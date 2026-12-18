import 'dart:async';
import 'dart:io';
import 'dart:math' show max;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/services/errors.dart';
import '../../../core/services/local_files.dart';
import '../domain/details.dart';
import '../domain/merge.dart';
import '../domain/video.dart';
import 'gif_writer.dart';
import 'video_container.dart';
import 'wav_reader.dart';

@LazySingleton(as: VideoRepository)
class LocalVideos implements VideoRepository {
  LocalVideos(this._files);
  final LocalFiles _files;
  static const _channel = MethodChannel('com.ma.toolix/video');

  @override
  Future<VideoFile?> pick({bool fromFiles = false}) async {
    final picked = await FilePicker.pickFile(
      type: fromFiles ? FileType.any : FileType.video,
    );
    if (picked == null) return null;
    final path = picked.path;
    if (path == null) throw AppFailure.unreadable;
    final file = File(path);
    try {
      final bytes = await file.length();
      if (bytes == 0) throw AppFailure.unsupported;
      return (name: picked.name, path: file.path, bytes: bytes);
    } catch (e) {
      await _discard(file);
      throw AppFailure.from(e);
    }
  }

  Future<void> _discard(File file) async {
    if (!Platform.isIOS) return _files.discardTemporary(file.path);
    try {
      // Darwin gives each pick a private subdirectory outside the app cache.
      final root = p.join(Directory.systemTemp.path, 'flutter_file_picker');
      if (p.equals(
        await file.parent.parent.resolveSymbolicLinks(),
        await Directory(root).resolveSymbolicLinks(),
      )) {
        await file.delete();
        await file.parent.delete();
      }
    } on FileSystemException {
      // The OS may have evicted the temporary copy.
    }
  }

  @override
  Future<void> discard(VideoFile source) => _discard(File(source.path));

  /// Display size after rotation, and the length in milliseconds.
  Future<Map<String, int>> _metadata(String path) async {
    try {
      final result = await _channel.invokeMapMethod<String, int>('inspect', {
        'input': path,
      });
      if (result case {'width': final int w, 'height': final int h}
          when w > 0 && h > 0) {
        return result;
      }
    } on MissingPluginException {
      throw VideoFailure.readerMissing;
    } on PlatformException catch (e) {
      if (e.code == 'ENOSPC') throw AppFailure.storageFull;
    }
    throw AppFailure.unsupported;
  }

  @override
  Future<VideoSize> inspect(String path) async {
    final result = await _metadata(path);
    return (width: result['width']!, height: result['height']!);
  }

  @override
  Future<VideoGif> gif(String path) async {
    final result = await _metadata(path);
    final duration = result['duration'] ?? 0;
    if (duration <= 0) throw AppFailure.unsupported;
    return VideoGif.initial((
      width: result['width']!,
      height: result['height']!,
    ), Duration(milliseconds: duration));
  }

  /// The first sound track, if any, and whether the file also has a picture.
  Future<({AudioTrack? track, bool video})> _audioInfo(String path) async {
    try {
      final result = await _channel.invokeMapMethod<String, Object?>(
        'audioInfo',
        {'input': path},
      );
      if (result case {'audio': final bool audio, 'video': final bool video}) {
        if (!audio) return (track: null, video: video);
        if (result
            case {
              'duration': final int duration,
              'aac': final bool aac,
              'rate': final int rate,
              'channels': final int channels,
            }
            when duration > 0 && rate > 0 && channels > 0) {
          return (
            track: (
              duration: Duration(milliseconds: duration),
              aac: aac,
              sampleRate: rate,
              channels: channels,
            ),
            video: video,
          );
        }
      }
    } on MissingPluginException {
      throw VideoFailure.readerMissing;
    } on PlatformException catch (e) {
      if (e.code == 'ENOSPC') throw AppFailure.storageFull;
    }
    throw AppFailure.unsupported;
  }

  @override
  Future<VideoAudio> audio(String path) async {
    final info = await _audioInfo(path);
    return VideoAudio(info.track ?? (throw VideoFailure.noAudio));
  }

  /// Encoders may pad or trim a few audio frames at either end.
  static bool _sameLength(Duration a, Duration b) =>
      (a - b).abs() <=
      Duration(
        milliseconds: (b.inMilliseconds * .05).round().clamp(500, 1 << 31),
      );

