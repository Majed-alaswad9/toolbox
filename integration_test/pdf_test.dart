import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/pdf/data/local_pdf_compress.dart';
import 'package:toolix/features/pdf/data/local_pdf_merge.dart';
import 'package:toolix/features/pdf/data/local_pdf_pages.dart';
import 'package:toolix/features/pdf/data/local_pdf_protect.dart';
import 'package:toolix/features/pdf/data/pdf_reader.dart';
import 'package:toolix/features/pdf/data/local_pdf_reorder.dart';
import 'package:toolix/features/pdf/data/local_pdf_unlock.dart';
import 'package:toolix/features/pdf/data/pdf_writer.dart';
import 'package:toolix/features/pdf/domain/pdf_compress.dart';
import 'package:toolix/features/pdf/domain/pdf_merge.dart';
import 'package:toolix/features/pdf/domain/pdf_pages.dart';
import 'package:toolix/features/pdf/domain/pdf_extract.dart';
import 'package:toolix/features/pdf/domain/pdf_protect.dart';
import 'package:toolix/features/pdf/domain/pdf_reorder.dart';
import 'package:toolix/features/pdf/domain/pdf_unlock.dart';

/// A PDF with vector pages that exercise rotation and crop boxes:
/// 1. 200 × 100 turned 90°, red square at the bottom-left of the media box.
/// 2. 300 × 300 cropped to 100 × 200, blue at the crop's bottom-left and
///    green outside it.
/// 3. 100 × 100 turned 270°, red square at the bottom-left of the media box.
Uint8List _vectorPdf() {
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R 5 0 R 7 0 R] /Count 3 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 100] /Rotate 90 '
        '/Contents 4 0 R >>',
    _stream('1 0 0 rg 0 0 50 50 re f'),
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 300] '
        '/CropBox [100 100 200 300] /Contents 6 0 R >>',
    _stream('0 1 0 rg 0 0 100 100 re f 0 0 1 rg 100 100 50 50 re f'),
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 100 100] /Rotate 270 '
        '/Contents 8 0 R >>',
    _stream('1 0 0 rg 0 0 50 50 re f'),
  ];
  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (final (index, body) in objects.indexed) {
    offsets.add(out.length);
    out.write('${index + 1} 0 obj\n$body\nendobj\n');
  }
  final xref = out.length;
  out
    ..write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n')
    ..writeAll([
      for (final offset in offsets)
        '${offset.toString().padLeft(10, '0')} 00000 n \n',
    ])
    ..write(
      'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xref\n%%EOF\n',
    );
  return latin1.encode(out.toString());
}

/// [_vectorPdf] with a fourth 200 × 100 page filled by a 2000 × 1000 JPEG
/// that is red on the left and blue on the right, so 720 DPI.
Uint8List _photoPdf() {
  final picture = img.Image(width: 2000, height: 1000);
  for (final pixel in picture) {
    pixel
      ..r = pixel.x < 1000 ? 230 : 20
      ..g = 20
      ..b = pixel.x < 1000 ? 20 : 230;
  }
  final jpeg = img.encodeJpg(picture, quality: 100);
  final vector = latin1.decode(_vectorPdf());
  final body = vector.substring(0, vector.indexOf('xref'));
  final out = BytesBuilder()
    ..add(
      latin1.encode(
        body.replaceFirst(
          '/Kids [3 0 R 5 0 R 7 0 R] /Count 3',
          '/Kids [3 0 R 5 0 R 7 0 R 9 0 R] /Count 4',
        ),
      ),
    );
  // The vector objects keep their places, numbered 1 to 8.
  final offsets = [
    for (final match in RegExp(
      r'\d+ 0 obj',
    ).allMatches(latin1.decode(out.toBytes())))
      match.start,
  ];
  void object(String head, [List<int>? data]) {
    offsets.add(out.length);
    out.add(latin1.encode('${offsets.length} 0 obj\n$head'));
    if (data != null) {
      out
        ..add(latin1.encode('\nstream\n'))
        ..add(data)
        ..add(latin1.encode('\nendstream'));
    }
    out.add(latin1.encode('\nendobj\n'));
  }

  object(
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 100] /Contents 10 0 R '
    '/Resources << /XObject << /Im 11 0 R >> >> >>',
  );
  const draw = 'q 200 0 0 100 0 0 cm /Im Do Q';
  object('<< /Length ${draw.length} >>', latin1.encode(draw));
  object(
    '<< /Type /XObject /Subtype /Image /Width 2000 /Height 1000 '
    '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode '
    '/Length ${jpeg.length} >>',
    jpeg,
  );
  final xref = out.length;
  out.add(
    latin1.encode(
      'xref\n0 ${offsets.length + 1}\n0000000000 65535 f \n'
      '${[for (final offset in offsets) '${offset.toString().padLeft(10, '0')} 00000 n \n'].join()}'
      'trailer\n<< /Size ${offsets.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xref\n%%EOF\n',
    ),
  );
  return out.takeBytes();
}

