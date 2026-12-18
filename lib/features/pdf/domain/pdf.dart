import 'dart:math';

import 'package:equatable/equatable.dart';

import '../../images/domain/photo.dart';

/// Groups this tool's copies in history.
const imagesToPdfOperation = 'pdf.images';

enum PdfPageSize {
  /// Each page is the photo's own size, one pixel to a point.
  fit(null),
  a4((width: 595.28, height: 841.89)),
  letter((width: 612, height: 792));

  const PdfPageSize(this.paper);

  /// Portrait size in points, a seventy-second of an inch.
  final PdfSize? paper;
}

/// How each photo is stored. The long edge is capped and the photo saved as
/// JPEG at [jpeg] quality.
enum PdfQuality {
  high(photoEdgeLimit, 90),
  balanced(2480, 80),
  small(1600, 70);

  const PdfQuality(this.edge, this.jpeg);
  final int edge;
  final int jpeg;
}

typedef PdfSize = ({double width, double height});

/// Where one photo goes on its page, in points from the bottom left.
final class PdfPlacement extends Equatable {
  const PdfPlacement({
    required this.page,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });
  final PdfSize page;
  final double x;
  final double y;
  final double width;
  final double height;

  @override
  List<Object?> get props => [page, x, y, width, height];
}

final class PdfOptions extends Equatable {
  const PdfOptions({
    this.pageSize = PdfPageSize.a4,
    this.margin = true,
    this.quality = PdfQuality.balanced,
  });
  final PdfPageSize pageSize;

  /// A white border around each photo on paper. Fitted pages have none.
  final bool margin;
  final PdfQuality quality;

  /// 10 mm on every side.
  static const marginPoints = 28.35;

  /// PDF readers refuse pages outside these bounds.
  static const minPage = 3.0, maxPage = 14400.0;

  PdfOptions copyWith({
    PdfPageSize? pageSize,
    bool? margin,
    PdfQuality? quality,
  }) => PdfOptions(
    pageSize: pageSize ?? this.pageSize,
    margin: margin ?? this.margin,
    quality: quality ?? this.quality,
  );

  /// Saves [photo] upright as JPEG, never larger than it is.
  PhotoJob jobFor(Photo photo) => PhotoJob(
    operation: imagesToPdfOperation,
    size: photo.size.within(quality.edge),
    format: PhotoFormat.jpeg,
    quality: quality.jpeg,
  );

  /// Paper turns to match the photo. The photo keeps its proportions and is
  /// centered, scaled to fill the printable area.
  PdfPlacement place(PixelSize photo) {
    final (w, h) = (photo.width.toDouble(), photo.height.toDouble());
    final PdfSize page;
    final double inset;
    if (pageSize.paper case final paper?) {
      final landscape = w > h;
      page = (
        width: landscape ? paper.height : paper.width,
        height: landscape ? paper.width : paper.height,
      );
      inset = margin ? marginPoints : 0;
    } else {
      final grow = max(1.0, minPage / min(w, h));
      final shrink = min(1.0, maxPage / (max(w, h) * grow));
      page = (
        width: max(minPage, w * grow * shrink),
        height: max(minPage, h * grow * shrink),
      );
      inset = 0;
    }
    final (areaWidth, areaHeight) = (
      page.width - 2 * inset,
      page.height - 2 * inset,
    );
    final scale = min(areaWidth / w, areaHeight / h);
    final (width, height) = (w * scale, h * scale);
    return PdfPlacement(
      page: page,
      x: (page.width - width) / 2,
      y: (page.height - height) / 2,
      width: width,
      height: height,
    );
  }

  @override
  List<Object?> get props => [pageSize, margin, quality];
}

typedef SavedPdf = ({String name, String path, int bytes});

/// The photo at [page], counted from zero, could not be added.
final class PdfPageFailure extends Equatable implements Exception {
  const PdfPageFailure(this.page, this.reason);
  final int page;
  final PhotoFailure reason;

  @override
  List<Object?> get props => [page, reason];
}

abstract interface class PdfRepository {
  /// One page per photo, in order. Throws [PdfPageFailure] for a photo that
  /// cannot be added, or a [PhotoFailure] for the whole document.
  Future<({SavedPdf pdf, int pages})> create(
    List<Photo> photos,
    PdfOptions options, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  });
  Future<List<SavedPdf>> recent();
  Future<void> share(SavedPdf pdf, ShareOrigin origin);
}
