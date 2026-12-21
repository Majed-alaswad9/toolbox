import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import '../../images/domain/photo.dart';
import 'pdf.dart';

/// Groups this tool's PDFs in history.
const pdfReorderOperation = 'pdf.reorder';

/// Larger files are refused, because the file is read whole.
const pdfReorderFileBytes = 100 * 1024 * 1024;

/// Longer PDFs are refused.
const pdfReorderPageLimit = 500;

/// One page of the new document: [page] of the original, counted from zero,
/// turned clockwise by [turns] quarter turns.
final class PdfPageEdit extends Equatable {
  const PdfPageEdit(this.page, [this.turns = 0]);
  final int page;

  /// 0 to 3.
  final int turns;

  /// Turned [by] more quarter turns, clockwise when positive.
  PdfPageEdit turned(int by) => PdfPageEdit(page, (turns + by) % 4);

  @override
  List<Object?> get props => [page, turns];
}

/// [count] pages in their original order, unturned.
List<PdfPageEdit> originalPages(int count) => List.unmodifiable([
  for (var page = 0; page < count; page++) PdfPageEdit(page),
]);

/// Whether [pages] is anything other than the [count] original pages as
/// they were.
bool pagesChanged(List<PdfPageEdit> pages, int count) {
  if (pages.length != count) return true;
  for (final (index, edit) in pages.indexed) {
    if (edit.page != index || edit.turns != 0) return true;
  }
  return false;
}

/// A PDF chosen for this session. Never persist [path].
final class PdfReorderFile extends Equatable {
  const PdfReorderFile({
    required this.path,
    required this.name,
    required this.bytes,
    required this.pages,
    this.signed = false,
  });
  final String path;
  final String name;
  final int bytes;

  /// Each page's displayed size in points, after its own rotation.
  final List<PdfSize> pages;

  /// Saving a new copy breaks the signature.
  final bool signed;

  @override
  List<Object?> get props => [path, name, bytes, pages, signed];
}

enum PdfReorderFailure implements Exception {
  /// Protected with a password or encrypted.
  locked,

  /// Not a PDF, or damaged.
  unsupported,
  empty,

  /// Over [pdfReorderFileBytes].
  tooBig,

  /// Over [pdfReorderPageLimit] pages.
  tooManyPages,

  /// Ran out of memory.
  tooLarge,
  read,
  storageFull,
  busy,
  cancelled,

  /// The copy could not be written or failed its check.
  save,
  history,
}

abstract interface class PdfReorderRepository {
  /// Opens a PDF from the system file picker. Null when nothing was chosen.
  Future<PdfReorderFile?> pick();

  /// Releases the picker's copy. Never touches the original.
  Future<void> discard(PdfReorderFile file);

  /// A PNG of [page], counted from zero, before any turn.
  Future<Uint8List> thumbnail(PdfReorderFile file, int page);

  /// Saves a new PDF with [pages] in order.
  Future<({SavedPdf pdf, int pages})> save(
    PdfReorderFile file,
    List<PdfPageEdit> pages, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  });

  Future<List<SavedPdf>> recent();
  Future<void> share(SavedPdf pdf, ShareOrigin origin);
}