String _stream(String content) =>
    '<< /Length ${content.length} >>\nstream\n$content\nendstream';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('PDF pages become upright images at their crop box', (
    tester,
  ) async {
    final services = configureDependencies();
    addTearDown(services.reset);
    final temporary = await services<AppDirectories>().temporary();
    final sandbox = await temporary.createTemp('pdf-pages-test-');
    addTearDown(() => sandbox.delete(recursive: true));
    final source = File(p.join(sandbox.path, 'vector.pdf'))
      ..writeAsBytesSync(_vectorPdf());
    final pdfs = services<PdfPagesRepository>() as LocalPdfPages
      ..choose = () async => (name: 'vector.pdf', path: source.path);

    final file = (await pdfs.pick())!;
    expect(file.pages, [
      (width: 100.0, height: 200.0),
      (width: 100.0, height: 200.0),
      (width: 100.0, height: 100.0),
    ]);

    final thumbnail = img.decodePng(await pdfs.thumbnail(file, 0))!;
    expect((thumbnail.width, thumbnail.height), (120, 240));

    final saved = <SavedPhoto>[];
    final progress = <double>[];
    await pdfs.render(
      file,
      [0, 1, 2],
      const PdfPagesOptions(
        format: PdfImageFormat.png,
        resolution: PdfResolution.screen,
      ),
      cancelled: () => false,
      progress: progress.add,
      saved: saved.add,
    );
    for (final copy in saved) {
      addTearDown(() => File(copy.path).parent.delete(recursive: true));
    }
    expect(progress, [1 / 3, 2 / 3, 1]);
    expect(saved.map((copy) => p.extension(copy.name)), everyElement('.png'));
    final pages = [
      for (final copy in saved)
        img.decodePng(File(copy.path).readAsBytesSync())!,
    ];
    expect(
      [for (final page in pages) (page.width, page.height)],
      [(100, 200), (100, 200), (100, 100)],
    );

    String color(img.Image image, int x, int y) {
      final pixel = image.getPixel(x, y);
      return switch ((pixel.r, pixel.g, pixel.b)) {
        (> 200, < 60, < 60) => 'red',
        (< 60, > 200, < 60) => 'green',
        (< 60, < 60, > 200) => 'blue',
        (> 240, > 240, > 240) => 'white',
        _ => 'other ${pixel.r},${pixel.g},${pixel.b}',
      };
    }

    // Turned 90° clockwise: the bottom-left corner moves to the top-left.
    expect(color(pages[0], 25, 25), 'red');
    expect(color(pages[0], 75, 175), 'white');
    expect(color(pages[0], 25, 175), 'white');
    // Only the crop box is drawn, and transparent paper is white.
    expect(color(pages[1], 25, 175), 'blue');
    expect(color(pages[1], 25, 25), 'white');
    expect(color(pages[1], 75, 125), 'white');
    // Turned 270°: the bottom-left corner moves to the bottom-right.
    expect(color(pages[2], 75, 75), 'red');
    expect(color(pages[2], 25, 25), 'white');
    expect(color(pages[2], 25, 75), 'white');

    // JPEG at 150 DPI.
    final jpeg = <SavedPhoto>[];
    await pdfs.render(
      file,
      [0],
      const PdfPagesOptions(),
      cancelled: () => false,
      progress: (_) {},
      saved: jpeg.add,
    );
    addTearDown(() => File(jpeg.single.path).parent.delete(recursive: true));
    final info = await readJpegInfo(File(jpeg.single.path));
    expect((info.width, info.height), (208, 417));
    expect(
      await temporary
          .list()
          .where((entry) => p.basename(entry.path).startsWith('toolix-work-'))
          .isEmpty,
      isTrue,
    );

    // The original is never changed.
    expect(source.readAsBytesSync(), _vectorPdf());
    await pdfs.discard(file);

    // A damaged file is refused natively.
    final broken = File(p.join(sandbox.path, 'broken.pdf'))
      ..writeAsStringSync('%PDF-1.4\nnot really\n');
    pdfs.choose = () async => (name: 'broken.pdf', path: broken.path);
    await expectLater(
      pdfs.pick(),
      throwsA(anyOf(PdfPagesFailure.unsupported, PdfPagesFailure.empty)),
    );
  });

  testWidgets('merged PDFs open in the platform renderer', (tester) async {
    final services = configureDependencies();
    addTearDown(services.reset);
    final temporary = await services<AppDirectories>().temporary();
    final sandbox = await temporary.createTemp('pdf-merge-test-');
    addTearDown(() => sandbox.delete(recursive: true));
    final picks = [
      for (final name in ['first.pdf', 'second.pdf'])
        (
          name: name,
          path: (File(
            p.join(sandbox.path, name),
          )..writeAsBytesSync(_vectorPdf())).path,
        ),
    ];
    final merger = services<PdfMergeRepository>() as LocalPdfMerge
      ..choose = () async => picks;
    final selection = await merger.pickMany(limit: pdfMergeLimit);
    expect(selection.files.map((file) => file.pages), [3, 3]);

    final progress = <double>[];
    final merged = await merger.merge(
      selection.files,
      cancelled: () => false,
      progress: progress.add,
      committing: () {},
    );
    addTearDown(() => File(merged.pdf.path).parent.delete(recursive: true));
    expect(merged.pages, 6);
    expect(progress.take(2), [1 / 3, 2 / 3]);
    expect(progress.last, 1);
    expect((await merger.recent()).first, merged.pdf);

    final pages = services<PdfPagesRepository>() as LocalPdfPages
      ..choose = () async => (name: merged.pdf.name, path: merged.pdf.path);
    final opened = (await pages.pick())!;
    const page = (width: 100.0, height: 200.0);
    const square = (width: 100.0, height: 100.0);
    expect(opened.pages, [page, page, square, page, page, square]);
    await pages.discard(opened);
    for (final file in selection.files) {
      await merger.discard(file);
    }
    expect(File(merged.pdf.path).existsSync(), isTrue);
  });

  testWidgets('compressed PDFs open in the platform renderer', (tester) async {
    final services = configureDependencies();
    addTearDown(services.reset);
    final temporary = await services<AppDirectories>().temporary();
    final sandbox = await temporary.createTemp('pdf-compress-test-');
    addTearDown(() => sandbox.delete(recursive: true));
    final source = File(p.join(sandbox.path, 'photo.pdf'))
      ..writeAsBytesSync(_photoPdf());
    final compressor = services<PdfCompressRepository>() as LocalPdfCompress
      ..choose = () async => (name: 'photo.pdf', path: source.path);
    final file = (await compressor.pick())!;
    expect(file.content.pages, 4);
    expect(file.content.images, 1);
    expect(file.content.sharpImages, 1);
    expect(file.content.recommended, PdfCompressLevel.balanced);

    final compressed = await compressor.compress(
      file,
      PdfCompressLevel.balanced,
      cancelled: () => false,
      progress: (_) {},
      committing: () {},
    );
    addTearDown(() => File(compressed.pdf.path).parent.delete(recursive: true));
    expect(compressed.pages, 4);
    expect(compressed.pdf.bytes, lessThan(file.bytes ~/ 4));
    expect(source.readAsBytesSync(), _photoPdf());

    final pages = services<PdfPagesRepository>() as LocalPdfPages
      ..choose = () async =>
          (name: compressed.pdf.name, path: compressed.pdf.path);
    final opened = (await pages.pick())!;
    const page = (width: 100.0, height: 200.0);
    expect(opened.pages, [
      page,
      page,
      (width: 100.0, height: 100.0),
      (width: 200.0, height: 100.0),
    ]);
    final saved = <SavedPhoto>[];
    await pages.render(
      opened,
      [0, 3],
      const PdfPagesOptions(
        format: PdfImageFormat.png,
        resolution: PdfResolution.screen,
      ),
      cancelled: () => false,
      progress: (_) {},
      saved: saved.add,
    );
    for (final copy in saved) {
      addTearDown(() => File(copy.path).parent.delete(recursive: true));
    }
    final rotated = img.decodePng(File(saved[0].path).readAsBytesSync())!;
    expect(rotated.getPixel(25, 25).r, greaterThan(200));
    final photo = img.decodePng(File(saved[1].path).readAsBytesSync())!;
    expect((photo.width, photo.height), (200, 100));
    final left = photo.getPixel(50, 50), right = photo.getPixel(150, 50);
    expect((left.r > 180, left.b < 70), (true, true));
    expect((right.b > 180, right.r < 70), (true, true));
    await pages.discard(opened);
    await compressor.discard(file);
  });

  testWidgets('reordered PDFs open in the platform renderer', (tester) async {
    final services = configureDependencies();
    addTearDown(services.reset);
    final temporary = await services<AppDirectories>().temporary();
    final sandbox = await temporary.createTemp('pdf-reorder-test-');
    addTearDown(() => sandbox.delete(recursive: true));
    final source = File(p.join(sandbox.path, 'vector.pdf'))
      ..writeAsBytesSync(_vectorPdf());
    final reorder = services<PdfReorderRepository>() as LocalPdfReorder
      ..choose = () async => (name: 'vector.pdf', path: source.path);
    final file = (await reorder.pick())!;
    expect(file.pages, hasLength(3));
    final thumbnail = img.decodePng(await reorder.thumbnail(file, 0))!;
    expect((thumbnail.width, thumbnail.height), (120, 240));

    // The cropped page turned right, then the first page turned to 180°.
    // The third page is deleted.
    final saved = await reorder.save(
      file,
      const [PdfPageEdit(1, 1), PdfPageEdit(0, 1)],
      cancelled: () => false,
      progress: (_) {},
      committing: () {},
    );
    addTearDown(() => File(saved.pdf.path).parent.delete(recursive: true));
    expect(saved.pages, 2);
    expect(source.readAsBytesSync(), _vectorPdf());

    final pages = services<PdfPagesRepository>() as LocalPdfPages
      ..choose = () async => (name: saved.pdf.name, path: saved.pdf.path);
    final opened = (await pages.pick())!;
    const wide = (width: 200.0, height: 100.0);
    expect(opened.pages, [wide, wide]);
    final images = <SavedPhoto>[];
    await pages.render(
      opened,
      [0, 1],
      const PdfPagesOptions(
        format: PdfImageFormat.png,
        resolution: PdfResolution.screen,
      ),
      cancelled: () => false,
      progress: (_) {},
      saved: images.add,
    );
    for (final copy in images) {
      addTearDown(() => File(copy.path).parent.delete(recursive: true));
    }
    // The crop's bottom-left corner turns to the top-left.
    final cropped = img.decodePng(File(images[0].path).readAsBytesSync())!;
    final blue = cropped.getPixel(25, 25);
    expect((blue.b > 200, blue.r < 60), (true, true));
    expect(cropped.getPixel(175, 75).r, greaterThan(200));
    // The media box's bottom-left corner turns to the top-right.
    final turned = img.decodePng(File(images[1].path).readAsBytesSync())!;
    final red = turned.getPixel(175, 25);
    expect((red.r > 200, red.b < 60), (true, true));
    expect(turned.getPixel(25, 75).g, greaterThan(200));
    await pages.discard(opened);
    await reorder.discard(file);
  });

  testWidgets('extracted pages open in the platform renderer', (tester) async {
    final services = configureDependencies();
    addTearDown(services.reset);
    final temporary = await services<AppDirectories>().temporary();
    final sandbox = await temporary.createTemp('pdf-extract-test-');
    addTearDown(() => sandbox.delete(recursive: true));
    final source = File(p.join(sandbox.path, 'vector.pdf'))
      ..writeAsBytesSync(_vectorPdf());
    final extract = services<PdfExtractRepository>() as LocalPdfExtract
      ..choose = () async => (name: 'vector.pdf', path: source.path);
    final file = (await extract.pick())!;
    expect(file.pages, hasLength(3));
    final saved = await extract.save(
      file,
      const [PdfPageEdit(0), PdfPageEdit(2)],
      cancelled: () => false,
      progress: (_) {},
      committing: () {},
    );
    addTearDown(() => File(saved.pdf.path).parent.delete(recursive: true));
    expect(saved.pages, 2);
    expect(source.readAsBytesSync(), _vectorPdf());
    expect((await extract.recent()).first, saved.pdf);
    expect(
      await services<PdfReorderRepository>().recent(),
      isNot(contains(saved.pdf)),
    );

    final pages = services<PdfPagesRepository>() as LocalPdfPages
      ..choose = () async => (name: saved.pdf.name, path: saved.pdf.path);
    final opened = (await pages.pick())!;
    expect(opened.pages, [file.pages[0], file.pages[2]]);
    await pages.discard(opened);
    await extract.discard(file);
  });

  testWidgets('protected PDFs are locked for the platform renderer', (
    tester,
  ) async {
    final services = configureDependencies();
    addTearDown(services.reset);
    final temporary = await services<AppDirectories>().temporary();
    final sandbox = await temporary.createTemp('pdf-protect-test-');
    addTearDown(() => sandbox.delete(recursive: true));
    final source = File(p.join(sandbox.path, 'vector.pdf'))
      ..writeAsBytesSync(_vectorPdf());
    final protect = services<PdfProtectRepository>() as LocalPdfProtect
      ..choose = () async => (name: 'vector.pdf', path: source.path);
    final file = (await protect.pick())!;
    expect(file.pages, 3);
    final saved = await protect.protect(
      file,
      'كلمة سر ٢٠٢٦',
      cancelled: () => false,
      progress: (_) {},
      committing: () {},
    );
    addTearDown(() => File(saved.pdf.path).parent.delete(recursive: true));
    expect(saved.pages, 3);
    expect(source.readAsBytesSync(), _vectorPdf());

    // Core Graphics sees the copy as encrypted and won't draw it without
    // the password.
    final copy = File(p.join(sandbox.path, 'copy.pdf'));
    File(saved.pdf.path).copySync(copy.path);
    final pages = services<PdfPagesRepository>() as LocalPdfPages
      ..choose = () async => (name: 'copy.pdf', path: copy.path);
    await expectLater(pages.pick(), throwsA(PdfPagesFailure.locked));
    final opened = PdfDocument.open(
      saved.pdf.path,
      strict: true,
      password: 'كلمة سر ٢٠٢٦',
    );
    expect(opened.pages(), hasLength(3));
    await protect.discard(file);
  });

  testWidgets('unlocked PDFs open in the platform renderer', (tester) async {
    final services = configureDependencies();
    addTearDown(services.reset);
    final temporary = await services<AppDirectories>().temporary();
    final sandbox = await temporary.createTemp('pdf-unlock-test-');
    addTearDown(() => sandbox.delete(recursive: true));
    final source = File(p.join(sandbox.path, 'vector.pdf'))
      ..writeAsBytesSync(_vectorPdf());
    final protect = services<PdfProtectRepository>() as LocalPdfProtect
      ..choose = () async => (name: 'vector.pdf', path: source.path);
    final protectedFile = (await protect.pick())!;
    final protected = await protect.protect(
      protectedFile,
      'كلمة سر ٢٠٢٦',
      cancelled: () => false,
      progress: (_) {},
      committing: () {},
    );
    await protect.discard(protectedFile);
    final picked = File(p.join(sandbox.path, 'protected.pdf'));
    File(protected.pdf.path).copySync(picked.path);

    final unlock = services<PdfUnlockRepository>() as LocalPdfUnlock
      ..choose = () async => (name: 'protected.pdf', path: picked.path);
    final file = (await unlock.pick())!;
    expect(
      (file.needsPassword, file.cipher, file.bits),
      (true, PdfLockCipher.aes256, 256),
    );
    await expectLater(
      unlock.unlock(
        file,
        'كلمة سر',
        cancelled: () => false,
        progress: (_) {},
        committing: () {},
      ),
      throwsA(PdfUnlockFailure.wrongPassword),
    );
    final saved = await unlock.unlock(
      file,
      'كلمة سر ٢٠٢٦',
      cancelled: () => false,
      progress: (_) {},
      committing: () {},
    );
    addTearDown(() => File(saved.pdf.path).parent.delete(recursive: true));
    expect(saved.pages, 3);
    expect(File(protected.pdf.path).existsSync(), isTrue);
    await unlock.discard(file);

    // Core Graphics, which refused the protected copy, draws this one.
    final copy = File(p.join(sandbox.path, 'copy.pdf'));
    File(saved.pdf.path).copySync(copy.path);
    final pages = services<PdfPagesRepository>() as LocalPdfPages
      ..choose = () async => (name: 'copy.pdf', path: copy.path);
    final opened = (await pages.pick())!;
    expect(opened.pages, hasLength(3));
    await pages.discard(opened);
  });
}
