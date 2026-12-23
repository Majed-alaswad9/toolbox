import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive_io.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/images/data/image_codec.dart';
import 'package:toolix/features/images/data/photo_transcoder.dart';
import 'package:toolix/features/images/data/raster.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/workflows/data/local_workflow_runner.dart';
import 'package:toolix/features/workflows/data/local_workflows.dart';
import 'package:toolix/features/workflows/data/zip_files.dart';
import 'package:toolix/features/workflows/domain/workflow.dart';
import 'package:toolix/features/workflows/domain/workflow_json.dart';

import 'fakes.dart';

/// Smooth color with some noise, which compresses about as well as a photo.
Raster _scene(int width, int height, {int noise = 24}) {
  final random = Random(5);
  final rgba = Uint8List(width * height * 4);
  for (var i = 0; i < width * height; i++) {
    final (x, y) = (i % width, i ~/ width);
    rgba.setAll(i * 4, [
      (x * 200 ~/ width) + random.nextInt(noise),
      (y * 200 ~/ height) + random.nextInt(noise),
      100 + (60 * sin(x / 30)).round() + random.nextInt(noise),
      255,
    ]);
  }
  return Raster(PixelSize(width, height), [
    (rgba: rgba, duration: Duration.zero),
  ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('com.ma.toolix/images');
  late Directory root;
  late HistoryStore history;
  late LocalFiles files;
  late PhotoTranscoder transcoder;
  late LocalWorkflowRunner runner;
  final qualities = <int>[];

  setUpAll(sqfliteFfiInit);
  setUp(() async {
    root = await Directory.systemTemp.createTemp('toolix-workflow-test');
    final db = createDatabaseFactoryFfi(noIsolate: true);
    await db.setDatabasesPath(root.path);
    history = HistoryStore(db);
    final temporary = await Directory(p.join(root.path, 'tmp')).create();
    files = LocalFiles(TestPaths(root, temporary: temporary), history);
    transcoder = PhotoTranscoder(ImageCodec());
    runner = LocalWorkflowRunner(files, transcoder);
    qualities.clear();
    // Stands in for the system codecs, with the same rules.
    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments as Map<Object?, Object?>;
      final target = File(args['target']! as String);
      if (await target.exists()) throw PlatformException(code: 'io');
      final bytes = await File(args['source']! as String).readAsBytes();
      final source = img.decodeImage(bytes)!;
      if (call.method == 'preview') {
        await target.writeAsBytes(pixel);
        return {
          'width': source.width,
          'height': source.height,
          'mimeType': sniffFormat(bytes)!.mimeType,
        };
      }
      final (width, height) = (args['width']! as int, args['height']! as int);
      if (width > source.width || height > source.height) {
        throw PlatformException(code: 'unsupported');
      }
      final scaled = img.copyResize(source, width: width, height: height);
      final quality = args['quality']! as int;
      if (args['format'] == 'jpg') qualities.add(quality);
      await target.writeAsBytes(
        args['format'] == 'jpg'
            ? img.encodeJpg(scaled, quality: quality)
            : img.encodePng(scaled),
      );
      return null;
    });
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    await history.close();
    await root.delete(recursive: true);
  });

  Future<Photo> photo(Raster raster, PhotoFormat format) async {
    final file = File(p.join(root.path, 'source.${format.extension}'));
    if (format == PhotoFormat.jpeg) {
      await file.writeAsBytes(
        img.encodeJpg(
          img.Image.fromBytes(
            width: raster.size.width,
            height: raster.size.height,
            bytes: raster.frames.first.rgba.buffer,
            numChannels: 4,
          ),
          quality: 95,
        ),
      );
    } else {
      writeRaster(raster, format, file.path);
    }
    return Photo(
      path: file.path,
      name: 'private-name.${format.extension}',
      bytes: await file.length(),
      size: raster.size,
      format: format,
      preview: pixel,
      frames: raster.frames.length,
    );
  }

  Future<WorkflowCopy> run(Photo source, Workflow workflow, {String? folder}) =>
      runner.process(
        source,
        workflowJob(source, workflow)!,
        maxBytes: workflow.maxBytes,
        folder: folder,
        cancelled: () => false,
        saving: (_) {},
      );

  test('reaches a file size in every format', () async {
    final source = await photo(_scene(900, 675), PhotoFormat.jpeg);
    for (final (format, kilobytes) in [
      (PhotoFormat.jpeg, 60),
      (PhotoFormat.webp, 60),
      (PhotoFormat.avif, 60),
      (PhotoFormat.png, 60),
      (PhotoFormat.webp, 10),
      (PhotoFormat.jpeg, 10),
    ]) {
      final watch = Stopwatch()..start();
      final copy = await run(
        source,
        Workflow(name: 'a', edge: 800, format: format, kilobytes: kilobytes),
      );
      final reason = '${format.name} $kilobytes';
      printOnFailure('$reason: $copy in ${watch.elapsed}');
      expect(copy.file.bytes, lessThanOrEqualTo(kilobytes * 1000));
      // The limit is used, not undercut by far.
      expect(
        copy.file.bytes,
        greaterThan(kilobytes * (format == PhotoFormat.png ? 500 : 600)),
        reason: reason,
      );
      expect(copy.size.longest, lessThanOrEqualTo(800));
      expect(copy.size.width / copy.size.height, closeTo(4 / 3, .02));
      expect(await File(copy.file.path).length(), copy.file.bytes);
      expect(
        sniffFormat(await File(copy.file.path).readAsBytes()),
        format,
        reason: reason,
      );
    }
    expect((await history.all()).map((e) => e.operation).toSet(), {
      workflowOperation,
    });
  });

  test('keeps the dimensions while a lower quality is enough', () async {
    final source = await photo(_scene(900, 675), PhotoFormat.jpeg);
    final limit = source.bytes ~/ 3000;
    final copy = await run(source, Workflow(name: 'a', kilobytes: limit));
    expect(copy.size, source.size);
    expect(qualities.first, 92);
    expect(qualities.reduce(min), greaterThanOrEqualTo(40));
    expect(qualities.length, lessThanOrEqualTo(6));
  });

  test('gives up on a limit no copy can meet', () async {
    final source = await photo(_scene(400, 300, noise: 200), PhotoFormat.webp);
    final scratch = await Directory(p.join(root.path, 'scratch')).create();
    await expectLater(
      transcoder.encodeWithin(
        source,
        PhotoJob(
          operation: workflowOperation,
          size: source.size,
          format: PhotoFormat.webp,
          quality: 92,
        ),
        20,
        scratch: scratch,
        output: File(p.join(scratch.path, 'output')),
        cancelled: () => false,
      ),
      throwsA(PhotoFailure.targetSize),
    );
  });

  test('copies a photo as it is when nothing has to change', () async {
    final source = await photo(_scene(90, 60), PhotoFormat.webp);
    final folder = await runner.openFolder();
    const keep = Workflow(name: 'a', edge: 1080, kilobytes: 500, zip: true);
    final kept = await run(source, keep, folder: folder);
    expect(
      await File(kept.file.path).readAsBytes(),
      await File(source.path).readAsBytes(),
    );
    expect(await history.all(), isEmpty);
    await runner.closeFolder(folder);
    expect(await Directory(folder).exists(), isFalse);
  });

  test('metadata alone goes without another encoding', () async {
    final picture = _scene(90, 60);
    final plain = img.Image.fromBytes(
      width: 90,
      height: 60,
      bytes: picture.frames.first.rgba.buffer,
      numChannels: 4,
    )..exif.imageIfd['Make'] = 'Secret';
    final file = File(p.join(root.path, 'exif.webp'));
    await file.writeAsBytes(img.WebPEncoder().encode(plain));
    final source = Photo(
      path: file.path,
      name: 'exif.webp',
      bytes: await file.length(),
      size: picture.size,
      format: PhotoFormat.webp,
      preview: pixel,
    );
    expect(await transcoder.metadata(source), isNotEmpty);
    final copy = await run(
      source,
      const Workflow(name: 'a', removeMetadata: true),
    );
    final bytes = await File(copy.file.path).readAsBytes();
    expect(latin1.decode(bytes), isNot(contains('Secret')));
    expect(
      img.decodeWebP(bytes)!.convert(numChannels: 4).toUint8List(),
      picture.frames.first.rgba,
    );
  });

  test('packs images in order into one ZIP under neutral names', () async {
    final folder = await runner.openFolder();
    final source = await photo(_scene(300, 200), PhotoFormat.jpeg);
    final copies = [
      for (final format in [PhotoFormat.webp, PhotoFormat.png])
        (await run(
          source,
          Workflow(name: 'a', edge: 100, format: format, zip: true),
          folder: folder,
        )).file,
    ];
    final fractions = <double>[];
    final pack = await runner.pack(
      copies,
      cancelled: () => false,
      saving: fractions.add,
    );
    expect(fractions.last, 1);
    final entry = (await history.all()).single;
    expect((entry.operation, entry.bytes), (workflowPackOperation, pack.bytes));
    final bytes = await File(pack.path).readAsBytes();
    // Stored, with sizes up front, so every reader can stream it.
    expect(bytes.sublist(0, 4), [0x50, 0x4b, 3, 4]);
    expect(bytes[6] & 8, 0);
    expect(bytes[8] | bytes[9] << 8, 0);
    final archive = ZipDecoder().decodeBytes(bytes, verify: true);
    expect(archive.files.map((file) => file.name), [
      'image-01.webp',
      'image-02.png',
    ]);
    for (final (index, copy) in copies.indexed) {
      expect(archive.files[index].content, await File(copy.path).readAsBytes());
    }
    expect(latin1.decode(bytes), isNot(contains('private-name')));
    // Leave the archive for a check by another reader.
    if (Platform.environment['TOOLIX_ZIP'] case final target?) {
      await File(pack.path).copy(target);
    }
    await expectLater(
      runner.pack(copies, cancelled: () => true, saving: (_) {}),
      throwsA(PhotoFailure.cancelled),
    );
    expect(
      () => writeImageZip(['/missing.png'], '/missing/a.zip'),
      throwsA(anything),
    );
  });

  group('stored workflows', () {
    late SharedPreferencesAsyncPlatform? old;
    late LocalWorkflows store;
    setUp(() {
      old = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      store = LocalWorkflows(files);
    });
    tearDown(() => SharedPreferencesAsyncPlatform.instance = old);
    const first = Workflow(name: 'One\u2028two', edge: 1080, zip: true);

    test('are added, replaced, removed and limited', () async {
      expect(await store.all(), isEmpty);
      final one = await store.save(first);
      final two = await store.save(const Workflow(name: 'B', kilobytes: 10));
      expect(one.id, isNotEmpty);
      expect(await LocalWorkflows(files).all(), [one, two]);
      final changed = Workflow(id: one.id, name: 'C', removeMetadata: true);
      await store.save(changed);
      expect(await store.all(), [changed, two]);
      await store.remove(changed);
      expect(await store.all(), [two]);
      for (var i = 1; i < workflowLimit; i++) {
        await store.save(first);
      }
      await expectLater(store.save(first), throwsA(WorkflowFailure.full));
      // Replacing still works.
      await store.save(two.withId(two.id));
    });

    test('open from a file, which must be a small workflow', () async {
      final file = File(p.join(root.path, 'tmp', 'shared.json'));
      store.choose = () async => (path: file.path);
      Future<void> write(List<int> bytes) => file.writeAsBytes(bytes);
      await write(utf8.encode('\ufeff${encodeWorkflow(first)}'));
      expect(await store.open(), first);
      expect(await store.all(), isEmpty);
      await write([0xff, 0xfe, 1]);
      await expectLater(store.open(), throwsA(WorkflowFailure.invalid));
      await write(List.filled(workflowFileLimit + 1, 0x20));
      await expectLater(store.open(), throwsA(WorkflowFailure.invalid));
      store.choose = () async => (path: '/missing.json');
      await expectLater(store.open(), throwsA(WorkflowFailure.read));
      store.choose = () async => null;
      expect(await store.open(), isNull);
    });

    test('share a file that the next launch removes', () async {
      const share = MethodChannel('dev.fluttercommunity.plus/share');
      final sent = <String>[];
      messenger.setMockMethodCallHandler(share, (call) async {
        final args = call.arguments as Map<Object?, Object?>;
        sent.addAll((args['paths']! as List).cast<String>());
        return 'done';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(share, null));
      await store.share(first, (x: 0, y: 0, width: 1, height: 1));
      final file = File(sent.single);
      expect(p.basename(file.path), 'toolix-workflow.json');
      expect(decodeWorkflow(await file.readAsString()), first);
      final temporary = Directory(p.join(root.path, 'tmp'));
      expect(p.isWithin(temporary.path, file.path), isTrue);
      final next = LocalFiles(TestPaths(root, temporary: temporary), history);
      await next.withWorkspace((_) async {});
      expect(await temporary.list().isEmpty, isTrue);
    });
  });
}
