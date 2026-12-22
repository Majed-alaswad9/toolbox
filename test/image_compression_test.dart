import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/image_compression/domain/compression.dart';
import 'package:toolix/features/image_compression/presentation/compression_cubit.dart';
import 'package:toolix/features/image_resize/domain/resize.dart';
import 'package:toolix/features/images/data/image_codec.dart';
import 'package:toolix/features/images/data/local_photos.dart';
import 'package:toolix/features/images/data/photo_picker.dart';
import 'package:toolix/features/images/data/photo_transcoder.dart';
import 'package:toolix/features/images/data/watermark_renderer.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/images/presentation/photo_tool_cubit.dart';

import 'fakes.dart';

/// Writes a chosen number of bytes instead of calling platform code.
class _Codec extends ImageCodec {
  int bytes = 40;
  PhotoFailure? failure;
  final encoded = <(PixelSize, PhotoFormat, int)>[];
  final cropped = <PixelRect?>[];
  Future<void> _write(String target) async {
    if (failure != null) throw failure!;
    await File(target).writeAsBytes(List.filled(bytes, 7));
  }

  @override
  Future<SourceInfo> preview({
    required String source,
    required String target,
    required int edge,
  }) async {
    await _write(target);
    return (size: const PixelSize(4000, 3000), format: PhotoFormat.png);
  }

  @override
  Future<void> encode({
    required String source,
    required String target,
    required PixelSize size,
    required PhotoFormat format,
    required int quality,
    PixelRect? crop,
    PhotoRotation? rotation,
    Stamp? stamp,
  }) {
    encoded.add((size, format, quality));
    cropped.add(crop);
    return _write(target);
  }
}

class _Picker implements PhotoPicker {
  Future<PickedPhoto?> Function() next = () async => null;
  @override
  Future<PickedPhoto?> pick() => next();
  @override
  Future<PickedPhoto?> pickFile() => next();
  @override
  Future<PickedPhoto?> capture() => next();
  @override
  Future<PickedPhoto?> recover() async => null;
  List<PickedPhoto?> many = [];
  final limits = <int>[];
  @override
  Future<List<PickedPhoto?>> pickMany(int limit) async {
    limits.add(limit);
    return many;
  }

  @override
  Future<List<PickedPhoto>> pickFiles() async => [?await next()];
  @override
  Future<List<PickedPhoto>> recoverMany() async => const [];
}

