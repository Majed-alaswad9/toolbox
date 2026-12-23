import 'dart:math';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import 'metadata.dart';
import 'watermark.dart';

/// Maximum output edge supported by both native encoders.
const photoEdgeLimit = 4096;

/// Pixels as displayed, after any EXIF rotation.
final class PixelSize extends Equatable {
  const PixelSize(this.width, this.height);
  final int width;
  final int height;

  int get longest => max(width, height);

  /// Keeps the aspect ratio and never enlarges.
  PixelSize within(int edge) => scaled(min(1, edge / longest));

  PixelSize scaled(double factor) => PixelSize(
    max(1, (width * factor).round()),
    max(1, (height * factor).round()),
  );

  @override
  List<Object?> get props => [width, height];
}

/// A region of the photo as displayed, in whole pixels.
final class PixelRect extends Equatable {
  const PixelRect(this.left, this.top, this.width, this.height);
  final int left;
  final int top;
  final int width;
  final int height;

  PixelSize get size => PixelSize(width, height);

  bool fitsIn(PixelSize bounds) =>
      left >= 0 &&
      top >= 0 &&
      width >= 1 &&
      height >= 1 &&
      left + width <= bounds.width &&
      top + height <= bounds.height;

  @override
  List<Object?> get props => [left, top, width, height];
}

enum PhotoFormat {
  jpeg('jpg', 'image/jpeg'),
  png('png', 'image/png'),
  heif('heic', 'image/heic'),
  gif('gif', 'image/gif'),
  webp('webp', 'image/webp'),
  avif('avif', 'image/avif'),
  svg('svg', 'image/svg+xml'),
  bmp('bmp', 'image/bmp'),
  tiff('tiff', 'image/tiff');

  const PhotoFormat(this.extension, this.mimeType);
  final String extension;
  final String mimeType;

  /// Handled by the system codecs on both platforms.
  bool get native => this == jpeg || this == png || this == heif;
  bool get supportsAnimation => this == gif || this == webp || this == avif;

  /// A lower quality makes the file smaller at the same dimensions.
  bool get lossy =>
      this == jpeg || this == heif || this == webp || this == avif;

  /// Flutter cannot show a saved copy of this format on every device.
  bool get needsPreview =>
      this == heif || this == avif || this == svg || this == tiff;
}

/// The picker grants access for this session only. Never persist this path.
final class Photo {
  const Photo({
    required this.path,
    required this.name,
    required this.bytes,
    required this.size,
    required this.format,
    required this.preview,
    this.frames = 1,
    this.canWriteHeic = false,
  });
  final String path;

  /// Null when the platform picker does not reveal the original name.
  final String? name;
  final int bytes;
  final PixelSize size;

  final PhotoFormat format;
  final Uint8List preview;

  /// Animation frames, or pages of a TIFF file.
  final int frames;
  final bool canWriteHeic;
  bool get animated => frames > 1 && format.supportsAnimation;
}

typedef SavedPhoto = ({String name, String path, int bytes});

extension SavedPhotoFiles on SavedPhoto {
  PhotoFormat get format => PhotoFormat.values.firstWhere(
    (format) => name.endsWith('.${format.extension}'),
  );

  String get previewPath => format.needsPreview ? '$path.preview.png' : path;
}

typedef ShareOrigin = ({double x, double y, double width, double height});

/// Clockwise rotation followed by reflection along the displayed axes.
final class PhotoRotation extends Equatable {
  const PhotoRotation([int quarterTurns = 0, int tenths = 0])
    : this.edit(quarterTurns: quarterTurns, tenths: tenths);

  const PhotoRotation.edit({
    this.quarterTurns = 0,
    this.tenths = 0,
    this.flipX = false,
    this.flipY = false,
  }) : assert(quarterTurns >= 0 && quarterTurns < 4),
       assert(tenths >= -450 && tenths <= 450);

  final int quarterTurns;
  final int tenths;
  final bool flipX;
  final bool flipY;

  PhotoRotation copyWith({int? tenths, bool? flipX, bool? flipY}) =>
      PhotoRotation.edit(
        quarterTurns: quarterTurns,
        tenths: tenths ?? this.tenths,
        flipX: flipX ?? this.flipX,
        flipY: flipY ?? this.flipY,
      );

