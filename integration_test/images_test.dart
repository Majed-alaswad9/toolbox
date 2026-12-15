import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/image_compression/domain/compression.dart';
import 'package:toolix/features/image_resize/domain/resize.dart';
import 'package:toolix/features/images/data/image_codec.dart';
import 'package:toolix/features/images/data/photo_picker.dart';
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