  Future<({VideoSize size, bool audio, List<VideoFormat> formats})>
  _conversionInfo(String path) async {
    try {
      final result = await _channel.invokeMapMethod<String, Object?>(
        'conversionInfo',
        {'input': path},
      );
      if (result
          case {
            'width': final int w,
            'height': final int h,
            'audio': final bool audio,
            'formats': final List<Object?> formats,
          }
          when w > 0 && h > 0) {
        return (
          size: (width: w, height: h),
          audio: audio,
          formats: [
            for (final f in VideoFormat.values)
              if (formats.contains(f.extension)) f,
          ],
        );
      }
    } on MissingPluginException {
      throw VideoFailure.readerMissing;
    } on PlatformException catch (e) {
      if (e.code == 'ENOSPC') throw AppFailure.storageFull;
    }
    throw AppFailure.unsupported;
  }

  @override
  Future<VideoConversion> conversion(String path) async {
    final info = await _conversionInfo(path);
    return VideoConversion(
      input: await videoContainer(File(path)),
      size: info.size,
      audio: info.audio,
      formats: info.formats,
    );
  }

  @override
  Future<VideoFile> process(
    VideoFile source,
    VideoJob job, {
    required bool Function() cancelled,
    required void Function(double?) progress,
    required void Function() committing,
  }) => _files.withWorkspace((scratch) async {
    final extension = switch (job) {
      VideoConversion() => job.output.extension,
      VideoGif() => 'gif',
      VideoAudio() => job.format.extension,
      _ => VideoFormat.mp4.extension,
    };
    final output = File(p.join(scratch.path, 'export.$extension'));
    if (cancelled()) throw AppFailure.cancelled;
    if (job is VideoResize && job.unchanged) throw VideoFailure.resize;
    if (job is VideoGif) {
      await _gif(source.path, scratch, output, job, cancelled, progress);
    } else if (job is VideoAudio) {
      final wav = job.format == AudioFormat.wav;
      await _encode(
        'audio',
        {
          'input': source.path,
          // WAV is captured while a throwaway M4A is encoded.
          'output': wav ? p.join(scratch.path, 'audio.m4a') : output.path,
          if (wav) 'wav': output.path,
          'format': job.format.extension,
          'aac': job.track.aac,
        },
        cancelled: cancelled,
        progress: progress,
        failure: VideoFailure.audio,
      );
    } else {
      await _encode(
        switch (job) {
          VideoResize() => 'resize',
          VideoConversion() => 'convert',
          _ => 'compress',
        },
        {
          'input': source.path,
          'output': output.path,
          if (job is VideoQuality) 'quality': job.name,
          if (job is VideoConversion) 'format': job.output.extension,
          if (job is VideoResize) ...{
            'width': job.target.width,
            'height': job.target.height,
          },
        },
        cancelled: cancelled,
        progress: progress,
        failure: switch (job) {
          VideoConversion() => VideoFailure.convert,
          VideoResize() => VideoFailure.resize,
          _ => VideoFailure.encoding,
        },
      );
    }
    if (cancelled()) throw AppFailure.cancelled;
    final size = await output.length();
    if (size == 0) throw VideoFailure.encoding;
    switch (job) {
      case VideoResize():
        if (await inspect(output.path) != job.target) {
          throw VideoFailure.resize;
        }
      case VideoConversion():
        final info = await _conversionInfo(output.path);
        if (info.size != job.size ||
            (job.audio && !info.audio) ||
            await videoContainer(output) != job.output) {
          throw VideoFailure.convert;
        }
      case VideoGif():
        if (await gifSize(output) != job.target) throw VideoFailure.gif;
      case VideoAudio(format: AudioFormat.wav):
        final info = await wavInfo(output);
        if (info == null || !_sameLength(info.duration, job.track.duration)) {
          throw VideoFailure.audio;
        }
      case VideoAudio():
        final info = await _audioInfo(output.path);
        if (info.video ||
            info.track == null ||
            !_sameLength(info.track!.duration, job.track.duration) ||
            await videoContainer(output) != VideoFormat.mp4) {
          throw VideoFailure.audio;
        }
      case VideoQuality():
        if (size >= source.bytes) throw VideoFailure.noReduction;
    }
    return _save(
      output,
      size,
      switch (job) {
        VideoResize() => 'video.resize',
        VideoQuality() => 'video.compress',
        VideoConversion() => 'video.convert',
        VideoGif() => 'video.gif',
        VideoAudio() => 'video.audio',
      },
      cancelled: cancelled,
      progress: progress,
      committing: committing,
    );
  });

