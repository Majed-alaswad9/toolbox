import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

import '../domain/metadata.dart';
import '../domain/photo.dart';
import 'foreground.dart';
import 'image_codec.dart';
import 'metadata.dart';
import 'raster.dart';
import 'watermark_renderer.dart';

typedef PhotoInfo = ({PixelSize size, PhotoFormat format, int frames});
typedef _Picture = ({PixelSize source, int count, Raster raster});

const _previewEdge = 960;
const _drawingByteLimit = 64 * 1024 * 1024;

/// Below this, artifacts are easy to see and fewer pixels look better.
const _lowestQuality = 40;

/// How much smaller the lowest quality can roughly make a file.
const _qualityGain = 6;

/// Reads and writes every [PhotoFormat].
///
/// System codecs handle JPEG, PNG and HEIC. The engine reads GIF, WebP, BMP
/// and SVG. Dart isolates do the rest. Pixels meet as a [Raster].
@lazySingleton
class PhotoTranscoder {
  PhotoTranscoder(this._native);
  final ImageCodec _native;

  Future<bool> canWriteHeic(Directory scratch) =>
      _native.canWriteHeic(p.join(scratch.path, 'probe'));

  /// Describes the file and writes a bounded still of it to [preview].
  /// Tools that only use system codecs leave [anyFormat] off.
  Future<PhotoInfo> inspect(
    String source, {
    required File preview,
    bool anyFormat = false,
  }) async {
    final format = anyFormat ? await _sniff(source) : null;
    if (format == null || format.native) {
      if (anyFormat && format == null) throw PhotoFailure.unsupported;
      final info = await _native.preview(
        source: source,
        target: preview.path,
        edge: _previewEdge,
      );
      return (size: info.size, format: info.format, frames: 1);
    }
    final picture = await _read(source, format);
    await _write(picture.raster, PhotoFormat.png, preview.path);
    return (size: picture.source, format: format, frames: picture.count);
  }

  /// The photo's upright pixels on white, for reading what it shows. [edge]
  /// bounds the longer side.
  Future<Raster> flatten(
    Photo source, {
    required int edge,
    required Directory scratch,
    required bool Function() cancelled,
  }) async {
    // Drawings have no pixels of their own, so small ones can be enlarged.
    final size = source.format == PhotoFormat.svg
        ? source.size.scaled(edge / source.size.longest)
        : source.size.within(edge);
    if (!source.format.native) {
      final raster = await _load(source, size, scratch, cancelled);
      final rgba = await _onWhite(raster.frames.first.rgba);
      return Raster(size, [(rgba: rgba, duration: Duration.zero)]);
    }
    // JPEG has no transparency and is much faster to write than PNG.
    final still = p.join(scratch.path, 'flat');
    await _native.encode(
      source: source.path,
      target: still,
      size: size,
      format: PhotoFormat.jpeg,
      quality: 95,
    );
    if (cancelled()) throw PhotoFailure.cancelled;
    return (await _read(still, PhotoFormat.jpeg, size: size)).raster;
  }

  static Future<Uint8List> _onWhite(Uint8List rgba) => Isolate.run(() {
    final flat = Uint8List.fromList(rgba);
    for (var i = 0; i < flat.length; i += 4) {
      final alpha = flat[i + 3];
      if (alpha == 255) continue;
      for (var c = i; c < i + 3; c++) {
        flat[c] = (flat[c] * alpha + 255 * (255 - alpha)) ~/ 255;
      }
      flat[i + 3] = 255;
    }
    return flat;
  });

  /// What a copy without metadata would leave out.
  Future<Set<MetadataKind>> metadata(Photo source) =>
      _scan(source.path, source.format);