Matcher _fails(PhotoFailure failure) => throwsA(failure);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('codec channel', () {
    const channel = MethodChannel('com.ma.toolix/images');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Future<void> encode() => ImageCodec().encode(
      source: 'a',
      target: 'b',
      size: const PixelSize(100, 50),
      format: PhotoFormat.png,
      quality: 80,
    );

    test('sends exact sizes and reads source details', () async {
      MethodCall? sent;
      Object? reply;
      messenger.setMockMethodCallHandler(channel, (call) async {
        sent = call;
        return reply;
      });
      await encode();
      expect(sent!.method, 'encode');
      expect(sent!.arguments, {
        'source': 'a',
        'target': 'b',
        'width': 100,
        'height': 50,
        'format': 'png',
        'quality': 80,
      });
      Future<SourceInfo> preview() =>
          ImageCodec().preview(source: 'a', target: 'b', edge: 960);
      for (final (mime, format) in const [
        ('image/jpeg', PhotoFormat.jpeg),
        ('image/png', PhotoFormat.png),
        ('image/heic', PhotoFormat.heif),
        ('image/heif', PhotoFormat.heif),
      ]) {
        reply = {'width': 30, 'height': 40, 'mimeType': mime};
        expect(await preview(), (
          size: const PixelSize(30, 40),
          format: format,
        ));
      }
      reply = {'width': 30, 'height': 40, 'mimeType': 'image/gif'};
      await expectLater(preview(), _fails(PhotoFailure.unsupported));
      for (final bad in [
        null,
        <String, Object>{},
        {'width': 0, 'height': 40, 'mimeType': 'image/jpeg'},
      ]) {
        reply = bad;
        await expectLater(preview(), _fails(PhotoFailure.read));
      }
    });

    test('iOS picker returns the copied file or a cancellation', () async {
      const photos = MethodChannel('com.ma.toolix/photos');
      addTearDown(() => messenger.setMockMethodCallHandler(photos, null));
      Map<String, String?>? reply = {'path': '/copy.heic', 'name': null};
      messenger.setMockMethodCallHandler(photos, (_) async => reply);
      expect(await PhotoPicker().pick(), (path: '/copy.heic', name: null));
      reply = null;
      expect(await PhotoPicker().pick(), isNull);
    });

    test('maps native error codes', () async {
      for (final entry in {
        'unsupported': PhotoFailure.unsupported,
        'tooLarge': PhotoFailure.tooLarge,
        'ENOSPC': PhotoFailure.storageFull,
        'io': PhotoFailure.process,
      }.entries) {
        messenger.setMockMethodCallHandler(
          channel,
          (_) async => throw PlatformException(code: entry.key),
        );
        await expectLater(encode(), _fails(entry.value));
      }
    });
  });

  group('local repository', () {
    late Directory root;
    late Directory temporary;
    late Directory documents;
    late HistoryStore history;
    late LocalFiles files;
    late _Codec codec;
    late _Picker picker;
    late LocalPhotos repository;
    late File original;

    setUpAll(sqfliteFfiInit);
    setUp(() async {
      root = await Directory.systemTemp.createTemp('toolix-test-');
      temporary = await Directory(p.join(root.path, 'tmp')).create();
      documents = await Directory(p.join(root.path, 'docs')).create();
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      history = HistoryStore(db);
      final paths = TestPaths(documents, temporary: temporary);
      files = LocalFiles(paths, history);
      codec = _Codec();
      picker = _Picker();
      repository = LocalPhotos(
        files,
        history,
        paths,
        PhotoTranscoder(codec),
        picker,
      );
      original = await File(p.join(temporary.path, 'secret trip.png'))
          .writeAsBytes(List.filled(100, 1));
    });
    setUp(() {
      picker.next = () async => (path: original.path, name: 'secret trip.png');
    });
    tearDown(() async {
      await history.close();
      await root.delete(recursive: true);
    });

    Future<Photo> prepare() async => (await repository.pick())!;
    Future<SavedPhoto> compress(
      Photo photo, {
      bool Function()? cancelled,
      void Function(double)? saving,
      void Function()? committing,
    }) => repository.process(
      photo,
      compressionJob(photo, 55),
      cancelled: cancelled ?? () => false,
      saving: saving ?? (_) {},
      committing: committing ?? () {},
    );
    Future<void> expectNothingSaved() async {
      expect(await documents.list().isEmpty, isTrue);
      expect(await history.recent(), isEmpty);
      // Only the picked file remains: every workspace was removed.
      expect((await temporary.list().toList()).single.path, original.path);
    }

    test(
      'prepares a bounded preview and saves a smaller anonymous copy',
      () async {
        final photo = await prepare();
        expect((photo.name, photo.bytes), ('secret trip.png', 100));
        expect(photo.preview.length, 40);
        final events = <Object>[];
        final copy = await compress(
          photo,
          saving: events.add,
          committing: () => events.add('commit'),
        );
        expect(
          (photo.size, photo.format),
          (const PixelSize(4000, 3000), PhotoFormat.png),
        );
        expect(codec.encoded, [
          (const PixelSize(2560, 1920), PhotoFormat.jpeg, 55),
        ]);
        expect(copy.name, endsWith('.jpg'));
        expect(events, [0.0, 1.0, 'commit']);
        expect(await File(copy.path).length(), 40);
        expect(copy.path, isNot(contains('secret')));
        expect(await original.readAsBytes(), List.filled(100, 1));
        expect((await temporary.list().toList()).single.path, original.path);
        expect(await repository.recent(compressionOperation), [copy]);
        await repository.discard(photo);
        expect(await original.exists(), isFalse);
      },
    );

    test('keeps a larger PNG when a tool does not require a saving', () async {
      final photo = await prepare();
      codec.bytes = 150;
      final copy = await repository.process(
        photo,
        resizeJob(photo, const PixelSize(400, 300)),
        cancelled: () => false,
        saving: (_) {},
        committing: () {},
      );
      expect(codec.encoded, [(const PixelSize(400, 300), PhotoFormat.png, 92)]);
      expect(copy.name, endsWith('.png'));
      expect(await repository.recent(resizeOperation), [copy]);
      expect(await repository.recent(compressionOperation), isEmpty);
    });

    test('keeps nothing when the result is not smaller', () async {
      final photo = await prepare();
      codec.bytes = 100;
      await expectLater(compress(photo), _fails(PhotoFailure.noReduction));
      await expectNothingSaved();
    });

    test('keeps nothing after cancellation or a codec failure', () async {
      final photo = await prepare();
      await expectLater(
        compress(photo, cancelled: () => codec.encoded.isNotEmpty),
        _fails(PhotoFailure.cancelled),
      );
      var cancel = false;
      await expectLater(
        compress(
          photo,
          cancelled: () => cancel,
          saving: (fraction) => cancel = fraction == 1,
        ),
        _fails(PhotoFailure.cancelled),
      );
      codec.failure = PhotoFailure.storageFull;
      await expectLater(compress(photo), _fails(PhotoFailure.storageFull));
      await expectNothingSaved();
    });

    test('releases the picked copy when it cannot be read', () async {
      codec.failure = PhotoFailure.unsupported;
      await expectLater(prepare(), _fails(PhotoFailure.unsupported));
      expect(await original.exists(), isFalse);
      picker.next = () async => throw PlatformException(code: 'ENOSPC');
      await expectLater(repository.pick(), _fails(PhotoFailure.storageFull));
      picker.next = () async => null;
      expect(await repository.pick(), isNull);
    });

    test('rejects an empty file and overlapping work', () async {
      await original.writeAsBytes([]);
      await expectLater(prepare(), _fails(PhotoFailure.unsupported));
      await files.withWorkspace(
        (_) => expectLater(compress(testPhoto()), _fails(PhotoFailure.busy)),
      );
    });

    test('picks several photos and releases what it cannot use', () async {
      Future<String> file(String name, int bytes) async =>
          (await File(p.join(temporary.path, name))
                  .writeAsBytes(List.filled(bytes, 1)))
              .path;
      final good = await file('good', 10);
      final empty = await file('empty', 0);
      final extra = await file('extra', 10);
      picker.many = [
        (path: good, name: 'good.png'),
        null,
        (path: empty, name: null),
        (path: extra, name: null),
      ];
      final selection = await repository.pickMany(limit: 3);
      expect(picker.limits, [3]);
      expect(selection.photos.map((photo) => photo.name), ['good.png']);
      expect(selection.failed, 2);
      expect(selection.failure, PhotoFailure.read);
      expect(selection.limited, isTrue);
      expect(await File(good).exists(), isTrue);
      expect(await File(empty).exists(), isFalse);
      expect(await File(extra).exists(), isFalse);
      // One free place uses the single-photo picker.
      final one = await repository.pickMany(limit: 1);
      expect(one.photos.single.name, 'secret trip.png');
      expect(picker.limits, [3]);
    });

    test('recent copies skip missing files and unsafe paths', () async {
      final photo = await prepare();
      final kept = await compress(photo);
      final removed = await compress(photo);
      await File(removed.path).delete();
      await history.record((
        operation: compressionOperation,
        output: '../tmp/secret trip.png',
        bytes: 1,
        created: DateTime.utc(2026),
      ));
      expect(await repository.recent(compressionOperation), [kept]);
    });
  });

  group('Cubit', () {
    late TestPhotos repository;
    late CompressionCubit cubit;
    setUp(() {
      repository = TestPhotos();
      cubit = CompressionCubit(repository);
    });
    tearDown(() => cubit.close());

    test(
      'loads history and reports a history failure without blocking',
      () async {
        repository.history = () async => throw StateError('db');
        await cubit.initialize();
        expect(cubit.state.phase, PhotoPhase.idle);
        expect(cubit.state.failure, PhotoFailure.history);
        await cubit.pick();
        expect(cubit.state.phase, PhotoPhase.ready);
        expect(cubit.state.failure, isNull);
      },
    );

    test('restores a photo picked before Android ended the process', () async {
      repository.recovered = () async => testPhoto('lost.jpg');
      await cubit.initialize();
      expect(cubit.state.phase, PhotoPhase.ready);
      expect(cubit.state.source!.name, 'lost.jpg');
    });

    test(
      'keeps the current photo when picking is cancelled or fails',
      () async {
        await cubit.initialize();
        await cubit.pick();
        repository.next = () async => null;
        await cubit.pick();
        expect(cubit.state.source!.name, 'holiday.png');
        repository.next = () async => throw PhotoFailure.unsupported;
        await cubit.pick();
        expect(cubit.state.phase, PhotoPhase.ready);
        expect(cubit.state.failure, PhotoFailure.unsupported);
        expect(repository.discarded, isEmpty);
        repository.next = () async => testPhoto('second.png');
        await cubit.pick();
        expect(repository.discarded, ['holiday.png']);
        cubit.clear();
        expect(cubit.state.source, isNull);
        expect(repository.discarded, ['holiday.png', 'second.png']);
      },
    );

    test('maps every slider step to a quality and back', () {
      expect(CompressionCubit.qualityFromSlider(0), 10);
      expect(CompressionCubit.qualityFromSlider(1), 100);
      for (var step = 0; step <= CompressionCubit.qualitySteps; step++) {
        final quality = CompressionCubit.qualityFromSlider(
          step / CompressionCubit.qualitySteps,
        );
        expect(quality % 5, 0);
        expect(
          CompressionCubit.qualityFromSlider(
            CompressionCubit.sliderFromQuality(quality),
          ),
          quality,
        );
      }
    });

    test('reports each phase and prepends the saved copy', () async {
      const old = (name: 'old.jpg', path: '/old.jpg', bytes: 1);
      repository.history = () async => List.filled(5, old);
      repository.work = (call) async {
        expect(call.job.quality, 10);
        call.saving(0.5);
        call.committing();
        cubit.cancel(); // Too late: the copy is already being recorded.
        expect(call.cancelled(), isFalse);
        return testCopy;
      };
      await cubit.initialize();
      await cubit.pick();
      cubit.setQuality(0);
      final phases = <(PhotoPhase, double?)>[];
      final events = cubit.stream.listen(
        (state) => phases.add((state.phase, state.progress)),
      );
      await cubit.run();
      await pumpEventQueue();
      await events.cancel();
      expect(phases, [
        (PhotoPhase.encoding, null),
        (PhotoPhase.saving, 0.5),
        (PhotoPhase.committing, null),
        (PhotoPhase.done, null),
      ]);
      expect(cubit.state.recent.first, testCopy);
      expect(cubit.state.recent.length, 5);
    });

    test('cancels cooperatively and ignores repeated requests', () async {
      final gate = Completer<void>();
      var calls = 0;
      repository.work = (call) async {
        calls++;
        await gate.future;
        if (call.cancelled()) throw PhotoFailure.cancelled;
        return testCopy;
      };
      await cubit.initialize();
      await cubit.pick();
      final work = cubit.run();
      await cubit.run();
      await cubit.pick();
      cubit.clear();
      cubit.cancel();
      expect(cubit.state.phase, PhotoPhase.cancelling);
      gate.complete();
      await work;
      expect(calls, 1);
      expect(cubit.state.phase, PhotoPhase.ready);
      expect(cubit.state.failure, PhotoFailure.cancelled);
    });

    test('closing releases current and late picker copies', () async {
      await cubit.initialize();
      await cubit.pick();
      final late = Completer<Photo?>();
      repository.next = () => late.future;
      final pick = cubit.pick();
      await cubit.close();
      late.complete(testPhoto('late.png'));
      await pick;
      expect(repository.discarded, ['holiday.png', 'late.png']);
    });

    for (final committing in [false, true]) {
      test(
        'closing during ${committing ? 'commit' : 'encoding'} releases the copy only after work returns',
        () async {
          await cubit.initialize();
          await cubit.pick();
          final result = Completer<SavedPhoto>();
          late ProcessCall active;
          repository.work = (call) {
            active = call;
            if (committing) call.committing();
            return result.future;
          };
          final work = cubit.run();
          await cubit.close();
          expect(active.cancelled(), isTrue);
          expect(repository.discarded, isEmpty);
          if (committing) {
            result.complete(testCopy);
          } else {
            result.completeError(PhotoFailure.cancelled);
          }
          await work;
          expect(repository.discarded, ['holiday.png']);
        },
      );
    }

    test('shares only known copies, once at a time', () async {
      const origin = (x: 0.0, y: 0.0, width: 1.0, height: 1.0);
      repository.history = () async => [testCopy];
      await cubit.initialize();
      final gate = Completer<void>();
      repository.sharing = () => gate.future;
      final first = cubit.share(testCopy, origin);
      expect(await cubit.share(testCopy, origin), isTrue);
      gate.complete();
      expect(await first, isTrue);
      expect(repository.shared, [testCopy]);
      expect(
        await cubit.share((name: 'x', path: '/x', bytes: 1), origin),
        isFalse,
      );
      repository.sharing = () async => throw StateError('gone');
      expect(await cubit.share(testCopy, origin), isFalse);
    });
  });
}
