import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/image_compression/domain/compression.dart';
import 'package:toolix/features/image_convert/domain/conversion.dart';
import 'package:toolix/features/image_resize/domain/resize.dart';
import 'package:toolix/features/images/data/image_codec.dart';
import 'package:toolix/features/images/data/photo_picker.dart';
import 'package:toolix/features/images/data/raster.dart';
import 'package:toolix/features/images/domain/photo.dart';

/// Deterministic noisy pixels with 40 transparent columns on the left expose
/// compression, white backing and transparency without the photo library.
Future<Uint8List> _png(int width, int height) async {
  final random = Random(7);
  final pixels = Uint8List(width * height * 4);
  for (var i = 0; i < pixels.length; i += 4) {
    if (i ~/ 4 % width < 40) continue;
    pixels[i] = random.nextInt(256);
    pixels[i + 1] = random.nextInt(256);
    pixels[i + 2] = random.nextInt(256);
    pixels[i + 3] = 255;
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(pixels);
  final descriptor = ui.ImageDescriptor.raw(
    buffer,
    width: width,
    height: height,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await descriptor.instantiateCodec();
  final image = (await codec.getNextFrame()).image;
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();
  return bytes!.buffer.asUint8List();
}

Future<(PixelSize, ByteData)> _decode(File file) async {
  final codec = await ui.instantiateImageCodec(await file.readAsBytes());
  final image = (await codec.getNextFrame()).image;
  final rgba = (await image.toByteData())!;
  final size = PixelSize(image.width, image.height);
  image.dispose();
  codec.dispose();
  return (size, rgba);
}

class _Picked extends PhotoPicker {
  _Picked(this.path);
  final String path;
  @override
  Future<PickedPhoto?> pick() async => (path: path, name: 'picked.png');
  @override
  Future<PickedPhoto?> pickFile() => pick();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  final codec = ImageCodec();
  var outputs = 0;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('images-test-');
  });
  tearDown(() => folder.delete(recursive: true));

  Future<File> png(int width, int height) async =>
      File(p.join(folder.path, 'source-$width.png'))
          .writeAsBytes(await _png(width, height));
  Future<File> encode(
    File source,
    PixelSize size, {
    PhotoFormat format = PhotoFormat.jpeg,
    int quality = 90,
  }) async {
    final target = File(p.join(folder.path, 'output-${outputs++}'));
    await codec.encode(
      source: source.path,
      target: target.path,
      size: size,
      format: format,
      quality: quality,
    );
    return target;
  }

  testWidgets('JPEG output is exact, white-backed and quality dependent', (
    tester,
  ) async {
    final source = await png(2800, 350);
    final original = await source.readAsBytes();
    const size = PixelSize(2560, 320);
    final high = await encode(source, size);
    final low = await encode(source, size, quality: 35);
    expect(await low.length(), lessThan(await high.length()));
    expect(await high.length(), lessThan(original.length));
    expect(await source.readAsBytes(), original);
    expect((await low.readAsBytes()).take(2), [255, 216]);
    final (actual, rgba) = await _decode(low);
    expect(actual, size);
    expect(rgba.getUint8(0), greaterThan(245));
    // A copy at the original size is allowed.
    expect((await _decode(await encode(low, size))).$1, size);
  });

  testWidgets('PNG output keeps transparency at exact sizes', (tester) async {
    final source = await png(400, 300);
    for (final size in const [
      PixelSize(200, 150),
      PixelSize(133, 100),
      PixelSize(1, 1),
      PixelSize(400, 300),
    ]) {
      final output = await encode(source, size, format: PhotoFormat.png);
      expect((await output.readAsBytes()).take(4), [137, 80, 78, 71]);
      final (actual, rgba) = await _decode(output);
      expect(actual, size);
      if (size.width == 1) continue;
      expect(rgba.getUint8(3), 0);
      expect(rgba.getUint8((size.width - 1) * 4 + 3), 255);
    }
  });

  testWidgets('preview describes the source and never enlarges it', (
    tester,
  ) async {
    final small = await png(80, 60);
    final target = File(p.join(folder.path, 'preview'));
    final info = await codec.preview(
      source: small.path,
      target: target.path,
      edge: 960,
    );
    expect(info, (size: const PixelSize(80, 60), format: PhotoFormat.png));
    expect((await _decode(target)).$1, const PixelSize(80, 60));
    await target.delete();
    final large = await png(1200, 900);
    final bounded = await codec.preview(
      source: large.path,
      target: target.path,
      edge: 960,
    );
    expect(bounded.size, const PixelSize(1200, 900));
    expect((await _decode(target)).$1, const PixelSize(960, 720));
  });

  testWidgets('rejects enlarging, overwriting and invalid input', (
    tester,
  ) async {
    final source = await png(80, 60);
    final bytes = await source.readAsBytes();
    await expectLater(
      encode(source, const PixelSize(81, 60)),
      throwsA(PhotoFailure.unsupported),
    );
    await expectLater(
      codec.encode(
        source: source.path,
        target: source.path,
        size: const PixelSize(80, 60),
        format: PhotoFormat.jpeg,
        quality: 80,
      ),
      throwsA(PhotoFailure.process),
    );
    expect(await source.readAsBytes(), bytes);
    final broken = await File(p.join(folder.path, 'broken'))
        .writeAsString('not an image');
    await expectLater(
      encode(broken, const PixelSize(10, 10)),
      throwsA(PhotoFailure.unsupported),
    );
  });

  testWidgets('EXIF rotation is applied and source metadata is dropped', (
    tester,
  ) async {
    final plain = await encode(await png(80, 60), const PixelSize(80, 60));
    // Description "secret" and orientation 6 (rotate 90 degrees clockwise).
    final exif = <int>[
      ...'Exif'.codeUnits, 0, 0, //
      ...'MM'.codeUnits, 0, 42, 0, 0, 0, 8, 0, 2, //
      1, 0x0e, 0, 2, 0, 0, 0, 7, 0, 0, 0, 38, //
      1, 0x12, 0, 3, 0, 0, 0, 1, 0, 6, 0, 0, //
      0, 0, 0, 0, ...'secret'.codeUnits, 0,
    ];
    final jpeg = await plain.readAsBytes();
    final tagged = File(p.join(folder.path, 'tagged.jpg'));
    await tagged.writeAsBytes([
      ...jpeg.take(2),
      0xff, 0xe1, 0, exif.length + 2, //
      ...exif,
      ...jpeg.skip(2),
    ]);
    final info = await codec.preview(
      source: tagged.path,
      target: p.join(folder.path, 'preview'),
      edge: 960,
    );
    expect(info, (size: const PixelSize(60, 80), format: PhotoFormat.jpeg));
    for (final size in const [PixelSize(60, 80), PixelSize(30, 40)]) {
      final output = await encode(tagged, size);
      expect(
        String.fromCharCodes(await output.readAsBytes()),
        isNot(contains('secret')),
      );
      final (actual, rgba) = await _decode(output);
      expect(actual, size);
      // The white left half of the stored pixels becomes the top half.
      double brightness(double at) {
        final row = (size.height * at).round();
        var sum = 0;
        for (var x = 0; x < size.width; x++) {
          sum += rgba.getUint8((row * size.width + x) * 4);
        }
        return sum / size.width;
      }

      expect(brightness(.125), greaterThan(245));
      expect(brightness(.875), lessThan(200));
    }
  });

  testWidgets(
    'conversion writes real JPEG and PNG copies with independent history',
    (tester) async {
      final services = configureDependencies();
      addTearDown(services.reset);
      final temporary = await services<AppDirectories>().temporary();
      final sandbox = await temporary.createTemp('convert-test-');
      addTearDown(() => sandbox.delete(recursive: true));
      // Both paths presented by the picker have a PNG name. Only the decoder
      // knows the actual file type, including after the first conversion.
      final source = File(p.join(sandbox.path, 'picked.png'));
      const size = PixelSize(320, 240);
      await source.writeAsBytes(await _png(size.width, size.height));
      await services.unregister<PhotoPicker>();
      services.registerSingleton<PhotoPicker>(_Picked(source.path));
      final repository = services<PhotoRepository>();
      for (final (input, target, signature) in const [
        (PhotoFormat.png, PhotoFormat.jpeg, [255, 216, 255]),
        (PhotoFormat.jpeg, PhotoFormat.png, [137, 80, 78, 71, 13, 10, 26, 10]),
      ]) {
        final before = await source.readAsBytes();
        final photo = (await repository.pick())!;
        expect(photo.format, input);
        final copy = await repository.process(
          photo,
          conversionJob(photo, target)!,
          cancelled: () => false,
          saving: (_) {},
          committing: () {},
        );
        final file = File(copy.path);
        addTearDown(() => file.parent.delete(recursive: true));
        final bytes = await file.readAsBytes();
        expect(bytes.take(signature.length), signature);
        expect(copy.name, endsWith('.${target.extension}'));
        expect(copy.bytes, bytes.length);
        final (actual, rgba) = await _decode(file);
        expect(actual, size);
        expect(rgba.getUint8(0), greaterThan(245));
        expect(await source.readAsBytes(), before);
        expect((await repository.recent(convertOperation)).first, copy);
        expect(
          await repository.recent(compressionOperation),
          isNot(contains(copy)),
        );
        await repository.discard(photo);
        if (target == PhotoFormat.jpeg) await file.copy(source.path);
      }
    },
  );

  testWidgets('HEIC content without an extension converts to JPEG and PNG', (
    tester,
  ) async {
    // Synthetic 96 × 64 red/blue split, encoded once using Apple ImageIO.
    final original = base64Decode(
      'AAAAJGZ0eXBoZWljAAAAAG1pZjFNaVBybWlhZk1pSEJoZWljAAABhW1ldGEAAAAAAAAA'
      'IWhkbHIAAAAAAAAAAHBpY3QAAAAAAAAAAAAAAAAAAAAAJGRpbmYAAAAcZHJlZgAAAAAA'
      'AAABAAAADHVybCAAAAABAAAADnBpdG0AAAAAAAEAAAAjaWluZgAAAAAAAQAAABVpbmZl'
      'AgAAAAABAABodmMxAAAAAOVpcHJwAAAAxGlwY28AAAATY29scm5jbHgAAgACAAaAAAAA'
      'DGNsbGkAywBAAAAAFGlzcGUAAAAAAAAAYAAAAEAAAAAJaXJvdAAAAAAQcGl4aQAAAAAD'
      'CAgIAAAAcGh2Y0MBA3AAAACwAAAAAAAe8AD8/fj4AAALA6AAAQAXQAEMAf//A3AAAAMA'
      'sAAAAwAAAwAecCShAAEAIkIBAQNwAAADALAAAAMAAAMAHqAUIEHBD4h7kWVTcCAgYAii'
      'AAEACUQBwGFyyEBTJAAAABlpcG1hAAAAAAAAAAEAAQaBAgMFhoQAAAAeaWxvYwAAAABE'
      'AAABAAEAAAABAAABuQAAAD0AAAABbWRhdAAAAAAAAABNAAAAOSgBr6NXRoF8//z2b//t'
      '3+y/BmJM5iTz++nfeGw//P4//+uENpQT/9oT//x3t34eDP0LEQyjscAxgA==',
    );
    final source = await File(p.join(folder.path, 'input'))
        .writeAsBytes(original);
    final info = await codec.preview(
      source: source.path,
      target: p.join(folder.path, 'thumb'),
      edge: 48,
    );
    expect(info, (size: const PixelSize(96, 64), format: PhotoFormat.heif));
    for (final format in const [PhotoFormat.jpeg, PhotoFormat.png]) {
      final file = await encode(
        source,
        info.size,
        format: format,
        quality: conversionQuality,
      );
      final (size, rgba) = await _decode(file);
      expect(size, info.size);
      final left = (32 * size.width + 16) * 4;
      final right = (32 * size.width + 80) * 4;
      expect(rgba.getUint8(left), greaterThan(rgba.getUint8(left + 2)));
      expect(rgba.getUint8(right + 2), greaterThan(rgba.getUint8(right)));
    }
    expect(await source.readAsBytes(), original);
  });

  testWidgets('every supported format converts to every other one', (
    tester,
  ) async {
    final services = configureDependencies();
    addTearDown(services.reset);
    final temporary = await services<AppDirectories>().temporary();
    final sandbox = await temporary.createTemp('matrix-test-');
    addTearDown(() => sandbox.delete(recursive: true));
    final source = File(p.join(sandbox.path, 'picked'));
    await services.unregister<PhotoPicker>();
    services.registerSingleton<PhotoPicker>(_Picked(source.path));
    final repository = services<PhotoRepository>();
    Future<Photo> open(List<int> bytes) async {
      await source.writeAsBytes(bytes, flush: true);
      return (await repository.pick(fromFiles: true, anyFormat: true))!;
    }

    Future<File> convert(Photo photo, PhotoFormat target) async {
      final copy = await repository.process(
        photo,
        conversionJob(photo, target)!,
        cancelled: () => false,
        saving: (_) {},
        committing: () {},
      );
      final file = File(copy.path);
      addTearDown(() => file.parent.delete(recursive: true));
      expect(await File(copy.previewPath).exists(), isTrue);
      expect((await repository.recent(convertOperation)).first, copy);
      return file;
    }

    // Odd dimensions, red on the left and blue on the right.
    const size = PixelSize(601, 403);
    final rgba = Uint8List(size.width * size.height * 4);
    for (var i = 0; i < rgba.length; i += 4) {
      final left = i ~/ 4 % size.width < 300;
      rgba.setAll(
        i,
        left ? const [210, 40, 40, 255] : const [40, 40, 210, 255],
      );
    }
    final png = File(p.join(sandbox.path, 'seed'));
    writeRaster(
      Raster(size, [(rgba: rgba, duration: Duration.zero)]),
      PhotoFormat.png,
      png.path,
    );
    final first = await open(await png.readAsBytes());
    // Recorded in the log, because HEIC output depends on the device.
    debugPrint('HEIC output available: ${first.canWriteHeic}');
    final files = {PhotoFormat.png: await png.readAsBytes()};
    for (final format in conversionTargets(first)) {
      files[format] = await (await convert(first, format)).readAsBytes();
    }
    expect(files.length, first.canWriteHeic ? 9 : 8);
    for (final MapEntry(key: input, value: bytes) in files.entries) {
      final photo = await open(bytes);
      expect((photo.format, photo.size, photo.frames), (input, size, 1));
      for (final target in conversionTargets(photo)) {
        final watch = Stopwatch()..start();
        final output = await convert(photo, target);
        final reason = '${input.name} to ${target.name}';
        final head = await output.openRead(0, 4096).expand((b) => b).toList();
        expect(sniffFormat(Uint8List.fromList(head)), target, reason: reason);
        // The shown file is the copy itself or a still decoded from it.
        final shown = target.needsPreview
            ? File('${output.path}.preview.png')
            : output;
        final (actual, pixels) = await _decode(shown);
        expect(
          actual,
          target.needsPreview
              ? conversionSize(photo, target).within(960)
              : conversionSize(photo, target),
          reason: reason,
        );
        for (final (x, red, blue) in [(.2, 210, 40), (.8, 40, 210)]) {
          final at =
              ((actual.height ~/ 2) * actual.width +
                  (actual.width * x).round()) *
              4;
          expect(pixels.getUint8(at), closeTo(red, 16), reason: reason);
          expect(pixels.getUint8(at + 2), closeTo(blue, 16), reason: reason);
        }
        debugPrint('$reason: ${watch.elapsedMilliseconds} ms');
      }
    }
    expect(await source.readAsBytes(), files.values.last);

    // Hardware encoders have minimum sizes, so icons need their own check.
    for (final size in const [PixelSize(24, 17), PixelSize(1, 1)]) {
      final icon = File(p.join(sandbox.path, 'icon-${size.width}'));
      final rgba = Uint8List(size.width * size.height * 4)
        ..fillRange(0, size.width * size.height * 4, 255);
      writeRaster(
        Raster(size, [(rgba: rgba, duration: Duration.zero)]),
        PhotoFormat.png,
        icon.path,
      );
      for (final target in conversionTargets(first)) {
        // Opening a result below replaces the picked file.
        final photo = await open(await icon.readAsBytes());
        final output = await convert(photo, target);
        final result = await open(await output.readAsBytes());
        expect(result.size, size, reason: '$size to ${target.name}');
      }
    }
  });

  testWidgets('a 12-megapixel photo converts within memory limits', (
    tester,
  ) async {
    final services = configureDependencies();
    addTearDown(services.reset);
    final temporary = await services<AppDirectories>().temporary();
    final source = File(p.join(temporary.path, 'large.png'));
    await source.writeAsBytes(await _png(4032, 3024));
    await services.unregister<PhotoPicker>();
    services.registerSingleton<PhotoPicker>(_Picked(source.path));
    final repository = services<PhotoRepository>();
    final photo = (await repository.pick(anyFormat: true))!;
    for (final target in conversionTargets(photo)) {
      final watch = Stopwatch()..start();
      final copy = await repository.process(
        photo,
        conversionJob(photo, target)!,
        cancelled: () => false,
        saving: (_) {},
        committing: () {},
      );
      debugPrint(
        '12 MP to ${target.name}: ${watch.elapsedMilliseconds} ms, '
        '${copy.bytes} bytes, peak ${ProcessInfo.maxRss >> 20} MB',
      );
      await File(copy.path).parent.delete(recursive: true);
    }
    await repository.discard(photo);
    expect(await source.exists(), isFalse);
  }, timeout: const Timeout(Duration(minutes: 10)));

  testWidgets('real services compress, resize, list and clean up', (
    tester,
  ) async {
    final services = configureDependencies();
    final temporary = await services<AppDirectories>().temporary();
    final stale = await Directory(p.join(temporary.path, 'toolix-work-stale'))
        .create();
    final source = File(p.join(temporary.path, 'picked.png'));
    await source.writeAsBytes(await _png(1200, 900));
    // Only the system picker's own interface is replaced.
    await services.unregister<PhotoPicker>();
    services.registerSingleton<PhotoPicker>(_Picked(source.path));
    final repository = services<PhotoRepository>();
    final photo = (await repository.pick())!;
    expect(photo.size, const PixelSize(1200, 900));
    expect(await stale.exists(), isFalse);
    for (final job in [
      compressionJob(photo, 60),
      resizeJob(photo, const PixelSize(600, 450)),
    ]) {
      final progress = <double>[];
      final copy = await repository.process(
        photo,
        job,
        cancelled: () => false,
        saving: progress.add,
        committing: () {},
      );
      final file = File(copy.path);
      expect(copy.bytes, lessThan(photo.bytes));
      expect(await file.length(), copy.bytes);
      expect((await _decode(file)).$1, job.size);
      expect(progress.last, 1);
      expect((await repository.recent(job.operation)).first, copy);
      await file.parent.delete(recursive: true);
      expect(await repository.recent(job.operation), isNot(contains(copy)));
    }
    expect(await source.exists(), isTrue);
    await repository.discard(photo);
    expect(await source.exists(), isFalse);
    await services.reset();
  });
}
