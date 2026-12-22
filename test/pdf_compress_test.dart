import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/home/domain/catalog.dart';
import 'package:toolix/features/pdf/data/local_pdf_compress.dart';
import 'package:toolix/features/pdf/data/pdf_compressor.dart';
import 'package:toolix/features/pdf/data/pdf_reader.dart';
import 'package:toolix/features/pdf/domain/pdf_compress.dart';
import 'package:toolix/features/pdf/presentation/compress_pdf_cubit.dart';
import 'package:toolix/features/pdf/presentation/images_to_pdf_cubit.dart'
    show PdfPhase;
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

/// A PDF with a classic cross-reference table. Values are objects as text,
/// or streams as their dictionary without Length and their data.
Uint8List _pdf(Map<int, Object> objects, {String trailer = ''}) {
  final out = BytesBuilder()..add(latin1.encode('%PDF-1.4\n'));
  final offsets = <int, int>{};
  final size = objects.keys.reduce(max) + 1;
  for (final number in objects.keys.toList()..sort()) {
    offsets[number] = out.length;
    out.add(latin1.encode('$number 0 obj\n'));
    switch (objects[number]) {
      case (final String dict, final List<int> data):
        out
          ..add(latin1.encode('<< /Length ${data.length} $dict >>\nstream\n'))
          ..add(data)
          ..add(latin1.encode('\nendstream'));
      case final String value:
        out.add(utf8.encode(value));
    }
    out.add(latin1.encode('\nendobj\n'));
  }
  final xref = out.length;
  final table = StringBuffer('xref\n0 $size\n');
  for (var number = 0; number < size; number++) {
    final offset = offsets[number];
    table.write(
      offset == null
          ? '0000000000 65535 f \n'
          : '${offset.toString().padLeft(10, '0')} 00000 n \n',
    );
  }
  out.add(
    latin1.encode(
      '${table}trailer\n<< /Size $size /Root 1 0 R$trailer >>\n'
      'startxref\n$xref\n%%EOF\n',
    ),
  );
  return out.takeBytes();
}

/// Random pixels compress poorly, like a detailed photo.
Uint8List _noise(int width, int height, int channels, [int seed = 1]) {
  final random = Random(seed);
  return Uint8List.fromList([
    for (var i = 0; i < width * height * channels; i++) random.nextInt(256),
  ]);
}

/// A JPEG with an EXIF orientation that PDF readers ignore.
Uint8List _photo(int width, int height) {
  final picture = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: _noise(width, height, 3).buffer,
  );
  picture.exif.imageIfd.orientation = 6;
  return img.encodeJpg(picture, quality: 95);
}

const _page =
    'q 200 0 0 150 0 0 cm /Im1 Do Q q 20 0 0 20 300 200 cm /Im3 Do Q '
    'BT /F1 12 Tf 20 20 Td (Hello) Tj ET /Fm1 Do';

