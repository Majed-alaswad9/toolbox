import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/features/audio/domain/audio_trim.dart';
import 'package:toolix/features/text/domain/speech.dart';
import 'package:toolix/features/videos/data/wav_reader.dart';

const _arabic =
    'مرحبا بكم في تطبيق تولكس. هذا اختبار لتحويل النص إلى صوت مسموع على '
    'الجهاز دون إنترنت.';
const _english =
    'Hello and welcome to this application. This is a test that turns written '
    'text into sound without a connection.';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final services = configureDependencies();
  final speeches = services<SpeechRepository>();
  final audio = services<AudioRepository>();
  late List<Voice> voices;
  setUpAll(() async {
    voices = await speeches.voices('ar');
    final languages = {for (final voice in voices) voice.language};
    debugPrint('SPEECH ${voices.length} voices: ${languages.join(' ')}');
    for (final voice in voices) {
      if (voice.code == 'ar') debugPrint('SPEECH ${voice.props}');
    }
  });
  tearDownAll(() async {
    await speeches.release();
    await services.reset();
  });

  /// Null, with a skipped test, when the device has no such voice.
  Voice? voice(String code) {
    final found = voices.where((voice) => voice.code == code).firstOrNull;
    if (found == null) markTestSkipped('No $code voice on this device');
    return found;
  }

  Future<AudioSource> speak(
    String text,
    Voice voice, {
    double speed = 1,
    SpeechPitch pitch = SpeechPitch.normal,
    bool Function()? cancelled,
    void Function(double)? progress,
  }) => speeches.speak(
    SpeechRequest(text: text, voice: voice, speed: speed, pitch: pitch),
    cancelled: cancelled ?? () => false,
    progress: progress ?? (_) {},
  );

  testWidgets('every installed Arabic and English voice speaks', (_) async {
    final failed = <String>[];
    for (final chosen in voices) {
      if (chosen.code != 'ar' && chosen.code != 'en') continue;
      try {
        final speech = await speak(
          chosen.code == 'ar' ? 'مرحبا بكم' : 'Hello there',
          chosen,
        );
        await speeches.discard(speech);
      } on SpeechFailure catch (failure) {
        failed.add('${chosen.id} ${failure.name}');
      }
    }
    debugPrint('SPEECH voices that failed: $failed');
    expect(failed, isEmpty);
  });

  for (final (code, text) in [('ar', _arabic), ('en', _english)]) {
    testWidgets('$code speech follows the speed', (_) async {
      final chosen = voice(code);
      if (chosen == null) return;
      final lengths = <double, int>{};
      for (final speed in [.75, 1.0, 2.0]) {
        final watch = Stopwatch()..start();
        final speech = await speak(text, chosen, speed: speed);
        lengths[speed] = speech.duration.inMilliseconds;
        debugPrint(
          'SPEECH $code ×$speed ${speech.duration.inMilliseconds} ms '
          '${speech.track.sampleRate} Hz in ${watch.elapsedMilliseconds} ms',
        );
        await speeches.discard(speech);
        expect(File(speech.file.path).existsSync(), isFalse);
      }
      expect(lengths[1.0], inInclusiveRange(4000, 15000));
      expect(lengths[1.0]! / lengths[2.0]!, inInclusiveRange(1.6, 2.4));
      expect(lengths[1.0]! / lengths[.75]!, inInclusiveRange(.65, .85));
    });

    testWidgets('$code speech saves in every format', (_) async {
      final chosen = voice(code);
      if (chosen == null) return;
      final speech = await speak('$text\n\n$text', chosen);
      final before = await File(speech.file.path).readAsBytes();
      for (final format in ClipFormat.values) {
        final copy = await speeches.save(
          speech,
          format,
          cancelled: () => false,
          progress: (_) {},
        );
        // The audio tools decode the copy with the system's own decoder.
        final opened = await audio.open(
          copy,
          cancelled: () => false,
          progress: (_) {},
        );
        debugPrint(
          'SPEECH $code ${format.name} ${opened.duration.inMilliseconds} of '
          '${speech.duration.inMilliseconds} ms, ${copy.bytes} bytes',
        );
        expect(
          (opened.duration - speech.duration).inMilliseconds.abs(),
          lessThan(150),
        );
        expect(opened.waveform.peaks.any((peak) => peak > 20), isTrue);
      }
      expect(await File(speech.file.path).readAsBytes(), before);
      expect((await speeches.recent()).length, greaterThanOrEqualTo(3));
      await speeches.discard(speech);
    });
  }

  testWidgets('a very short word plays to its end', (_) async {
    final chosen = voice('ar') ?? voice('en');
    if (chosen == null) return;
    final speech = await speak(chosen.code == 'ar' ? 'لا' : 'No', chosen);
    expect(speech.duration.inMilliseconds, greaterThanOrEqualTo(599));
    await audio.play(AudioTrim.whole(speech));
    expect(await audio.position(), isNotNull);
    for (var i = 0; i < 30 && await audio.position() != null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(await audio.position(), isNull);
    await speeches.discard(speech);
  });

  testWidgets('an Arabic voice reads mixed text', (_) async {
    final chosen = voice('ar');
    if (chosen == null) return;
    final arabic = await speak('أهلا بكم في', chosen);
    final mixed = await speak('أهلا بكم في Hello world', chosen);
    expect(mixed.duration, greaterThan(arabic.duration));
    await speeches.discard(arabic);
    await speeches.discard(mixed);
  });

  testWidgets('an English voice does not save silence', (_) async {
    final chosen = voice('en');
    if (chosen == null) return;
    // Some engines spell foreign letters out. Then there must be sound.
    try {
      final speech = await speak('مرحبا بكم في التطبيق', chosen);
      debugPrint('SPEECH en voice reads Arabic: ${speech.duration}');
      expect(speech.duration.inMilliseconds, greaterThan(599));
      await speeches.discard(speech);
    } on SpeechFailure catch (failure) {
      debugPrint('SPEECH en voice on Arabic: $failure');
      expect(failure, SpeechFailure.unreadable);
    }
  });

  testWidgets('pitch changes the voice', (_) async {
    final chosen = voice('en');
    if (chosen == null) return;
    final rises = <SpeechPitch, double>{};
    for (final pitch in SpeechPitch.values) {
      final speech = await speak(_english, chosen, pitch: pitch);
      rises[pitch] = await _voicePitch(File(speech.file.path));
      debugPrint('SPEECH pitch ${pitch.name} ${rises[pitch]} Hz');
      await speeches.discard(speech);
    }
    expect(rises[SpeechPitch.high], greaterThan(rises[SpeechPitch.normal]!));
    expect(rises[SpeechPitch.low], lessThan(rises[SpeechPitch.normal]!));
  });

  testWidgets('cancelling stops quickly and the next one works', (_) async {
    final chosen = voice('en');
    if (chosen == null) return;
    var stop = false;
    final watch = Stopwatch();
    await expectLater(
      speak(
        List.filled(150, _english).join(' '),
        chosen,
        cancelled: () => stop,
        progress: (_) {
          stop = true;
          watch.start();
        },
      ),
      throwsA(AppFailure.cancelled),
    );
    debugPrint('SPEECH cancelled in ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsedMilliseconds, lessThan(3000));
    final speech = await speak('Hello again', chosen);
    await speeches.discard(speech);
  });

  testWidgets('a full page of text', (_) async {
    final chosen = voice('ar') ?? voice('en');
    if (chosen == null) return;
    final line = chosen.code == 'ar' ? _arabic : _english;
    final text = List.filled(4000 ~/ line.length, line).join(' ');
    final watch = Stopwatch()..start();
    final speech = await speak(text, chosen);
    debugPrint(
      'SPEECH ${text.length} characters ${speech.duration.inSeconds} s in '
      '${watch.elapsedMilliseconds} ms',
    );
    // Every sentence is there: about as long as the same line times its count.
    final one = await speak(line, chosen);
    expect(
      speech.duration.inMilliseconds /
          (one.duration.inMilliseconds * (4000 ~/ line.length)),
      inInclusiveRange(.9, 1.15),
    );
    await speeches.discard(speech);
    await speeches.discard(one);
  });
}

/// The middle of the pitches found in loud 40 ms windows.
Future<double> _voicePitch(File file) async {
  final info = (await wavInfo(file))!;
  final bytes = await file.readAsBytes();
  final samples = Int16List.sublistView(
    Uint8List.fromList(bytes.sublist(info.start, info.start + info.bytes)),
  );
  final window = info.sampleRate ~/ 25;
  final found = <double>[];
  for (var at = 0; at + window * 2 < samples.length; at += window * 2) {
    var energy = 0.0;
    for (var i = 0; i < window; i++) {
      energy += samples[at + i].toDouble() * samples[at + i];
    }
    if (energy / window < 1000000) continue;
    var best = 0.0, lag = 0;
    for (var l = info.sampleRate ~/ 400; l < info.sampleRate ~/ 70; l++) {
      var sum = 0.0;
      for (var i = 0; i < window; i += 2) {
        sum += samples[at + i].toDouble() * samples[at + i + l];
      }
      if (sum > best) (best, lag) = (sum, l);
    }
    if (lag > 0 && best > energy / 2 * .6) found.add(info.sampleRate / lag);
  }
  found.sort();
  return found.isEmpty ? 0 : found[found.length ~/ 2];
}
