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
import '../domain/audio_trim.dart';
import 'mp3_writer.dart';
import 'sound_files.dart';
import 'sound_input.dart';

const audioConvertOperation = 'audio.convert';

@LazySingleton(as: AudioConverter)
class LocalAudioConvert implements AudioConverter {
  LocalAudioConvert(this._files, this._history, this._paths);
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;

  /// The system picker; replaced in tests.
  Future<List<PickedSound>> Function() choose = chooseSounds;

  @override
  Future<ConvertSelection> pick({
    required int limit,
    Set<String> kept = const {},
  }) async => pickSounds(await choose(), _files, limit: limit, kept: kept);

  @override
  Future<void> discard(AudioFile file) => _files.discardPicked(file.path);

  @override
  Future<AudioFile> convert(
    ConvertSource source,
    AudioConversion conversion, {
    required bool Function() cancelled,
    required void Function(double?) progress,
  }) => _files.withWorkspace((scratch) async {
    if (conversion.problem(source) case final problem?) throw problem;
    final format = conversion.format;
    final output = File(p.join(scratch.path, 'export.${format.extension}'));
    if (cancelled()) throw AppFailure.cancelled;
    switch (format) {
      case ClipFormat.mp3:
        await _mp3(
          source,
          output,
          scratch,
          kbps: conversion.kbps(source)!,
          cancelled: cancelled,
          progress: progress,
        );
      case ClipFormat.wav:
        await decodeSound(
          source,
          output,
          scratch,
          cancelled: cancelled,
          progress: progress,
          share: .9,
        );
      case ClipFormat.m4a:
        final copies = conversion.copies(source);
        await runNative(
          videoChannel,
          'audio',
          {
            'input': source.file.path,
            'output': output.path,
            'format': format.extension,
            'aac': copies,
            if (conversion.kbps(source) case final kbps?)
              'bitrate': kbps * 1000,
          },
          cancelled: cancelled,
          progress: progress,
          failure: AudioFailure.convert,
        );
    }
    if (cancelled()) throw AppFailure.cancelled;
    final size = await output.length();
    if (size == 0 ||
        !await checkSound(
          output,
          format,
          expected: source.track.duration,
          sampleRate: source.track.sampleRate,
        )) {
      throw AudioFailure.convert;
    }
    progress(.9);
    // A generic name keeps the original's name out of history and shares.
    final name =
        'toolix-${DateTime.now().microsecondsSinceEpoch}.${format.extension}';
    final copy = await _files.save(
      operation: audioConvertOperation,
      name: name,
      chunks: output.openRead(),
      isCancelled: cancelled,
      onProgress: (bytes) => progress(.9 + .1 * bytes / size),
    );
    return (path: copy.path, name: name, bytes: size);
  });

  /// The system decodes the sound to WAV, and LAME encodes that.
  static Future<void> _mp3(
    ConvertSource source,
    File output,
    Directory scratch, {
    required int kbps,
    required bool Function() cancelled,
    required void Function(double?) progress,
  }) async {
    var wav = File(source.file.path);
    var before = 0.0;
    // A 16-bit WAV file is ready as it is.
    if (await wavInfo(wav) == null) {
      wav = File(p.join(scratch.path, 'sound.wav'));
      before = .5;
      await decodeSound(
        source,
        wav,
        scratch,
        cancelled: cancelled,
        progress: progress,
        share: before,
      );
      if (cancelled()) throw AppFailure.cancelled;
    }
    await encodeMp3(
      wav,
      output,
      kbps: kbps,
      cancelled: cancelled,
      progress: (fraction) => progress(before + (.9 - before) * fraction),
    );
  }

  @override
  Future<List<AudioFile>> recent() =>
      recentSounds(_history, _paths, audioConvertOperation);

  @override
  Future<void> share(List<AudioFile> copies, ShareOrigin origin) =>
      shareSounds(copies, origin);
}