/// Two pages that share their content and resources. Im1 is a 1200 × 900
/// photo drawn 200 × 150 points wide, so 432 DPI. Im2 is a gray photo drawn
/// inside a form scaled to a quarter, so 288 DPI. Im3 is a flat drawing.
/// Im4 is only drawn by an annotation, which the scan does not follow.
/// The catalog and form carry private editor data, the first page has a
/// thumbnail, and object 30 is unused.
Uint8List _document({String catalog = ''}) {
  final flat = Uint8List(200 * 200 * 3);
  for (var i = 0; i < flat.length; i++) {
    flat[i] = (i ~/ 3) % 200 < 100 ? 40 : 220;
  }
  return _pdf({
    1:
        '<< /Type /Catalog /Pages 2 0 R '
        '/PieceInfo << /App << /Private 20 0 R >> >>$catalog >>',
    2:
        '<< /Type /Pages /Kids [3 0 R 4 0 R] /Count 2 '
        '/MediaBox [0 0 400 300] /Resources 7 0 R >>',
    3:
        '<< /Type /Page /Parent 2 0 R /Contents 5 0 R /Thumb 12 0 R '
        '/Annots [15 0 R] >>',
    4:
        '<< /Type /Page /Parent 2 0 R /Contents 13 0 R /Rotate 90 '
        '/CropBox [10 10 390 290] >>',
    5: ('', latin1.encode(_page)),
    6: (
      '/Type /XObject /Subtype /Image /Width 1200 /Height 900 '
          '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode',
      _photo(1200, 900),
    ),
    7:
        '<< /XObject << /Im1 6 0 R /Im3 10 0 R /Fm1 9 0 R >> '
        '/Font << /F1 11 0 R >> >>',
    8: (
      '/Type /XObject /Subtype /Image /Width 300 /Height 200 '
          '/ColorSpace /DeviceGray /BitsPerComponent 8 /Filter /FlateDecode',
      zlib.encode(_noise(300, 200, 1, 2)),
    ),
    9: (
      '/Type /XObject /Subtype /Form /BBox [0 0 300 200] '
          '/Matrix [0.25 0 0 0.25 0 0] /Resources << /XObject '
          '<< /Im2 8 0 R >> >> /PieceInfo << /App << /Private 20 0 R >> >>',
      latin1.encode('q 300 0 0 200 0 0 cm /Im2 Do Q'),
    ),
    10: (
      '/Type /XObject /Subtype /Image /Width 200 /Height 200 '
          '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode',
      zlib.encode(flat),
    ),
    11: '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    12: (
      '/Width 4 /Height 4 /ColorSpace /DeviceRGB /BitsPerComponent 8',
      Uint8List(48),
    ),
    13: ('', latin1.encode(_page)),
    15:
        '<< /Type /Annot /Subtype /Stamp /Rect [0 0 100 75] '
        '/AP << /N 16 0 R >> >>',
    16: (
      '/Type /XObject /Subtype /Form /BBox [0 0 100 75] '
          '/Resources << /XObject << /Im4 17 0 R >> >>',
      latin1.encode('q 100 0 0 75 0 0 cm /Im4 Do Q'),
    ),
    17: (
      '/Type /XObject /Subtype /Image /Width 800 /Height 600 '
          '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode',
      img.encodeJpg(
        img.Image.fromBytes(
          width: 800,
          height: 600,
          bytes: _noise(800, 600, 3, 3).buffer,
        ),
        quality: 95,
      ),
    ),
    20: ('', latin1.encode('private editor data')),
    30: ('', latin1.encode('an unused old revision')),
    40: '<< /Title (Report) >>',
  }, trailer: ' /Info 40 0 R /ID [<0A0B> <0A0B>]');
}

PdfDict _dict(PdfDocument document, PdfValue? value) =>
    document.resolve(value)! as PdfDict;

/// The image a page's resources name.
PdfStream _image(PdfDocument document, String name, [PdfDict? resources]) {
  resources ??= _dict(document, document.pages().first.dict['Resources']);
  return document.resolve(_dict(document, resources['XObject'])[name])!
      as PdfStream;
}

