import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/videos/data/gif_writer.dart';
import 'package:toolix/features/videos/data/local_videos.dart';
import 'package:toolix/features/videos/data/video_container.dart';
import 'package:toolix/features/videos/data/wav_reader.dart';
import 'package:toolix/features/videos/domain/details.dart';
import 'package:toolix/features/videos/domain/merge.dart';
import 'package:toolix/features/videos/domain/video.dart';
import 'package:toolix/features/videos/presentation/video_cubit.dart';

import 'fakes.dart';

class _PickedVideo extends LocalVideos {
  _PickedVideo(super.files, this.input);
  final VideoFile input;
  @override
  Future<VideoFile?> pick({bool fromFiles = false}) async => input;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.ma.toolix/video');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory root;
  late LocalVideos videos;
  late HistoryStore history;
  late VideoFile input;
  setUpAll(sqfliteFfiInit);
  setUp(() async {
    root = await Directory.systemTemp.createTemp('toolix-video-test-');
    final db = createDatabaseFactoryFfi(noIsolate: true);
    await db.setDatabasesPath(root.path);
    history = HistoryStore(db);
    videos = LocalVideos(LocalFiles(TestPaths(root), history));
    final file = await File('${root.path}/movie.mov')
        .writeAsBytes(Uint8List(20));
    input = (path: file.path, name: 'movie.mov', bytes: 20);
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    await history.close();
    await root.delete(recursive: true);
  });

  test('missing native reader must not report an unreadable video', () async {
    final cubit = VideoCubit(
      _PickedVideo(LocalFiles(TestPaths(root), history), input),
    );
    addTearDown(cubit.close);
    await cubit.pick(tool: VideoTool.resize);
    expect(cubit.state.failure, VideoFailure.readerMissing);
  });

  Future<VideoFile> run({bool Function()? cancelled}) => videos.process(
    input,
    VideoQuality.balanced,
    cancelled: cancelled ?? () => false,
    progress: (_) {},
    committing: () => fail('must not commit'),
  );

