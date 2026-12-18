import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/videos/data/local_videos.dart';
import 'package:toolix/features/videos/data/video_container.dart';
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
}
