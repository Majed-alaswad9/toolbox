import 'dart:convert';

import 'package:equatable/equatable.dart';

import '../../images/domain/photo.dart';
import 'pdf.dart';

/// Groups protected documents in history.
const pdfProtectOperation = 'pdf.protect';

/// The largest PDF that can be protected. The file is read whole, so this
/// bounds memory.
const pdfProtectFileBytes = 100 * 1024 * 1024;

/// The fewest characters a password may have.
const pdfPasswordMinLength = 6;

/// The most UTF-8 bytes PDF readers compare; longer passwords would be cut.
const pdfPasswordMaxBytes = 127;

enum PdfPasswordProblem {
  /// Fewer than [pdfPasswordMinLength] characters.
  tooShort,

  /// More than [pdfPasswordMaxBytes] bytes.
  tooLong,

  /// Contains a line break, tab or other control character.
  invisible,

  /// The confirmation differs.
  mismatch,
}

/// Why [password], typed again as [confirmation], can't be used, or null.
/// Spaces count, and letters of any language are allowed.
PdfPasswordProblem? checkPdfPassword(String password, String confirmation) {
  if (password.runes.length < pdfPasswordMinLength) {
    return PdfPasswordProblem.tooShort;
  }
  if (utf8.encode(password).length > pdfPasswordMaxBytes) {
    return PdfPasswordProblem.tooLong;
  }
  if (password.runes.any((code) => code < 0x20 || code == 0x7f)) {
    return PdfPasswordProblem.invisible;
  }
  if (password != confirmation) return PdfPasswordProblem.mismatch;
  return null;
}

/// A PDF chosen for this session. Never persist [path].
final class PdfProtectFile extends Equatable {
  const PdfProtectFile({
    required this.path,
    required this.name,
    required this.bytes,
    required this.pages,
    this.signed = false,
  });
  final String path;
  final String name;
  final int bytes;
  final int pages;

  /// Saving a protected copy breaks the signature.
  final bool signed;

  @override
  List<Object?> get props => [path, name, bytes, pages, signed];
}

enum PdfProtectFailure implements Exception {
  /// Already encrypted, with or without a password.
  locked,

  /// Not a PDF, or too damaged to find its pages.
  unsupported,
  empty,

  /// Larger than [pdfProtectFileBytes].
  tooBig,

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

abstract interface class PdfProtectRepository {
  /// Opens one PDF from the system file picker. Null when nothing was
  /// chosen. A file that can't be protected is released before the failure
  /// is thrown.
  Future<PdfProtectFile?> pick();

  /// Releases the picker's copy. Never touches the original.
  Future<void> discard(PdfProtectFile file);

  /// Saves a copy of [file] that opens only with [password].
  Future<({SavedPdf pdf, int pages})> protect(
    PdfProtectFile file,
    String password, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  });

  Future<List<SavedPdf>> recent();
  Future<void> share(SavedPdf pdf, ShareOrigin origin);
}
