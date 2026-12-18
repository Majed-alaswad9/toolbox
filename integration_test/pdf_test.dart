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
import 'package:toolix/features/pdf/data/local_pdf_merge.dart';
import 'package:toolix/features/pdf/data/local_pdf_pages.dart';
import 'package:toolix/features/pdf/data/pdf_writer.dart';
import 'package:toolix/features/pdf/domain/pdf_merge.dart';
import 'package:toolix/features/pdf/domain/pdf_pages.dart';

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
}
