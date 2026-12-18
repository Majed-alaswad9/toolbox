import 'package:equatable/equatable.dart';

import '../../images/domain/photo.dart';
import 'pdf.dart';

/// Groups merged documents in history.
const pdfMergeOperation = 'pdf.merge';

/// The most PDFs in one merge.
const pdfMergeLimit = 20;

/// The largest PDF that can be merged. Each file is read whole, one at a
/// time, so this bounds memory.
const pdfMergeFileBytes = 100 * 1024 * 1024;

/// A PDF chosen for this session. Never persist [path].
final class PdfDocumentFile extends Equatable {
  const PdfDocumentFile({
    required this.path,
    required this.name,
    required this.bytes,
    required this.pages,
  });
  final String path;
  final String name;
  final int bytes;
  final int pages;

  @override
  List<Object?> get props => [path, name, bytes, pages];
}

enum PdfMergeFailure implements Exception {
  /// Encrypted, with or without a password.
  locked,

  /// Not a PDF, or too damaged to find its pages.
  unsupported,
  empty,

  /// Larger than [pdfMergeFileBytes].
  tooBig,
  tooLarge,
  read,
  storageFull,
  busy,
  cancelled,
  merge,
  history,
}

/// The file at [index] stopped the merge.
final class PdfFileFailure extends Equatable implements Exception {
  const PdfFileFailure(this.index, this.reason);
  final int index;
  final PdfMergeFailure reason;

  @override
  List<Object?> get props => [index, reason];
}

typedef PdfFileSelection = ({
  List<PdfDocumentFile> files,
  int failed,
  PdfMergeFailure? failure,
  bool limited,
});

abstract interface class PdfMergeRepository {
  /// Opens up to [limit] PDFs from the system file picker and counts their
  /// pages. Files that cannot be merged are released and counted in
  /// `failed`, with the first reason.
  Future<PdfFileSelection> pickMany({required int limit});

  /// Releases the picker's copy. Never touches the original.
  Future<void> discard(PdfDocumentFile file);

  /// Merges [files] in order into one saved PDF.
  Future<({SavedPdf pdf, int pages})> merge(
    List<PdfDocumentFile> files, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  });

  Future<List<SavedPdf>> recent();

  Future<void> share(SavedPdf pdf, ShareOrigin origin);
}
