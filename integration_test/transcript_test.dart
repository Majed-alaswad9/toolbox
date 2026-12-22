import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/features/audio/domain/audio_trim.dart';
import 'package:toolix/features/text/domain/speech.dart';
import 'package:toolix/features/text/domain/transcript.dart';

import '../test/sound_fixtures.dart';

const _texts = {
  SpokenLanguage.arabic:
      'ذهب الولد إلى المدرسة في الصباح. كان الطقس جميلا والسماء صافية. '
      'التقى بأصدقائه أمام الباب ثم دخلوا إلى الصف معا.',
  SpokenLanguage.english:
      'The boy went to school in the morning. The weather was nice and the '
      'sky was clear. He met his friends at the door and they walked into '
      'the classroom together.',
};

/// The share of wrong letters a system voice may cause. This catches broken
/// code, not a weak model: PROGRESS has the accuracy on real speech. The
/// makers' graphs, run without this app, miss 9.2% to 11.0% of the letters of
/// Apple's compact Arabic voice, depending on where the sound starts.
const _limits = {SpokenLanguage.arabic: .13, SpokenLanguage.english: .05};

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final services = configureDependencies();
  final speeches = services<SpeechRepository>();
  final transcripts = services<TranscriptRepository>();
  final recorder = services<SpeechRecorder>();
  late List<Voice> voices;
  setUpAll(() async => voices = await speeches.voices('en'));
  tearDownAll(() async {
    await speeches.release();
    await services.reset();
  });

  /// Null, with a skipped test, when the device has no such voice.
  Future<AudioSource?> say(String text, SpokenLanguage language) async {
    final voice = suggestVoice(text, voices, language.code);
    if (voice == null) {
      markTestSkipped('No ${language.code} voice on this device');
      return null;
    }
    final AudioSource speech;
    try {
      speech = await speeches.speak(
        SpeechRequest(text: text, voice: voice),
        cancelled: () => false,
        progress: (_) {},
      );
    } on SpeechFailure catch (failure) {
      // Voice data can be damaged, which speech_test.dart reports.
      markTestSkipped('The ${language.code} voice failed: ${failure.name}');
      return null;
    }
    addTearDown(() => speeches.discard(speech));
    return speech;
  }

  SpokenSound sound(AudioFile file, Duration duration) => (
    name: file.name,
    path: file.path,
    bytes: file.bytes,
    duration: duration,
    recorded: false,
  );

  Future<String> listen(
    SpokenSound sound,
    SpokenLanguage language, {
    bool Function()? cancelled,
    void Function(double)? progress,
    void Function(String)? heard,
  }) => transcripts.listen(
    sound,
    language,
    cancelled: cancelled ?? () => false,
    progress: progress ?? (_) {},
    heard: heard ?? (_) {},
  );

  for (final MapEntry(key: language, value: text) in _texts.entries) {
    testWidgets('${language.name} speech in every format', (_) async {
      final speech = await say(text, language);
      if (speech == null) return;
      for (final format in ClipFormat.values) {
        final copy = await speeches.save(
          speech,
          format,
          cancelled: () => false,
          progress: (_) {},
        );
        final before = await File(copy.path).readAsBytes();
        final steps = <double>[], growing = <String>[];
        final watch = Stopwatch()..start();
        final words = await listen(
          sound(copy, speech.duration),
          language,
          progress: steps.add,
          heard: growing.add,
        );
        final wrong = _errors(_letters(text), _letters(words));
        debugPrint(
          'TRANSCRIPT ${language.code} ${format.name} '
          '${speech.duration.inMilliseconds} ms in '
          '${watch.elapsedMilliseconds} ms, '
          '${_percent(wrong)} of letters and '
          '${_percent(_errors(_words(text), _words(words)))} of words wrong: '
          '$words',
        );
        expect(wrong, lessThanOrEqualTo(_limits[language]!));
        expect(steps, orderedEquals([...steps]..sort()));
        expect(growing.last, words);
        expect(await File(copy.path).readAsBytes(), before);
      }
    });
  }

  testWidgets('silence and music without words are not made up', (_) async {
    final folder = await getTemporaryDirectory();
    for (final (name, tones) in [
      ('silence', List.filled(20, 0)),
      ('tone', List.filled(20, 440)),
    ]) {
      final file = File(p.join(folder.path, '$name.wav'));
      await file.writeAsBytes(toneWav(tones));
      for (final language in SpokenLanguage.values) {
        await expectLater(
          listen((
            name: '$name.wav',
            path: file.path,
            bytes: await file.length(),
            duration: const Duration(seconds: 20),
            recorded: false,
          ), language),
          throwsA(TranscriptFailure.noSpeech),
        );
      }
      await file.delete();
    }
  });

  testWidgets('cancelling a long file stops quickly', (_) async {
    const language = SpokenLanguage.english;
    final text = List.filled(20, _texts[language]!).join('\n\n');
    final speech = await say(text, language);
    if (speech == null) return;
    var stop = false;
    final watch = Stopwatch();
    await expectLater(
      listen(
        sound(speech.file, speech.duration),
        language,
        cancelled: () => stop,
        heard: (_) {
          stop = true;
          watch.start();
        },
      ),
      throwsA(AppFailure.cancelled),
    );
    debugPrint('TRANSCRIPT cancelled in ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsedMilliseconds, lessThan(3000));

    // The next one starts from a clean state and hears all of it.
    watch
      ..reset()
      ..start();
    final words = await listen(sound(speech.file, speech.duration), language);
    final wrong = _errors(_letters(text), _letters(words));
    debugPrint(
      'TRANSCRIPT ${speech.duration.inSeconds} s in '
      '${watch.elapsedMilliseconds} ms, ${_percent(wrong)} of letters wrong, '
      'memory ${ProcessInfo.currentRss >> 20} of '
      '${ProcessInfo.maxRss >> 20} MB',
    );
    expect(wrong, lessThanOrEqualTo(_limits[language]!));
    await speeches.discard(speech);
    final scratch = (await getTemporaryDirectory()).listSync().where(
      (entry) => p.basename(entry.path).startsWith('toolix-work-'),
    );
    expect(scratch, isEmpty);
  });

  // Turn the microphone off for the app before every run, because installing
  // it again forgets that. Then nothing is recorded.
  testWidgets('a refused microphone is reported', (_) async {
    await expectLater(recorder.start(), throwsA(TranscriptFailure.blocked));
    expect(await recorder.status(), isNull);
    await recorder.cancel();
  }, skip: !const bool.fromEnvironment('MICROPHONE_OFF'));
}

String _percent(double share) => '${(share * 100).toStringAsFixed(1)}%';

List<String> _letters(String text) => _words(text).join(' ').split('');

/// What was added, left out and changed, as a share of [a].
double _errors(List<String> a, List<String> b) {
  var row = Uint32List.fromList([for (var i = 0; i <= b.length; i++) i]);
  for (var i = 1; i <= a.length; i++) {
    final next = Uint32List(b.length + 1)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      next[j] = min(
        min(row[j], next[j - 1]) + 1,
        row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
      );
    }
    row = next;
  }
  return row.last / a.length;
}

/// Without marks, and with the letters that Arabic writers use freely.
List<String> _words(String text) => text
    .toLowerCase()
    .replaceAll(RegExp('[\u064b-\u0652\u0640]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
    .trim()
    .split(RegExp(r'\s+'));
