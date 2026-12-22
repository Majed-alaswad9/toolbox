import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/text/data/local_recorder.dart';
import 'package:toolix/features/text/data/local_transcripts.dart';
import 'package:toolix/features/text/data/speech_parts.dart';
import 'package:toolix/features/text/data/word_pieces.dart';
import 'package:toolix/features/text/domain/transcript.dart';
import 'package:toolix/features/text/presentation/transcript_cubit.dart';

import 'fakes.dart';
import 'sound_fixtures.dart';

const _origin = (x: 0.0, y: 0.0, width: 1.0, height: 1.0);

/// Seconds of a voice at a loudness in decibels, or of the quiet room.
typedef _Stretch = ({double seconds, double? voice});
_Stretch _say(double seconds, [double level = -20]) =>
    (seconds: seconds, voice: level);
_Stretch _hush(double seconds) => (seconds: seconds, voice: null);

/// Syllables of 200 ms: loud, then 12 dB softer, over noise at [room].
Int16List _sound(List<_Stretch> stretches, {double room = -70}) {
  final random = Random(1);
  final samples = <int>[];
  for (final (:seconds, :voice) in stretches) {
    for (var i = 0; i < seconds * speechRate; i++) {
      final soft = i ~/ (speechRate ~/ 10) % 2 == 1;
      final level = voice == null ? room : voice - (soft ? 12 : 0);
      // Even noise with this power.
      final peak = 32768 * pow(10, level / 20) * sqrt(3);
      samples.add(((random.nextDouble() * 2 - 1) * peak).round());
    }
  }
  return Int16List.fromList(samples);
}

List<SpeechPart> _parts(Int16List sound) =>
    speechParts((SpeechLevels()..add(sound)).finish(), sound.length);

double _seconds(int samples) => samples / speechRate;