  /// Writes [output]. Returns a still decoded from the written pixels when the
  /// app cannot display that format itself, which also proves it is readable.
  Future<File?> encode(
    Photo source,
    PhotoJob job, {
    required Directory scratch,
    required File output,
    required bool Function() cancelled,
  }) async {
    if (job.stripMetadata) return _strip(source, job, scratch, output);
    if (job.removeBackground) {
      if (!source.format.native ||
          job.format != PhotoFormat.png ||
          job.watermark != null ||
          job.rotation != null ||
          job.crop != null) {
        throw PhotoFailure.unsupported;
      }
      final mask = await _segment(source.preview, cancelled);
      if (cancelled()) throw PhotoFailure.cancelled;
      final raster = await _load(source, job.size, scratch, cancelled);
      await _saveCutout(raster, mask, output.path);
      return null;
    }
    if (job.watermark != null && (job.rotation != null || job.crop != null)) {
      throw PhotoFailure.unsupported;
    }
    if ((job.rotation != null || job.watermark != null) &&
        (!source.format.native || !job.format.native)) {
      throw PhotoFailure.unsupported;
    }
    // Only the system codecs can crop.
    if (job.crop != null && !source.format.native) {
      throw PhotoFailure.unsupported;
    }
    var written = output;
    if (job.format == PhotoFormat.svg) {
      // Embedding a photo as PNG would multiply its size for no visible gain.
      final photo =
          source.format == PhotoFormat.jpeg ||
          source.format == PhotoFormat.heif;
      final kind = photo ? PhotoFormat.jpeg : PhotoFormat.png;
      final picture = File(p.join(scratch.path, 'embedded'));
      await _still(source, job, kind, picture.path, scratch, cancelled);
      await writeSvg(picture, kind, job.size, output.path);
      // A large embedded picture can exceed the limit for opening drawings.
      written = picture;
    } else if (job.format.native) {
      await _still(source, job, job.format, output.path, scratch, cancelled);
    } else {
      final raster = await _load(
        source,
        job.size,
        scratch,
        cancelled,
        animated: source.animated && job.format.supportsAnimation,
        crop: job.crop,
      );
      await _write(raster, job.format, output.path);
    }
    if (!job.format.needsPreview || cancelled()) return null;
    final preview = File(p.join(scratch.path, 'output-preview'));
    try {
      await inspect(written.path, preview: preview, anyFormat: true);
    } on PhotoFailure {
      throw PhotoFailure.process;
    }
    return preview;
  }

  /// Encodes a [job] without edits so that the file has at most [maxBytes].
  /// Lowers the quality first, where the format has one, and then the
  /// dimensions. Returns the dimensions it ended with.
  Future<PixelSize> encodeWithin(
    Photo source,
    PhotoJob job,
    int maxBytes, {
    required Directory scratch,
    required File output,
    required bool Function() cancelled,
  }) async {
    final format = job.format;
    if (format == PhotoFormat.svg ||
        job.stripMetadata ||
        job.removeBackground ||
        job.crop != null ||
        job.rotation != null ||
        job.watermark != null) {
      throw PhotoFailure.unsupported;
    }
    var size = job.size;
    for (var round = 0; round < 8; round++) {
      // The codecs never overwrite, so each round has a folder of its own.
      final folder = await Directory(p.join(scratch.path, 'fit-$round'))
          .create();
      final raster = source.format.native && format.native
          ? null
          : await _load(
              source,
              size,
              folder,
              cancelled,
              animated: source.animated && format.supportsAnimation,
            );
      var path = source.path;
      if (raster != null && format.native) {
        path = p.join(folder.path, 'pixels');
        await _write(raster, PhotoFormat.png, path);
      }
      var tries = 0;
      Future<({File file, int bytes})> attempt([int? quality]) async {
        if (cancelled()) throw PhotoFailure.cancelled;
        final file = File(p.join(folder.path, 'try-${tries++}'));
        if (format.native) {
          await _native.encode(
            source: path,
            target: file.path,
            size: size,
            format: format,
            quality: quality ?? job.quality,
          );
        } else {
          await _write(raster!, format, file.path, quality: quality);
        }
        return (file: file, bytes: await file.length());
      }

      var best = await attempt();
      var expected = maxBytes.toDouble();
      if (best.bytes > maxBytes && format.lossy) {
        if (best.bytes > maxBytes * _qualityGain * 2) {
          // Far too large at any quality. Skip slow encodings that can't fit.
          expected *= _qualityGain;
        } else {
          best = await attempt(_lowestQuality);
          var (low, high) = (_lowestQuality, job.quality);
          while (best.bytes <= maxBytes * .92 && high - low > 4) {
            final middle = (low + high) ~/ 2;
            final next = await attempt(middle);
            if (next.bytes <= maxBytes) {
              (best, low) = (next, middle);
            } else {
              high = middle;
            }
          }
        }
      }
      if (best.bytes <= maxBytes) {
        await best.file.rename(output.path);
        await folder.delete(recursive: true);
        return size;
      }
      await folder.delete(recursive: true);
      // The file shrinks with the area, or a little less.
      final factor = sqrt(expected / best.bytes) * .95;
      size = size.scaled(factor.clamp(.1, .9));
      if (size.longest < 16) break;
    }
    throw PhotoFailure.targetSize;
  }

