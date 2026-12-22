import 'dart:io';

import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/errors.dart';
import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../../videos/data/native_media.dart';
import '../../videos/data/wav_reader.dart';
import '../domain/audio_convert.dart';
import '../domain/audio_merge.dart';
import '../domain/audio_trim.dart';
import 'mp3_writer.dart';
import 'sound_files.dart';
import 'sound_input.dart';
import 'sound_joiner.dart';

const audioMergeOperation = 'audio.merge';

@LazySingleton(as: AudioMerger)
class LocalAudioMerge implements AudioMerger {
  LocalAudioMerge(this._files, this._history, this._paths);
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;

  /// The system picker; replaced in tests.
  Future<List<PickedSound>> Function() choose = chooseSounds;

  @override
  Future<ConvertSelection> pick({
    required int limit,
    Set<String> kept = const {},
  }) async => pickSounds(
    await choose(),
    _files,
    limit: limit,
    kept: kept,
    refuse: (source) =>
        source.track.channels > 2 ? AudioFailure.surround : null,
  );

  @override
  Future<void> discard(AudioFile file) => _files.discardPicked(file.path);

  /// Every file is decoded and added to one WAV file, which is then encoded.
  @override
  Future<AudioFile> merge(
    AudioMerge job, {
    required bool Function() cancelled,
    required void Function(double? fraction) progress,
    required void Function() committing,
  }) => _files.withWorkspace((scratch) async {
    if (job.problem case final problem?) throw problem;
    if (!job.ready) throw AudioFailure.merge;
    if (cancelled()) throw AppFailure.cancelled;
    final format = job.format;
    final joined = SoundJoiner(
      File(p.join(scratch.path, 'joined.wav')),
      sampleRate: job.sampleRate,
      channels: job.channels,
    );
    // The share of the work before encoding, split by each file's length.
    final before = format == ClipFormat.wav ? .9 : .6;
    final total = job.sources.fold(
      0,
      (sum, source) => sum + source.track.duration.inMilliseconds,
    );
    var done = 0;
    for (final (index, source) in job.sources.indexed) {
      final length = source.track.duration.inMilliseconds;
      try {
        await _add(
          source,
          joined,
          scratch,
          gap: index == 0 ? Duration.zero : job.gap,
          level: job.level,
          cancelled: cancelled,
          progress: (part) => progress(before * (done + length * part) / total),
        );
      } on AudioFailure {
        throw MergeFileFailure(source.file.name);
      }
      done += length;
    }
    await joined.finish();
    if (cancelled()) throw AppFailure.cancelled;
    final output = await _encode(
      job,
      joined.file,
      scratch,
      cancelled: cancelled,
      progress: (part) => progress(before + (.9 - before) * part),
    );
    if (cancelled()) throw AppFailure.cancelled;
    final size = await output.length();
    if (size == 0 ||
        !await checkSound(
          output,
          format,
          expected: joined.duration,
          sampleRate: job.sampleRate,
        )) {
      throw AudioFailure.merge;
    }
    progress(.9);
    // A generic name keeps the originals' names out of history and shares.
    final name =
        'toolix-${DateTime.now().microsecondsSinceEpoch}.${format.extension}';
    final copy = await _files.save(
      operation: audioMergeOperation,
      name: name,
      chunks: output.openRead(),
      isCancelled: cancelled,
      onProgress: (bytes) => progress(.9 + .1 * bytes / size),
      onCommitting: committing,
    );
    return (path: copy.path, name: name, bytes: size);
  });

  static Future<void> _add(
    ConvertSource source,
    SoundJoiner joined,
    Directory scratch, {
    required Duration gap,
    required bool level,
    required bool Function() cancelled,
    required void Function(double part) progress,
  }) async {
    var wav = File(source.file.path);
    var before = 0.0;
    // A 16-bit WAV file is ready as it is.
    final decoded = await wavInfo(wav) == null;
    if (decoded) {
      before = .5;
      wav = File(p.join(scratch.path, 'sound.wav'));
      await decodeSound(
        source,
        wav,
        scratch,
        cancelled: cancelled,
        progress: (part) => part == null ? null : progress(part),
        share: before,
      );
      if (cancelled()) throw AppFailure.cancelled;
      if (!await checkSound(
        wav,
        ClipFormat.wav,
        expected: source.track.duration,
        sampleRate: source.track.sampleRate,
      )) {
        throw AudioFailure.merge;
      }
    }
    await joined.add(
      wav,
      gap: gap,
      level: level,
      cancelled: cancelled,
      progress: (part) => progress(before + (1 - before) * part),
    );
    // Only one decoded file takes space at a time.
    if (decoded) await wav.delete();
  }

  static Future<File> _encode(
    AudioMerge job,
    File wav,
    Directory scratch, {
    required bool Function() cancelled,
    required void Function(double part) progress,
  }) async {
    final format = job.format;
    if (format == ClipFormat.wav) return wav;
    final output = File(p.join(scratch.path, 'export.${format.extension}'));
    final kbps = job.kbps!;
    if (format == ClipFormat.mp3) {
      try {
        await encodeMp3(
          wav,
          output,
          kbps: kbps,
          cancelled: cancelled,
          progress: progress,
        );
      } on AudioFailure {
        throw AudioFailure.merge;
      }
      return output;
    }
    await runNative(
      videoChannel,
      'audio',
      {
        'input': wav.path,
        'output': output.path,
        'format': format.extension,
        'aac': false,
        'bitrate': kbps * 1000,
      },
      cancelled: cancelled,
      progress: (part) => part == null ? null : progress(part),
      failure: AudioFailure.merge,
      share: 1,
    );
    return output;
  }

  @override
  Future<List<AudioFile>> recent() =>
      recentSounds(_history, _paths, audioMergeOperation);

  @override
  Future<void> share(AudioFile copy, ShareOrigin origin) =>
      shareSounds([copy], origin);
}