Uint8List _wav(Int16List samples) {
  final header = toneWav(const [440], rate: speechRate, channels: 1);
  ByteData.sublistView(header)
    ..setUint32(4, 36 + samples.length * 2, Endian.little)
    ..setUint32(40, samples.length * 2, Endian.little);
  return join([header.take(44).toList(), Uint8List.sublistView(samples)]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('parts', () {
    test('levels are in decibels and count the last short step', () {
      final levels =
          (SpeechLevels()
                ..add(Int16List(levelStep))
                ..add(Int16List(levelStep)..fillRange(0, levelStep, 16384))
                ..add(Int16List(10)..fillRange(0, 10, 32767)))
              .finish();
      expect(levels, hasLength(3));
      expect(levels[0], -100);
      expect(levels[1], closeTo(-6.02, .01));
      expect(levels[2], closeTo(0, .01));
    });

    test('nothing, silence and steady noise hold no speech', () {
      expect(speechParts(Float64List(0), 0), isEmpty);
      expect(_parts(Int16List(speechRate * 5)), isEmpty);
      expect(_parts(_sound([_hush(20)], room: -40)), isEmpty);
    });

    test('a click is not a word', () {
      final sound = _sound([_hush(4)]);
      sound.fillRange(speechRate, speechRate + 200, 20000);
      expect(_parts(sound), isEmpty);
    });

    test('one sentence is cut close to its ends', () {
      final part = _parts(_sound([_hush(2), _say(3), _hush(2)])).single;
      expect(_seconds(part.start), closeTo(1.7, .15));
      expect(_seconds(part.end), closeTo(5.2, .15));
      expect(part.paragraph, isFalse);
    });

    test('short sentences are heard together, long pauses split', () {
      final parts = _parts(
        _sound([
          _hush(1),
          for (var i = 0; i < 3; i++) ...[_say(1.5), _hush(.6)],
          _hush(3),
          _say(2),
          _hush(1),
        ]),
      );
      expect(parts, hasLength(2));
      expect(parts.map((part) => part.paragraph), [false, true]);
      expect(_seconds(parts.first.end - parts.first.start), closeTo(6.1, .4));
    });

    test('speech without pauses is cut without losing or doubling any', () {
      final sound = _sound([_hush(1), _say(50), _hush(1)]);
      final parts = _parts(sound);
      expect(parts.length, greaterThanOrEqualTo(4));
      for (final (i, part) in parts.indexed) {
        expect(_seconds(part.end - part.start), lessThanOrEqualTo(15.3));
        if (i > 0) expect(part.start, parts[i - 1].end);
      }
      expect(_seconds(parts.first.start), lessThanOrEqualTo(1));
      expect(_seconds(parts.last.end), greaterThanOrEqualTo(51));
    });

    test('a far speaker is heard next to a close one', () {
      final parts = _parts(
        _sound([
          _hush(1), _say(8, -15), _hush(1.5), _say(8, -48), _hush(1.5), //
          _say(8, -15), _hush(1),
        ]),
      );
      final covered = parts.fold(0, (sum, part) => sum + part.end - part.start);
      expect(_seconds(covered), greaterThan(23));
      expect(
        parts.any(
          (part) => _seconds(part.start) < 13 && _seconds(part.end) > 15,
        ),
        isTrue,
      );
    });

    test('a loud room does not hide the voice', () {
      final sound = _sound([_hush(3), _say(5), _hush(3)], room: -42);
      final part = _parts(sound).single;
      expect(_seconds(part.start), closeTo(2.7, .3));
      expect(_seconds(part.end), closeTo(8.3, .3));
    });
  });

  group('word pieces', () {
    Uint8List file(List<List<int>> pieces, {bool header = false}) => join([
      if (header) ...[
        [0xff, 0xff, 0x42, 0x54, 0x4f, 0x4b, 1, 0],
        [pieces.length, 0, 0, 0, 0, 0, 0, 0],
      ],
      for (final piece in pieces) ...[
        piece.length < 128
            ? [piece.length]
            : [piece.length % 128 + 128, piece.length ~/ 128],
        piece,
      ],
    ]);
    final pieces = [
      '<unk>', '<s>', '</s>', '▁مر', 'حبا', '▁', '<0xD9>', '<0x85>', '.', //
      'x' * 300,
    ].map(utf8.encode).toList();

    test('are read with and without a header', () {
      for (final header in [false, true]) {
        final words = WordPieces.parse(file(pieces, header: header));
        expect(words.length, pieces.length);
        expect(words.spell([1, 3, 4, 2]), 'مرحبا');
        // The two bytes of one letter arrive apart.
        expect(words.spell([3, 4, 5, 6, 7, 8]), 'مرحبا م.');
        expect(words.spell([9]), 'x' * 300);
        expect(words.spell([6]), isEmpty);
      }
    });

    test('damaged files are refused', () {
      final whole = file(pieces, header: true);
      for (final bytes in [
        Uint8List(0),
        whole.sublist(0, whole.length - 1),
        whole.sublist(0, 20),
        whole.sublist(0)..[6] = 2,
      ]) {
        expect(() => WordPieces.parse(bytes), throwsFormatException);
      }
    });

    for (final language in SpokenLanguage.values) {
      test('the ${language.name} model has all its pieces', () {
        final words = WordPieces.parse(
          File('assets/models/moonshine_${language.code}_words.bin')
              .readAsBytesSync(),
        );
        expect(words.length, greaterThan(10000));
        expect(words.spell(const [0, 1, 2]), isEmpty);
      });
    }

    test('endless repetitions are cut, real ones stay', () {
      expect(withoutEchoes('لا لا لا شكرا'), 'لا لا لا شكرا');
      expect(withoutEchoes('نعم ${'لا ' * 40}شكرا'), 'نعم لا شكرا');
      expect(withoutEchoes('go ${'to the end ' * 9}'.trim()), 'go to the end');
      expect(withoutEchoes(''), '');
    });
  });

  group('service', () {
    const text = MethodChannel('com.ma.toolix/text');
    const video = MethodChannel('com.ma.toolix/video');
    const microphone = MethodChannel('com.ma.toolix/recorder');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late Directory root;
    late HistoryStore history;
    late LocalFiles files;
    late LocalTranscripts transcripts;
    late int closes;

    setUpAll(sqfliteFfiInit);
    setUp(() async {
      root = await Directory.systemTemp.createTemp('toolix-transcript-test');
      final temporary = await Directory('${root.path}/tmp').create();
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      history = HistoryStore(db);
      final paths = TestPaths(root, temporary: temporary);
      files = LocalFiles(paths, history);
      transcripts = LocalTranscripts(files, history, paths);
      closes = 0;
      messenger.setMockMethodCallHandler(text, (call) async {
        if (call.method == 'close') closes++;
        return null;
      });
    });
    tearDown(() async {
      for (final channel in [text, video, microphone]) {
        messenger.setMockMethodCallHandler(channel, null);
      }
      await history.close();
      await root.delete(recursive: true);
    });

    List<FileSystemEntity> leftovers() =>
        Directory('${root.path}/tmp').listSync();

    Future<SpokenSound> sound(Int16List samples) async {
      final file = await File('${root.path}/a.wav').writeAsBytes(_wav(samples));
      return (
        name: 'a.wav',
        path: file.path,
        bytes: file.lengthSync(),
        duration: Duration(seconds: samples.length ~/ speechRate),
        recorded: false,
      );
    }

    Future<String> listen(SpokenSound sound, {bool Function()? cancelled}) =>
        transcripts.listen(
          sound,
          SpokenLanguage.arabic,
          cancelled: cancelled ?? () => false,
          progress: (_) {},
          heard: (_) {},
        );

    test('writes down each piece in order', () async {
      final samples = _sound([
        _hush(1), _say(8), _hush(1), _say(8), _hush(3), _say(8), _hush(1), //
      ]);
      final wav = await File('${root.path}/a.wav').writeAsBytes(_wav(samples));
      final heard = <Float32List>[], steps = <double>[], texts = <String>[];
      final result = await transcribe(
        wav,
        (samples) async {
          heard.add(samples);
          return heard.length == 2 ? 'two two two two two' : '${heard.length}';
        },
        (fraction, text) {
          steps.add(fraction);
          texts.add(text);
        },
      );
      expect(result, '1 two\n3');
      expect(texts, ['1', '1 two', '1 two\n3']);
      expect(steps, orderedEquals([...steps]..sort()));
      expect(steps.last, lessThanOrEqualTo(1));
      final parts = _parts(samples);
      expect(heard.map((piece) => piece.length), [
        for (final part in parts) part.end - part.start,
      ]);
      expect(heard.first[5000], samples[parts.first.start + 5000] / 32768);
    });

    test('only 16 kHz mono is written down', () async {
      final wav = await File('${root.path}/a.wav')
          .writeAsBytes(toneWav(const [440]));
      await expectLater(
        transcribe(wav, (_) async => '', (_, _) {}),
        throwsFormatException,
      );
    });

    test('silence is not an error of the file', () async {
      final quiet = await sound(Int16List(speechRate * 3));
      final before = await File(quiet.path).readAsBytes();
      await expectLater(listen(quiet), throwsA(TranscriptFailure.noSpeech));
      expect(closes, 1);
      expect(leftovers(), isEmpty);
      expect(await File(quiet.path).readAsBytes(), before);
    });

    test('a missing model fails and cancelling stops', () async {
      final speech = await sound(_sound([_hush(1), _say(4), _hush(1)]));
      // Nothing answers the worker's channel outside a device.
      await expectLater(listen(speech), throwsA(TranscriptFailure.listen));
      await expectLater(
        listen(speech, cancelled: () => true),
        throwsA(AppFailure.cancelled),
      );
      expect(leftovers(), isEmpty);
    });

    test('picks one file and refuses very long or silent ones', () async {
      final path = '${root.path}/tmp/pick.m4a';
      Map<String, Object?> reply(Duration length) => {
        'audio': true,
        'video': false,
        'duration': length.inMilliseconds,
        'aac': true,
        'rate': 44100,
        'channels': 1,
      };
      late Map<String, Object?> info;
      messenger.setMockMethodCallHandler(video, (_) async => info);
      transcripts.choose = () async {
        await File(path).writeAsBytes(Uint8List(5000));
        return (name: 'pick.m4a', path: path);
      };
      info = reply(const Duration(minutes: 2));
      final picked = (await transcripts.pick())!;
      expect(picked.duration, const Duration(minutes: 2));
      expect(picked.recorded, isFalse);
      expect(picked.bytes, 5000);
      info = reply(transcriptLimit + const Duration(seconds: 1));
      await expectLater(transcripts.pick(), throwsA(TranscriptFailure.tooLong));
      info = {'audio': false, 'video': true};
      await expectLater(transcripts.pick(), throwsA(TranscriptFailure.noSound));
      transcripts.choose = () async => null;
      expect(await transcripts.pick(), isNull);
    });

    test('saves UTF-8 under its own history', () async {
      final file = await transcripts.save('مرحبا\nHello');
      expect(await File(file.path).readAsString(), 'مرحبا\nHello');
      expect((await transcripts.recent()).single.path, file.path);
      expect(
        (await history.recent(limit: 5)).single.operation,
        transcriptOperation,
      );
    });

    group('recorder', () {
      late LocalRecorder recorder;
      late Object? Function(MethodCall call) device;
      setUp(() {
        recorder = LocalRecorder(files);
        device = (call) => call.method == 'stop' ? 2500 : null;
        messenger.setMockMethodCallHandler(microphone, (call) async {
          if (call.method == 'start') {
            final output = (call.arguments as Map)['output'] as String;
            final result = device(call);
            await File(output).writeAsBytes(Uint8List(1000));
            return result;
          }
          return device(call);
        });
      });

      test('returns one private recording at a time', () async {
        await recorder.start();
        await expectLater(recorder.start(), throwsA(AppFailure.busy));
        device = (call) => switch (call.method) {
          'status' => {'time': 1200, 'level': 1.4},
          'stop' => 2500,
          _ => null,
        };
        expect(await recorder.status(), (
          time: const Duration(milliseconds: 1200),
          level: 1.0,
        ));
        final sound = await recorder.stop();
        expect(sound.recorded, isTrue);
        expect(sound.bytes, 1000);
        expect(sound.duration, const Duration(milliseconds: 2500));
        expect(leftovers(), hasLength(1));
        await transcripts.discard(sound);
        expect(leftovers(), isEmpty);
        device = (_) => null;
        expect(await recorder.status(), isNull);
        await expectLater(recorder.stop(), throwsA(TranscriptFailure.record));
      });

      test('failures say what went wrong and leave nothing', () async {
        for (final (code, failure) in [
          ('denied', TranscriptFailure.denied),
          ('blocked', TranscriptFailure.blocked),
          ('busy', AppFailure.busy),
          ('record', TranscriptFailure.record),
          ('ENOSPC', AppFailure.storageFull),
        ]) {
          device = (_) => throw PlatformException(code: code);
          await expectLater(recorder.start(), throwsA(failure));
        }
        device = (call) => call.method == 'stop' ? 300 : null;
        await recorder.start();
        await expectLater(recorder.stop(), throwsA(TranscriptFailure.tooShort));
        await recorder.start();
        await recorder.cancel();
        await recorder.cancel();
        expect(leftovers(), isEmpty);
      });
    });
  });

  group('cubit', () {
    late TestTranscripts transcripts;
    late TestRecorder recorder;
    late TranscriptCubit cubit;
    setUp(() async {
      transcripts = TestTranscripts();
      recorder = TestRecorder();
      cubit = TranscriptCubit(transcripts, recorder);
      await cubit.initialize(SpokenLanguage.arabic);
    });
    tearDown(() => cubit.close());

    test('a picked file is written down in the chosen language', () async {
      cubit.selectLanguage(SpokenLanguage.english);
      await cubit.pick();
      expect(cubit.state.phase, TranscriptPhase.done);
      expect(cubit.state.text, 'Hello there');
      await cubit.listen(SpokenLanguage.arabic);
      expect(cubit.state.language, SpokenLanguage.arabic);
      expect(cubit.state.text, 'مرحبا بكم');
      expect(transcripts.heard, hasLength(2));
      expect(transcripts.discarded, isEmpty);
      cubit.clear();
      expect(cubit.state.phase, TranscriptPhase.idle);
      expect(cubit.state.language, SpokenLanguage.arabic);
      expect(transcripts.discarded, hasLength(1));
    });

    test('closing the picker or a bad file leads back', () async {
      transcripts.next = () async => null;
      await cubit.pick();
      expect(cubit.state.phase, TranscriptPhase.idle);
      expect(cubit.state.failure, isNull);
      transcripts.next = () async => throw TranscriptFailure.tooLong;
      await cubit.pick();
      expect(cubit.state.failure, TranscriptFailure.tooLong);
    });

    test('records, shows the time and writes it down', () async {
      await cubit.record();
      expect(cubit.state.phase, TranscriptPhase.recording);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(cubit.state.time, const Duration(seconds: 3));
      expect(cubit.state.level, .5);
      await cubit.finishRecording();
      expect(cubit.state.phase, TranscriptPhase.done);
      expect(cubit.state.sound!.recorded, isTrue);
      expect(recorder.stops, 1);
    });

    test('ends by itself after a call, at the limit or when hidden', () async {
      final binding = TestWidgetsFlutterBinding.instance;
      for (final end in <void Function()>[
        () => recorder.now = null,
        () => recorder.now = (time: transcriptLimit, level: 0),
        () {
          binding
            ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
            ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        },
      ]) {
        recorder.now = (time: Duration.zero, level: 0);
        await cubit.record();
        expect(cubit.state.phase, TranscriptPhase.recording);
        end();
        await Future<void>.delayed(const Duration(milliseconds: 250));
        expect(cubit.state.phase, TranscriptPhase.done);
        cubit.clear();
      }
      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(recorder.stops, 3);
    });

    test('a refused microphone and a short tap are explained', () async {
      recorder.starting = () async => throw TranscriptFailure.blocked;
      await cubit.record();
      expect(cubit.state.failure, TranscriptFailure.blocked);
      recorder.starting = () async {};
      recorder.stopError = TranscriptFailure.tooShort;
      await cubit.record();
      expect(cubit.state.failure, isNull);
      await cubit.finishRecording();
      expect(cubit.state.failure, TranscriptFailure.tooShort);
      expect(cubit.state.phase, TranscriptPhase.idle);
      await cubit.record();
      await cubit.cancelRecording();
      expect(recorder.cancels, 1);
      expect(cubit.state.failure, isNull);
    });

    test('cancelling keeps the sound for another try', () async {
      final gate = Completer<String>();
      transcripts.work = (call) {
        call.progress(.5);
        call.heard('مرحبا');
        return gate.future;
      };
      final job = cubit.pick();
      await pumpEventQueue();
      expect(cubit.state.progress, .5);
      expect(cubit.state.text, 'مرحبا');
      cubit
        ..clear() // Not while it is running.
        ..cancel();
      expect(cubit.state.phase, TranscriptPhase.cancelling);
      gate.complete('late');
      await job;
      expect(cubit.state.phase, TranscriptPhase.ready);
      expect(cubit.state.failure, AppFailure.cancelled);
      expect(cubit.state.text, isEmpty);
      expect(transcripts.discarded, isEmpty);
      transcripts.work = (_) async => throw TranscriptFailure.noSpeech;
      await cubit.listen();
      expect(cubit.state.failure, TranscriptFailure.noSpeech);
    });

    test('leaving removes the sound once nothing reads it', () async {
      final gate = Completer<String>();
      transcripts.work = (_) => gate.future;
      final job = cubit.pick();
      await pumpEventQueue();
      await cubit.close();
      expect(transcripts.discarded, isEmpty);
      gate.completeError(AppFailure.cancelled);
      await job;
      expect(transcripts.discarded, hasLength(1));

      final recording = TranscriptCubit(transcripts, recorder);
      await recording.initialize(SpokenLanguage.english);
      await recording.record();
      await recording.close();
      expect(recorder.cancels, 1);

      final asking = TranscriptCubit(transcripts, recorder);
      await asking.initialize(SpokenLanguage.english);
      final answer = Completer<void>();
      recorder.starting = () => answer.future;
      final question = asking.record();
      await asking.close();
      answer.complete();
      await question;
      expect(recorder.cancels, 2);
    });

    test('saving and sharing report failures', () async {
      expect(await cubit.save('x'), isNull);
      expect(transcripts.saved, isEmpty);
      await cubit.pick();
      expect(await cubit.save('مرحبا'), isNull);
      expect(cubit.state.recent.single.name, 'toolix-1.txt');
      transcripts.saveError = AppFailure.storageFull;
      expect(await cubit.save('x'), AppFailure.storageFull);
      transcripts.saveError = StateError('x');
      expect(await cubit.save('x'), TranscriptFailure.save);
      expect(await cubit.shareText('مرحبا', _origin), isTrue);
      expect(transcripts.sharedTexts, ['مرحبا']);
    });

    test('lost history does not stop the tool', () async {
      transcripts.history = () async => throw StateError('x');
      final other = TranscriptCubit(transcripts, recorder);
      addTearDown(other.close);
      await other.initialize(SpokenLanguage.english);
      expect(other.state.failure, TranscriptFailure.history);
      expect(other.state.phase, TranscriptPhase.idle);
    });
  });
}
