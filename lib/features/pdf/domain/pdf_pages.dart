import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import '../../images/domain/photo.dart';
import 'pdf.dart';

/// Groups this tool's images in history.
const pdfPagesOperation = 'pdf.pages';

/// The most pages saved in one run.
const pdfPageLimit = 50;

/// Long edge of a page thumbnail, in pixels.
const pdfThumbnailEdge = 240;

enum PdfImageFormat {
  jpeg(PhotoFormat.jpeg),
  png(PhotoFormat.png);

  const PdfImageFormat(this.photo);
  final PhotoFormat photo;

  /// JPEG quality. PNG ignores it.
  static const quality = 90;
}

enum PdfResolution {
  screen(72),
  standard(150),
  high(300);

  const PdfResolution(this.dpi);
  final int dpi;
}

final class PdfPagesOptions extends Equatable {
  const PdfPagesOptions({
    this.format = PdfImageFormat.jpeg,
    this.resolution = PdfResolution.standard,
  });
  final PdfImageFormat format;
  final PdfResolution resolution;

  PdfPagesOptions copyWith({
    PdfImageFormat? format,
    PdfResolution? resolution,
  }) => PdfPagesOptions(
    format: format ?? this.format,
    resolution: resolution ?? this.resolution,
  );

  /// A page at [resolution], within the codecs' 4,096 px.
  PixelSize pixels(PdfSize page) => pagePixels(page, resolution.dpi / 72);

  @override
  List<Object?> get props => [format, resolution];
}

/// [page] in points scaled by [scale], at least one pixel and within
/// [photoEdgeLimit].
PixelSize pagePixels(PdfSize page, double scale) => PixelSize(
  (page.width * scale).round().clamp(1, 1 << 20),
  (page.height * scale).round().clamp(1, 1 << 20),
).within(photoEdgeLimit);

/// A thumbnail [pdfThumbnailEdge] pixels on its long edge.
PixelSize thumbnailPixels(PdfSize page) {
  final longest = page.width > page.height ? page.width : page.height;
  return pagePixels(page, pdfThumbnailEdge / longest);
}

/// A PDF chosen for this session. Never persist [path].
final class PdfFile extends Equatable {
  const PdfFile({
    required this.path,
    required this.name,
    required this.bytes,
    required this.pages,
  });
  final String path;
  final String name;
  final int bytes;

  /// Each page's displayed size in points, after its own rotation.
  final List<PdfSize> pages;

  @override
  List<Object?> get props => [path, name, bytes, pages];
}

enum PdfPagesFailure implements Exception {
  /// Protected with a password.
  locked,

  /// Not a PDF, or damaged.
  unsupported,
  empty,
  read,
  tooLarge,
  storageFull,
  busy,
  cancelled,

  /// A page could not be drawn or saved.
  render,
  history,
}

abstract interface class PdfPagesRepository {
  /// Opens a PDF from the system file picker. Null when nothing was chosen.
  Future<PdfFile?> pick();

  /// Releases the picker's copy. Never touches the original.
  Future<void> discard(PdfFile file);

  /// A PNG of [page], counted from zero, for the page grid.
  Future<Uint8List> thumbnail(PdfFile file, int page);

  /// Saves one image of each of [pages], in order, reporting each copy to
  /// [saved] as soon as it is stored. Stops at the first failure.
  Future<void> render(
    PdfFile file,
    List<int> pages,
    PdfPagesOptions options, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function(SavedPhoto copy) saved,
  });
}