  /// Copies [source] without metadata, then proves the copy opens with the
  /// same dimensions and frames and has nothing left to remove.
  Future<File?> _strip(
    Photo source,
    PhotoJob job,
    Directory scratch,
    File output,
  ) async {
    if (job.format != source.format ||
        job.size != source.size ||
        job.removeBackground ||
        job.crop != null ||
        job.rotation != null ||
        job.watermark != null) {
      throw PhotoFailure.unsupported;
    }
    await _stripFile(source.path, output.path, source.format);
    final preview = File(p.join(scratch.path, 'output-preview'));
    final PhotoInfo copy;
    try {
      copy = await inspect(output.path, preview: preview, anyFormat: true);
    } on PhotoFailure {
      throw PhotoFailure.process;
    }
    if (copy.size != source.size ||
        copy.format != source.format ||
        copy.frames != source.frames ||
        (await _scan(output.path, source.format)).isNotEmpty) {
      throw PhotoFailure.process;
    }
    return source.format.needsPreview ? preview : null;
  }

  static Future<Set<MetadataKind>> _scan(String path, PhotoFormat format) =>
      Isolate.run(() => scanMetadata(path, format));

  static Future<void> _stripFile(
    String path,
    String target,
    PhotoFormat format,
  ) => Isolate.run(() {
    stripMetadata(path, target, format);
  });

  Future<Float32List> _segment(
    Uint8List preview,
    bool Function() cancelled,
  ) async {
    final codec = await ui.instantiateImageCodec(
      preview,
      targetWidth: modelEdge,
      targetHeight: modelEdge,
    );
    final Uint8List rgba;
    try {
      final frame = await codec.getNextFrame();
      rgba = await _pixels(frame.image, const PixelSize(modelEdge, modelEdge));
    } finally {
      codec.dispose();
    }
    final input = await Isolate.run(() => modelInput(rgba));
    if (cancelled()) throw PhotoFailure.cancelled;
    final result = await _native.segment(input);
    return Isolate.run(() {
      // Channel buffers may be read-only.
      final mask = Float32List.fromList(result);
      normalizeMask(mask);
      return mask;
    });
  }

  static Future<void> _saveCutout(
    Raster raster,
    Float32List mask,
    String path,
  ) => Isolate.run(() => saveCutout(raster, mask, path));

  /// Writes a JPEG, PNG or HEIC, using the system codec directly if it can
  /// also read the source.
  Future<void> _still(
    Photo source,
    PhotoJob job,
    PhotoFormat format,
    String target,
    Directory scratch,
    bool Function() cancelled,
  ) async {
    var path = source.path;
    if (!source.format.native) {
      final raster = await _load(source, job.size, scratch, cancelled);
      final png = format == PhotoFormat.png;
      path = png ? target : p.join(scratch.path, 'still');
      await _write(raster, PhotoFormat.png, path);
      if (png) return;
      if (cancelled()) throw PhotoFailure.cancelled;
    }
    final stamp = job.watermark == null
        ? null
        : await prepareStamp(job.watermark!, job.size, scratch);
    if (cancelled()) throw PhotoFailure.cancelled;
    await _native.encode(
      stamp: stamp,
      source: path,
      target: target,
      size: job.size,
      format: format,
      quality: job.quality,
      rotation: job.rotation,
      crop: job.crop,
    );
  }

  Future<Raster> _load(
    Photo source,
    PixelSize size,
    Directory scratch,
    bool Function() cancelled, {
    bool animated = false,
    PixelRect? crop,
  }) async {
    var (path, format) = (source.path, source.format);
    if (format.native) {
      // The system codec applies rotation and color profiles.
      path = p.join(scratch.path, 'decoded');
      await _native.encode(
        source: source.path,
        target: path,
        size: size,
        format: PhotoFormat.png,
        quality: 100,
        crop: crop,
      );
      format = PhotoFormat.png;
    }
    final picture = await _read(
      path,
      format,
      size: size,
      animated: animated,
      cancelled: cancelled,
    );
    if (cancelled()) throw PhotoFailure.cancelled;
    return picture.raster;
  }

  /// Without a [size], the result is bounded for use as a preview.
  Future<_Picture> _read(
    String path,
    PhotoFormat format, {
    PixelSize? size,
    bool animated = false,
    bool Function()? cancelled,
  }) => switch (format) {
    PhotoFormat.svg => _readDrawing(path, size),
    PhotoFormat.avif ||
    PhotoFormat.tiff => _readInIsolate(path, format, size, animated),
    _ => _readWithEngine(path, size, animated, cancelled ?? () => false),
  };

