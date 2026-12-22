import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/errors.dart';
import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../../audio/data/sound_files.dart';
import '../../audio/data/sound_input.dart';
import '../../audio/data/sound_joiner.dart';
import '../../audio/domain/audio_trim.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../../videos/data/native_media.dart';
import '../../videos/data/wav_reader.dart';
import '../domain/image_text.dart' show SavedText;
import '../domain/transcript.dart';
import 'speech_parts.dart';
import 'text_files.dart';
import 'word_pieces.dart';

const _channel = MethodChannel('com.ma.toolix/text');

/// The shares of the work that decoding and resampling take.
const _decoding = .1, _resampling = .05;

@LazySingleton(as: TranscriptRepository)
class LocalTranscripts implements TranscriptRepository {
  LocalTranscripts(this._files, this._history, this._paths);
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;

  /// The system picker; replaced in tests.
  Future<PickedSound?> Function() choose = () async {
    final picked = await FilePicker.pickFile(type: FileType.audio);
    return picked == null ? null : (name: picked.name, path: picked.path);
  };

  @override
  Future<SpokenSound?> pick() async {
    final picked = await choose();
    if (picked == null) return null;
    final chosen = await pickSounds(
      [picked],
      _files,
      limit: 1,
      refuse: (source) => source.track.duration > transcriptLimit
          ? TranscriptFailure.tooLong
          : null,
    );
    if (chosen.failure case final failure?) throw _failure(failure);
    final (:file, :track, container: _) = chosen.sources.single;
    return (
      name: file.name,
      path: file.path,
      bytes: file.bytes,
      duration: track.duration,
      recorded: false,
    );
  }

  @override
  Future<String> listen(
    SpokenSound sound,
    SpokenLanguage language, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function(String text) heard,
  }) async {
    try {
      return await _files.withWorkspace((scratch) async {
        final wav = await _wav(sound, scratch, cancelled, progress);
        final plain = SoundJoiner(
          File(p.join(scratch.path, 'plain.wav')),
          sampleRate: speechRate,
          channels: 1,
        );
        await plain.add(
          wav,
          cancelled: cancelled,
          progress: (done) => progress(_decoding + _resampling * done),
        );
        await plain.finish();
        final words = await rootBundle.load(
          'assets/models/moonshine_${language.code}_words.bin',
        );
        if (cancelled()) throw AppFailure.cancelled;
        const before = _decoding + _resampling;
        try {
          final text = await _run(
            (
              token: RootIsolateToken.instance!,
              path: plain.file.path,
              language: language.code,
              words: TransferableTypedData.fromList([
                Uint8List.sublistView(words),
              ]),
            ),
            cancelled,
            (done, text) {
              progress(before + (1 - before) * done);
              if (text.isNotEmpty) heard(text);
            },
          );
          if (text.isEmpty) throw TranscriptFailure.noSpeech;
          return text;
        } finally {
          // Queued behind a run that was still going, so nothing outlives
          // this job.
          await _channel.invokeMethod<void>('close');
        }
      });
    } catch (error) {
      throw _failure(error);
    }
  }

  /// [sound] as 16-bit WAV. The original when it already is.
  static Future<File> _wav(
    SpokenSound sound,
    Directory scratch,
    bool Function() cancelled,
    void Function(double) progress,
  ) async {
    final file = File(sound.path);
    var info = await wavInfo(file);
    if (info != null) {
      if (info.channels > 2) throw TranscriptFailure.surround;
      return file;
    }
    final track = (await readSound(sound.path)).track;
    if (track == null) throw TranscriptFailure.noSound;
    final wav = File(p.join(scratch.path, 'decoded.wav'));
    await decodeSound(
      (
        file: (name: sound.name, path: sound.path, bytes: sound.bytes),
        track: track,
        container: await soundContainer(file),
      ),
      wav,
      scratch,
      cancelled: cancelled,
      progress: (done) => progress(done ?? 0),
      share: _decoding,
    );
    if (cancelled()) throw AppFailure.cancelled;
    info = await wavInfo(wav);
    if (info == null) throw TranscriptFailure.listen;
    if (info.channels > 2) throw TranscriptFailure.surround;
    return wav;
  }

  @override
  Future<void> discard(SpokenSound sound) => sound.recorded
      ? discardRecording(sound.path)
      : _files.discardPicked(sound.path);

  @override
  Future<SavedText> save(String text) async {
    try {
      return await saveText(_files, text, operation: transcriptOperation);
    } catch (error) {
      throw _failure(error, TranscriptFailure.save);
    }
  }

  @override
  Future<List<SavedText>> recent() =>
      recentTexts(_history, _paths, operation: transcriptOperation);

  @override
  Future<void> share(SavedText file, ShareOrigin origin) =>
      shareTextFile(file, origin);

  @override
  Future<void> shareText(String text, ShareOrigin origin) =>
      shareWords(text, origin);

  static Exception _failure(
    Object error, [
    Exception fallback = TranscriptFailure.listen,
  ]) => switch (error) {
    TranscriptFailure() => error,
    AudioFailure.noSound => TranscriptFailure.noSound,
    _ => switch (AppFailure.from(error)) {
      AppFailure.unreadable => fallback,
      final failure => failure,
    },
  };
}

