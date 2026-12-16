import 'dart:math';

import '../../images/domain/photo.dart';

const convertOperation = 'image.convert';

/// Applies to JPEG and HEIC. The other encoders have one fixed setting.
const conversionQuality = 92;

/// Drawings have no pixels of their own, so small icons are not kept tiny.
const _drawingEdge = 1024;

/// All frames are in memory while an animation is encoded.
const _animationPixels = 40 * 1000 * 1000;

bool keepsAnimation(Photo source, PhotoFormat target) =>
    source.animated && target.supportsAnimation;

PixelSize conversionSize(Photo source, PhotoFormat target) {
  final size = source.size;
  if (source.format == PhotoFormat.svg) {
    return size.scaled(
      size.longest.clamp(_drawingEdge, photoEdgeLimit) / size.longest,
    );
  }
  final still = size.within(photoEdgeLimit);
  if (!keepsAnimation(source, target)) return still;
  final pixels = still.width * still.height * source.frames;
  return still.scaled(min(1, sqrt(_animationPixels / pixels)));
}

/// Every other format this device can write.
List<PhotoFormat> conversionTargets(Photo source) => [
  for (final format in PhotoFormat.values)
    if (format != source.format &&
        (format != PhotoFormat.heif || source.canWriteHeic))
      format,
];

/// Keeps the user's [current] choice unless it is unavailable or would drop
/// an animation without the user asking for it.
PhotoFormat suggestedTarget(Photo source, PhotoFormat current) {
  final targets = conversionTargets(source);
  final suitable = source.animated
      ? targets.where((format) => format.supportsAnimation)
      : targets;
  return suitable.contains(current) ? current : suitable.first;
}

PhotoJob? conversionJob(Photo source, PhotoFormat target) {
  if (!conversionTargets(source).contains(target)) return null;
  return PhotoJob(
    operation: convertOperation,
    size: conversionSize(source, target),
    format: target,
    quality: conversionQuality,
  );
}