  // Static helpers keep callbacks and services out of the isolate's message.
  static Future<_Picture> _readInIsolate(
    String path,
    PhotoFormat format,
    PixelSize? size,
    bool animated,
  ) => Isolate.run(
    () => readRaster(
      path,
      format,
      edge: _previewEdge,
      size: size,
      animated: animated,
    ),
  );

  static Future<void> _write(
    Raster raster,
    PhotoFormat format,
    String path, {
    int? quality,
  }) => Isolate.run(() => writeRaster(raster, format, path, quality: quality));

  static Future<PhotoFormat?> _sniff(String path) async {
    final file = await File(path).open();
    try {
      return sniffFormat(await file.read(4096));
    } finally {
      await file.close();
    }
  }

  static Future<_Picture> _readWithEngine(
    String path,
    PixelSize? size,
    bool animated,
    bool Function() cancelled,
  ) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      buffer = await ui.ImmutableBuffer.fromFilePath(path);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final source = PixelSize(descriptor.width, descriptor.height);
      checkSourceSize(source.width, source.height);
      final target = size ?? source.within(_previewEdge);
      codec = await descriptor.instantiateCodec(
        targetWidth: target.width,
        targetHeight: target.height,
      );
      final frames = <RasterFrame>[];
      for (var i = 0; i < (animated ? codec.frameCount : 1); i++) {
        if (cancelled()) throw PhotoFailure.cancelled;
        final frame = await codec.getNextFrame();
        frames.add((
          rgba: await _pixels(frame.image, target),
          duration: _frameTime(frame.duration),
        ));
      }
      return (
        source: source,
        count: codec.frameCount,
        raster: Raster(target, frames, repeats: codec.repetitionCount),
      );
    } on PhotoFailure {
      rethrow;
    } on FileSystemException {
      rethrow;
    } on Exception {
      throw PhotoFailure.unsupported;
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  /// Browsers show frames without a usable delay for 100 ms.
  static Duration _frameTime(Duration duration) => duration.inMilliseconds <= 10
      ? const Duration(milliseconds: 100)
      : duration;

  /// Takes ownership of [image]. Animated files ignore the codec's own target.
  static Future<Uint8List> _pixels(ui.Image image, PixelSize size) async {
    if (image.width != size.width || image.height != size.height) {
      final source = image;
      try {
        image = await _draw(size, (canvas, bounds) {
          canvas.drawImageRect(
            source,
            ui.Rect.fromLTWH(
              0,
              0,
              source.width.toDouble(),
              source.height.toDouble(),
            ),
            bounds,
            ui.Paint()..filterQuality = ui.FilterQuality.medium,
          );
        });
      } finally {
        source.dispose();
      }
    }
    try {
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      if (data == null) throw PhotoFailure.process;
      return Uint8List.sublistView(data);
    } finally {
      image.dispose();
    }
  }

  static Future<ui.Image> _draw(
    PixelSize size,
    void Function(ui.Canvas canvas, ui.Rect bounds) paint,
  ) async {
    final recorder = ui.PictureRecorder();
    final bounds = ui.Rect.fromLTWH(
      0,
      0,
      size.width.toDouble(),
      size.height.toDouble(),
    );
    paint(ui.Canvas(recorder, bounds), bounds);
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(size.width, size.height);
    } finally {
      picture.dispose();
    }
  }

  /// Only embedded images are drawn. The renderer never follows links.
  static Future<_Picture> _readDrawing(String path, PixelSize? size) async {
    final file = File(path);
    if (await file.length() > _drawingByteLimit) throw PhotoFailure.tooLarge;
    final text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
    final PictureInfo drawing;
    try {
      drawing = await vg.loadPicture(SvgStringLoader(text), null);
    } catch (_) {
      throw PhotoFailure.unsupported;
    }
    try {
      final ui.Size(:width, :height) = drawing.size;
      if (!(width > 0 && height > 0 && width.isFinite && height.isFinite)) {
        throw PhotoFailure.unsupported;
      }
      // Small icons stay sharp in the preview, because they are redrawn.
      final source = PixelSize(
        width.ceil().clamp(1, 1 << 20),
        height.ceil().clamp(1, 1 << 20),
      );
      final target = size ?? source.scaled(_previewEdge / source.longest);
      final image = await _draw(target, (canvas, bounds) {
        canvas
          ..scale(bounds.width / width, bounds.height / height)
          ..drawPicture(drawing.picture);
      });
      return (
        source: source,
        count: 1,
        raster: Raster(target, [
          (rgba: await _pixels(image, target), duration: Duration.zero),
        ]),
      );
    } finally {
      drawing.picture.dispose();
    }
  }
}
