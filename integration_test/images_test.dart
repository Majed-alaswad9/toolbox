import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/image_background/domain/background.dart';
import 'package:toolix/features/image_compression/domain/compression.dart';
import 'package:toolix/features/image_convert/domain/conversion.dart';
import 'package:toolix/features/image_crop/domain/crop.dart';
import 'package:toolix/features/image_resize/domain/resize.dart';
import 'package:toolix/features/image_rotate/domain/rotation.dart';
import 'package:toolix/features/image_watermark/domain/watermark_job.dart';
import 'package:toolix/features/images/data/image_codec.dart';
import 'package:toolix/features/images/domain/watermark.dart';
import 'package:toolix/features/images/data/photo_picker.dart';
import 'package:toolix/features/images/data/raster.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/image_metadata/domain/metadata_job.dart';
import 'package:toolix/features/pdf/data/pdf_writer.dart';
import 'package:toolix/features/pdf/domain/pdf.dart';
import 'package:toolix/features/images/data/metadata.dart';
import 'package:image/image.dart' as img;

import 'metadata_fixtures.dart';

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

/// The mean red value across one row, at [at] of the height.
double _brightness(ByteData rgba, PixelSize size, double at) {
  final row = ((size.height - 1) * at).round();
  var sum = 0;
  for (var x = 0; x < size.width; x++) {
    sum += rgba.getUint8((row * size.width + x) * 4);
  }
  return sum / size.width;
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

/// Hands over several files, as the system file picker would.
class _PickedFiles extends PhotoPicker {
  _PickedFiles(this.paths);
  final List<String> paths;
  @override
  Future<List<PickedPhoto>> pickFiles() async => [
    for (final path in paths) (path: path, name: p.basename(path)),
  ];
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

  /// An 80 × 60 JPEG stored with orientation 6, so it shows as 60 × 80 with
  /// its white left half on top. Its EXIF description is "secret".
  Future<File> rotatedJpeg() async {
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
    return tagged;
  }

  testWidgets(
    'offline background removal isolates a sphere and saves a transparent PNG',
    (tester) async {
      const size = PixelSize(480, 360);
      final rgba = Uint8List(size.width * size.height * 4);
      for (var y = 0; y < size.height; y++) {
        for (var x = 0; x < size.width; x++) {
          final dx = (x - 240) / 110, dy = (y - 180) / 110;
          final radius = dx * dx + dy * dy;
          final light = (sqrt(max(0, 1 - radius)) * .8 - dx * .35 - dy * .4)
              .clamp(0.0, 1.0);
          final offset = (y * size.width + x) * 4;
          rgba.setAll(
            offset,
            radius > 1
                ? [245, 245, 245, 255]
                : [
                    90 + (light * 150).round(),
                    15 + (light * 35).round(),
                    25,
                    255,
                  ],
          );
        }
      }
      final file = File(p.join(folder.path, 'sphere.png'));
      writeRaster(
        Raster(size, [(rgba: rgba, duration: Duration.zero)]),
        PhotoFormat.png,
        file.path,
      );
      final original = await file.readAsBytes();
      final services = configureDependencies();
      addTearDown(services.reset);
      await services.unregister<PhotoPicker>();
      services.registerSingleton<PhotoPicker>(_Picked(file.path));
      final repo = services<PhotoRepository>();
      final photo = (await repo.pick())!;
      final copy = await repo.process(
        photo,
        backgroundJob(photo),
        cancelled: () => false,
        saving: (_) {},
        committing: () {},
      );
      addTearDown(() => File(copy.path).parent.delete(recursive: true));
      expect(copy.name, endsWith('.png'));
      expect((await repo.recent(backgroundOperation)).first, copy);
      final (actual, pixels) = await _decode(File(copy.path));
      expect(actual, size);
      int alpha(int x, int y) => pixels.getUint8((y * size.width + x) * 4 + 3);
      for (final (x, y) in [(240, 180), (200, 140), (280, 220)]) {
        expect(alpha(x, y), greaterThan(230));
      }
      for (final (x, y) in [(20, 20), (455, 25), (30, 310), (445, 330)]) {
        expect(alpha(x, y), 0);
      }
      expect(await file.readAsBytes(), original);
      await repo.discard(photo);
    },
  );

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
    final tagged = await rotatedJpeg();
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
      expect(_brightness(rgba, size, .125), greaterThan(245));
      expect(_brightness(rgba, size, .875), lessThan(200));
    }
  });

  testWidgets('crop keeps exactly the chosen region, rotated or scaled', (
    tester,
  ) async {
    // Red, green, blue and white quadrants of 200 × 150.
    const size = PixelSize(400, 300);
    final rgba = Uint8List(size.width * size.height * 4);
    for (var i = 0; i < rgba.length; i += 4) {
      final x = i ~/ 4 % size.width, y = i ~/ 4 ~/ size.width;
      rgba.setAll(i, switch ((x < 200, y < 150)) {
        (true, true) => const [255, 0, 0, 255],
        (false, true) => const [0, 255, 0, 255],
        (true, false) => const [0, 0, 255, 255],
        (false, false) => const [255, 255, 255, 255],
      });
    }
    final source = File(p.join(folder.path, 'quadrants'));
    writeRaster(
      Raster(size, [(rgba: rgba, duration: Duration.zero)]),
      PhotoFormat.png,
      source.path,
    );
    Future<(PixelSize, ByteData)> crop(
      File from,
      PixelRect region,
      PixelSize output, {
      PhotoFormat format = PhotoFormat.png,
    }) async {
      final target = File(p.join(folder.path, 'crop-${outputs++}'));
      await codec.encode(
        source: from.path,
        target: target.path,
        size: output,
        format: format,
        quality: 95,
        crop: region,
      );
      return _decode(target);
    }

    List<int> at(ByteData rgba, PixelSize size, int x, int y) => [
      for (var c = 0; c < 3; c++) rgba.getUint8((y * size.width + x) * 4 + c),
    ];
    Matcher near(List<int> color) =>
        equals([for (final channel in color) closeTo(channel, 12)]);
    for (final (region, output, format, color) in const [
      (
        PixelRect(200, 0, 200, 150),
        PixelSize(200, 150),
        PhotoFormat.png,
        [0, 255, 0],
      ),
      (
        PixelRect(0, 150, 200, 150),
        PixelSize(100, 75),
        PhotoFormat.jpeg,
        [0, 0, 255],
      ),
      (
        PixelRect(399, 299, 1, 1),
        PixelSize(1, 1),
        PhotoFormat.png,
        [255, 255, 255],
      ),
      (
        PixelRect(10, 10, 37, 23),
        PixelSize(37, 23),
        PhotoFormat.png,
        [255, 0, 0],
      ),
    ]) {
      final (actual, pixels) = await crop(
        source,
        region,
        output,
        format: format,
      );
      final reason = '$region to $output';
      expect(actual, output, reason: reason);
      // Every corner of the copy comes from the one quadrant. Scaling filters
      // across the region's border, so a scaled copy's outer pixel can blend
      // with its neighbor.
      final inset = output == region.size ? 0 : 2;
      for (final (x, y) in [
        (inset, inset),
        (output.width - 1 - inset, inset),
        (inset, output.height - 1 - inset),
        (output.width - 1 - inset, output.height - 1 - inset),
      ]) {
        expect(at(pixels, output, x, y), near(color), reason: '$reason $x,$y');
      }
    }
    // Straddling the middle keeps all four colors in place.
    final (_, middle) = await crop(
      source,
      const PixelRect(100, 75, 200, 150),
      const PixelSize(200, 150),
    );
    const mid = PixelSize(200, 150);
    expect(at(middle, mid, 5, 5), near(const [255, 0, 0]));
    expect(at(middle, mid, 194, 5), near(const [0, 255, 0]));
    expect(at(middle, mid, 5, 144), near(const [0, 0, 255]));
    expect(at(middle, mid, 194, 144), near(const [255, 255, 255]));

    // Regions are in displayed pixels, after EXIF rotation.
    final tagged = await rotatedJpeg();
    final (_, top) = await crop(
      tagged,
      const PixelRect(0, 0, 60, 40),
      const PixelSize(60, 40),
      format: PhotoFormat.jpeg,
    );
    expect(_brightness(top, const PixelSize(60, 40), .5), greaterThan(245));
    final (_, bottom) = await crop(
      tagged,
      const PixelRect(0, 40, 60, 40),
      const PixelSize(30, 20),
      format: PhotoFormat.jpeg,
    );
    expect(_brightness(bottom, const PixelSize(30, 20), .5), lessThan(200));

    for (final (region, output) in const [
      (PixelRect(300, 0, 101, 10), PixelSize(10, 10)),
      (PixelRect(-1, 0, 10, 10), PixelSize(10, 10)),
      (PixelRect(0, 0, 10, 10), PixelSize(11, 10)),
    ]) {
      await expectLater(
        crop(source, region, output),
        throwsA(PhotoFailure.unsupported),
        reason: '$region to $output',
      );
    }
  });

  testWidgets(
    'watermark saves Arabic text and a translucent logo in the selected corners',
    (tester) async {
      final services = configureDependencies();
      addTearDown(services.reset);
      final file = File(p.join(folder.path, 'blank'));
      const size = PixelSize(320, 200);
      writeRaster(
        Raster(size, [
          (rgba: Uint8List(320 * 200 * 4), duration: Duration.zero),
        ]),
        PhotoFormat.png,
        file.path,
      );
      final original = await file.readAsBytes();
      await services.unregister<PhotoPicker>();
      services.registerSingleton<PhotoPicker>(_Picked(file.path));
      final repo = services<PhotoRepository>();
      final photo = (await repo.pick())!;
      Future<ByteData> save(Watermark mark) async {
        final copy = await repo.process(
          photo,
          watermarkJob(photo, mark)!,
          cancelled: () => false,
          saving: (_) {},
          committing: () {},
        );
        addTearDown(() => File(copy.path).parent.delete(recursive: true));
        expect((await repo.recent(watermarkOperation)).first, copy);
        final (actual, pixels) = await _decode(File(copy.path));
        expect(actual, size);
        return pixels;
      }

      final text = await save(
        const Watermark(text: 'تجربة Toolix', size: 50, opacity: 100),
      );
      var painted = 0;
      for (var i = 0; i < 320 * 200; i++) {
        if (text.getUint8(i * 4 + 3) == 0) continue;
        expect(i % 320, greaterThanOrEqualTo(160));
        expect(i ~/ 320, greaterThanOrEqualTo(100));
        painted++;
      }
      expect(painted, greaterThan(30));
      final logo = File(p.join(folder.path, 'logo'));
      writeRaster(
        Raster(const PixelSize(1, 2), [
          (
            rgba: Uint8List.fromList([255, 0, 0, 255, 0, 0, 255, 255]),
            duration: Duration.zero,
          ),
        ]),
        PhotoFormat.png,
        logo.path,
      );
      final pixels = await save(
        Watermark(
          useLogo: true,
          logo: Logo(await logo.readAsBytes(), .5),
          position: MarkPosition.topLeft,
          size: 50,
          opacity: 50,
        ),
      );
      int channel(int x, int y, int c) =>
          pixels.getUint8((y * 320 + x) * 4 + c);
      expect(channel(25, 15, 3), closeTo(128, 1));
      expect(channel(25, 15, 0), greaterThan(110));
      expect(channel(25, 90, 2), greaterThan(110));
      expect(channel(25, 160, 3), 0);
      expect(channel(160, 15, 3), 0);
      expect(await file.readAsBytes(), original);
      await repo.discard(photo);
    },
  );

  testWidgets('rotate and flip preserve every PNG pixel and alpha', (
    tester,
  ) async {
    final services = configureDependencies();
    addTearDown(services.reset);
    final source = await png(83, 51);
    final original = await source.readAsBytes();
    final (_, pixels) = await _decode(source);
    await services.unregister<PhotoPicker>();
    services.registerSingleton<PhotoPicker>(_Picked(source.path));
    final repository = services<PhotoRepository>();
    final photo = (await repository.pick())!;
    for (final angle in const [
      PhotoRotation(1),
      PhotoRotation(2),
      PhotoRotation(3),
      PhotoRotation.edit(flipX: true),
      PhotoRotation.edit(flipY: true),
      PhotoRotation.edit(flipX: true, flipY: true),
      PhotoRotation.edit(quarterTurns: 1, flipX: true),
      PhotoRotation.edit(quarterTurns: 3, flipY: true),
    ]) {
      final turns = angle.quarterTurns;
      final job = rotationJob(photo, angle);
      final copy = await repository.process(
        photo,
        job,
        cancelled: () => false,
        saving: (_) {},
        committing: () {},
      );
      addTearDown(() => File(copy.path).parent.delete(recursive: true));
      expect((await repository.recent(rotateOperation)).first, copy);
      final (size, result) = await _decode(File(copy.path));
      expect(
        size,
        turns.isEven ? const PixelSize(83, 51) : const PixelSize(51, 83),
      );
      for (var y = 0; y < 51; y++) {
        for (var x = 0; x < 83; x++) {
          final (dx, dy) = switch (turns) {
            0 => (x, y),
            1 => (50 - y, x),
            2 => (82 - x, 50 - y),
            _ => (y, 82 - x),
          };
          final outX = angle.flipX ? size.width - 1 - dx : dx;
          final outY = angle.flipY ? size.height - 1 - dy : dy;
          expect(
            result.getUint32((outY * size.width + outX) * 4),
            pixels.getUint32((y * 83 + x) * 4),
          );
        }
      }
    }
    expect(await source.readAsBytes(), original);
    await repository.discard(photo);
  });

  testWidgets('fine rotation fills corners and follows the preview', (
    tester,
  ) async {
    const size = PixelSize(121, 81);
    final rgba = Uint8List(size.width * size.height * 4);
    for (var y = 0; y < size.height; y++) {
      for (var x = 0; x < size.width; x++) {
        rgba.setAll((y * size.width + x) * 4, [x * 2, y * 3, 0, 255]);
      }
    }
    final source = File(p.join(folder.path, 'gradient'));
    writeRaster(
      Raster(size, [(rgba: rgba, duration: Duration.zero)]),
      PhotoFormat.png,
      source.path,
    );
    for (final angle in const [
      PhotoRotation(0, 123),
      PhotoRotation(1, -450),
      PhotoRotation(2, 1),
      PhotoRotation(3, 450),
      PhotoRotation.edit(quarterTurns: 1, tenths: -123, flipX: true),
      PhotoRotation.edit(tenths: 234, flipY: true),
    ]) {
      final target = File(p.join(folder.path, 'fine-${outputs++}'));
      final output = angle.apply(size);
      await codec.encode(
        source: source.path,
        target: target.path,
        size: output,
        rotation: angle,
        format: PhotoFormat.png,
        quality: 92,
      );
      final (actual, pixels) = await _decode(target);
      expect(actual, output);
      final theta = angle.quarterTurns * pi / 2 + angle.radians;
      for (final x in [0, actual.width ~/ 2, actual.width - 1]) {
        for (final y in [0, actual.height ~/ 2, actual.height - 1]) {
          final offset = (y * actual.width + x) * 4;
          final dx =
              (x - actual.width ~/ 2) *
              (angle.flipX ? -1 : 1) /
              angle.zoom(size);
          final dy =
              (y - actual.height ~/ 2) *
              (angle.flipY ? -1 : 1) /
              angle.zoom(size);
          expect(pixels.getUint8(offset + 3), 255);
          expect(
            pixels.getUint8(offset),
            closeTo(2 * (60 + dx * cos(theta) + dy * sin(theta)), 3),
          );
          expect(
            pixels.getUint8(offset + 1),
            closeTo(3 * (40 - dx * sin(theta) + dy * cos(theta)), 3),
          );
        }
      }
    }
  });

  testWidgets('vertical flip mirrors the displayed EXIF-corrected JPEG', (
    tester,
  ) async {
    final source = await rotatedJpeg();
    final target = File(p.join(folder.path, 'flipped'));
    await codec.encode(
      source: source.path,
      target: target.path,
      size: const PixelSize(60, 80),
      rotation: const PhotoRotation.edit(flipY: true),
      format: PhotoFormat.jpeg,
      quality: 92,
    );
    final (size, rgba) = await _decode(target);
    expect(size, const PixelSize(60, 80));
    expect(_brightness(rgba, size, .125), lessThan(200));
    expect(_brightness(rgba, size, .875), greaterThan(245));
  });

  testWidgets('rotation follows EXIF correction and scaling', (tester) async {
    final tagged = await rotatedJpeg();
    final target = File(p.join(folder.path, 'turned'));
    await codec.encode(
      source: tagged.path,
      target: target.path,
      size: const PixelSize(30, 40),
      rotation: const PhotoRotation(2),
      format: PhotoFormat.jpeg,
      quality: 92,
    );
    final (size, rgba) = await _decode(target);
    expect(size, const PixelSize(30, 40));
    expect(_brightness(rgba, size, .125), lessThan(200));
    expect(_brightness(rgba, size, .875), greaterThan(245));
    expect(
      String.fromCharCodes(await target.readAsBytes()),
      isNot(contains('secret')),
    );
  });

  testWidgets('a crop job saves through the real services', (tester) async {
    final services = configureDependencies();
    addTearDown(services.reset);
    final temporary = await services<AppDirectories>().temporary();
    final source = File(p.join(temporary.path, 'crop-source.png'));
    await source.writeAsBytes(await _png(640, 480));
    await services.unregister<PhotoPicker>();
    services.registerSingleton<PhotoPicker>(_Picked(source.path));
    final repository = services<PhotoRepository>();
    final photo = (await repository.pick())!;
    final frame = dragFrame(
      fittedFrame(photo.size, 1),
      CropHandle.bottomRight,
      const Offset(-180, -180),
      photo: photo.size,
      ratio: 1,
    );
    final job = cropJob(photo, CropSettings(CropAspect.square, frame));
    expect(job.crop, const PixelRect(80, 0, 300, 300));
    final copy = await repository.process(
      photo,
      job,
      cancelled: () => false,
      saving: (_) {},
      committing: () {},
    );
    addTearDown(() => File(copy.path).parent.delete(recursive: true));
    expect(copy.name, endsWith('.png'));
    expect((await _decode(File(copy.path))).$1, const PixelSize(300, 300));
    expect((await repository.recent(cropOperation)).first, copy);
    await repository.discard(photo);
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

  testWidgets('metadata is removed from every format without re-encoding', (
    tester,
  ) async {
    final services = configureDependencies();
    final temporary = await services<AppDirectories>().temporary();
    final exif = img.ExifData();
    exif.imageIfd
      ..make = 'PhoneMaker'
      ..['Artist'] = 'Jane Doe';
    exif.gpsIfd.setGpsLocation(latitude: 21.42, longitude: 39.82);
    final picture = img.Image(width: 30, height: 20);
    for (final pixel in picture) {
      pixel
        ..r = pixel.x * 8
        ..g = pixel.y * 12
        ..b = 90;
    }
    final drawing = utf8.encode(
      '<svg xmlns="http://www.w3.org/2000/svg" width="30" height="20" '
      'inkscape:export-filename="/Users/jane/a.png"><metadata><dc:creator>'
      'Jane</dc:creator></metadata><rect width="30" height="20" '
      'fill="#36c"/></svg>',
    );
    final fixtures = <String, List<int>>{
      'apple.heic': base64Decode(heicFixture),
      'apple.avif': base64Decode(avifFixture),
      'apple.jpg': base64Decode(jpegFixture),
      'apple.png': base64Decode(pngFixture),
      'apple.tiff': base64Decode(tiffFixture),
      'apple.gif': base64Decode(gifFixture),
      'dart.jpg': img.encodeJpg(picture..exif = exif),
      'drawing.svg': drawing,
      'trailing.bmp': [...img.encodeBmp(picture), ...'Jane'.codeUnits],
    };
    final paths = <String>[];
    for (final MapEntry(:key, :value) in fixtures.entries) {
      final file = File(p.join(temporary.path, 'toolix-pick-$key'));
      await file.writeAsBytes(value);
      paths.add(file.path);
    }
    await services.unregister<PhotoPicker>();
    services.registerSingleton<PhotoPicker>(_PickedFiles(paths));
    final repository = services<PhotoRepository>();
    final selection = await repository.pickMany(
      limit: 20,
      fromFiles: true,
      anyFormat: true,
    );
    expect(selection.failed, 0, reason: '${selection.failure}');
    expect(selection.photos, hasLength(fixtures.length));
    for (final photo in selection.photos) {
      final original = await File(photo.path).readAsBytes();
      final found = await repository.metadata(photo);
      expect(found, isNotEmpty, reason: photo.name);
      final job = metadataJob(photo, MetadataFindings({photo.path: found}))!;
      final copy = await repository.process(
        photo,
        job,
        cancelled: () => false,
        saving: (_) {},
        committing: () {},
      );
      final file = File(copy.path);
      expect(copy.format, photo.format, reason: photo.name);
      expect(await file.length(), copy.bytes);
      expect(
        await Isolate.run(() => scanMetadata(file.path, photo.format)),
        isEmpty,
        reason: photo.name,
      );
      final text = latin1.decode(await file.readAsBytes());
      for (final secret in ['Jane', 'PhoneMaker', '/Users']) {
        expect(text.contains(secret), isFalse, reason: '${photo.name} $secret');
      }
      // The system decoder sees identical pixels in the same orientation.
      if (photo.format.native) {
        Future<(SourceInfo, Uint8List)> look(String path) async {
          final preview = File('$path.look');
          final info = await codec.preview(
            source: path,
            target: preview.path,
            edge: 960,
          );
          final bytes = await preview.readAsBytes();
          await preview.delete();
          return (info, bytes);
        }

        final (before, beforePixels) = await look(photo.path);
        final (after, afterPixels) = await look(copy.path);
        expect(after, before, reason: photo.name);
        expect(afterPixels, beforePixels, reason: photo.name);
      }
      expect(await File(photo.path).readAsBytes(), original);
      expect((await repository.recent(metadataOperation)).first, copy);
      await file.parent.delete(recursive: true);
      await repository.discard(photo);
    }
    await services.reset();
  });

  testWidgets('images become upright JPEG pages of one PDF', (tester) async {
    final services = configureDependencies();
    addTearDown(services.reset);
    final temporary = await services<AppDirectories>().temporary();
    final sandbox = await temporary.createTemp('pdf-test-');
    addTearDown(() => sandbox.delete(recursive: true));
    Future<String> place(File file, String name) async =>
        (await file.copy(p.join(sandbox.path, name))).path;
    final bmp = File(p.join(folder.path, 'red.bmp'))
      ..writeAsBytesSync(
        img.encodeBmp(
          img.Image(width: 50, height: 30)..clear(img.ColorRgb8(230, 20, 20)),
        ),
      );
    final paths = [
      await place(await png(640, 480), 'transparent.png'),
      await place(await rotatedJpeg(), 'rotated.jpg'),
      await place(bmp, 'red.bmp'),
    ];
    await services.unregister<PhotoPicker>();
    services.registerSingleton<PhotoPicker>(_PickedFiles(paths));
    final selection = await services<PhotoRepository>().pickMany(
      limit: 20,
      fromFiles: true,
      anyFormat: true,
    );
    final photos = selection.photos;
    expect(
      [for (final photo in photos) photo.format],
      const [PhotoFormat.png, PhotoFormat.jpeg, PhotoFormat.bmp],
    );
    final progress = <double>[];
    final result = await services<PdfRepository>().create(
      photos,
      const PdfOptions(),
      cancelled: () => false,
      progress: progress.add,
      committing: () {},
    );
    final file = File(result.pdf.path);
    addTearDown(() => file.parent.delete(recursive: true));
    expect(result.pages, 3);
    expect(await checkPdf(file), 3);
    expect(progress.last, 1);
    expect(await services<PdfRepository>().recent(), contains(result.pdf));
    expect(
      await temporary
          .list()
          .where((entry) => p.basename(entry.path).startsWith('toolix-work-'))
          .isEmpty,
      isTrue,
    );

    final bytes = await file.readAsBytes();
    final text = latin1.decode(bytes);
    expect(
      RegExp(r'/MediaBox \[0 0 ([\d.]+) ([\d.]+)\]')
          .allMatches(text)
          .map((m) => '${m[1]}x${m[2]}'),
      ['841.89x595.28', '595.28x841.89', '841.89x595.28'],
    );
    final images = [
      for (final match in RegExp(
        r'/Width (\d+) /Height (\d+) /ColorSpace /DeviceRGB '
        r'/BitsPerComponent 8 /Filter /DCTDecode /Length (\d+) >>\nstream\n',
      ).allMatches(text))
        (
          size: PixelSize(int.parse(match[1]!), int.parse(match[2]!)),
          jpeg: bytes.sublist(match.end, match.end + int.parse(match[3]!)),
        ),
    ];
    expect(
      [for (final image in images) image.size],
      const [PixelSize(640, 480), PixelSize(60, 80), PixelSize(50, 30)],
    );
    final decoded = <(PixelSize, ByteData)>[];
    for (final (index, image) in images.indexed) {
      final jpeg = File(p.join(folder.path, 'page-$index.jpg'));
      await jpeg.writeAsBytes(image.jpeg);
      decoded.add(await _decode(jpeg));
      expect(decoded.last.$1, image.size);
    }
    // Transparent columns are backed with white.
    expect(decoded[0].$2.getUint8((240 * 640 + 10) * 4), greaterThan(245));
    // EXIF orientation is applied: the white half is on top.
    expect(_brightness(decoded[1].$2, decoded[1].$1, .125), greaterThan(245));
    expect(_brightness(decoded[1].$2, decoded[1].$1, .875), lessThan(200));
    final red = decoded[2].$2;
    expect(red.getUint8((15 * 50 + 25) * 4), greaterThan(200));
    expect(red.getUint8((15 * 50 + 25) * 4 + 1), lessThan(60));

    for (final photo in photos) {
      await services<PhotoRepository>().discard(photo);
    }
    for (final path in paths) {
      expect(await File(path).exists(), isFalse);
    }
  });
}
