import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/errors.dart';
import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../../audio/data/sound_export.dart';
import '../../audio/data/sound_files.dart';
import '../../audio/data/sound_joiner.dart';
import '../../audio/domain/audio_convert.dart';
import '../../audio/domain/audio_trim.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../../videos/data/native_media.dart';
import '../../videos/data/wav_reader.dart';
import '../domain/speech.dart';
import 'speech_pieces.dart';

/// Between two pieces, on top of the little silence a voice ends with.
const _gap = Duration(milliseconds: 250);

/// One short word can be over before a player has started.
const _shortest = Duration(milliseconds: 600);

@LazySingleton(as: SpeechRepository)
class LocalSpeech implements SpeechRepository {
  LocalSpeech(this._files, this._history, this._paths);
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;
  static const _channel = MethodChannel('com.ma.toolix/speech');

  /// Swept at the next launch if the app is killed.
  static const _draft = 'toolix-work-';

  @override
  bool get hasVoiceSettings => Platform.isAndroid;

  @override
  Future<List<Voice>> voices(String language) async {
    final List<Object?> found;
    try {
      found =
          await _channel.invokeListMethod<Object?>('voices', {
            'language': language,
          }) ??
          const [];
    } on PlatformException {
      throw SpeechFailure.voices;
    } on MissingPluginException {
      throw SpeechFailure.voices;
    }
    return List.unmodifiable([
      for (final voice in found)
        if (voice case {
          'id': final String id,
          'language': final String language,
          'languageName': final String languageName,
          'name': final String? name,
          'quality': final int quality,
        })
          Voice(
            id: id,
            language: language,
            languageName: languageName,
            name: name,
            quality: quality,
          ),
    ]);
  }

  @override
  Future<AudioSource> speak(
    SpeechRequest request, {
    required bool Function() cancelled,
    required void Function(double) progress,
  }) => _files.withWorkspace((scratch) async {
    final pieces = speechPieces(request.text);
    final total = pieces.fold(0, (sum, piece) => sum + piece.length);
    final folder = await (await _paths.temporary()).createTemp(_draft);
    try {
      final output = File(p.join(folder.path, 'speech.wav'));
      SoundJoiner? speech;
      var done = 0;
      for (final (index, piece) in pieces.indexed) {
        if (cancelled()) throw AppFailure.cancelled;
        final part = File(p.join(scratch.path, '$index.wav'));
        try {
          await runNative(
            _channel,
            'speak',
            {
              'text': piece,
              'voice': request.voice.id,
              'speed': request.speed,
              'pitch': request.pitch.factor,
              'output': part.path,
            },
            cancelled: cancelled,
            progress: (_) {},
            failure: SpeechFailure.speak,
          );
        } on SpeechFailure {
          // Some engines refuse a line of marks that others pass over.
          if (spokenCharacters(piece) > 0) rethrow;
        }
        if (cancelled()) throw AppFailure.cancelled;
        if (await _heard(part, piece) case final info?) {
          speech ??= SoundJoiner(
            output,
            sampleRate: info.sampleRate,
            channels: info.channels,
          );
          await speech.add(
            part,
            gap: speech.duration == Duration.zero ? Duration.zero : _gap,
            cancelled: cancelled,
            progress: (_) {},
          );
        }
        if (await part.exists()) await part.delete();
        progress((done += piece.length) / total);
      }
      if (cancelled()) throw AppFailure.cancelled;
      // Nothing but marks that no voice reads.
      if (speech == null) throw SpeechFailure.unreadable;
      await speech.pad(_shortest);
      await speech.finish();
      return AudioSource(
        file: (
          name: p.basename(output.path),
          path: output.path,
          bytes: await output.length(),
        ),
        track: (
          duration: speech.duration,
          aac: false,
          sampleRate: speech.sampleRate,
          channels: speech.channels,
        ),
        container: SoundContainer.wav,
        waveform: Waveform(Uint8List(0)),
      );
    } catch (_) {
      await _delete(folder);
      rethrow;
    }
  });

  /// The format of a spoken [piece], or null when it holds nothing to say.
  /// Voices skip letters they don't know without reporting an error.
  static Future<WavInfo?> _heard(File part, String piece) async {
    final characters = spokenCharacters(piece);
    final info = await part.exists() ? await wavInfo(part) : null;
    if (info == null) {
      if (characters == 0) return null;
      // An empty file is silence. Anything else is a format we can't read.
      final bytes = await part.exists() ? await part.length() : 0;
      throw bytes <= 4096 ? SpeechFailure.unreadable : SpeechFailure.speak;
    }
    final path = part.path;
    final loud = await Isolate.run(() => _loud(path, info));
    // Even at double speed a voice needs five times as long for a letter.
    if (loud < const Duration(milliseconds: 5) * characters) {
      throw SpeechFailure.unreadable;
    }
    return loud == Duration.zero ? null : info;
  }

  /// How much of the file can be heard.
  static Duration _loud(String path, WavInfo info) {
    final file = File(path).openSync();
    try {
      file.setPositionSync(info.start);
      final samples = Int16List.sublistView(file.readSync(info.bytes));
      var loud = 0;
      for (final sample in samples) {
        if (sample.abs() > 330) loud++;
      }
      return Duration(
        microseconds:
            loud *
            Duration.microsecondsPerSecond ~/
            (info.sampleRate * info.channels),
      );
    } finally {
      file.closeSync();
    }
  }

  @override
  Future<AudioFile> save(
    AudioSource speech,
    ClipFormat format, {
    required bool Function() cancelled,
    required void Function(double?) progress,
  }) => exportSound(
    _files,
    (file: speech.file, track: speech.track, container: speech.container),
    AudioConversion(format: format),
    operation: speechOperation,
    cancelled: cancelled,
    progress: progress,
  );

  @override
  Future<void> discard(AudioSource speech) async {
    final folder = File(speech.file.path).parent;
    if (p.basename(folder.path).startsWith(_draft)) await _delete(folder);
  }

  static Future<void> _delete(Directory folder) async {
    try {
      await folder.delete(recursive: true);
    } on FileSystemException {
      // The next launch removes what is left.
    }
  }

  @override
  Future<List<AudioFile>> recent() =>
      recentSounds(_history, _paths, speechOperation);

  @override
  Future<void> share(AudioFile copy, ShareOrigin origin) =>
      shareSounds([copy], origin);

  @override
  Future<bool> openVoiceSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openSettings') ?? false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> release() async {
    try {
      await _channel.invokeMethod<void>('release');
    } on PlatformException {
      // It was not running.
    } on MissingPluginException {
      // Reported when the voices were listed.
    }
  }
}
