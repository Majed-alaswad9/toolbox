import 'package:equatable/equatable.dart';

import '../../images/domain/photo.dart';
import 'pdf.dart';

/// Groups compressed documents in history.
const pdfCompressOperation = 'pdf.compress';

/// The largest PDF that can be compressed. The file is read whole, so this
/// bounds memory.
const pdfCompressFileBytes = 100 * 1024 * 1024;

/// How far pictures may go. Text, fonts and drawings never lose anything.
enum PdfCompressLevel {
  /// Streams are packed tighter and unused data is dropped. Pictures keep
  /// every pixel.
  lossless(null, null),

  /// Pictures are kept up to 150 DPI where they appear and saved as JPEG.
  balanced(150, 75),

  /// Pictures are kept up to 96 DPI with stronger JPEG compression.
  strong(96, 60);

  const PdfCompressLevel(this.dpi, this.jpeg);

  /// The most pixels per inch a picture keeps where it is drawn, or null to
  /// keep every picture as it is.
  final int? dpi;
  final int? jpeg;

  bool get lossy => dpi != null;
}

/// What a PDF is made of, measured by the bytes each part takes in the file.
final class PdfContent extends Equatable {
  const PdfContent({
    required this.pages,
    required this.bytes,
    required this.imageBytes,
    required this.fontBytes,
    required this.images,
    required this.sharpImages,
    required this.signed,
  });
  final int pages;
  final int bytes;
  final int imageBytes;
  final int fontBytes;

  /// Pictures drawn on the pages, without the masks that shape them.
  final int images;

  /// Pictures drawn sharper than [PdfCompressLevel.balanced] keeps them.
  final int sharpImages;

  /// A digital signature would no longer match a rewritten file.
  final bool signed;

  /// Text, drawings, page structure and anything else.
  int get otherBytes =>
      bytes - imageBytes - fontBytes < 0 ? 0 : bytes - imageBytes - fontBytes;

  double share(int part) => bytes == 0 ? 0 : part / bytes;

  /// Pictures are worth reducing once they are a fifth of the file.
  PdfCompressLevel get recommended => images > 0 && imageBytes * 5 >= bytes
      ? PdfCompressLevel.balanced
      : PdfCompressLevel.lossless;

  @override
  List<Object?> get props => [
    pages,
    bytes,
    imageBytes,
    fontBytes,
    images,
    sharpImages,
    signed,
  ];
}

/// A PDF chosen for this session. Never persist [path].
final class PdfCompressFile extends Equatable {
  const PdfCompressFile({
    required this.path,
    required this.name,
    required this.content,
  });
  final String path;
  final String name;
  final PdfContent content;
  int get bytes => content.bytes;

  @override
  List<Object?> get props => [path, name, content];
}

enum PdfCompressFailure implements Exception {
  /// Encrypted, with or without a password.
  locked,

  /// Not a PDF, or too damaged to find its pages.
  unsupported,
  empty,

  /// Larger than [pdfCompressFileBytes].
  tooBig,
  tooLarge,
  read,
  storageFull,
  busy,
  cancelled,

  /// The copy would not be smaller than the original, so it is not saved.
  notSmaller,
  compress,
  history,
}

abstract interface class PdfCompressRepository {
  /// Opens one PDF from the system file picker and measures its content.
  /// Returns null when the picker is cancelled. A file that cannot be
  /// compressed is released before the failure is thrown.
  Future<PdfCompressFile?> pick();

  /// Releases the picker's copy. Never touches the original.
  Future<void> discard(PdfCompressFile file);

  /// Saves a smaller copy of [file]. Throws [PdfCompressFailure.notSmaller]
  /// and saves nothing when the copy is not smaller.
  Future<({SavedPdf pdf, int pages})> compress(
    PdfCompressFile file,
    PdfCompressLevel level, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  });

  Future<List<SavedPdf>> recent();

  Future<void> share(SavedPdf pdf, ShareOrigin origin);
}
