import 'dart:math';
import 'dart:ui' show Offset, Rect, Size;

import 'package:equatable/equatable.dart';

import '../../images/domain/photo.dart';

const cropOperation = 'image.crop';
const cropQuality = 92;

enum CropAspect {
  free(0, 0),
  original(0, 0),
  square(1, 1),
  landscape(4, 3),
  portrait(3, 4),
  wide(16, 9),
  tall(9, 16);

  const CropAspect(this.across, this.down);
  final int across;
  final int down;

  /// Width divided by height, or null when the frame can take any shape.
  double? ratioFor(PixelSize photo) => switch (this) {
    free => null,
    original => photo.width / photo.height,
    _ => across / down,
  };
}

/// Grabbed while dragging the frame. Edges move one side. Corners move two.
enum CropHandle {
  topLeft,
  top,
  topRight,
  right,
  bottomRight,
  bottom,
  bottomLeft,
  left,
  move;

  bool get corner => switch (this) {
    topLeft || topRight || bottomRight || bottomLeft => true,
    _ => false,
  };

  bool get movesLeft => this == topLeft || this == left || this == bottomLeft;
  bool get movesRight =>
      this == topRight || this == right || this == bottomRight;
  bool get movesTop => this == topLeft || this == top || this == topRight;
  bool get movesBottom =>
      this == bottomLeft || this == bottom || this == bottomRight;
}

/// The chosen shape and the frame, in displayed source pixels.
final class CropSettings extends Equatable {
  const CropSettings(this.aspect, this.frame);
  final CropAspect aspect;
  final Rect frame;

  @override
  List<Object?> get props => [aspect, frame];
}

/// The frame cannot shrink below this, so it stays easy to grab.
double minCropSide(PixelSize photo) =>
    max(1, min(photo.width, photo.height) / 20);

/// The largest centered frame of [ratio], or the whole photo.
Rect fittedFrame(PixelSize photo, double? ratio) {
  final width = photo.width.toDouble(), height = photo.height.toDouble();
  if (ratio == null) return Rect.fromLTWH(0, 0, width, height);
  final across = min(width, height * ratio);
  final down = across / ratio;
  return Rect.fromLTWH((width - across) / 2, (height - down) / 2, across, down);
}

CropSettings cropFor(PixelSize photo, CropAspect aspect) =>
    CropSettings(aspect, fittedFrame(photo, aspect.ratioFor(photo)));

/// Where [start] ends up when [handle] is dragged by [delta] source pixels.
/// The frame stays inside [photo], keeps [ratio] and never turns inside out.
Rect dragFrame(
  Rect start,
  CropHandle handle,
  Offset delta, {
  required PixelSize photo,
  double? ratio,
}) {
  final bounds = Size(photo.width.toDouble(), photo.height.toDouble());
  final least = minCropSide(photo);
  if (handle == CropHandle.move) {
    final dx = delta.dx.clamp(-start.left, bounds.width - start.right);
    final dy = delta.dy.clamp(-start.top, bounds.height - start.bottom);
    return start.shift(Offset(dx, dy));
  }
  if (ratio == null) {
    var Rect(:left, :top, :right, :bottom) = start;
    if (handle.movesLeft) {
      left = (left + delta.dx).clamp(0, right - least);
    }
    if (handle.movesRight) {
      right = (right + delta.dx).clamp(left + least, bounds.width);
    }
    if (handle.movesTop) {
      top = (top + delta.dy).clamp(0, bottom - least);
    }
    if (handle.movesBottom) {
      bottom = (bottom + delta.dy).clamp(top + least, bounds.height);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }
  // A fixed shape is only resized from its corners, around the opposite one.
  if (!handle.corner) return start;
  final anchorX = handle.movesLeft ? start.right : start.left;
  final anchorY = handle.movesTop ? start.bottom : start.top;
  final across = (handle.movesLeft ? -delta.dx : delta.dx) + start.width;
  final down = (handle.movesTop ? -delta.dy : delta.dy) + start.height;
  // Follow whichever side the finger stretched more.
  var width = across / start.width >= down / start.height
      ? across
      : down * ratio;
  final room = min(
    handle.movesLeft ? anchorX : bounds.width - anchorX,
    (handle.movesTop ? anchorY : bounds.height - anchorY) * ratio,
  );
  width = width.clamp(min(room, max(least, least * ratio)), room);
  final height = width / ratio;
  return Rect.fromLTWH(
    handle.movesLeft ? anchorX - width : anchorX,
    handle.movesTop ? anchorY - height : anchorY,
    width,
    height,
  );
}

/// Whole pixels inside the photo. A fixed ratio is kept as exactly as
/// rounding allows.
PixelRect cropRegion(Rect frame, PixelSize photo, double? ratio) {
  var width = frame.width.round().clamp(1, photo.width);
  var height = frame.height.round().clamp(1, photo.height);
  if (ratio != null) {
    height = (width / ratio).round().clamp(1, photo.height);
    width = (height * ratio).round().clamp(1, photo.width);
  }
  return PixelRect(
    frame.left.round().clamp(0, photo.width - width),
    frame.top.round().clamp(0, photo.height - height),
    width,
    height,
  );
}

/// The saved copy keeps the cropped pixels, within the encoders' limit.
PixelSize cropOutput(PixelRect region) => region.size.within(photoEdgeLimit);

PhotoJob cropJob(Photo source, CropSettings settings) {
  final region = cropRegion(
    settings.frame,
    source.size,
    settings.aspect.ratioFor(source.size),
  );
  return PhotoJob(
    operation: cropOperation,
    size: cropOutput(region),
    format: source.format == PhotoFormat.png
        ? PhotoFormat.png
        : PhotoFormat.jpeg,
    quality: cropQuality,
    crop: region,
  );
}
