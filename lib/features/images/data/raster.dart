import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:avif_native/avif_native.dart';
import 'package:image/image.dart' as img;

import '../domain/photo.dart';

/// Bounds the memory used to decode one picture before it is scaled.
const _sourcePixelLimit = 64 * 1000 * 1000;
const _sourceByteLimit = 256 * 1024 * 1024;

typedef RasterFrame = ({Uint8List rgba, Duration duration});

/// Straight RGBA frames of one size. This is what every Dart codec exchanges.
final class Raster {
  const Raster(this.size, this.frames, {this.repeats = endless});
  static const endless = -1;

  final PixelSize size;
  final List<RasterFrame> frames;

  /// Extra plays after the first one, or [endless].
  final int repeats;
}

/// Everything below is synchronous and CPU bound. Run it in an isolate.

void checkSourceSize(int width, int height) {
  if (width < 1 || height < 1) throw PhotoFailure.unsupported;
  if (width * height > _sourcePixelLimit) throw PhotoFailure.tooLarge;
}

/// Reads TIFF and AVIF, which the engine cannot decode on every device.
/// [edge] bounds the result. [size] asks for exact dimensions.
({PixelSize source, int count, Raster raster}) readRaster(
  String path,
  PhotoFormat format, {
  int? edge,
  PixelSize? size,
  bool animated = false,
}) {
  final file = File(path);
  if (file.lengthSync() > _sourceByteLimit) throw PhotoFailure.tooLarge;
  final bytes = file.readAsBytesSync();
  PixelSize target(PixelSize source) => size ?? source.within(edge!);
  try {
    if (format == PhotoFormat.tiff) {
      final decoder = img.TiffDecoder();
      final info = decoder.startDecode(bytes);
      if (info == null || decoder.numFrames() == 0) {
        throw PhotoFailure.unsupported;
      }
      checkSourceSize(info.images.first.width, info.images.first.height);
      var page = decoder.decodeFrame(0);
      if (page == null) throw PhotoFailure.unsupported;
      page = img.bakeOrientation(page);
      final source = PixelSize(page.width, page.height);
      final scaled = target(source);
      return (
        source: source,
        count: decoder.numFrames(),
        raster: Raster(scaled, [
          (rgba: _scale(page, scaled), duration: Duration.zero),
        ]),
      );
    }
    final decoder = AvifDecoder(bytes);
    try {
      final source = PixelSize(decoder.width, decoder.height);
      checkSourceSize(source.width, source.height);
      final scaled = target(source);
      return (
        source: source,
        count: decoder.frameCount,
        raster: Raster(scaled, [
          for (var i = 0; i < (animated ? decoder.frameCount : 1); i++)
            _avifFrame(decoder.getNextFrame(), scaled),
        ], repeats: max(Raster.endless, decoder.repetitionCount)),
      );
    } finally {
      decoder.dispose();
    }
  } on img.ImageException {
    throw PhotoFailure.unsupported;
  } on AvifDecodeException {
    throw PhotoFailure.unsupported;
  }
}

RasterFrame _avifFrame(AvifFrame frame, PixelSize size) => (
  rgba: _scale(_image(frame.rgba, PixelSize(frame.width, frame.height)), size),
  duration: frame.duration,
);

img.Image _image(Uint8List rgba, PixelSize size) => img.Image.fromBytes(
  width: size.width,
  height: size.height,
  bytes: rgba.buffer,
  bytesOffset: rgba.offsetInBytes,
  numChannels: 4,
);

Uint8List _scale(img.Image image, PixelSize size) {
  // Palettes, grayscale and 16-bit samples all become 8-bit RGBA first.
  var rgba = image;
  if (image.numChannels != 4 ||
      image.hasPalette ||
      image.format != img.Format.uint8) {
    rgba = image.convert(
      format: img.Format.uint8,
      numChannels: 4,
      alpha: image.numChannels == 4 ? null : 255,
    );
  }
  if (rgba.width != size.width || rgba.height != size.height) {
    rgba = img.copyResize(
      rgba,
      width: size.width,
      height: size.height,
      interpolation: img.Interpolation.average,
    );
  }
  return rgba.toUint8List();
}

/// Writes the formats without a system encoder on both platforms. [quality]
/// from 40 to 90 trades quality for a smaller WebP or AVIF file.
void writeRaster(
  Raster raster,
  PhotoFormat format,
  String path, {
  int? quality,
}) {
  final bytes = switch (format) {
    PhotoFormat.png => _png(raster),
    PhotoFormat.gif => _gif(raster),
    PhotoFormat.webp => _webp(raster, quality ?? 94),
    PhotoFormat.avif => _avif(raster, quality ?? 90),
    PhotoFormat.bmp => _bmp(raster),
    PhotoFormat.tiff => _tiff(raster),
    PhotoFormat.jpeg ||
    PhotoFormat.heif ||
    PhotoFormat.svg => throw ArgumentError.value(format),
  };
  File(path).writeAsBytesSync(bytes, flush: true);
}

