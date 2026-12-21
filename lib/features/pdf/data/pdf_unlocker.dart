import 'dart:io';

import '../domain/pdf_unlock.dart';
import 'pdf_reader.dart';
import 'pdf_reorderer.dart' show checkRewrittenPages;
import 'pdf_rewriter.dart';
import 'pdf_security.dart';

/// What can be learned about a PDF at [path] before its password is given.
/// Throws [PdfUnlockFailure.notProtected] for a file that is not encrypted,
/// [PdfUnlockFailure.unsupported] for one protected in a way that can't be
/// opened, and [PdfStructureError] for a damaged or empty one.
PdfUnlockFile inspectLockedPdf(String path, {required String name}) {
  final bytes = File(path).readAsBytesSync();
  final locked = PdfDocument.read(bytes, allowLocked: true);
  if (!locked.encrypted) throw PdfUnlockFailure.notProtected;
  final encrypt = locked.encryption;
  final kind = encrypt == null ? null : PdfSecurity.kind(encrypt);
  if (kind == null) throw PdfUnlockFailure.unsupported;
  final cipher = switch (kind.cipher) {
    PdfCipher.rc4 => PdfLockCipher.rc4,
    PdfCipher.aes128 => PdfLockCipher.aes128,
    PdfCipher.aes256 => PdfLockCipher.aes256,
    // Strings and streams in the clear, with only the key protected.
    PdfCipher.none => throw PdfUnlockFailure.unsupported,
  };
  PdfDocument? open;
  try {
    // Restricted files have an empty user password.
    open = PdfDocument.read(bytes, password: '');
  } on PdfStructureError catch (error) {
    if (error != PdfStructureError.encrypted) rethrow;
  }
  final pages = open?.pages();
  if (pages != null && pages.isEmpty) throw PdfStructureError.empty;
  return PdfUnlockFile(
    path: path,
    name: name,
    bytes: bytes.length,
    cipher: cipher,
    bits: kind.bits,
    needsPassword: open == null,
    pages: pages?.length,
    signed: open != null && isSignedPdf(open),
  );
}

/// Writes a copy of the encrypted PDF at [source] to [output] without its
/// encryption or permission restrictions, and returns its page count.
/// [password] is the user or owner password, and empty for a file that
/// opens without one. Every object the document uses is copied, decrypted
/// but otherwise unchanged, so pages, bookmarks, links, forms and
/// information stay. The copy is read back strictly and every page
/// compared. Runs synchronously, so call it from another isolate. Throws
/// [PdfStructureError.encrypted] for a wrong password and
/// [PdfUnlockFailure.notProtected] for a file without encryption.
int removePdfPassword(
  String source,
  String output,
  String password,
  void Function(double fraction) progress,
) {
  final bytes = File(source).readAsBytesSync();
  final document = PdfDocument.read(bytes, password: password);
  if (!document.encrypted) throw PdfUnlockFailure.notProtected;
  final pages = document.pages();
  if (pages.isEmpty) throw PdfStructureError.empty;
  final catalogNumber = document.catalog;
  if (catalogNumber == null || document.object(catalogNumber) is! PdfDict) {
    throw PdfStructureError.damaged;
  }
  final (:objects, :root, :info) = copyPdfObjects(
    document,
    catalogNumber,
    progress: (fraction) => progress(fraction * .1),
  );
  writePackedPdf(
    File(output),
    version: pdfVersion(bytes),
    objects: objects,
    root: root,
    info: info,
    id: pdfId(document),
    progress: (fraction) => progress(.1 + fraction * .8),
  );
  // Strict reading without a password also proves nothing is encrypted.
  try {
    checkRewrittenPages(output, document, pages, [
      for (var page = 0; page < pages.length; page++) (page, 0),
    ]);
  } on PdfStructureError {
    throw const FormatException('Copy');
  }
  progress(1);
  return pages.length;
}