  /// Streams a checked export into the app's files and history. The last
  /// tenth of progress covers the copy.
  Future<VideoFile> _save(
    File output,
    int size,
    String operation, {
    required bool Function() cancelled,
    required void Function(double?) progress,
    required void Function() committing,
  }) async {
    final name =
        'toolix-${DateTime.now().microsecondsSinceEpoch}${p.extension(output.path)}';
    progress(.9);
    final copy = await _files.save(
      operation: operation,
      name: name,
      chunks: output.openRead(),
      isCancelled: cancelled,
      onCommitting: committing,
      onProgress: (bytes) => progress(.9 + .1 * bytes / size),
    );
    return (path: copy.path, name: name, bytes: size);
  }

  @override
  Future<VideoDetails> details(VideoFile file) async {
    final Map<String, Object?>? result;
    try {
      result = await _channel.invokeMapMethod<String, Object?>('details', {
        'input': file.path,
      });
    } on MissingPluginException {
      throw VideoFailure.readerMissing;
    } on PlatformException catch (e) {
      if (e.code == 'ENOSPC') throw AppFailure.storageFull;
      throw AppFailure.unsupported;
    }
    if (result
        case {
          'width': final int width,
          'height': final int height,
          'duration': final int duration,
          'codec': final String codec,
        }
        when width > 0 && height > 0 && duration > 0) {
      final rate = (result['frameRate'] as num?)?.toDouble();
      return VideoDetails(
        file: file,
        container: await videoContainer(File(file.path)),
        size: (width: width, height: height),
        duration: Duration(milliseconds: duration),
        codec: codec,
        frameRate: rate != null && rate > 0 && rate < 1000 ? rate : null,
        hdr: result['hdr'] == true,
        sound: switch (result) {
          {
            'audioCodec': final String codec,
            'sampleRate': final int rate,
            'channels': final int channels,
          } =>
            (codec: codec, sampleRate: rate, channels: channels),
          _ => null,
        },
      );
    }
    throw AppFailure.unsupported;
  }

  @override
  Future<({List<VideoFile> files, int failed})> pickMany({
    bool fromFiles = false,
  }) async {
    final picked = await FilePicker.pickFiles(
      type: fromFiles ? FileType.any : FileType.video,
    );
    final files = <VideoFile>[];
    var failed = 0;
    for (final entry in picked) {
      final path = entry.path;
      if (path == null) {
        failed++;
        continue;
      }
      final file = File(path);
      try {
        final bytes = await file.length();
        if (bytes == 0) throw AppFailure.unsupported;
        files.add((name: entry.name, path: file.path, bytes: bytes));
      } catch (_) {
        failed++;
        await _discard(file);
      }
    }
    return (files: files, failed: failed);
  }

  @override
  Future<MergeClip> clip(VideoFile file) async {
    final metadata = await _metadata(file.path);
    final duration = metadata['duration'] ?? 0;
    if (duration <= 0) throw AppFailure.unsupported;
    final sound = await _audioInfo(file.path);
    return MergeClip(
      file,
      (width: metadata['width']!, height: metadata['height']!),
      Duration(milliseconds: duration),
      audio: sound.track != null,
    );
  }