Uint8List _png(Raster raster) =>
    img.PngEncoder(level: 4)
        .encode(_image(raster.frames.first.rgba, raster.size));

Uint8List _webp(Raster raster, int quality) {
  img.Image? animation;
  for (final frame in raster.frames) {
    final image = _image(frame.rgba, raster.size)
      ..frameDuration = frame.duration.inMilliseconds;
    if (animation == null) {
      animation = image;
      // WebP counts every play. Zero is endless.
      image.loopCount = raster.repeats + 1;
    } else {
      animation.addFrame(image);
    }
  }
  return img.WebPEncoder(
    lossless: false,
    quality: quality,
    method: 4,
    exact: false,
  ).encode(animation!);
}

/// AV1 counts the other way, from 0 for the best to 63. 90 means 8 to 20.
Uint8List _avif(Raster raster, int quality) => encodeAvifFrames(
  width: raster.size.width,
  height: raster.size.height,
  frames: [
    for (final frame in raster.frames)
      AvifEncodeFrame(rgba: frame.rgba, duration: frame.duration),
  ],
  options: AvifEncodeOptions(
    speed: 8,
    minQuantizer: 8 + (90 - quality) * 4 ~/ 5,
    maxQuantizer: 20 + (90 - quality) * 4 ~/ 5,
    minQuantizerAlpha: 0,
    maxQuantizerAlpha: 8,
    repetitionCount: raster.repeats,
  ),
);

/// The package's own quantization drops transparency, so one palette entry is
/// reserved here for pixels that are mostly transparent.
Uint8List _gif(Raster raster) {
  const clear = 255;
  final encoder = img.GifEncoder(repeat: max(0, raster.repeats));
  final pixels = raster.size.width * raster.size.height;
  for (final frame in raster.frames) {
    final rgba = frame.rgba;
    var transparent = false;
    for (var i = 3; i < rgba.length && !transparent; i += 4) {
      transparent = rgba[i] < 128;
    }
    final source = _image(rgba, raster.size);
    final quantizer = img.NeuralQuantizer(
      source,
      numberOfColors: transparent ? clear : 256,
    );
    final dithered = img.ditherImage(source, quantizer: quantizer);
    final palette = img.PaletteUint8(256, 4);
    for (var i = 0; i < 256; i++) {
      palette.setRgba(
        i,
        quantizer.palette.getRed(i),
        quantizer.palette.getGreen(i),
        quantizer.palette.getBlue(i),
        transparent && i == clear ? 0 : 255,
      );
    }
    final indexed = img.Image(
      width: raster.size.width,
      height: raster.size.height,
      numChannels: 4,
      palette: palette,
    );
    final from = dithered.toUint8List();
    final to = indexed.toUint8List();
    for (var i = 0; i < pixels; i++) {
      to[i] = rgba[i * 4 + 3] < 128 ? clear : from[i];
    }
    encoder.addFrame(
      indexed,
      duration: (frame.duration.inMilliseconds / 10).round(),
    );
  }
  final bytes = encoder.finish()!;
  if (raster.repeats != 0) return bytes;
  // The encoder always adds a loop block, where zero means endless. Playing
  // once is expressed by leaving out those 19 bytes after the 13-byte header.
  return (BytesBuilder(copy: false)
        ..add(Uint8List.sublistView(bytes, 0, 13))
        ..add(Uint8List.sublistView(bytes, 32)))
      .takeBytes();
}

/// 24-bit and white backed, because most readers ignore alpha in BMP files.
Uint8List _bmp(Raster raster) {
  final PixelSize(:width, :height) = raster.size;
  final rgba = raster.frames.first.rgba;
  final stride = (width * 3 + 3) & ~3;
  final bytes = Uint8List(54 + stride * height);
  ByteData.sublistView(bytes)
    ..setUint16(0, 0x424d)
    ..setUint32(2, bytes.length, Endian.little)
    ..setUint32(10, 54, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, width, Endian.little)
    ..setInt32(22, height, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 24, Endian.little)
    ..setUint32(34, stride * height, Endian.little)
    ..setInt32(38, 2835, Endian.little)
    ..setInt32(42, 2835, Endian.little);
  for (var y = 0; y < height; y++) {
    var to = 54 + (height - 1 - y) * stride;
    var from = y * width * 4;
    for (var x = 0; x < width; x++, from += 4) {
      final alpha = rgba[from + 3];
      final white = 255 * (255 - alpha);
      bytes[to++] = (rgba[from + 2] * alpha + white) ~/ 255;
      bytes[to++] = (rgba[from + 1] * alpha + white) ~/ 255;
      bytes[to++] = (rgba[from] * alpha + white) ~/ 255;
    }
  }
  return bytes;
}