  test(
    'equal size is rejected before persistence and scratch is removed',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'compress') {
          await File(input.path).copy(call.arguments['output'] as String);
        }
        return null;
      });
      await expectLater(run(), throwsA(VideoFailure.noReduction));
      expect(await root.list().map((entry) => entry.path).toList(), [
        input.path,
      ]);
      expect(await history.recent(), isEmpty);
    },
  );

  test('native cancellation completes before workspace cleanup', () async {
    final reply = Completer<void>();
    var cancel = false;
    late File partial;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'compress') {
        partial = await File(call.arguments['output'] as String)
            .writeAsBytes([1]);
        cancel = true;
        await reply.future;
      } else if (call.method == 'cancel') {
        expect(await partial.exists(), isTrue);
        reply.complete();
      }
      return null;
    });
    await expectLater(
      run(cancelled: () => cancel),
      throwsA(AppFailure.cancelled),
    );
    expect(await partial.exists(), isFalse);
    expect(await File(input.path).length(), 20);
    expect(await history.recent(), isEmpty);
  });

  test('native full disk is reported without a history entry', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(code: 'ENOSPC'),
    );
    await expectLater(run(), throwsA(AppFailure.storageFull));
    expect(await history.recent(), isEmpty);
  });
  for (final matches in [true, false]) {
    test(
      'resize verifies dimensions, independent of byte savings: $matches',
      () async {
        const size = (width: 1280, height: 720);
        const job = VideoResize(size, VideoResolution.p360);
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'resize') {
            expect(call.arguments['width'], 640);
            expect(call.arguments['height'], 360);
            await File(call.arguments['output'] as String)
                .writeAsBytes(Uint8List(40));
          }
          if (call.method == 'inspect') {
            return {'width': matches ? 640 : 638, 'height': 360};
          }
          return null;
        });
        final export = videos.process(
          input,
          job,
          cancelled: () => false,
          progress: (_) {},
          committing: () {},
        );
        if (matches) {
          expect((await export).bytes, 40);
          expect((await history.recent()).single.operation, 'video.resize');
        } else {
          await expectLater(export, throwsA(VideoFailure.resize));
          expect(await history.recent(), isEmpty);
        }
      },
    );
  }
  test('container detection ignores misleading filenames', () async {
    final file = File(input.path);
    for (final entry in {
      '....ftypqt  ': VideoFormat.mov,
      '....ftyp3gp4': VideoFormat.threeGp,
      '....ftypM4V ': VideoFormat.m4v,
      '....ftypmp42': VideoFormat.mp4,
      '\x1a\x45\xdf\xa3..\x42\x82\x84webm': VideoFormat.webm,
      '\x1a\x45\xdf\xa3..matroska': VideoFormat.mkv,
      'RIFF....AVI ': VideoFormat.avi,
      'not a video': null,
    }.entries) {
      await file.writeAsBytes(entry.key.codeUnits);
      expect(await videoContainer(file), entry.value);
    }
  });

  for (final failure in ['audio', 'container', 'dimensions', 'none']) {
    test('verify converted video before saving: $failure', () async {
      final job = VideoConversion(
        input: VideoFormat.mp4,
        size: (width: 640, height: 360),
        audio: true,
        formats: [VideoFormat.mov],
      );
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'convert') {
          expect(call.arguments['format'], 'mov');
          await File(call.arguments['output'] as String).writeAsString(
            '....ftyp${failure == 'container' ? 'isom' : 'qt  '}${'x' * 40}',
          );
        }
        if (call.method == 'conversionInfo') {
          return {
            'width': failure == 'dimensions' ? 320 : 640,
            'height': 360,
            'audio': failure != 'audio',
            'formats': ['mp4', 'mov'],
          };
        }
        return null;
      });
      final export = videos.process(
        input,
        job,
        cancelled: () => false,
        progress: (_) {},
        committing: () {},
      );
      if (failure == 'none') {
        final copy = await export;
        expect(copy.name, endsWith('.mov'));
        expect(copy.bytes, greaterThan(input.bytes));
        expect((await history.recent()).single.operation, 'video.convert');
      } else {
        await expectLater(export, throwsA(VideoFailure.convert));
        expect(await history.recent(), isEmpty);
      }
    });
  }

  test('GIF options read the display size and length', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'inspect');
      return {'width': 1080, 'height': 1920, 'duration': 7250};
    });
    final gif = await videos.gif(input.path);
    expect(gif.source, (width: 1080, height: 1920));
    expect(gif.duration, const Duration(milliseconds: 7250));
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => {'width': 640, 'height': 360},
    );
    await expectLater(videos.gif(input.path), throwsA(AppFailure.unsupported));
  });

  for (final valid in [true, false]) {
    test('GIF reads native frames, encodes and saves: $valid', () async {
      final job = VideoGif.initial(
        (width: 1280, height: 720),
        const Duration(seconds: 20),
      ).at(const Duration(seconds: 3)).withRate(5).withEdge(240);
      late String scratch;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method != 'gif') return null;
        final args = call.arguments as Map;
        expect([args['start'], args['end'], args['rate']], [3000, 8000, 5]);
        expect([args['width'], args['height']], [240, 136]);
        expect(args['input'], input.path);
        final frames = args['frames'] as String;
        scratch = File(frames).parent.path;
        expect(File(args['output'] as String).parent.path, scratch);
        // A frame short when invalid. Timestamps are milliseconds.
        final count = valid ? 25 : 24;
        await File(frames).writeAsBytes(Uint8List(240 * 136 * 3 * count));
        return {
          'timestamps': [for (var i = 0; i < 25; i++) 3000 + i * 200],
        };
      });
      final progress = <double?>[];
      final export = videos.process(
        input,
        job,
        cancelled: () => false,
        progress: progress.add,
        committing: () {},
      );
      if (valid) {
        final copy = await export;
        expect(copy.name, endsWith('.gif'));
        expect(await gifSize(File(copy.path)), (width: 240, height: 136));
        expect((await history.recent()).single.operation, 'video.gif');
        expect(progress, contains(.9));
      } else {
        await expectLater(export, throwsA(VideoFailure.gif));
        expect(await history.recent(), isEmpty);
      }
      expect(await Directory(scratch).exists(), isFalse);
      expect(await File(input.path).length(), 20);
    });
  }

  test('native GIF failure is not a compression failure', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(code: 'unsupported'),
    );
    await expectLater(
      videos.process(
        input,
        VideoGif.initial((width: 640, height: 360), const Duration(seconds: 2)),
        cancelled: () => false,
        progress: (_) {},
        committing: () {},
      ),
      throwsA(VideoFailure.gif),
    );
  });

  Map<String, Object?> sound({
    bool video = true,
    int duration = 2500,
    bool aac = true,
  }) => {
    'audio': true,
    'video': video,
    'duration': duration,
    'aac': aac,
    'rate': 8000,
    'channels': 1,
  };

  Uint8List wav(int rate, int channels, int bytes, {bool list = false}) {
    final header = BytesBuilder()
      ..add('RIFF'.codeUnits)
      ..add(Uint8List(4))
      ..add('WAVE'.codeUnits);
    if (list) {
      // Other chunks may come first. Odd sizes are padded.
      header
        ..add('LIST'.codeUnits)
        ..add([3, 0, 0, 0, 1, 2, 3, 0]);
    }
    final fmt = ByteData(24)
      ..setUint32(0, 0x20746d66, Endian.little)
      ..setUint32(4, 16, Endian.little)
      ..setUint16(8, 1, Endian.little)
      ..setUint16(10, channels, Endian.little)
      ..setUint32(12, rate, Endian.little)
      ..setUint32(16, rate * channels * 2, Endian.little)
      ..setUint16(20, channels * 2, Endian.little)
      ..setUint16(22, 16, Endian.little);
    final data = ByteData(8)
      ..setUint32(0, 0x61746164, Endian.little)
      ..setUint32(4, bytes, Endian.little);
    return (header
          ..add(fmt.buffer.asUint8List())
          ..add(data.buffer.asUint8List())
          ..add(Uint8List(bytes)))
        .takeBytes();
  }

  test('WAV header walk reads format and length', () async {
    final file = File('${root.path}/a.wav');
    await file.writeAsBytes(wav(8000, 2, 32000, list: true));
    expect(await wavInfo(file), (
      sampleRate: 8000,
      channels: 2,
      duration: const Duration(seconds: 1),
      start: 56,
      bytes: 32000,
    ));
    // A data chunk longer than the file is incomplete.
    await file.writeAsBytes(wav(8000, 2, 32000).sublist(0, 1000));
    expect(await wavInfo(file), isNull);
    await file.writeAsString('RIFF....AVI LIST');
    expect(await wavInfo(file), isNull);
  });

  test('audio options read the first sound track', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'audioInfo');
      return sound(aac: false);
    });
    final job = await videos.audio(input.path);
    expect(job.track, (
      duration: const Duration(milliseconds: 2500),
      aac: false,
      sampleRate: 8000,
      channels: 1,
    ));
    expect(job.format, AudioFormat.m4a);
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => {'audio': false, 'video': true},
    );
    await expectLater(videos.audio(input.path), throwsA(VideoFailure.noAudio));
  });

  for (final (format, outcome) in [
    (AudioFormat.m4a, 'ok'),
    (AudioFormat.m4a, 'video'),
    (AudioFormat.m4a, 'short'),
    (AudioFormat.wav, 'ok'),
    (AudioFormat.wav, 'short'),
  ]) {
    test('verify ${format.label} audio before saving: $outcome', () async {
      final job = VideoAudio((
        duration: const Duration(milliseconds: 2500),
        aac: true,
        sampleRate: 8000,
        channels: 1,
      ), format);
      late String output;
      messenger.setMockMethodCallHandler(channel, (call) async {
        final args = call.arguments as Map;
        if (call.method == 'audio') {
          expect([args['format'], args['aac']], [format.extension, true]);
          output = args['output'] as String;
          if (format == AudioFormat.wav) {
            expect(output, endsWith('audio.m4a'));
            // 2.5 s or 1 s of 8 kHz mono.
            await File(args['wav'] as String)
                .writeAsBytes(wav(8000, 1, outcome == 'ok' ? 40000 : 16000));
          } else {
            expect(args.containsKey('wav'), isFalse);
            await File(output).writeAsString('....ftypM4A ${'x' * 40}');
          }
        }
        if (call.method == 'audioInfo') {
          expect(args['input'], output);
          return sound(
            video: outcome == 'video',
            duration: outcome == 'short' ? 1000 : 2450,
          );
        }
        return null;
      });
      final export = videos.process(
        input,
        job,
        cancelled: () => false,
        progress: (_) {},
        committing: () {},
      );
      if (outcome == 'ok') {
        final copy = await export;
        expect(copy.name, endsWith('.${format.extension}'));
        expect((await history.recent()).single.operation, 'video.audio');
      } else {
        await expectLater(export, throwsA(VideoFailure.audio));
        expect(await history.recent(), isEmpty);
      }
    });
  }

  test('a merge clip reads display size, length and sound', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      return switch (call.method) {
        'inspect' => {'width': 360, 'height': 640, 'duration': 2500},
        'audioInfo' => {'audio': false, 'video': true},
        _ => null,
      };
    });
    expect(
      await videos.clip(input),
      MergeClip(
        input,
        (width: 360, height: 640),
        const Duration(milliseconds: 2500),
        audio: false,
      ),
    );
  });

  for (final outcome in ['ok', 'size', 'short', 'silent', 'native']) {
    test('verify a merge before saving: $outcome', () async {
      final job = VideoMerge([
        MergeClip(
          input,
          (width: 640, height: 360),
          const Duration(seconds: 2),
          audio: true,
        ),
        MergeClip(
          (path: '/other.mp4', name: 'other.mp4', bytes: 9),
          (width: 360, height: 640),
          const Duration(seconds: 3),
          audio: false,
        ),
      ]);
      messenger.setMockMethodCallHandler(channel, (call) async {
        final args = call.arguments as Map;
        switch (call.method) {
          case 'merge':
            expect(args['inputs'], [input.path, '/other.mp4']);
            expect(
              [args['width'], args['height'], args['audio']],
              [640, 360, true],
            );
            if (outcome == 'native') {
              throw PlatformException(code: 'unsupported');
            }
            await File(args['output'] as String)
                .writeAsString('....ftypisom${'x' * 40}');
          case 'inspect':
            return {
              'width': 640,
              'height': outcome == 'size' ? 362 : 360,
              'duration': outcome == 'short' ? 3500 : 5040,
            };
          case 'audioInfo':
            return outcome == 'silent'
                ? {'audio': false, 'video': true}
                : {
                    'audio': true,
                    'video': true,
                    'duration': 5000,
                    'aac': true,
                    'rate': 44100,
                    'channels': 1,
                  };
        }
        return null;
      });
      final run = videos.merge(
        job,
        cancelled: () => false,
        progress: (_) {},
        committing: () {},
      );
      if (outcome == 'ok') {
        final copy = await run;
        expect(copy.name, endsWith('.mp4'));
        expect(await File(copy.path).exists(), isTrue);
        expect((await history.recent()).single.operation, 'video.merge');
      } else {
        await expectLater(run, throwsA(VideoFailure.merge));
        expect(await history.recent(), isEmpty);
      }
      expect(await File(input.path).length(), 20);
    });
  }

  test('details read the container from content and keep the input', () async {
    await File(input.path).writeAsString('....ftypqt  ${'x' * 12}');
    final file = (path: input.path, name: 'movie.mov', bytes: 24);
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'details');
      return {
        'width': 1080,
        'height': 1920,
        'duration': 3200,
        'codec': 'hvc1',
        'frameRate': 59.94,
        'hdr': true,
        'audioCodec': 'aac ',
        'sampleRate': 44100,
        'channels': 1,
      };
    });
    expect(
      await videos.details(file),
      VideoDetails(
        file: file,
        container: VideoFormat.mov,
        size: (width: 1080, height: 1920),
        duration: const Duration(milliseconds: 3200),
        codec: 'hvc1',
        frameRate: 59.94,
        hdr: true,
        sound: (codec: 'aac ', sampleRate: 44100, channels: 1),
      ),
    );
    expect(await File(input.path).length(), 24);
    expect(await history.recent(), isEmpty);

    messenger.setMockMethodCallHandler(channel, (call) async {
      return {'width': 640, 'height': 360, 'duration': 0, 'codec': 'avc1'};
    });
    await expectLater(videos.details(file), throwsA(AppFailure.unsupported));
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(code: 'unsupported'),
    );
    await expectLater(videos.details(file), throwsA(AppFailure.unsupported));
  });
}