int? _int(PdfDocument document, PdfStream stream, String key) =>
    document.integer(stream.dict[key]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('toolix-compress-');
  });
  tearDown(() => root.delete(recursive: true));

  String write(String name, List<int> bytes) {
    final file = File(p.join(root.path, name))..writeAsBytesSync(bytes);
    return file.path;
  }

  group('compressor', () {
    test('measures pictures, fonts, sharp pictures and signatures', () {
      final source = _document();
      final content = analyzePdf(write('a.pdf', source));
      final document = PdfDocument.read(source);
      int length(int number) =>
          (document.object(number)! as PdfStream).data.length;
      expect(content.pages, 2);
      expect(content.bytes, source.length);
      // The thumbnail is not counted, as it will be dropped.
      expect(content.images, 4);
      expect(
        content.imageBytes,
        length(6) + length(8) + length(10) + length(17),
      );
      expect(content.fontBytes, 0);
      // Im4 is only drawn by an annotation, so its size is unknown.
      expect(content.sharpImages, 3);
      expect(content.signed, isFalse);
      expect(content.recommended, PdfCompressLevel.balanced);

      final signed = analyzePdf(
        write('b.pdf', _document(catalog: ' /AcroForm << /SigFlags 3 >>')),
      );
      expect(signed.signed, isTrue);
      final text = analyzePdf(
        write(
          'c.pdf',
          _pdf({
            1: '<< /Type /Catalog /Pages 2 0 R >>',
            2: '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
            3: '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 10 10] >>',
          }),
        ),
      );
      expect(text.images, 0);
      expect(text.recommended, PdfCompressLevel.lossless);
    });

    test('balanced reduces photos to 150 DPI where they appear', () {
      final source = _document();
      final output = p.join(root.path, 'out.pdf');
      final progress = <double>[];
      expect(
        compressPdf(
          write('a.pdf', source),
          output,
          PdfCompressLevel.balanced,
          progress.add,
        ),
        2,
      );
      expect(progress, isNotEmpty);
      expect(progress.last, lessThanOrEqualTo(1));
      final bytes = File(output).readAsBytesSync();
      expect(bytes.length, lessThan(source.length ~/ 4));
      final document = PdfDocument.read(bytes, strict: true);
      expect(latin1.decode(bytes.sublist(0, 9)), '%PDF-1.5\n');

      // 432 DPI becomes 150, upright although the JPEG said to turn it.
      final photo = _image(document, 'Im1');
      expect(photo.dict.name('Filter'), 'DCTDecode');
      expect(
        (_int(document, photo, 'Width'), _int(document, photo, 'Height')),
        (417, 313),
      );
      final decoded = img.decodeJpg(photo.data)!;
      expect((decoded.width, decoded.height), (417, 313));

      // The form's matrix counts: 288 DPI becomes 150, and gray becomes RGB.
      final form =
          document.resolve(
                _dict(
                  document,
                  _dict(
                    document,
                    document.pages().first.dict['Resources'],
                  )['XObject'],
                )['Fm1'],
              )!
              as PdfStream;
      final gray = _image(
        document,
        'Im2',
        _dict(document, form.dict['Resources']),
      );
      expect(
        (_int(document, gray, 'Width'), _int(document, gray, 'Height')),
        (156, 104),
      );
      expect(gray.dict.name('ColorSpace'), 'DeviceRGB');
      expect(gray.dict.name('Filter'), 'DCTDecode');
      expect(form.dict['PieceInfo'], isNull);

      // A flat drawing stays lossless, with every pixel.
      final flat = _image(document, 'Im3');
      expect(flat.dict.name('Filter'), 'FlateDecode');
      expect(_int(document, flat, 'Width'), 200);
      final original = PdfDocument.read(source);
      expect(
        decodeStream(flat, document),
        decodeStream(original.object(10)! as PdfStream, original),
      );

      // A picture drawn where the scan cannot follow keeps its size.
      final page = document.pages().first.dict;
      final stamp = _dict(document, (page['Annots']! as PdfArray).items.first);
      final appearance =
          document.resolve(_dict(document, stamp['AP'])['N'])! as PdfStream;
      final hidden = _image(
        document,
        'Im4',
        _dict(document, appearance.dict['Resources']),
      );
      expect(_int(document, hidden, 'Width'), 800);

      // Both pages share one content stream, now deflated, unchanged.
      final pages = document.pages();
      expect(pages[0].dict['Contents'], isA<PdfRef>());
      expect(
        (pages[0].dict['Contents']! as PdfRef).number,
        (pages[1].dict['Contents']! as PdfRef).number,
      );
      final content = document.resolve(pages[0].dict['Contents'])! as PdfStream;
      expect(content.dict.name('Filter'), 'FlateDecode');
      expect(latin1.decode(decodeStream(content, document)), _page);
      expect(document.integer(pages[1].dict['Rotate']), 90);

      // Extras and unused objects are gone. Information and ID stay.
      final catalog = _dict(document, document.trailer['Root']);
      expect(catalog['PieceInfo'], isNull);
      expect(page['Thumb'], isNull);
      expect(
        latin1.decode(bytes, allowInvalid: true),
        isNot(contains('Private')),
      );
      for (final number in document.objectNumbers) {
        final value = document.object(number);
        if (value is PdfStream &&
            value.dict.name('Type') != 'ObjStm' &&
            value.dict.name('Filter') != 'DCTDecode') {
          expect(
            latin1.decode(decodeStream(value, document)),
            isNot(contains('unused')),
          );
        }
      }
      final info = _dict(document, document.trailer['Info']);
      expect(latin1.decode((info['Title']! as PdfString).raw), '(Report)');
      expect(document.trailer['ID'], isA<PdfArray>());
    });

    test('strong goes to 96 DPI; lossless keeps every picture', () {
      final source = write('a.pdf', _document());
      final strong = p.join(root.path, 'strong.pdf');
      final lossless = p.join(root.path, 'lossless.pdf');
      compressPdf(source, strong, PdfCompressLevel.strong, (_) {});
      compressPdf(source, lossless, PdfCompressLevel.lossless, (_) {});
      final small = PdfDocument.open(strong, strict: true);
      expect(_int(small, _image(small, 'Im1'), 'Width'), 267);

      final kept = PdfDocument.open(lossless, strict: true);
      final original = PdfDocument.open(source);
      expect(_image(kept, 'Im1').data, (original.object(6)! as PdfStream).data);
      expect(File(lossless).lengthSync(), lessThan(File(source).lengthSync()));
      expect(File(strong).lengthSync(), lessThan(File(lossless).lengthSync()));
    });

    test('a second pass finds nothing more to save', () {
      final first = p.join(root.path, 'first.pdf');
      final second = p.join(root.path, 'second.pdf');
      compressPdf(
        write('a.pdf', _document()),
        first,
        PdfCompressLevel.balanced,
        (_) {},
      );
      compressPdf(first, second, PdfCompressLevel.balanced, (_) {});
      expect(File(second).lengthSync(), File(first).lengthSync());
    });

    test('refuses encrypted and empty files and never overwrites', () {
      final output = p.join(root.path, 'out.pdf');
      File(output).writeAsStringSync('taken');
      expect(
        () => compressPdf(
          write('a.pdf', _document()),
          output,
          PdfCompressLevel.balanced,
          (_) {},
        ),
        throwsA(isA<FileSystemException>()),
      );
      final locked = _pdf({
        1: '<< /Type /Catalog /Pages 2 0 R >>',
        2: '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
        3: '<< /Type /Page /Parent 2 0 R >>',
      }, trailer: ' /Encrypt << /Filter /Standard >>');
      expect(
        () => analyzePdf(write('locked.pdf', locked)),
        throwsA(PdfStructureError.encrypted),
      );
      final empty = _pdf({
        1: '<< /Type /Catalog /Pages 2 0 R >>',
        2: '<< /Type /Pages /Kids [] /Count 0 >>',
      });
      expect(
        () => compressPdf(
          write('empty.pdf', empty),
          p.join(root.path, 'e.pdf'),
          PdfCompressLevel.lossless,
          (_) {},
        ),
        throwsA(PdfStructureError.empty),
      );
    });

    test('JPEGs lose EXIF and must match the color space', () {
      final jpeg = img.encodeJpg(
        img.Image.fromBytes(width: 8, height: 8, bytes: _noise(8, 8, 3).buffer),
      );
      final withExif = Uint8List.fromList([
        ...jpeg.sublist(0, 2),
        0xff, 0xe1, 0x00, 0x08, ...latin1.encode('Exif'), 0, 0, //
        ...jpeg.sublist(2),
      ]);
      expect(plainJpeg(withExif, 3), jpeg);
      expect(plainJpeg(withExif, 1), isNull);
      expect(plainJpeg(Uint8List.fromList([1, 2, 3, 4]), 3), isNull);
    });
  });

  group('repository', () {
    late Directory temporary;
    late Directory documents;
    late HistoryStore history;
    late LocalPdfCompress pdfs;
    ({String name, String? path})? picked;

    setUpAll(sqfliteFfiInit);
    setUp(() async {
      temporary = await Directory(p.join(root.path, 'tmp')).create();
      documents = await Directory(p.join(root.path, 'docs')).create();
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      history = HistoryStore(db);
      final paths = TestPaths(documents, temporary: temporary);
      pdfs = LocalPdfCompress(LocalFiles(paths, history), history, paths)
        ..choose = () async => picked;
    });
    tearDown(() => history.close());

    ({String name, String? path}) pick(String name, List<int> bytes) {
      final file = File(p.join(temporary.path, name))..writeAsBytesSync(bytes);
      return (name: name, path: file.path);
    }

    test(
      'measures the picked file and refuses what it cannot compress',
      () async {
        picked = null;
        expect(await pdfs.pick(), isNull);
        picked = pick('Report.pdf', _document());
        final file = (await pdfs.pick())!;
        expect(file.name, 'Report.pdf');
        expect(file.content.images, 4);

        Future<void> refused(
          ({String name, String? path}) entry,
          PdfCompressFailure failure,
        ) async {
          picked = entry;
          await expectLater(pdfs.pick(), throwsA(failure));
          expect(File(entry.path!).existsSync(), isFalse);
        }

        await refused(
          pick('photo.pdf', latin1.encode('GIF89a')),
          PdfCompressFailure.unsupported,
        );
        final big = File(p.join(temporary.path, 'big.pdf'));
        big.openSync(mode: FileMode.write)
          ..truncateSync(pdfCompressFileBytes + 1)
          ..closeSync();
        await refused((
          name: 'big.pdf',
          path: big.path,
        ), PdfCompressFailure.tooBig);
        await refused(
          pick(
            'locked.pdf',
            _pdf({
              1: '<< /Type /Catalog /Pages 2 0 R >>',
              2: '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
              3: '<< /Type /Page /Parent 2 0 R >>',
            }, trailer: ' /Encrypt 9 0 R'),
          ),
          PdfCompressFailure.locked,
        );
        picked = (name: 'lost.pdf', path: null);
        await expectLater(pdfs.pick(), throwsA(PdfCompressFailure.read));
      },
    );

    test('saves a smaller copy under a generic name', () async {
      picked = pick('Report.pdf', _document());
      final file = (await pdfs.pick())!;
      final progress = <double>[];
      var committed = false;
      final result = await pdfs.compress(
        file,
        PdfCompressLevel.balanced,
        cancelled: () => false,
        progress: progress.add,
        committing: () => committed = true,
      );
      expect(result.pages, 2);
      expect(result.pdf.name, matches(RegExp(r'^toolix-\d+\.pdf$')));
      expect(result.pdf.bytes, lessThan(file.bytes));
      expect(result.pdf.bytes, File(result.pdf.path).lengthSync());
      expect(progress.last, 1);
      expect(progress, orderedEquals([...progress]..sort()));
      expect(committed, isTrue);
      expect(await pdfs.recent(), [result.pdf]);
      expect(File(file.path).lengthSync(), file.bytes);
      expect(
        temporary.listSync().where(
          (e) => p.basename(e.path).startsWith('toolix-work-'),
        ),
        isEmpty,
      );

      // The copy is already as small as this level makes it.
      picked = pick('again.pdf', File(result.pdf.path).readAsBytesSync());
      final again = (await pdfs.pick())!;
      await expectLater(
        pdfs.compress(
          again,
          PdfCompressLevel.balanced,
          cancelled: () => false,
          progress: (_) {},
          committing: () {},
        ),
        throwsA(PdfCompressFailure.notSmaller),
      );
      expect(await pdfs.recent(), [result.pdf]);
    });

    test('cancelling stops the work and saves nothing', () async {
      picked = pick('Report.pdf', _document());
      final file = (await pdfs.pick())!;
      await expectLater(
        pdfs.compress(
          file,
          PdfCompressLevel.balanced,
          cancelled: () => true,
          progress: (_) {},
          committing: () {},
        ),
        throwsA(PdfCompressFailure.cancelled),
      );
      expect(await pdfs.recent(), isEmpty);
      await pdfs.discard(file);
      expect(File(file.path).existsSync(), isFalse);
    });
  });

  group('cubit', () {
    test('a picked file starts at its recommended level', () async {
      final pdfs = TestPdfCompress()
        ..picked = () async => testCompressFile(imageBytes: 0, images: 0);
      final cubit = CompressPdfCubit(pdfs);
      await cubit.initialize();
      await cubit.pick();
      expect(cubit.state.level, PdfCompressLevel.lossless);
      cubit.select(PdfCompressLevel.strong);
      expect(cubit.state.level, PdfCompressLevel.strong);

      final first = cubit.state.file!;
      pdfs.picked = () async => testCompressFile(name: 'b.pdf');
      await cubit.pick();
      expect(cubit.state.file!.name, 'b.pdf');
      expect(cubit.state.level, PdfCompressLevel.balanced);
      expect(pdfs.discarded, [first]);

      // A cancelled or failed pick keeps the open file.
      pdfs.picked = () async => null;
      await cubit.pick();
      expect(cubit.state.file!.name, 'b.pdf');
      pdfs.picked = () async => throw PdfCompressFailure.locked;
      await cubit.pick();
      expect(cubit.state.file!.name, 'b.pdf');
      expect(cubit.state.failure, PdfCompressFailure.locked);
      await cubit.close();
      expect(pdfs.discarded, hasLength(2));
    });

    test('compresses, reports progress and keeps the copy', () async {
      final release = Completer<void>();
      final pdfs = TestPdfCompress()..picked = () async => testCompressFile();
      final work = pdfs.work;
      pdfs.work = (call) async {
        call.progress(.5);
        await release.future;
        return work(call);
      };
      final cubit = CompressPdfCubit(pdfs);
      await cubit.initialize();
      await cubit.pick();
      final running = cubit.compress();
      expect(cubit.state.phase, PdfPhase.creating);
      expect(cubit.state.progress, .5);
      cubit.select(PdfCompressLevel.strong);
      expect(cubit.state.level, PdfCompressLevel.balanced);
      release.complete();
      await running;
      expect(pdfs.calls.single.level, PdfCompressLevel.balanced);
      expect(cubit.state.copy!.pdf, testPdf);
      expect(cubit.state.recent, [testPdf]);
      expect(cubit.state.canCompress, isFalse);
      expect(
        await cubit.share(testPdf, (x: 0, y: 0, width: 1, height: 1)),
        isTrue,
      );
      expect(pdfs.shared, [testPdf]);

      // Another level clears the copy so it can be compressed again.
      cubit.select(PdfCompressLevel.strong);
      expect(cubit.state.copy, isNull);
      expect(cubit.state.canCompress, isTrue);
      cubit.clear();
      expect(cubit.state.file, isNull);
      expect(cubit.state.recent, [testPdf]);
      await cubit.close();
    });

    test('failures, cancelling and closing while compressing', () async {
      final pdfs = TestPdfCompress()
        ..picked = (() async => testCompressFile())
        ..work = (_) async => throw PdfCompressFailure.notSmaller;
      final cubit = CompressPdfCubit(pdfs);
      await cubit.initialize();
      await cubit.pick();
      await cubit.compress();
      expect(cubit.state.failure, PdfCompressFailure.notSmaller);
      expect(cubit.state.phase, PdfPhase.idle);

      final release = Completer<void>();
      pdfs.work = (call) async {
        await release.future;
        if (call.cancelled()) throw PdfCompressFailure.cancelled;
        return (pdf: testPdf, pages: 1);
      };
      final running = cubit.compress();
      cubit.cancel();
      expect(cubit.state.phase, PdfPhase.cancelling);
      release.complete();
      await running;
      expect(cubit.state.failure, PdfCompressFailure.cancelled);

      final hold = Completer<void>();
      pdfs.work = (call) async {
        await hold.future;
        return (pdf: testPdf, pages: 1);
      };
      final last = cubit.compress();
      await cubit.close();
      expect(pdfs.discarded, isEmpty);
      hold.complete();
      await last;
      expect(pdfs.discarded, hasLength(1));
    });

    test('unreadable history is a hint', () async {
      final pdfs = TestPdfCompress()
        ..history = () async => throw const FileSystemException('x');
      final cubit = CompressPdfCubit(pdfs);
      await cubit.initialize();
      expect(cubit.state.failure, PdfCompressFailure.history);
      expect(cubit.state.phase, PdfPhase.idle);
      await cubit.close();
    });
  });

  group('page', () {
    test('the tool is listed under PDF', () {
      expect(ToolCategory.pdf.tools, contains(Tool.compressPdf));
      expect(Tool.compressPdf.path, '/pdf/compress');
    });

    for (final language in [AppLanguage.en, AppLanguage.ar]) {
      for (final appearance in [Appearance.light, Appearance.dark]) {
        testWidgets('measure, choose a level and compress in '
            '${language.name} ${appearance.name}', (tester) async {
          // Tall enough that the list builds every section.
          await tester.binding.setSurfaceSize(const Size(360, 1800));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final pdfs = TestPdfCompress()
            ..picked = () async => testCompressFile(signed: true);
          final release = Completer<void>();
          final work = pdfs.work;
          pdfs.work = (call) async {
            call.progress(.4);
            await release.future;
            return work(call);
          };
          await launch(
            tester,
            pdfCompress: pdfs,
            initial: Preferences(language: language, appearance: appearance),
          );
          final s = lookupAppLocalizations(Locale(language.name));
          await tapVisible(tester, find.text(s.categoryPdf));
          await tapVisible(tester, find.text(s.toolCompressPdf));
          expect(find.text(s.compressPdfHelp), findsOneWidget);

          await tapVisible(tester, find.text(s.pdfChoose));
          expect(find.text('report.pdf'), findsOneWidget);
          expect(find.text(s.pdfInside), findsOneWidget);
          expect(find.text(s.pdfPartImages), findsOneWidget);
          expect(find.text(s.pdfSigned), findsOneWidget);
          expect(
            find.text('${s.pdfImageCount(3)} · ${s.pdfSharpImages(2, 150)}'),
            findsOneWidget,
          );
          expect(
            find.text(s.pdfRecommended(s.pdfLevelBalanced)),
            findsOneWidget,
          );
          expect(find.text(s.pdfBalancedInfo(150)), findsOneWidget);

          await tapVisible(tester, find.text(s.pdfLevelStrong));
          expect(find.text(s.pdfStrongInfo(96)), findsOneWidget);

          await tapVisible(
            tester,
            find.widgetWithText(AppButton, s.pdfCompress),
          );
          expect(find.byType(ProcessingProgress), findsOneWidget);
          expect(find.text(s.pdfCompressing), findsOneWidget);
          expect(pdfs.calls.single.level, PdfCompressLevel.strong);
          release.complete();
          await tester.pumpAndSettle();
          expect(find.text(s.savedInApp), findsOneWidget);
          // 480 KB from 4 MB.
          expect(find.textContaining('88'), findsOneWidget);
          await tapVisible(tester, find.text(s.pdfShare));
          expect(pdfs.shared, [testPdf]);
          expect(tester.takeException(), isNull);

          await tapVisible(tester, find.text(s.pdfCompressNew));
          expect(find.text(s.compressPdfHelp), findsOneWidget);
          expect(find.text(s.pdfRecent), findsOneWidget);
          expect(pdfs.discarded, hasLength(1));
        });
      }
    }

    testWidgets('a file that is already compact suggests a stronger level', (
      tester,
    ) async {
      final pdfs = TestPdfCompress()
        ..picked = (() async => testCompressFile())
        ..work = (_) async => throw PdfCompressFailure.notSmaller;
      await tester.binding.setSurfaceSize(const Size(400, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await launch(tester, pdfCompress: pdfs);
      final s = lookupAppLocalizations(const Locale('en'));
      await tapVisible(tester, find.text(s.categoryPdf));
      await tapVisible(tester, find.text(s.toolCompressPdf));
      await tapVisible(tester, find.text(s.pdfChoose));
      await tapVisible(tester, find.widgetWithText(AppButton, s.pdfCompress));
      expect(
        find.text('${s.pdfCompressNotSmaller} ${s.pdfTryStronger}'),
        findsOneWidget,
      );
      pdfs.picked = () async => throw PdfCompressFailure.locked;
      await tapVisible(tester, find.text(s.pdfChooseAnother));
      expect(find.text(s.pdfCompressLocked), findsOneWidget);
      expect(find.text('report.pdf'), findsOneWidget);
    });
  });
}
