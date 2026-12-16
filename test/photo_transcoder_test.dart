import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:toolix/features/image_convert/domain/conversion.dart';
import 'package:toolix/features/images/data/image_codec.dart';
import 'package:toolix/features/images/data/photo_transcoder.dart';
import 'package:toolix/features/images/data/raster.dart';
import 'package:toolix/features/images/domain/photo.dart';

import 'fakes.dart';

/// Three 20 px columns: clear, opaque red and half-transparent blue.
const _size = PixelSize(60, 31);
Uint8List _columns([int shift = 0]) {
  final rgba = Uint8List(_size.width * _size.height * 4);
  for (var i = 0; i < rgba.length; i += 4) {
    final column = (i ~/ 4 % _size.width ~/ 20 + shift) % 3;
    if (column == 1) rgba.setAll(i, const [220, 30, 30, 255]);
    if (column == 2) rgba.setAll(i, const [30, 30, 220, 128]);
  }
  return rgba;
}

Raster _raster({int frames = 1, int repeats = Raster.endless}) =>
    Raster(_size, [
      for (var i = 0; i < frames; i++)
        (rgba: _columns(i), duration: Duration(milliseconds: 120 + i * 40)),
    ], repeats: repeats);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  final transcoder = PhotoTranscoder(ImageCodec());
  var files = 0;
  setUp(() async => folder = await Directory.systemTemp.createTemp('codec-'));
  tearDown(() => folder.delete(recursive: true));
  File fresh() => File(p.join(folder.path, '${files++}'));

  Future<PhotoInfo> inspect(File file, [File? preview]) => transcoder.inspect(
    file.path,
    preview: preview ?? fresh(),
    anyFormat: true,
  );

  /// The middle pixel of each column.
  List<List<int>> sample(img.Image image) => [
    for (final x in [10, 30, 50])
      [for (final channel in image.getPixel(x, 15)) channel.toInt()],
  ];

  Matcher near(List<List<int>> colors) => equals([
    for (final color in colors)
      [for (final channel in color) closeTo(channel, 6)],
  ]);
  const transparent = [
    [0, 0, 0, 0],
    [220, 30, 30, 255],
    [30, 30, 220, 128],
  ];

  test('detects content by signature, not by name', () {
    Uint8List box(String brand, [List<String> compatible = const []]) =>
        Uint8List.fromList([
          0, 0, 0, 16 + compatible.length * 4, //
          ...'ftyp$brand'.codeUnits, 0, 0, 0, 0,
          ...compatible.join().codeUnits,
        ]);
    for (final (bytes, format) in [
      ([0xff, 0xd8, 0xff, 0xe0], PhotoFormat.jpeg),
      ([0x89, ...'PNG'.codeUnits], PhotoFormat.png),
      ('GIF89a'.codeUnits, PhotoFormat.gif),
      ('RIFF0000WEBP'.codeUnits, PhotoFormat.webp),
      ('RIFF0000WAVE'.codeUnits, null),
      ('BM'.codeUnits, PhotoFormat.bmp),
      ([0x49, 0x49, 42, 0], PhotoFormat.tiff),
      ([0x4d, 0x4d, 0, 42], PhotoFormat.tiff),
      (box('avif'), PhotoFormat.avif),
      (box('mif1', ['mif1', 'avif']), PhotoFormat.avif),
      (box('heic', ['mif1']), PhotoFormat.heif),
      (box('mp42', ['isom']), null),
      ('ï»¿ <?xml?><svg>'.codeUnits, PhotoFormat.svg),
      ('<html><body>'.codeUnits, null),
      ('plain text <svg>'.codeUnits, null),
      (<int>[], null),
    ]) {
      expect(sniffFormat(Uint8List.fromList(bytes)), format);
    }
  });

  test('still encoders keep or flatten transparency as described', () async {
    for (final format in [
      PhotoFormat.png,
      PhotoFormat.webp,
      PhotoFormat.gif,
      PhotoFormat.bmp,
      PhotoFormat.avif,
      PhotoFormat.tiff,
    ]) {
      final file = fresh();
      writeRaster(_raster(), format, file.path);
      if (format != PhotoFormat.png) {
        final preview = fresh();
        expect(await inspect(file, preview), (
          size: _size,
          format: format,
          frames: 1,
        ));
        final still = img.decodePng(await preview.readAsBytes())!;
        expect(
          sample(still),
          near(switch (format) {
            PhotoFormat.bmp => const [
              [255, 255, 255, 255],
              [220, 30, 30, 255],
              [142, 142, 237, 255],
            ],
            PhotoFormat.gif => const [
              [0, 0, 0, 0],
              [220, 30, 30, 255],
              [30, 30, 220, 255],
            ],
            _ => transparent,
          }),
          reason: format.name,
        );
      } else {
        expect(
          sample(img.decodePng(await file.readAsBytes())!),
          near(transparent),
        );
      }
    }
  });

  test('animation keeps frames, timing and looping across formats', () async {
    const animated = [PhotoFormat.gif, PhotoFormat.webp, PhotoFormat.avif];
    for (final from in animated) {
      for (final repeats in [Raster.endless, 0, 2]) {
        final file = fresh();
        writeRaster(_raster(frames: 3, repeats: repeats), from, file.path);
        final info = await inspect(file);
        expect(info, (size: _size, format: from, frames: 3));
        final photo = Photo(
          path: file.path,
          name: null,
          bytes: await file.length(),
          size: info.size,
          format: info.format,
          preview: pixel,
          frames: info.frames,
        );
        for (final to in animated.where((format) => format != from)) {
          final output = fresh();
          await transcoder.encode(
            photo,
            conversionJob(photo, to)!,
            scratch: await folder.createTemp(),
            output: output,
            cancelled: () => false,
          );
          final reason = '${from.name} to ${to.name}, $repeats';
          final bytes = await output.readAsBytes();
          if (to == PhotoFormat.avif) {
            final result = readRaster(
              output.path,
              to,
              size: _size,
              animated: true,
            );
            expect(result.count, 3, reason: reason);
            expect(result.raster.repeats, repeats, reason: reason);
            expect(
              [
                for (final frame in result.raster.frames)
                  frame.duration.inMilliseconds,
              ],
              [120, 160, 200],
              reason: reason,
            );
            continue;
          }
          final result = img.decodeImage(bytes)!;
          expect(
            [for (final frame in result.frames) frame.frameDuration],
            [120, 160, 200],
            reason: reason,
          );
          final second = result.frames[1].convert(numChannels: 4);
          expect(second.getPixel(10, 15).r, closeTo(220, 8), reason: reason);
          expect(second.getPixel(50, 15).a, 0, reason: reason);
        }
      }
    }
  });

  test(
    'a still output uses the first frame and cancels between steps',
    () async {
      final file = fresh();
      writeRaster(_raster(frames: 3), PhotoFormat.gif, file.path);
      final photo = Photo(
        path: file.path,
        name: null,
        bytes: 1,
        size: _size,
        format: PhotoFormat.gif,
        preview: pixel,
        frames: 3,
      );
      Future<File?> encode(File output, bool Function() cancelled) async =>
          transcoder.encode(
            photo,
            conversionJob(photo, PhotoFormat.tiff)!,
            scratch: await folder.createTemp(),
            output: output,
            cancelled: cancelled,
          );
      final output = fresh();
      final preview = await encode(output, () => false);
      expect((await inspect(output)).frames, 1);
      expect(sample(img.decodePng(await preview!.readAsBytes())!)[1][0], 220);
      final none = fresh();
      await expectLater(
        encode(none, () => true),
        throwsA(PhotoFailure.cancelled),
      );
      expect(await none.exists(), isFalse);
    },
  );

  test('SVG is drawn at the requested size and wraps pictures', () async {
    const drawing =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 12">'
        '<rect x="12" width="12" height="12" fill="#dc1e1e"/></svg>';
    final file = await fresh().writeAsString(drawing);
    final preview = fresh();
    final info = await inspect(file, preview);
    expect(info, (
      size: const PixelSize(24, 12),
      format: PhotoFormat.svg,
      frames: 1,
    ));
    expect(img.decodePng(await preview.readAsBytes())!.width, 960);
    final photo = Photo(
      path: file.path,
      name: null,
      bytes: 1,
      size: info.size,
      format: info.format,
      preview: pixel,
    );
    final png = fresh();
    await transcoder.encode(
      photo,
      conversionJob(photo, PhotoFormat.png)!,
      scratch: await folder.createTemp(),
      output: png,
      cancelled: () => false,
    );
    final image = img.decodePng(await png.readAsBytes())!;
    expect((image.width, image.height), (1024, 512));
    expect(image.getPixel(100, 100).a, 0);
    expect(image.getPixel(900, 100).r, 220);
    // A clean vector edge, rather than an enlarged 24 px picture.
    expect(image.getPixel(510, 100).a, 0);
    expect(image.getPixel(513, 100).a, 255);

    final wrapped = fresh();
    await writeSvg(
      png,
      PhotoFormat.png,
      conversionSize(photo, PhotoFormat.png),
      wrapped.path,
    );
    final text = await wrapped.readAsString();
    expect(
      base64Decode(RegExp('base64,([^"]+)').firstMatch(text)!.group(1)!),
      await png.readAsBytes(),
    );
    expect((await inspect(wrapped)).size, const PixelSize(1024, 512));
  });

  test('TIFF reports pages and reads 16-bit, gray and rotated files', () async {
    // 8 × 4 mid-gray, and three pages, both written by Pillow's encoder.
    final gray = await fresh().writeAsBytes(
      base64Decode(
        'SUkqAAgAAAAJAAABBAABAAAACAAAAAEBBAABAAAABAAAAAIBAwABAAAAEAAAAAMBAw'
        'ABAAAAAQAAAAYBAwABAAAAAQAAABEBBAABAAAAegAAABYBBAABAAAABAAAABcBBAAB'
        'AAAAQAAAABwBAwABAAAAAQAAAAAAAAAAgACAAIAAgACAAIAAgACAAIAAgACAAIAAgA'
        'CAAIAAgACAAIAAgACAAIAAgACAAIAAgACAAIAAgACAAIAAgACA',
      ),
    );
    final preview = fresh();
    expect((await inspect(gray, preview)).size, const PixelSize(8, 4));
    final pixel = img.decodePng(await preview.readAsBytes())!.getPixel(4, 2);
    expect([pixel.r, pixel.g, pixel.b, pixel.a], [128, 128, 128, 255]);

    final pages = await fresh().writeAsBytes(
      base64Decode(
        'SUkqAAgAAAAIAAABBAABAAAACAAAAAEBBAABAAAABAAAAAMBAwABAAAAAQAAAAYBAw'
        'ABAAAAAQAAABEBBAABAAAAbgAAABYBBAABAAAABAAAABcBBAABAAAABAAAABwBAwAB'
        'AAAAAQAAAIgAAAD/////AAAAAAAAAAAAAAAAAABJSSoACAAAAAgAAAEEAAEAAAAIAA'
        'AAAQEEAAEAAAAEAAAAAwEDAAEAAAABAAAABgEDAAEAAAABAAAAEQEEAAEAAADuAAAA'
        'FgEEAAEAAAAEAAAAFwEEAAEAAAAEAAAAHAEDAAEAAAABAAAACAEAAP////8AAAAAAA'
        'AAAAAAAAAAAElJKgAIAAAACAAAAQQAAQAAAAgAAAABAQQAAQAAAAQAAAADAQMAAQAA'
        'AAEAAAAGAQMAAQAAAAEAAAARAQQAAQAAAG4BAAAWAQQAAQAAAAQAAAAXAQQAAQAAAA'
        'QAAAAcAQMAAQAAAAEAAAAAAAAA/////wAAAAAAAAAAAAAAAAAA',
      ),
    );
    expect((await inspect(pages)).frames, 3);

    final rotated = fresh();
    writeRaster(_raster(), PhotoFormat.tiff, rotated.path);
    final bytes = await rotated.readAsBytes();
    // The seventh directory entry holds the orientation.
    expect(bytes[10 + 6 * 12], 274 & 0xff);
    bytes[10 + 6 * 12 + 8] = 6;
    await rotated.writeAsBytes(bytes);
    expect((await inspect(rotated)).size, const PixelSize(31, 60));
  });

  test('rejects damaged, unknown and oversized input', () async {
    for (final bytes in [
      'GIF89a broken'.codeUnits,
      [...'RIFF0000WEBPVP8 '.codeUnits, 1, 2, 3],
      'BM broken'.codeUnits,
      [0x49, 0x49, 42, 0, 8, 0, 0, 0],
      [0, 0, 0, 16, ...'ftypavif'.codeUnits, 0, 0, 0, 0],
      '<svg xmlns="http://www.w3.org/2000/svg"></svg>'.codeUnits,
      '<svg viewBox="0 0 0 0"><rect'.codeUnits,
      '%PDF-1.7'.codeUnits,
    ]) {
      await expectLater(
        inspect(await fresh().writeAsBytes(bytes)),
        throwsA(PhotoFailure.unsupported),
        reason: String.fromCharCodes(bytes),
      );
    }
    expect(() => checkSourceSize(20000, 20000), throwsA(PhotoFailure.tooLarge));
  });
}
