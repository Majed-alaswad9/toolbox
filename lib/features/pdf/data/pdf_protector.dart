import 'dart:io';
import 'dart:math';

import 'pdf_reader.dart';
import 'pdf_reorderer.dart' show checkRewrittenPages;
import 'pdf_rewriter.dart';
import 'pdf_security.dart';

/// Writes a copy of the PDF at [source] to [output] that opens only with
/// [password], encrypted with AES-256, and returns its page count. Every
/// object the document uses is copied with its data unchanged before
/// encryption, so pages, bookmarks, links, forms and information stay. The
/// copy is read back with the password and every page compared, and it must
/// refuse to open without it. Runs synchronously, so call it from another
/// isolate. Throws [PdfStructureError], with `encrypted` for a file that is
/// already protected.
int protectPdf(
  String source,
  String output,
  String password,
  void Function(double fraction) progress, {
  Random? random,
}) {
  final bytes = File(source).readAsBytesSync();
  final document = PdfDocument.read(bytes);
  final pages = document.pages();
  if (pages.isEmpty) throw PdfStructureError.empty;
  final catalogNumber = document.catalog;
  final catalog = catalogNumber == null ? null : document.object(catalogNumber);
  if (catalogNumber == null || catalog is! PdfDict) {
    throw PdfStructureError.damaged;
  }

  // AES-256 is PDF 2.0, or Adobe's extension level 8 to PDF 1.7.
  final source2 = pdfVersion(bytes).startsWith('2.');
  final extensions = switch (document.resolve(catalog['Extensions'])) {
    final PdfDict dict => dict.entries,
    _ => const <String, PdfValue>{},
  };
  final overrides = <int, PdfValue?>{
    if (!source2)
      catalogNumber: PdfDict({
        ...catalog.entries,
        'Extensions': PdfDict({
          ...extensions,
          'ADBE': PdfDict({
            'BaseVersion': const PdfName('1.7'),
            'ExtensionLevel': PdfNumber.integer(8),
          }),
        }),
      }),
  };
  final (:objects, :root, :info) = copyPdfObjects(
    document,
    catalogNumber,
    overrides: overrides,
    progress: (fraction) => progress(fraction * .1),
  );
  writePackedPdf(
    File(output),
    version: source2 ? pdfVersion(bytes) : '1.7',
    objects: objects,
    root: root,
    info: info,
    id: pdfId(document) ?? _newId(random ?? Random.secure()),
    encryption: PdfEncryption.aes256(password, random: random),
    progress: (fraction) => progress(.1 + fraction * .8),
  );

  try {
    checkRewrittenPages(output, document, pages, [
      for (var page = 0; page < pages.length; page++) (page, 0),
    ], password: password);
  } on PdfStructureError {
    // The password must open the copy; this is not the source's error.
    throw const FormatException('Unlock');
  }
  try {
    PdfDocument.open(output);
    throw const FormatException('Not protected');
  } on PdfStructureError catch (error) {
    if (error != PdfStructureError.encrypted) {
      throw const FormatException('Unlock');
    }
  }
  progress(1);
  return pages.length;
}

/// Readers expect an ID in an encrypted file.
PdfArray _newId(Random random) {
  final id = pdfHexString([for (var i = 0; i < 16; i++) random.nextInt(256)]);
  return PdfArray([id, id]);
}
