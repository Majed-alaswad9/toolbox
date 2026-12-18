import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/services/errors.dart';
import '../../../core/services/local_files.dart';
import '../domain/video.dart';
import 'video_container.dart';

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

  @override
  Future<VideoSize> inspect(String path) async {
    try {
      final result = await _channel.invokeMapMethod<String, int>('inspect', {
        'input': path,
      });
      if (result case {'width': final int w, 'height': final int h}
          when w > 0 && h > 0) {
        return (width: w, height: h);
      }
    } on MissingPluginException {
      throw VideoFailure.readerMissing;
    } on PlatformException catch (e) {
      if (e.code == 'ENOSPC') throw AppFailure.storageFull;
    }
    throw AppFailure.unsupported;
  }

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
    final format = job is VideoConversion ? job.output : VideoFormat.mp4;
    final output = File(p.join(scratch.path, 'export.${format.extension}'));
    if (cancelled()) throw AppFailure.cancelled;
    if (job is VideoResize && job.unchanged) throw VideoFailure.resize;
    await _encode(source.path, output.path, job, cancelled, progress);
    if (cancelled()) throw AppFailure.cancelled;
    final size = await output.length();
    if (size == 0) throw VideoFailure.encoding;
    if (job is VideoResize) {
      if (await inspect(output.path) != job.target) throw VideoFailure.resize;
    } else if (job is VideoConversion) {
      final info = await _conversionInfo(output.path);
      if (info.size != job.size ||
          (job.audio && !info.audio) ||
          await videoContainer(output) != job.output) {
        throw VideoFailure.convert;
      }
    } else if (size >= source.bytes) {
      throw VideoFailure.noReduction;
    }
    final name =
        'toolix-${DateTime.now().microsecondsSinceEpoch}.${format.extension}';
    progress(.9);
    final copy = await _files.save(
      operation: switch (job) {
        VideoResize() => 'video.resize',
        VideoQuality() => 'video.compress',
        VideoConversion() => 'video.convert',
      },
      name: name,
      chunks: output.openRead(),
      isCancelled: cancelled,
      onCommitting: committing,
      onProgress: (bytes) => progress(.9 + .1 * bytes / size),
    );
    return (path: copy.path, name: name, bytes: size);
  });

  // Poll only during the native export. Await its terminal reply before
  // releasing the workspace, even if the screen has been closed.
  Future<void> _encode(
    String input,
    String output,
    VideoJob job,
    bool Function() cancelled,
    void Function(double?) progress,
  ) async {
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
          if (timer.isActive && value != null) progress(.9 * value);
        }
      } on PlatformException {
        // The export reply is authoritative.
      } finally {
        polling = false;
      }
    });
    try {
      await _channel.invokeMethod<void>(
        switch (job) {
          VideoResize() => 'resize',
          VideoQuality() => 'compress',
          VideoConversion() => 'convert',
        },
        {
          'input': input,
          'output': output,
          if (job is VideoQuality) 'quality': job.name,
          if (job is VideoConversion) 'format': job.output.extension,
          if (job is VideoResize) ...{
            'width': job.target.width,
            'height': job.target.height,
          },
        },
      );
    } on MissingPluginException {
      throw VideoFailure.readerMissing;
    } on PlatformException catch (e) {
      if (cancelled()) throw AppFailure.cancelled;
      if (e.code == 'ENOSPC') throw AppFailure.storageFull;
      if (job is VideoConversion) throw VideoFailure.convert;
      throw job is VideoResize ? VideoFailure.resize : VideoFailure.encoding;
    } finally {
      timer.cancel();
    }
  }

  @override
  Future<void> share(VideoFile copy, Rect origin) async {
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            copy.path,
            mimeType: VideoFormat.values
                .firstWhere((f) => copy.name.endsWith('.${f.extension}'))
                .mime,
          ),
        ],
        sharePositionOrigin: origin,
      ),
    );
    if (result.status == ShareResultStatus.unavailable) {
      throw VideoFailure.share;
    }
  }
}