/// Removes a recording and the folder that was made for it.
Future<void> discardRecording(String path) async {
  try {
    await File(path).parent.delete(recursive: true);
  } on FileSystemException {
    // The next launch removes what is left.
  }
}

typedef _Job = ({
  RootIsolateToken token,
  String path,
  String language,
  TransferableTypedData words,
});

/// How often a running job looks for a cancel.
const _cancelCheck = Duration(milliseconds: 100);

/// Listens in another isolate. Cancelling kills it. Completes only after the
/// isolate has exited.
Future<String> _run(
  _Job job,
  bool Function() cancelled,
  void Function(double fraction, String text) progress,
) async {
  final port = ReceivePort();
  final Isolate isolate;
  try {
    isolate = await Isolate.spawn(
      _work,
      (port.sendPort, job),
      onExit: port.sendPort,
      onError: port.sendPort,
    );
  } catch (_) {
    port.close();
    rethrow;
  }
  var killed = false;
  void check() {
    if (!killed && cancelled()) {
      killed = true;
      isolate.kill(priority: Isolate.immediate);
    }
  }

  final timer = Timer.periodic(_cancelCheck, (_) => check());
  String? text;
  Object? failure;
  try {
    await for (final message in port) {
      switch (message) {
        case (final double fraction, final String heard):
          check();
          if (!killed) progress(fraction, heard);
        case final String result:
          text = result;
        case final Exception error:
          failure = error;
        case null:
          port.close();
        default:
          // Uncaught errors arrive as two strings.
          failure ??= TranscriptFailure.listen;
      }
    }
  } finally {
    timer.cancel();
  }
  if (killed || cancelled()) throw AppFailure.cancelled;
  if (failure != null) throw failure;
  return text ?? (throw TranscriptFailure.listen);
}

Future<void> _work((SendPort, _Job) message) async {
  final (port, job) = message;
  try {
    BackgroundIsolateBinaryMessenger.ensureInitialized(job.token);
    final words = WordPieces.parse(job.words.materialize().asUint8List());
    final text = await transcribe(
      File(job.path),
      (samples) async => words.spell(
        await _channel.invokeMethod<Int32List>('listen', {
              'language': job.language,
              'samples': samples,
            }) ??
            const [],
      ),
      (fraction, text) => port.send((fraction, text)),
    );
    // The messenger's own port would keep this isolate alive.
    Isolate.exit(port, text);
  } catch (_) {
    Isolate.exit(port, TranscriptFailure.listen);
  }
}

/// The words in [wav], a 16 kHz mono file, one spoken piece at a time.
/// [hear] turns the samples of a piece into words.
Future<String> transcribe(
  File wav,
  Future<String> Function(Float32List samples) hear,
  void Function(double fraction, String text) progress,
) async {
  final info = await wavInfo(wav);
  if (info == null || info.sampleRate != speechRate || info.channels != 1) {
    throw const FormatException();
  }
  final sound = wav.openSync();
  try {
    final samples = info.bytes ~/ 2;
    Int16List read(int from, int to) {
      sound.setPositionSync(info.start + from * 2);
      return Int16List.sublistView(sound.readSync((to - from) * 2));
    }

    final levels = SpeechLevels();
    const step = speechRate * 10;
    for (var at = 0; at < samples; at += step) {
      levels.add(read(at, at + step < samples ? at + step : samples));
    }
    final parts = speechParts(levels.finish(), samples);
    final text = StringBuffer();
    for (final part in parts) {
      final pcm = read(part.start, part.end);
      final piece = Float32List(pcm.length);
      for (var i = 0; i < pcm.length; i++) {
        piece[i] = pcm[i] / 32768;
      }
      final words = withoutEchoes(await hear(piece));
      if (words.isNotEmpty) {
        if (text.isNotEmpty) text.write(part.paragraph ? '\n' : ' ');
        text.write(words);
      }
      progress(part.end / samples, '$text');
    }
    return '$text';
  } finally {
    sound.closeSync();
  }
}