  // Turning the displayed image clockwise also turns its reflection axes.
  PhotoRotation turnRight() => PhotoRotation.edit(
    quarterTurns: (quarterTurns + 1) % 4,
    tenths: tenths,
    flipX: flipY,
    flipY: flipX,
  );

  double get radians => tenths * pi / 1800;
  bool get atDefault => quarterTurns == 0 && tenths == 0 && !flipX && !flipY;

  // A half turn and both reflections cancel each other.
  bool get unchanged =>
      atDefault || (quarterTurns == 2 && tenths == 0 && flipX && flipY);

  PixelSize apply(PixelSize size) =>
      quarterTurns.isOdd ? PixelSize(size.height, size.width) : size;

  /// Project the output frame back onto each source axis. The shorter
  /// axis needs the larger scale to keep all four corners covered.
  double zoom(PixelSize size) {
    if (tenths == 0) return 1;
    final ratio = size.longest / min(size.width, size.height);
    return cos(radians) + ratio * sin(radians).abs();
  }

  @override
  List<Object> get props => [quarterTurns, tenths, flipX, flipY];
}

/// What a tool asks for. [operation] also groups its history.
final class PhotoJob extends Equatable {
  const PhotoJob({
    required this.operation,
    required this.size,
    required this.format,
    required this.quality,
    this.mustShrink = false,
    this.removeBackground = false,
    this.stripMetadata = false,
    this.crop,
    this.rotation,
    this.watermark,
  });
  final String operation;

  /// Of the output. Scales [crop], or the whole photo when there is none.
  final PixelSize size;
  final PhotoFormat format;

  /// Ignored by lossless formats.
  final int quality;

  /// Discard a copy whose file is not smaller than the original's.
  final bool mustShrink;
  final bool removeBackground;

  /// Copies the file without its metadata instead of re-encoding it. [size]
  /// and [format] must match the source and no other edit is allowed.
  final bool stripMetadata;

  /// The part of the source to keep. Null keeps all of it.
  final PixelRect? crop;

  /// Clockwise, after EXIF correction and cropping. [size] is the final size.
  final PhotoRotation? rotation;
  final Watermark? watermark;

  @override
  List<Object?> get props => [
    operation,
    size,
    format,
    quality,
    mustShrink,
    removeBackground,
    stripMetadata,
    crop,
    rotation,
    watermark,
  ];
}

/// Photos chosen at once. [failed] counts files that could not be prepared,
/// for the first of which [failure] gives the reason. [limited] is true when
/// more were chosen than allowed and the rest were released.
typedef PhotoSelection = ({
  List<Photo> photos,
  int failed,
  PhotoFailure? failure,
  bool limited,
});

enum PhotoFailure implements Exception {
  unsupported,
  tooLarge,
  storageFull,
  busy,
  cancelled,
  noReduction,

  /// No usable copy is as small as the user asked for.
  targetSize,
  noSubject,
  noText,
  noCamera,
  read,
  process,
  history,
}

abstract interface class PhotoRepository {
  /// [anyFormat] accepts every [PhotoFormat] instead of only native ones.
  /// [fromCamera] opens the system camera instead of the library.
  Future<Photo?> pick({
    bool recover = false,
    bool fromFiles = false,
    bool fromCamera = false,
    bool anyFormat = false,
  });

  /// Up to [limit] photos, in the order chosen.
  Future<PhotoSelection> pickMany({
    required int limit,
    bool recover = false,
    bool fromFiles = false,
    bool anyFormat = false,
  });

  /// What a copy without metadata would leave out.
  Future<Set<MetadataKind>> metadata(Photo source);

  /// Releases the picker's temporary copy. Never touches the original.
  Future<void> discard(Photo source);
  Future<List<SavedPhoto>> recent(String operation);
  Future<SavedPhoto> process(
    Photo source,
    PhotoJob job, {
    required bool Function() cancelled,
    required void Function(double fraction) saving,
    required void Function() committing,
  });
  Future<void> share(SavedPhoto photo, ShareOrigin origin);

  /// Hands several copies to one share sheet.
  Future<void> shareAll(List<SavedPhoto> photos, ShareOrigin origin);
}