  @override
  Future<VideoFile> merge(
    VideoMerge job, {
    required bool Function() cancelled,
    required void Function(double?) progress,
    required void Function() committing,
  }) => _files.withWorkspace((scratch) async {
    if (!job.ready) throw VideoFailure.merge;
    final output = File(p.join(scratch.path, 'export.mp4'));
    if (cancelled()) throw AppFailure.cancelled;
    final frame = job.frame;
    await _encode(
      'merge',
      {
        'inputs': [for (final clip in job.clips) clip.file.path],
        'output': output.path,
        'width': frame.width,
        'height': frame.height,
        'audio': job.audio,
      },
      cancelled: cancelled,
      progress: progress,
      failure: VideoFailure.merge,
    );
    if (cancelled()) throw AppFailure.cancelled;
    final size = await output.length();
    if (size == 0) throw VideoFailure.merge;
    final metadata = await _metadata(output.path);
    final length = Duration(milliseconds: metadata['duration'] ?? 0);
    final expected = job.duration;
    final slack = Duration(
      milliseconds: max(1000, expected.inMilliseconds * 3 ~/ 100),
    );
    if ((metadata['width'], metadata['height']) !=
            (frame.width, frame.height) ||
        (length - expected).abs() > slack ||
        (job.audio && (await _audioInfo(output.path)).track == null) ||
        await videoContainer(output) != VideoFormat.mp4) {
      throw VideoFailure.merge;
    }
    return _save(
      output,
      size,
      'video.merge',
      cancelled: cancelled,
      progress: progress,
      committing: committing,
    );
  });

  /// The native reader writes scaled RGB frames. Dart then encodes the GIF.
  Future<void> _gif(
    String input,
    Directory scratch,
    File output,
    VideoGif job,
    bool Function() cancelled,
    void Function(double?) progress,
  ) async {
    final frames = p.join(scratch.path, 'frames.rgb');
    final size = job.target;
    final result = await _encode(
      'gif',
      {
        'input': input,
        // Android encodes a throwaway video while it reads the frames.
        'output': p.join(scratch.path, 'frames.mp4'),
        'frames': frames,
        'start': job.start.inMilliseconds,
        'end': job.end.inMilliseconds,
        'rate': job.rate,
        'width': size.width,
        'height': size.height,
      },
      cancelled: cancelled,
      progress: progress,
      failure: VideoFailure.gif,
      share: .5,
    );
    if (cancelled()) throw AppFailure.cancelled;
    final timestamps = switch (result) {
      {'timestamps': final List<Object?> list} =>
        list.whereType<int>().toList(),
      _ => const <int>[],
    };
    if (timestamps.isEmpty ||
        await File(frames).length() !=
            timestamps.length * gifFrameBytes(size)) {
      throw VideoFailure.gif;
    }
    await encodeGif(
      frames: frames,
      output: output.path,
      size: size,
      delays: gifDelays(timestamps, job.rate),
      cancelled: cancelled,
      progress: (fraction) => progress(.5 + .4 * fraction),
    );
  }

  // Poll only during the native export. Await its terminal reply before
  // releasing the workspace, even if the screen has been closed.
  Future<Object?> _encode(
    String method,
    Map<String, Object?> arguments, {
    required bool Function() cancelled,
    required void Function(double?) progress,
    required VideoFailure failure,
    double share = .9,
  }) async {
    var polling = false;
    final timer = Timer.periodic(const Duration(milliseconds: 250), (
      timer,
    ) async {
      if (polling) return;
      polling = true;
      try {
        if (cancelled()) {
          await _channel.invokeMethod<void>('cancel');
          timer.cancel();
        } else {
          final value = await _channel.invokeMethod<double>('progress');
          if (timer.isActive && value != null) progress(share * value);
        }
      } on PlatformException {
        // The export reply is authoritative.
      } finally {
        polling = false;
      }
    });
    try {
      return await _channel.invokeMethod<Object?>(method, arguments);
    } on MissingPluginException {
      throw VideoFailure.readerMissing;
    } on PlatformException catch (e) {
      if (cancelled()) throw AppFailure.cancelled;
      if (e.code == 'ENOSPC') throw AppFailure.storageFull;
      throw failure;
    } finally {
      timer.cancel();
    }
  }

  @override
  Future<void> share(VideoFile copy, Rect origin) async {
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(copy.path, mimeType: _mime(copy.name))],
        sharePositionOrigin: origin,
      ),
    );
    if (result.status == ShareResultStatus.unavailable) {
      throw VideoFailure.share;
    }
  }

  static String _mime(String name) {
    final extension = p.extension(name).replaceFirst('.', '');
    if (extension == 'gif') return 'image/gif';
    for (final format in AudioFormat.values) {
      if (format.extension == extension) return format.mime;
    }
    return VideoFormat.values.firstWhere((f) => f.extension == extension).mime;
  }
}
