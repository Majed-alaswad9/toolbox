import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/audio/domain/audio_trim.dart';
import 'package:toolix/features/text/data/local_speech.dart';
import 'package:toolix/features/text/data/speech_pieces.dart';
import 'package:toolix/features/text/domain/speech.dart';
import 'package:toolix/features/text/presentation/speech_cubit.dart';
import 'package:toolix/features/videos/data/wav_reader.dart';

import 'fakes.dart';
import 'sound_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('pieces', () {
    test('short text stays whole and paragraphs are split', () {
      expect(speechPieces('  '), isEmpty);
      expect(speechPieces(' مرحبا.\nكيف حالك؟ '), ['مرحبا.\nكيف حالك؟']);
      expect(speechPieces('One.\n\n \nTwo.'), ['One.', 'Two.']);
    });

    test('long text is cut after a sentence, never inside a number', () {
      const text = 'It costs 3.50 today. Tomorrow it is 4.75 or more';
      expect(speechPieces(text, length: 40), [
        'It costs 3.50 today.',
        'Tomorrow it is 4.75 or more',
      ]);
      expect(speechPieces('هل وصلت الرسالة؟ نعم وصلت اليوم', length: 20), [
        'هل وصلت الرسالة؟',
        'نعم وصلت اليوم',
      ]);
    });

    test('nothing but white space is lost', () {
      final text = [
        for (var i = 0; i < 300; i++)
          'الجملة رقم $i، وفيها word ثم ${'👍' * (i % 4)}${i % 7 == 0 ? '.' : ''}',
        'x' * 1300,
        '👍' * 700,
      ].join(' ');
      final pieces = speechPieces(text);
      String solid(String text) => text.replaceAll(RegExp(r'\s'), '');
      expect(solid(pieces.join()), solid(text));
      for (final piece in pieces) {
        expect(piece.length, inInclusiveRange(1, speechPieceLength));
        // Half of a character would become a replacement mark.
        expect(String.fromCharCodes(piece.runes), piece);
        expect(piece.runes.any((r) => r >= 0xd800 && r <= 0xdfff), isFalse);
      }
    });
  });

  group('voice', () {
    const better = Voice(
      id: 'daniel',
      language: 'en-GB',
      languageName: 'English (United Kingdom)',
      quality: 2,
    );
    const irish = Voice(id: 'moira', language: 'en-IE', languageName: 'x');

    test('any Arabic letter asks for an Arabic voice', () {
      Voice? pick(String text, [String language = 'en']) =>
          suggestVoice(text, const [samantha, majed], language);
      expect(pick('Hello'), samantha);
      expect(pick('مرحبا'), majed);
      expect(pick('A long English text with كلمة'), majed);
      expect(pick('123'), samantha);
      expect(pick('123', 'ar'), majed);
      expect(suggestVoice('مرحبا', const [samantha], 'en'), isNull);
    });

    test('prefers quality, then American English', () {
      const plain = Voice(id: 'us', language: 'en-US', languageName: 'x');
      expect(suggestVoice('Hi', const [irish, plain], 'en'), plain);
      expect(suggestVoice('Hi', const [samantha, better], 'en'), better);
    });
  });

  group('service', () {
    const channel = MethodChannel('com.ma.toolix/speech');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late Directory root;
    late HistoryStore history;
    late LocalSpeech speeches;
    late List<Map<Object?, Object?>> spoken;
    late FutureOr<void> Function(File output, String text) voice;

    /// Loud sound of this length, as a voice would write it.
    Uint8List sound(int tenths) {
      final whole = toneWav(
        List.filled(tenths ~/ 10 + 1, 440),
        rate: 22050,
        channels: 1,
      );
      final bytes = tenths * 2205 * 2;
      ByteData.sublistView(whole).setUint32(40, bytes, Endian.little);
      return Uint8List.sublistView(whole, 0, 44 + bytes);
    }

    setUpAll(sqfliteFfiInit);
    setUp(() async {
      root = await Directory.systemTemp.createTemp('toolix-speech-test');
      final temporary = await Directory('${root.path}/tmp').create();
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      history = HistoryStore(db);
      final paths = TestPaths(root, temporary: temporary);
      speeches = LocalSpeech(LocalFiles(paths, history), history, paths);
      spoken = [];
      voice = (output, text) => output.writeAsBytes(sound(20));
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'speak') {
          final args = call.arguments as Map<Object?, Object?>;
          spoken.add(args);
          await voice(File(args['output']! as String), args['text']! as String);
        }
        return null;
      });
    });
    tearDown(() async {
      messenger.setMockMethodCallHandler(channel, null);
      await history.close();
      await root.delete(recursive: true);
    });

    List<String> leftovers() => [
      for (final entry in Directory('${root.path}/tmp').listSync())
        entry.uri.pathSegments.lastWhere((part) => part.isNotEmpty),
    ];

    Future<AudioSource> speak(
      String text, {
      bool Function()? cancelled,
      void Function(double)? progress,
    }) => speeches.speak(
      SpeechRequest(
        text: text,
        voice: majed,
        speed: 1.5,
        pitch: SpeechPitch.high,
      ),
      cancelled: cancelled ?? () => false,
      progress: progress ?? (_) {},
    );

    test('joins the pieces with a pause and reports progress', () async {
      final steps = <double>[];
      final speech = await speak('الأولى.\n\nالثانية.', progress: steps.add);
      expect(spoken.map((args) => args['text']), ['الأولى.', 'الثانية.']);
      expect(spoken.first['voice'], 'majed');
      expect(spoken.first['speed'], 1.5);
      expect(spoken.first['pitch'], 1.25);
      expect(steps, orderedEquals([...steps]..sort()));
      expect(steps.last, 1);
      final each = (await wavInfo(
        await File('${root.path}/one.wav').writeAsBytes(sound(20)),
      ))!.duration;
      final info = (await wavInfo(File(speech.file.path)))!;
      expect(info.sampleRate, 22050);
      expect(info.channels, 1);
      expect(speech.duration, info.duration);
      expect((info.duration - each * 2).inMilliseconds, closeTo(250, 2));
      expect(speech.file.bytes, await File(speech.file.path).length());
      expect(leftovers(), hasLength(1));
      await speeches.discard(speech);
      expect(leftovers(), isEmpty);
    });

    test('a very short word is long enough to play', () async {
      voice = (output, _) => output.writeAsBytes(sound(2));
      final speech = await speak('لا');
      expect(speech.duration, greaterThanOrEqualTo(_ms * 599));
      expect(AudioTrim.whole(speech).length, speech.duration);
    });

    test('silence instead of words is an error, marks alone are not', () async {
      final silence = Uint8List(44 + 400)
        ..setAll(0, toneWav(const [440], rate: 22050, channels: 1).take(44));
      ByteData.sublistView(silence).setUint32(40, 400, Endian.little);
      voice = (output, text) =>
          output.writeAsBytes(text == '***' ? silence : sound(20));
      final speech = await speak('كلمة\n\n***\n\nكلمة');
      expect(spoken, hasLength(3));
      expect(speech.duration, lessThan(const Duration(seconds: 5)));
      await speeches.discard(speech);

      voice = (output, _) => output.writeAsBytes(silence);
      await expectLater(speak('مرحبا'), throwsA(SpeechFailure.unreadable));
      await expectLater(speak('***'), throwsA(SpeechFailure.unreadable));
      voice = (_, _) {};
      await expectLater(speak('مرحبا'), throwsA(SpeechFailure.unreadable));
      expect(leftovers(), isEmpty);
    });

    test('failures and cancelling leave nothing behind', () async {
      voice = (_, _) => throw PlatformException(code: 'speech');
      await expectLater(speak('مرحبا'), throwsA(SpeechFailure.speak));
      voice = (_, _) => throw PlatformException(code: 'ENOSPC');
      await expectLater(speak('مرحبا'), throwsA(AppFailure.storageFull));
      voice = (output, _) => output.writeAsBytes(Uint8List(9000));
      await expectLater(speak('مرحبا'), throwsA(SpeechFailure.speak));
      spoken.clear();
      voice = (output, _) => output.writeAsBytes(sound(20));
      await expectLater(
        speak('الأولى.\n\nالثانية.', cancelled: () => spoken.isNotEmpty),
        throwsA(AppFailure.cancelled),
      );
      expect(spoken, hasLength(1));
      expect(leftovers(), isEmpty);
    });

    test('saves WAV under its own history', () async {
      final speech = await speak('مرحبا');
      final copy = await speeches.save(
        speech,
        ClipFormat.wav,
        cancelled: () => false,
        progress: (_) {},
      );
      expect(
        await File(copy.path).readAsBytes(),
        await File(speech.file.path).readAsBytes(),
      );
      expect((await speeches.recent()).single.path, copy.path);
      expect(
        (await history.recent(limit: 5)).single.operation,
        speechOperation,
      );
    });

    test('lists voices and reports a missing system service', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => [
          {
            'id': 'a',
            'language': 'ar-001',
            'languageName': 'العربية',
            'name': null,
            'quality': 300,
          },
          {'id': 'broken'},
        ],
      );
      final voices = await speeches.voices('ar');
      expect(voices.single.name, isNull);
      expect(voices.single.code, 'ar');
      messenger.setMockMethodCallHandler(channel, null);
      await expectLater(speeches.voices('ar'), throwsA(SpeechFailure.voices));
      await speeches.release();
    });
  });

  group('cubit', () {
    late TestSpeeches speeches;
    late TestAudio audio;
    late SpeechCubit cubit;

    setUp(() async {
      speeches = TestSpeeches();
      audio = TestAudio();
      cubit = SpeechCubit(speeches, audio);
      await cubit.initialize('en');
    });
    tearDown(() => cubit.close());

    test('speaks what is typed, plays it and returns to the start', () async {
      expect(cubit.state.canCreate, isFalse);
      cubit.edit('مرحبا');
      expect(cubit.state.voice, majed);
      await cubit.create();
      expect(speeches.requests.single.text, 'مرحبا');
      expect(cubit.state.playing, isTrue);
      expect(audio.played.single.start, Duration.zero);
      audio.time = const Duration(milliseconds: 9900);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(cubit.state.position, const Duration(milliseconds: 9900));
      audio.time = null;
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(cubit.state.playing, isFalse);
      expect(cubit.state.position, Duration.zero);
    });

    test('pausing keeps the place, moving goes on only if it played', () async {
      cubit.edit('Hello');
      await cubit.create();
      cubit.seek(const Duration(seconds: 4));
      expect(cubit.state.playing, isFalse);
      await cubit.settle();
      expect(cubit.state.playing, isTrue);
      expect(audio.played.last.start, const Duration(seconds: 4));
      cubit.pause();
      expect(cubit.state.position, const Duration(seconds: 4));
      cubit.seek(const Duration(seconds: 2));
      await cubit.settle();
      expect(cubit.state.playing, isFalse);
      await cubit.play();
      expect(audio.played.last.start, const Duration(seconds: 2));
    });

    test('any change outdates the sound', () async {
      for (final change in <void Function()>[
        () => cubit.edit('${cubit.state.text}!'),
        () => cubit.selectVoice(coded),
        () => cubit.selectSpeed(2),
        () => cubit.selectPitch(SpeechPitch.low),
      ]) {
        cubit.edit('Hello ${speeches.requests.length}');
        await cubit.create();
        await cubit.save();
        expect(cubit.state.copy, isNotNull);
        change();
        expect(cubit.state.speech, isNull);
        expect(cubit.state.copy, isNull);
        expect(cubit.state.playing, isFalse);
      }
      expect(speeches.discarded, hasLength(4));
      expect(cubit.state.recent, hasLength(4));
    });

    test('another format asks for another copy of the same sound', () async {
      cubit.edit('Hello');
      await cubit.create();
      await cubit.save();
      expect(cubit.state.copy!.name, 'toolix-1.mp3');
      cubit.selectFormat(ClipFormat.wav);
      expect(cubit.state.copy, isNull);
      expect(cubit.state.speech, isNotNull);
      await cubit.save();
      expect(cubit.state.copy!.name, 'toolix-1.wav');
      expect(speeches.requests, hasLength(1));
    });

    test('warns when the chosen voice skips Arabic', () {
      cubit
        ..edit('Hello مرحبا')
        ..selectVoice(samantha);
      expect(cubit.state.skipsArabic, isTrue);
      cubit.selectVoice(null);
      expect(cubit.state.skipsArabic, isFalse);
      cubit.edit('x' * (SpeechRequest.limit + 1));
      expect(cubit.state.canCreate, isFalse);
    });

    test('cancelling and failures return to the text', () async {
      final gate = Completer<AudioSource>();
      speeches.work = (_) => gate.future;
      cubit.edit('Hello');
      final job = cubit.create();
      cubit.cancel();
      expect(cubit.state.phase, SpeechPhase.cancelling);
      gate.completeError(SpeechFailure.speak);
      await job;
      expect(cubit.state.failure, AppFailure.cancelled);
      speeches.work = (_) async => throw SpeechFailure.unreadable;
      await cubit.create();
      expect(cubit.state.failure, SpeechFailure.unreadable);
      expect(cubit.state.text, 'Hello');
    });

    test('a sound that arrives after leaving is removed', () async {
      final gate = Completer<AudioSource>();
      speeches.work = (_) => gate.future;
      cubit.edit('Hello');
      final job = cubit.create();
      await cubit.close();
      gate.complete(testSound());
      await job;
      expect(speeches.discarded, hasLength(1));
      expect(speeches.releases, 1);
      expect(audio.played, isEmpty);
    });

    test('voices can be read again', () async {
      speeches.installed = () async => throw SpeechFailure.voices;
      final other = SpeechCubit(speeches, audio);
      addTearDown(other.close);
      await other.initialize('ar');
      expect(other.state.failure, SpeechFailure.voices);
      speeches.installed = () async => const [majed];
      await other.retryVoices();
      expect(other.state.failure, isNull);
      expect(other.state.voice, majed);
    });
  });
}

const _ms = Duration(milliseconds: 1);