/// Baseline uncompressed RGBA. The package omits the alpha tag and describes
/// strips as tiles, which other readers can misinterpret.
Uint8List _tiff(Raster raster) {
  final PixelSize(:width, :height) = raster.size;
  final rgba = raster.frames.first.rgba;
  const short = 3, long = 4, rational = 5;
  const entries = 14, directory = 8, bits = directory + 2 + entries * 12 + 4;
  const resolution = bits + 8, pixels = resolution + 8;
  final bytes = Uint8List(pixels + rgba.length);
  final data = ByteData.sublistView(bytes);
  bytes.setAll(0, const [0x49, 0x49, 42, 0, directory, 0, 0, 0]);
  data.setUint16(directory, entries, Endian.little);
  var at = directory + 2;
  void tag(int id, int type, int count, int value) {
    data
      ..setUint16(at, id, Endian.little)
      ..setUint16(at + 2, type, Endian.little)
      ..setUint32(at + 4, count, Endian.little)
      ..setUint32(at + 8, value, Endian.little);
    at += 12;
  }

  tag(256, long, 1, width);
  tag(257, long, 1, height);
  tag(258, short, 4, bits);
  tag(259, short, 1, 1); // Uncompressed.
  tag(262, short, 1, 2); // RGB.
  tag(273, long, 1, pixels);
  tag(274, short, 1, 1); // Upright.
  tag(277, short, 1, 4);
  tag(278, long, 1, height);
  tag(279, long, 1, rgba.length);
  tag(282, rational, 1, resolution);
  tag(283, rational, 1, resolution);
  tag(296, short, 1, 2); // Inches.
  tag(338, short, 1, 2); // Straight alpha.
  for (var i = 0; i < 4; i++) {
    data.setUint16(bits + i * 2, 8, Endian.little);
  }
  data
    ..setUint32(resolution, 72, Endian.little)
    ..setUint32(resolution + 4, 1, Endian.little);
  bytes.setAll(pixels, rgba);
  return bytes;
}

/// Embeds [raster] in an SVG document. The picture is not traced into paths.
Future<void> writeSvg(
  File raster,
  PhotoFormat format,
  PixelSize size,
  String path,
) async {
  final PixelSize(:width, :height) = size;
  final sink = File(path).openWrite()
    ..write(
      '<svg xmlns="http://www.w3.org/2000/svg" '
      'xmlns:xlink="http://www.w3.org/1999/xlink" '
      'width="$width" height="$height" viewBox="0 0 $width $height">'
      '<image width="$width" height="$height" '
      'xlink:href="data:${format.mimeType};base64,',
    );
  await sink.addStream(
    raster.openRead().transform(base64.encoder).transform(ascii.encoder),
  );
  sink.write('"/></svg>');
  await sink.close();
}

/// Reads the file's signature. Names and extensions can be misleading.
PhotoFormat? sniffFormat(Uint8List head) {
  bool at(int offset, List<int> signature) {
    if (head.length < offset + signature.length) return false;
    for (var i = 0; i < signature.length; i++) {
      if (head[offset + i] != signature[i]) return false;
    }
    return true;
  }

  if (at(0, const [0xff, 0xd8, 0xff])) return PhotoFormat.jpeg;
  if (at(0, const [0x89, 0x50, 0x4e, 0x47])) return PhotoFormat.png;
  if (at(0, 'GIF8'.codeUnits)) return PhotoFormat.gif;
  if (at(0, 'RIFF'.codeUnits) && at(8, 'WEBP'.codeUnits)) {
    return PhotoFormat.webp;
  }
  if (at(0, 'BM'.codeUnits)) return PhotoFormat.bmp;
  if (at(0, const [0x49, 0x49, 42, 0]) || at(0, const [0x4d, 0x4d, 0, 42])) {
    return PhotoFormat.tiff;
  }
  if (at(4, 'ftyp'.codeUnits) && head.length >= 16) {
    // The major brand can be generic, so compatible brands count as well.
    final end = min(head.length, ByteData.sublistView(head).getUint32(0));
    final brands = [
      for (var i = 8; i + 4 <= end; i += 4)
        if (i != 12) String.fromCharCodes(head, i, i + 4),
    ];
    if (brands.any((brand) => brand == 'avif' || brand == 'avis')) {
      return PhotoFormat.avif;
    }
    const heif = {'heic', 'heix', 'heim', 'heis', 'hevc', 'mif1', 'msf1'};
    return brands.any(heif.contains) ? PhotoFormat.heif : null;
  }
  final text = latin1.decode(head).replaceFirst('ï»¿', '');
  return text.trimLeft().startsWith('<') && text.contains('<svg')
      ? PhotoFormat.svg
      : null;
}
