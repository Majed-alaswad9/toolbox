import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/audio/data/frame_cutter.dart';
import 'package:toolix/features/audio/data/local_audio.dart';
import 'package:toolix/features/audio/data/local_audio_convert.dart';
import 'package:toolix/features/audio/data/local_audio_merge.dart';
import 'package:toolix/features/audio/domain/audio_convert.dart';
import 'package:toolix/features/audio/domain/audio_merge.dart';
import 'package:toolix/features/audio/domain/audio_trim.dart';
import 'package:toolix/features/videos/data/wav_reader.dart';
import 'package:toolix/features/videos/domain/video.dart' show VideoFailure;

import 'fakes.dart';
import 'sound_fixtures.dart';

const _ms = Duration(milliseconds: 1);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('toolix-audio-test-');
  });
  tearDown(() => root.delete(recursive: true));

  Future<File> write(String name, List<int> bytes) =>
      File('${root.path}/$name').writeAsBytes(bytes);

  Future<(FrameCount, Uint8List)> cut(
    File input,
    Duration start,
    Duration end, {
    bool Function()? cancelled,
  }) async {
    final output = File('${root.path}/cut-${start.inMicroseconds}');
    final count = await cutFrames(
      input,
      output,
      start: start,
      end: end,
      cancelled: cancelled ?? () => false,
      progress: (value) => expect(value, inInclusiveRange(0, 1)),
    );
    return (count, await output.readAsBytes());
  }

  group('frames', () {
    test('formats are told apart by content, not by name', () async {
      final mp3 = join([for (var i = 0; i < 4; i++) mp3Frame(i)]);
      for (final (name, bytes, kind) in [
        ('a.wav', mp3, FrameKind.mp3),
        ('b.mp3', join([id3Tag(), id3Tag(), mp3]), FrameKind.mp3),
        ('c.mp3', join([Uint8List(3000), mp3]), FrameKind.mp3),
        ('d', join([for (var i = 0; i < 4; i++) adtsFrame(i)]), FrameKind.adts),
        ('e.mp3', toneWav([440]), null),
        ('f.mp3', join(['RIFF____WAVE'.codeUnits, mp3]), null),
        ('g.mp3', join(['    ftypM4A '.codeUnits, mp3]), null),
        // One header alone could be any bytes.
        ('h.mp3', join([mp3Frame(0), Uint8List(900)]), null),
        ('i.mp3', 'short'.codeUnits, null),
        ('j.mp3', Uint8List(200000), null),
      ]) {
        expect(await frameKind(await write(name, bytes)), kind, reason: name);
      }
    });

    test('a part keeps its frames byte for byte, without tags', () async {
      final frames = [for (var i = 0; i < 400; i++) mp3Frame(i)];
      final input = await write(
        'in.mp3',
        join([
          id3Tag(),
          ...frames,
          [...'TAG'.codeUnits, ...Uint8List(125)],
        ]),
      );
      expect((await countFrames(input)).frames, 400);
      final (count, bytes) = await cut(input, _ms * 2000, _ms * 5000);
      // Frame n covers n to n + 1 times 26.12 ms.
      expect(count.frames, 192 - 76);
      expect(count.duration.inMilliseconds, 3030);
      final header = bytes.length - count.frames * 417;
      expect(bytes.sublist(header), join(frames.sublist(76, 192)));
      expect(String.fromCharCodes(bytes), isNot(contains('Secret')));

      // The header before them describes the new file.
      expect(String.fromCharCodes(bytes, 36, 40), 'Info');
      final info = ByteData.sublistView(bytes);
      expect(info.getUint32(40), 7);
      expect(info.getUint32(44), count.frames);
      expect(info.getUint32(48), bytes.length);
      final seek = bytes.sublist(52, 152);
      expect(seek.first, lessThan(4));
      expect(seek[50], closeTo(128, 3));
      for (var i = 1; i < 100; i++) {
        expect(seek[i], greaterThanOrEqualTo(seek[i - 1]));
      }
      // Cutting the copy again must not count its header as sound.
      final again = await write('again.mp3', bytes);
      expect(await countFrames(again), count);
      final (part, _) = await cut(again, Duration.zero, _ms * 1000);
      expect(part.frames, 39);
    });

    test('a variable bitrate is marked and cut by time', () async {
      final input = await write(
        'vbr.mp3',
        join([
          for (var i = 0; i < 100; i++) mp3Frame(i, level: i < 50 ? 9 : 11),
        ]),
      );
      final (count, bytes) = await cut(input, _ms * 1000, _ms * 2000);
      expect(count.frames, 77 - 38);
      expect(String.fromCharCodes(bytes, 36, 40), 'Xing');
      expect(bytes.sublist(bytes.length - 626), mp3Frame(76, level: 11));
    });

    test('sound kept in earlier frames comes along silenced', () async {
      final frames = [for (var i = 0; i < 40; i++) mp3Frame(i, back: 400)];
      final (count, bytes) = await cut(
        await write('in.mp3', join(frames)),
        _ms * 523,
        _ms * 800,
      );
      // Frame 20 is the first of the part. It reaches 400 bytes back, past
      // the 381 bytes of sound in frame 19.
      expect(count.frames, 31 - 20 + 2);
      final at = bytes.length - count.frames * 417;
      Uint8List frame(int i) => bytes.sublist(at + i * 417, at + (i + 1) * 417);
      for (final i in [0, 1]) {
        expect(frame(i).sublist(0, 4), frames[18 + i].sublist(0, 4));
        expect(frame(i).sublist(4, 36), Uint8List(32));
        expect(frame(i).sublist(36), frames[18 + i].sublist(36));
      }
      expect(bytes.sublist(at + 834), join(frames.sublist(20, 31)));
      // At the start of the file there is nothing to bring along.
      final (whole, _) = await cut(
        await write('start.mp3', join(frames)),
        Duration.zero,
        _ms * 800,
      );
      expect(whole.frames, 31);
    });

    test(
      'a silenced frame keeps its size and a checksum that matches',
      () async {
        // With a checksum, the side information starts two bytes later.
        final frames = [
          for (var i = 0; i < 40; i++)
            mp3Frame(i)
              ..[1] = 0xFA
              ..[6] = 400 >> 1
              ..[7] = 0x11,
        ];
        final (count, bytes) = await cut(
          await write('crc.mp3', join(frames)),
          _ms * 523,
          _ms * 800,
        );
        expect(count.frames, 31 - 20 + 2);
        final at = bytes.length - count.frames * 417;
        expect(bytes.sublist(at, at + 6), [0xFF, 0xFA, 0x90, 0, 0xC0, 0x5C]);
        expect(bytes.sublist(at + 6, at + 38), Uint8List(32));
        expect(bytes.sublist(at + 38, at + 417), frames[18].sublist(38));
      },
    );

    test('damage in the middle is skipped', () async {
      final input = await write(
        'damaged.mp3',
        join([
          for (var i = 0; i < 20; i++) mp3Frame(i),
          Uint8List(777)..fillRange(0, 777, 0xFF),
          for (var i = 20; i < 40; i++) mp3Frame(i),
          mp3Frame(40).sublist(0, 200),
        ]),
      );
      expect((await countFrames(input)).frames, 40);
    });

    test('raw AAC is cut without adding a header', () async {
      final frames = [
        for (var i = 0; i < 300; i++) adtsFrame(i, payload: 100 + i % 90),
      ];
      final input = await write('in.aac', join(frames));
      final (count, bytes) = await cut(input, _ms * 1000, _ms * 2000);
      // Each frame lasts 23.22 ms.
      expect(count.frames, 87 - 43);
      expect(bytes, join(frames.sublist(43, 87)));
    });

    test('large files are read in parts', () async {
      // 1.7 MB, several read windows.
      final frames = [for (var i = 0; i < 4000; i++) mp3Frame(i)];
      final input = await write('big.mp3', join(frames));
      final (count, bytes) = await cut(input, _ms * 1000, _ms * 100000);
      expect(count.frames, 3829 - 38);
      expect(
        bytes.sublist(bytes.length - count.frames * 417),
        join(frames.sublist(38, 3829)),
      );
    });

    test('cancelling and files without frames', () async {
      final input = await write(
        'in.mp3',
        join([for (var i = 0; i < 40; i++) mp3Frame(i)]),
      );
      await expectLater(
        cut(input, Duration.zero, _ms * 900, cancelled: () => true),
        throwsA(AppFailure.cancelled),
      );
      await expectLater(
        cut(await write('no.mp3', Uint8List(5000)), Duration.zero, _ms * 900),
        throwsA(AppFailure.unsupported),
      );
    });
  });

  group('repository', () {
    const audio = MethodChannel('com.ma.toolix/audio');
    const video = MethodChannel('com.ma.toolix/video');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late HistoryStore history;
    late LocalAudio sounds;
    late LocalAudioConvert converter;
    late LocalAudioMerge merger;
    late Directory temporary;
    final calls = <MethodCall>[];

    /// What the native side reports about a file it is asked to inspect.
    late Map<String, Object> Function(String path) inspect;
    late Future<Object?> Function(Map<Object?, Object?> args) export;
    late Object? Function() waveform;

    Map<String, Object> track(
      int duration, {
      bool aac = false,
      int channels = 2,
    }) => {
      'audio': true,
      'video': false,
      'duration': duration,
      'aac': aac,
      'rate': 44100,
      'channels': channels,
    };

    setUpAll(sqfliteFfiInit);
    setUp(() async {
      calls.clear();
      temporary = await Directory('${root.path}/tmp').create();
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      history = HistoryStore(db);
      final paths = TestPaths(root, temporary: temporary);
      final files = LocalFiles(paths, history);
      sounds = LocalAudio(files, history, paths);
      converter = LocalAudioConvert(files, history, paths);
      merger = LocalAudioMerge(files, history, paths);
      inspect = (_) => track(10000);
      export = (_) async => null;
      waveform = () => {
        'duration': 10440,
        'peaks': Uint8List.fromList(List.filled(209, 90)),
      };
      messenger.setMockMethodCallHandler(audio, (call) async {
        calls.add(call);
        return switch (call.method) {
          'waveform' => waveform(),
          'position' => 1500,
          _ => null,
        };
      });
      messenger.setMockMethodCallHandler(video, (call) async {
        calls.add(call);
        final args = call.arguments as Map<Object?, Object?>? ?? const {};
        return switch (call.method) {
          'audioInfo' => inspect(args['input']! as String),
          'audio' => await export(args),
          _ => null,
        };
      });
    });
    tearDown(() async {
      messenger.setMockMethodCallHandler(audio, null);
      messenger.setMockMethodCallHandler(video, null);
      await history.close();
    });

    Future<AudioSource> open(String name, List<int> bytes) async {
      final file = await write(name, bytes);
      return sounds.open(
        (name: name, path: file.path, bytes: bytes.length),
        cancelled: () => false,
        progress: (_) {},
      );
    }

    Future<AudioFile> save(AudioTrim trim, {bool Function()? cancelled}) =>
        sounds.trim(
          trim,
          cancelled: cancelled ?? () => false,
          progress: (value) => expect(value, inInclusiveRange(0, 1)),
          committing: () {},
        );

    AudioTrim part(AudioSource source) =>
        AudioTrim.whole(source).endingAt(_ms * 5000).startingAt(_ms * 2000);

    List<int> mp3(int frames) =>
        join([for (var i = 0; i < frames; i++) mp3Frame(i)]);

    test('picking keeps the name and refuses an empty file', () async {
      final file = await File('${temporary.path}/a.mp3').writeAsBytes([1]);
      sounds.choose = () async => (name: 'My song.mp3', path: file.path);
      expect(await sounds.pick(), (
        name: 'My song.mp3',
        path: file.path,
        bytes: 1,
      ));
      sounds.choose = () async => null;
      expect(await sounds.pick(), isNull);
      sounds.choose = () async => (name: 'cloud.mp3', path: null);
      await expectLater(sounds.pick(), throwsA(AppFailure.unreadable));
      await file.writeAsBytes([]);
      sounds.choose = () async => (name: 'a.mp3', path: file.path);
      await expectLater(sounds.pick(), throwsA(AppFailure.unsupported));
      // The picker's copy is not left behind.
      if (!Platform.isIOS) expect(await file.exists(), isFalse);
    });

    test(
      'opening reads the sound once and trusts its decoded length',
      () async {
        final source = await open('a.mp3', mp3(400));
        expect(source.container, SoundContainer.mp3);
        expect(source.duration, _ms * 10440);
        expect(source.waveform.peaks, hasLength(209));
        expect((await open('b', toneWav([440]))).container, SoundContainer.wav);
        expect(
          (await open('c', 'OggS and more bytes'.codeUnits)).container,
          SoundContainer.other,
        );
      },
    );

    test('files that cannot be opened say why', () async {
      inspect = (_) => {'audio': false, 'video': true};
      await expectLater(open('a', mp3(9)), throwsA(AudioFailure.noSound));
      inspect = (_) => track(10000);
      waveform = () => throw PlatformException(code: 'unsupported');
      await expectLater(open('a', mp3(9)), throwsA(AppFailure.unsupported));
      waveform = () => {'duration': 0, 'peaks': Uint8List(0)};
      await expectLater(open('a', mp3(9)), throwsA(AppFailure.unsupported));
      messenger.setMockMethodCallHandler(video, null);
      await expectLater(open('a', mp3(9)), throwsA(VideoFailure.readerMissing));
    });

    test('an MP3 stays an MP3 without native encoding', () async {
      final bytes = mp3(400);
      final source = await open('Private name.mp3', bytes);
      inspect = (_) => track(3030);
      final copy = await save(part(source));
      expect(calls.where((call) => call.method == 'audio'), isEmpty);
      expect(copy.name, matches(r'^toolix-\d+\.mp3$'));
      expect((await countFrames(File(copy.path))).frames, 116);
      expect(await File(source.file.path).readAsBytes(), bytes);
      expect(await temporary.list().toList(), isEmpty);
      expect((await history.recent()).single.operation, 'audio.trim');
      expect(await sounds.recent(), [copy]);
    });

    test('other formats are exported natively between the times', () async {
      final source = await open('a.mp3', mp3(400));
      export = (args) async {
        await File(args['output']! as String)
            .writeAsBytes('    ftypM4A and sound'.codeUnits);
        return null;
      };
      inspect = (_) => track(3040, aac: true);
      final copy = await save(part(source).choose(ClipFormat.m4a));
      expect(copy.name, endsWith('.m4a'));
      final args =
          calls.singleWhere((call) => call.method == 'audio').arguments
              as Map<Object?, Object?>;
      expect(args['input'], source.file.path);
      expect(
        (args['start'], args['end'], args['format'], args['aac']),
        (2000, 5000, 'm4a', false),
      );
    });

    test('raw AAC is cut first, then wrapped whole', () async {
      inspect = (_) => track(10000, aac: true);
      final source = await open(
        'a.aac',
        join([for (var i = 0; i < 450; i++) adtsFrame(i)]),
      );
      expect(source.container, SoundContainer.adts);
      late int frames;
      export = (args) async {
        expect(args.containsKey('start'), isFalse);
        expect(args['aac'], isTrue);
        frames = (await countFrames(File(args['input']! as String))).frames;
        await File(args['output']! as String)
            .writeAsBytes('    ftypM4A and sound'.codeUnits);
        return null;
      };
      inspect = (_) => track(3000, aac: true);
      final trim = part(source);
      expect(trim.format, ClipFormat.m4a);
      await save(trim);
      expect(frames, 216 - 86);

      // Listening plays the same frames, and reports times in the whole file.
      calls.clear();
      await sounds.play(trim);
      final play =
          calls.singleWhere((call) => call.method == 'play').arguments
              as Map<Object?, Object?>;
      final clip = File(play['input']! as String);
      expect(clip.path, isNot(source.file.path));
      expect((await countFrames(clip)).frames, frames);
      expect(play['start'], 0);
      expect(play['end'], closeTo(3000, 40));
      expect(await sounds.position(), _ms * 3500);
      await sounds.stop();
      expect(await temporary.list().toList(), isEmpty);
    });

    test('listening plays the original between the times', () async {
      final source = await open('a.mp3', mp3(400));
      await sounds.play(part(source));
      final play = calls.singleWhere((call) => call.method == 'play');
      expect(play.arguments, {
        'input': source.file.path,
        'start': 2000,
        'end': 5000,
      });
      expect(await sounds.position(), _ms * 1500);
      messenger.setMockMethodCallHandler(
        audio,
        (call) async => call.method == 'play'
            ? throw PlatformException(code: 'unsupported')
            : null,
      );
      await expectLater(
        sounds.play(part(source)),
        throwsA(AudioFailure.playback),
      );
      expect(await sounds.position(), isNull);
    });

    test('a WAV part is checked to the length that was asked for', () async {
      final source = await open('a.wav', toneWav([200, 300]));
      final trim = AudioTrim.whole(source).endingAt(_ms * 1000);
      expect(trim.format, ClipFormat.wav);
      export = (args) async {
        expect(args['output'], endsWith('audio.m4a'));
        await File(args['wav']! as String).writeAsBytes(toneWav([200]));
        return null;
      };
      expect((await save(trim)).name, endsWith('.wav'));
      await expectLater(
        save(trim.endingAt(_ms * 1400)),
        throwsA(AudioFailure.trim),
      );
      expect(await sounds.recent(), hasLength(1));
    });

    test('nothing is saved from a wrong or failed export', () async {
      final source = await open('a.mp3', mp3(400));
      final trim = part(source).choose(ClipFormat.m4a);
      Future<Object?> good(Map<Object?, Object?> args) async {
        await File(args['output']! as String)
            .writeAsBytes('    ftypM4A and sound'.codeUnits);
        return null;
      }

      for (final (name, run, info, failure) in [
        ('length', good, track(4000), AudioFailure.trim),
        ('silent', good, {'audio': false, 'video': false}, AudioFailure.trim),
        ('picture', good, {...track(3000), 'video': true}, AudioFailure.trim),
        (
          'container',
          (Map<Object?, Object?> args) async {
            await File(args['output']! as String).writeAsBytes(mp3(3));
          },
          track(3000),
          AudioFailure.trim,
        ),
        (
          'encoder',
          (Map<Object?, Object?> _) async =>
              throw PlatformException(code: 'unsupported'),
          track(3000),
          AudioFailure.trim,
        ),
        (
          'full',
          (Map<Object?, Object?> _) async =>
              throw PlatformException(code: 'ENOSPC'),
          track(3000),
          AppFailure.storageFull,
        ),
      ]) {
        export = run;
        inspect = (_) => info;
        await expectLater(save(trim), throwsA(failure), reason: name);
      }
      await expectLater(
        save(trim, cancelled: () => true),
        throwsA(AppFailure.cancelled),
      );
      expect(await sounds.recent(), isEmpty);
      expect(await temporary.list().toList(), isEmpty);
    });

    group('converter', () {
      /// Picks one file that the system reports as [info].
      Future<ConvertSource> choose(
        List<int> bytes,
        Map<String, Object> info,
      ) async {
        final file = await File('${temporary.path}/in').writeAsBytes(bytes);
        inspect = (_) => info;
        converter.choose = () async => [(name: 'My song', path: file.path)];
        return (await converter.pick(limit: 20)).sources.single;
      }

      Future<AudioFile> convert(
        ConvertSource source,
        AudioConversion conversion, {
        bool Function()? cancelled,
      }) => converter.convert(
        source,
        conversion,
        cancelled: cancelled ?? () => false,
        progress: (value) => expect(value ?? 0, inInclusiveRange(0, 1)),
      );

      test('picking reports what was left out and why', () async {
        Future<String> file(String name, List<int> bytes) async =>
            (await File('${temporary.path}/$name').writeAsBytes(bytes)).path;
        final a = await file('a', mp3(400));
        final silent = await file('silent', mp3(5));
        final c = await file('c', '    ftypM4A and sound'.codeUnits);
        final extra = await file('extra', mp3(5));
        final kept = await file('kept', mp3(5));
        inspect = (path) => path == silent
            ? {'audio': false, 'video': false}
            : track(9000, aac: path == c);
        converter.choose = () async => [
          (name: 'kept', path: kept),
          (name: 'a', path: a),
          (name: 'a', path: a),
          (name: 'cloud', path: null),
          (name: 'silent', path: silent),
          (name: 'c', path: c),
          (name: 'extra', path: extra),
        ];
        final picked = await converter.pick(limit: 2, kept: {kept});
        expect([for (final s in picked.sources) s.file.name], ['a', 'c']);
        expect(picked.sources.first.container, SoundContainer.mp3);
        // An MP3 is as long as its frames, whatever the system guesses.
        expect(
          picked.sources.first.track.duration.inMilliseconds,
          closeTo(10449, 30),
        );
        expect(picked.sources.last.container, SoundContainer.m4a);
        expect(picked.failed, 2);
        expect(picked.failure, AppFailure.unreadable);
        expect(picked.limited, isTrue);
        if (!Platform.isIOS) {
          expect(await File(silent).exists(), isFalse);
          expect(await File(extra).exists(), isFalse);
        }
        expect(await File(a).exists(), isTrue);
        expect(await File(kept).exists(), isTrue);
      });

      test('a WAV becomes an MP3 at the chosen bitrate', () async {
        final wav = toneWav([440, 660]);
        final source = await choose(wav, track(2000));
        for (final quality in AudioQuality.values) {
          final copy = await convert(source, AudioConversion(quality: quality));
          expect(copy.name, matches(r'^toolix-\d+\.mp3$'));
          final file = File(copy.path);
          expect(copy.bytes, await file.length());
          expect(copy.bytes * 8 / 2000, closeTo(quality.mp3, quality.mp3 * .1));
          // The first frame is the tag that states the length.
          final head = String.fromCharCodes(
            (await file.readAsBytes()).take(64),
          );
          expect(head, contains('Info'));
          expect(
            (await countFrames(file)).duration.inMilliseconds,
            closeTo(2000, 90),
          );
        }
        expect(calls.where((call) => call.method == 'audio'), isEmpty);
        expect(await File(source.file.path).readAsBytes(), wav);
        expect(await converter.recent(), hasLength(3));
        expect(await sounds.recent(), isEmpty);
      });

      test('other sound is decoded before it becomes an MP3', () async {
        final source = await choose(
          'OggS and more bytes'.codeUnits,
          track(2000),
        );
        export = (args) async {
          expect(args['format'], 'wav');
          await File(args['wav']! as String)
              .writeAsBytes(toneWav([440, 660], channels: 1));
          return null;
        };
        final copy = await convert(source, const AudioConversion());
        expect((await countFrames(File(copy.path))).frames, greaterThan(70));
        expect(calls.where((call) => call.method == 'audio'), hasLength(1));
      });

      test('AAC is copied or encoded at the chosen bitrate', () async {
        final source = await choose(
          '    ftypqt   and sound'.codeUnits,
          track(10000, aac: true),
        );
        final requests = <Map<Object?, Object?>>[];
        export = (args) async {
          requests.add(args);
          await File(args['output']! as String)
              .writeAsBytes('    ftypM4A and sound'.codeUnits);
          return null;
        };
        const conversion = AudioConversion(format: ClipFormat.m4a);
        await convert(source, conversion);
        await convert(
          source,
          conversion.copyWith(keepAac: false, quality: AudioQuality.small),
        );
        expect(
          [for (final r in requests) (r['aac'], r['bitrate'])],
          [(true, null), (false, 96000)],
        );
      });

      test('nothing is saved from a wrong, failed or stopped run', () async {
        final source = await choose(
          'OggS and more bytes'.codeUnits,
          track(2000),
        );
        const mp3 = AudioConversion();
        const wav = AudioConversion(format: ClipFormat.wav);
        // Decoded only half of the sound.
        export = (args) async {
          await File(args['wav']! as String).writeAsBytes(toneWav([440]));
          return null;
        };
        inspect = (_) => track(1000);
        await expectLater(convert(source, mp3), throwsA(AudioFailure.convert));
        await expectLater(convert(source, wav), throwsA(AudioFailure.convert));
        export = (_) async => throw PlatformException(code: 'unsupported');
        await expectLater(convert(source, mp3), throwsA(AudioFailure.convert));
        export = (_) async => throw PlatformException(code: 'ENOSPC');
        await expectLater(
          convert(source, mp3),
          throwsA(AppFailure.storageFull),
        );
        final tone = await choose(toneWav([440, 660]), track(2000));
        var checks = 0;
        await expectLater(
          convert(tone, mp3, cancelled: () => ++checks > 1),
          throwsA(AppFailure.cancelled),
        );
        expect(await converter.recent(), isEmpty);
        expect(
          [await for (final entry in temporary.list()) entry.path],
          ['${temporary.path}/in'],
        );
      });
    });

    group('merger', () {
      /// Picks files that the system reports as [infos], by their paths.
      Future<List<ConvertSource>> choose(
        Map<String, (List<int>, Map<String, Object>)> picked,
      ) async {
        final infos = <String, Map<String, Object>>{};
        for (final MapEntry(key: name, value: (bytes, info))
            in picked.entries) {
          final file = File('${temporary.path}/$name');
          await file.writeAsBytes(bytes);
          infos[file.path] = info;
        }
        inspect = (path) => infos[path] ?? track(4000);
        merger.choose = () async => [
          for (final name in picked.keys)
            (name: name, path: '${temporary.path}/$name'),
        ];
        return (await merger.pick(limit: 20)).sources;
      }

      Future<AudioFile> merge(AudioMerge job, {bool Function()? cancelled}) =>
          merger.merge(
            job,
            cancelled: cancelled ?? () => false,
            progress: (value) => expect(value ?? 0, inInclusiveRange(0, 1)),
            committing: () {},
          );

      test('surround sound is refused when picked', () async {
        inspect = (_) => track(1000, channels: 6);
        final file = await File('${temporary.path}/six')
            .writeAsBytes(toneWav([440], channels: 6));
        merger.choose = () async => [(name: 'six', path: file.path)];
        final picked = await merger.pick(limit: 20);
        expect(picked.sources, isEmpty);
        expect(picked.failure, AudioFailure.surround);
        if (!Platform.isIOS) expect(await file.exists(), isFalse);
      });

      test('WAV files join in order as WAV and as MP3', () async {
        final a = toneWav([440]), b = toneWav([660, 880]);
        final sources = await choose({
          'a': (a, track(1000)),
          'b': (b, track(2000)),
        });
        final job = AudioMerge(
          sources: sources.reversed.toList(),
          gap: const Duration(seconds: 1),
        );
        final wav = await merge(job.copyWith(format: ClipFormat.wav));
        expect(wav.name, matches(r'^toolix-\d+\.wav$'));
        expect(await File(wav.path).readAsBytes(), [
          ...toneWav([0, 0, 0, 0]).take(44),
          ...b.skip(44),
          ...Uint8List(44100 * 4),
          ...a.skip(44),
        ]);
        final song = await merge(job);
        expect(
          (await countFrames(File(song.path))).duration.inMilliseconds,
          closeTo(4000, 90),
        );
        expect(calls.where((call) => call.method == 'audio'), isEmpty);
        expect(await File(sources.first.file.path).readAsBytes(), a);
        expect(await merger.recent(), hasLength(2));
        expect(await converter.recent(), isEmpty);
      });

      test('other formats are decoded first and M4A is encoded', () async {
        final sources = await choose({
          'a': ('OggS and more bytes'.codeUnits, track(2000)),
          'b': (toneWav([660, 880]), track(2000)),
        });
        final requests = <Map<Object?, Object?>>[];
        export = (args) async {
          requests.add(args);
          if (args['wav'] case final String wav) {
            await File(wav).writeAsBytes(toneWav([440, 440], channels: 1));
          } else {
            final joined = await wavInfo(File(args['input']! as String));
            expect(joined!.duration, _ms * 4000);
            await File(args['output']! as String)
                .writeAsBytes('    ftypM4A and sound'.codeUnits);
          }
          return null;
        };
        await merge(AudioMerge(sources: sources, format: ClipFormat.m4a));
        expect(
          [for (final r in requests) (r['format'], r['aac'], r['bitrate'])],
          [('wav', false, null), ('m4a', false, 160000)],
        );
      });

      test('nothing is saved from a wrong, failed or stopped run', () async {
        final sources = await choose({
          'a': (toneWav([660, 880]), track(2000)),
          'b': ('OggS and more bytes'.codeUnits, track(2000)),
        });
        final job = AudioMerge(sources: sources);
        const bad = MergeFileFailure('b');
        // Decoded only half of the sound.
        export = (args) async {
          await File(args['wav']! as String).writeAsBytes(toneWav([440]));
          return null;
        };
        await expectLater(merge(job), throwsA(bad));
        export = (_) async => throw PlatformException(code: 'unsupported');
        await expectLater(merge(job), throwsA(bad));
        export = (_) async => throw PlatformException(code: 'ENOSPC');
        await expectLater(merge(job), throwsA(AppFailure.storageFull));
        await expectLater(
          merge(AudioMerge(sources: [sources.first])),
          throwsA(AudioFailure.merge),
        );
        var checks = 0;
        await expectLater(
          merge(job, cancelled: () => ++checks > 1),
          throwsA(AppFailure.cancelled),
        );
        expect(await merger.recent(), isEmpty);
        expect(
          {await for (final entry in temporary.list()) entry.path},
          {'${temporary.path}/a', '${temporary.path}/b'},
        );
      });
    });
  });
}
