import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/errors.dart';
import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../../videos/data/native_media.dart';
import '../domain/audio_trim.dart';
import 'frame_cutter.dart';
import 'sound_files.dart';

const audioTrimOperation = 'audio.trim';

@LazySingleton(as: AudioRepository)
class LocalAudio implements AudioRepository {
  LocalAudio(this._files, this._history, this._paths);
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;
  static const _channel = MethodChannel('com.ma.toolix/audio');

  /// The system picker; replaced in tests.
  Future<({String name, String? path})?> Function() choose = () async {
    final picked = await FilePicker.pickFile(type: FileType.audio);
    return picked == null ? null : (name: picked.name, path: picked.path);
  };

  /// A cut copy of raw AAC being played, and where it starts in the file.
  ({Directory folder, Duration start})? _preview;

  @override
  Future<AudioFile?> pick() async {
    final picked = await choose();
    if (picked == null) return null;
    final path = picked.path;
    if (path == null) throw AppFailure.unreadable;
    try {
      final bytes = await File(path).length();
      if (bytes == 0) throw AppFailure.unsupported;
      return (name: picked.name, path: path, bytes: bytes);
    } catch (error) {
      await _files.discardPicked(path);
      throw AppFailure.from(error);
    }
  }

  @override
  Future<void> discard(AudioFile file) => _files.discardPicked(file.path);

  @override
  Future<AudioSource> open(
    AudioFile file, {
    required bool Function() cancelled,
    required void Function(double?) progress,
  }) async {
    final track =
        (await readSound(file.path)).track ?? (throw AudioFailure.noSound);
    final container = await soundContainer(File(file.path));
    if (cancelled()) throw AppFailure.cancelled;
    final levels = await runNative(
      _channel,
      'waveform',
      {'input': file.path},
      cancelled: cancelled,
      progress: progress,
      failure: AppFailure.unsupported,
      share: 1,
    );
    if (cancelled()) throw AppFailure.cancelled;
    if (levels
        case {'duration': final int duration, 'peaks': final Uint8List peaks}
        when duration > 0 && peaks.isNotEmpty) {
      return AudioSource(
        file: file,
        track: (
          // Counted while decoding. The file's own claim can be a guess.
          duration: Duration(milliseconds: duration),
          aac: track.aac,
          sampleRate: track.sampleRate,
          channels: track.channels,
        ),
        container: container,
        waveform: Waveform(peaks),
      );
    }
    throw AppFailure.unsupported;
  }

  @override
  Future<AudioFile> trim(
    AudioTrim job, {
    required bool Function() cancelled,
    required void Function(double?) progress,
    required void Function() committing,
  }) => _files.withWorkspace((scratch) async {
    final format = job.format;
    final output = File(p.join(scratch.path, 'export.${format.extension}'));
    if (cancelled()) throw AppFailure.cancelled;
    final Duration expected;
    if (format == ClipFormat.mp3) {
      final cut = await cutFrames(
        File(job.source.file.path),
        output,
        start: job.start,
        end: job.end,
        cancelled: cancelled,
        progress: (fraction) => progress(.9 * fraction),
      );
      if ((await countFrames(output)).frames != cut.frames) {
        throw AudioFailure.trim;
      }
      expected = cut.duration;
    } else {
      expected = await _export(job, scratch, output, cancelled, progress);
    }
    if (cancelled()) throw AppFailure.cancelled;
    final size = await output.length();
    if (size == 0 ||
        !await checkSound(
          output,
          format,
          expected: expected,
          sampleRate: job.source.track.sampleRate,
        )) {
      throw AudioFailure.trim;
    }
    progress(.9);
    // A generic name keeps the original's name out of history and shares.
    final name =
        'toolix-${DateTime.now().microsecondsSinceEpoch}.${format.extension}';
    final copy = await _files.save(
      operation: audioTrimOperation,
      name: name,
      chunks: output.openRead(),
      isCancelled: cancelled,
      onCommitting: committing,
      onProgress: (bytes) => progress(.9 + .1 * bytes / size),
    );
    return (path: copy.path, name: name, bytes: size);
  });

  Future<Duration> _export(
    AudioTrim job,
    Directory scratch,
    File output,
    bool Function() cancelled,
    void Function(double?) progress,
  ) async {
    var input = job.source.file.path;
    var expected = job.length;
    // Raw AAC has no index to find a time with, so its frames are cut first.
    final raw = job.source.container == SoundContainer.adts;
    if (raw) {
      final clip = File(p.join(scratch.path, 'clip.aac'));
      expected = (await _cutRaw(job, clip, cancelled)).duration;
      input = clip.path;
    }
    final wav = job.format == ClipFormat.wav;
    await runNative(
      videoChannel,
      'audio',
      {
        'input': input,
        // WAV is captured while a throwaway M4A is encoded.
        'output': wav ? p.join(scratch.path, 'audio.m4a') : output.path,
        if (wav) 'wav': output.path,
        'format': job.format.extension,
        'aac': job.source.track.aac,
        if (!raw) ...{
          'start': job.start.inMilliseconds,
          'end': job.end.inMilliseconds,
        },
      },
      cancelled: cancelled,
      progress: progress,
      failure: AudioFailure.trim,
    );
    return expected;
  }

  static Future<FrameCount> _cutRaw(
    AudioTrim job,
    File output, [
    bool Function()? cancelled,
  ]) => cutFrames(
    File(job.source.file.path),
    output,
    start: job.start,
    end: job.end,
    cancelled: cancelled ?? () => false,
    progress: (_) {},
  );

  @override
  Future<void> play(AudioTrim part) async {
    await stop();
    var input = part.source.file.path;
    var (start, end) = (part.start, part.end);
    try {
      if (part.source.container == SoundContainer.adts) {
        final folder = await (await _paths.temporary()).createTemp(
          'toolix-work-',
        );
        _preview = (folder: folder, start: start);
        final clip = File(p.join(folder.path, 'preview.aac'));
        end = (await _cutRaw(part, clip)).duration;
        start = Duration.zero;
        input = clip.path;
      }
      await _channel.invokeMethod<void>('play', {
        'input': input,
        'start': start.inMilliseconds,
        'end': end.inMilliseconds,
      });
    } catch (_) {
      await _releasePreview();
      throw AudioFailure.playback;
    }
  }

  @override
  Future<Duration?> position() async {
    final int? time;
    try {
      time = await _channel.invokeMethod<int>('position');
    } on PlatformException {
      return null;
    }
    if (time == null) {
      await _releasePreview();
      return null;
    }
    return Duration(milliseconds: time) + (_preview?.start ?? Duration.zero);
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException {
      // Nothing was playing.
    } on MissingPluginException {
      // Reported when the file is opened.
    }
    await _releasePreview();
  }

  Future<void> _releasePreview() async {
    final preview = _preview;
    _preview = null;
    try {
      await preview?.folder.delete(recursive: true);
    } on FileSystemException {
      // The next launch removes what is left.
    }
  }

  @override
  Future<List<AudioFile>> recent() =>
      recentSounds(_history, _paths, audioTrimOperation);

  @override
  Future<void> share(AudioFile copy, ShareOrigin origin) =>
      shareSounds([copy], origin);
}
