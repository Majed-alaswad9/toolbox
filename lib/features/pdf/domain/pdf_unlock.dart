import 'package:equatable/equatable.dart';

import '../../images/domain/photo.dart';
import 'pdf.dart';

/// Groups unlocked documents in history.
const pdfUnlockOperation = 'pdf.unlock';

/// The largest PDF that can be unlocked. The file is read whole, so this
/// bounds memory.
const pdfUnlockFileBytes = 100 * 1024 * 1024;

/// How a PDF's strings and streams are encrypted.
enum PdfLockCipher { rc4, aes128, aes256 }

/// A protected PDF chosen for this session. Never persist [path].
final class PdfUnlockFile extends Equatable {
  const PdfUnlockFile({
    required this.path,
    required this.name,
    required this.bytes,
    required this.cipher,
    required this.bits,
    required this.needsPassword,
    this.pages,
    this.signed = false,
  });
  final String path;
  final String name;
  final int bytes;
  final PdfLockCipher cipher;

  /// The key length.
  final int bits;

  /// Opening it takes a password. Otherwise it opens freely and only its
  /// permissions are restricted, which the copy drops without one.
  final bool needsPassword;

  /// Known only for files that open without a password.
  final int? pages;

  /// Saving an unlocked copy breaks the signature. Known only for files
  /// that open without a password.
  final bool signed;

  @override
  List<Object?> get props => [
    path,
    name,
    bytes,
    cipher,
    bits,
    needsPassword,
    pages,
    signed,
  ];
}

enum PdfUnlockFailure implements Exception {
  /// Not encrypted, so there is nothing to remove.
  notProtected,

  /// Not a PDF, too damaged, or protected another way, such as with
  /// certificates or a reader plug-in.
  unsupported,
  empty,

  /// Larger than [pdfUnlockFileBytes].
  tooBig,

  /// The password opens neither as user nor as owner.
  wrongPassword,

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

abstract interface class PdfUnlockRepository {
  /// Opens one PDF from the system file picker. Null when nothing was
  /// chosen. A file that can't be unlocked is released before the failure
  /// is thrown.
  Future<PdfUnlockFile?> pick();

  /// Releases the picker's copy. Never touches the original.
  Future<void> discard(PdfUnlockFile file);

  /// Saves a copy of [file] without encryption or restrictions. [password]
  /// is its user or owner password, and is ignored for files that open
  /// without one.
  Future<({SavedPdf pdf, int pages})> unlock(
    PdfUnlockFile file,
    String password, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  });

  Future<List<SavedPdf>> recent();
  Future<void> share(SavedPdf pdf, ShareOrigin origin);
}
