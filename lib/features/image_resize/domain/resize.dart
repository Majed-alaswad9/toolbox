import 'package:equatable/equatable.dart';

import '../../images/domain/photo.dart';

const resizeOperation = 'image.resize';

/// Bounds the memory used while drawing the copy.
const resizeLimit = photoEdgeLimit;
const resizePresets = [25, 50, 75];

enum SizeField { width, height }

/// Either a usable size, or the field that holds an unusable value.
final class ResizeTarget extends Equatable {
  const ResizeTarget(PixelSize this.size) : invalid = null;
  const ResizeTarget.invalid(SizeField this.invalid) : size = null;
  final PixelSize? size;
  final SizeField? invalid;

  @override
  List<Object?> get props => [size, invalid];
}

/// The largest copy allowed. Enlarging cannot add detail, so it is not offered.
PixelSize largestCopy(PixelSize source) => source.within(resizeLimit);

/// Null when the preset would exceed the limit.
PixelSize? presetSize(PixelSize source, int percent) {
  final size = source.scaled(percent / 100);
  return size.longest > resizeLimit ? null : size;
}

ResizeTarget defaultTarget(PixelSize source) => ResizeTarget(
  presetSize(source, 50) ?? presetSize(source, 25) ?? largestCopy(source),
);

/// Derives the other side from the one entered, keeping the aspect ratio.
ResizeTarget targetFrom(PixelSize source, SizeField field, String text) {
  final limit = largestCopy(source);
  final value = int.tryParse(text) ?? 0;
  int other(int length, int against, int most) =>
      (value * length / against).round().clamp(1, most);
  return switch (field) {
    SizeField.width when value >= 1 && value <= limit.width => ResizeTarget(
      PixelSize(value, other(source.height, source.width, limit.height)),
    ),
    SizeField.height when value >= 1 && value <= limit.height => ResizeTarget(
      PixelSize(other(source.width, source.height, limit.width), value),
    ),
    _ => ResizeTarget.invalid(field),
  };
}

PhotoJob resizeJob(Photo source, PixelSize size) => PhotoJob(
  operation: resizeOperation,
  size: size,
  format: source.format == PhotoFormat.png ? PhotoFormat.png : PhotoFormat.jpeg,
  quality: 92,
);

/// Longest sides offered for batches, common for sharing and the web.
const resizeEdges = [1080, 1600, 2048];

/// Scales every photo of a batch in the same way: by a percentage, or so
/// that the longest side is at most [edge].
final class ResizeRule extends Equatable {
  const ResizeRule.percent(int this.percent) : edge = null;
  const ResizeRule.edge(int this.edge) : percent = null;
  final int? percent;
  final int? edge;

  /// Null when the photo is already this small.
  PixelSize? sizeFor(PixelSize source) {
    final size = switch (percent) {
      final percent? => source.scaled(percent / 100),
      null => source.within(edge!),
    }.within(resizeLimit);
    return size == source ? null : size;
  }

  @override
  List<Object?> get props => [percent, edge];
}
