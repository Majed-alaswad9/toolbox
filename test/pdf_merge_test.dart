import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/home/domain/catalog.dart';
import 'package:toolix/features/pdf/data/local_pdf_merge.dart';
import 'package:toolix/features/pdf/data/pdf_merger.dart';
import 'package:toolix/features/pdf/data/pdf_reader.dart';
import 'package:toolix/features/pdf/domain/pdf_merge.dart';
import 'package:toolix/features/pdf/presentation/images_to_pdf_cubit.dart'
    show PdfPhase;
import 'package:toolix/features/pdf/presentation/merge_pdf_cubit.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

String _stream(String data, [String extra = '']) =>
    '<< /Length ${data.length}$extra >>\nstream\n$data\nendstream';

/// A PDF with a classic cross-reference table. [junk] is inserted after
/// the header without fixing the offsets, as damaged files do.
Uint8List _classic(
  Map<int, String> objects, {
  String trailer = '',
  String junk = '',
}) {
  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int, int>{};
  final size = objects.keys.reduce((a, b) => a > b ? a : b) + 1;
  for (final number in objects.keys.toList()..sort()) {
    offsets[number] = out.length;
    out.write('$number 0 obj\n${objects[number]}\nendobj\n');
  }
  final xref = out.length;
  out.write('xref\n0 $size\n');
  for (var number = 0; number < size; number++) {
    final offset = offsets[number];
    out.write(
      offset == null
          ? '0000000000 65535 f \n'
          : '${offset.toString().padLeft(10, '0')} 00000 n \n',
    );
  }
  out.write(
    'trailer\n<< /Size $size /Root 1 0 R$trailer >>\n'
    'startxref\n$xref\n%%EOF\n',
  );
  final text = out.toString();
  return latin1.encode(
    junk.isEmpty ? text : text.replaceFirst('\n', '\n$junk'),
  );
}

/// Two pages that inherit size, rotation and resources from the tree,
/// with a link, a shared font and references to the catalog and tree.
Uint8List _report({String trailer = '', String junk = ''}) => _classic(
  {
    1: '<< /Type /Catalog /Pages 2 0 R >>',
    2:
        '<< /Type /Pages /Kids [3 0 R 5 0 R] /Count 2 '
        '/MediaBox [0 0 200 300] /Rotate 90 /Resources 7 0 R >>',
    3: '<< /Type /Page /Parent 2 0 R /Contents 4 0 R >>',
    4: _stream('BT /F1 12 Tf (Report \\(one\\)) Tj ET'),
    5:
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 400 100] '
        '/Contents 6 0 R /Annots [8 0 R] >>',
    6: _stream('BT /F1 12 Tf <48656C6C6F> Tj ET'),
    7: '<< /Font << /F1 9 0 R >> /ProcSet [/PDF /Text] >>',
    8:
        '<< /Type /Annot /Subtype /Link /P 5 0 R /Rect [0 0 10 10] '
        '/Dest [3 0 R /Fit] /Back 1 0 R /Tree 2 0 R /Gone 30 0 R >>',
    9: '<< /Type /Font /Subtype /Type1 /BaseFont /Helv#20Bold /Extra null >>',
  },
  trailer: trailer,
  junk: junk,
);

/// A PDF 1.5 file whose catalog, tree and page live in a compressed object
/// stream, listed by a cross-reference stream with a PNG Up predictor.
Uint8List _compressed() {
  final out = BytesBuilder()..add(latin1.encode('%PDF-1.5\n'));
  final offsets = <int, int>{};
  void object(int number, String dict, List<int> data) {
    offsets[number] = out.length;
    out
      ..add(latin1.encode('$number 0 obj\n$dict\nstream\n'))
      ..add(data)
      ..add(latin1.encode('\nendstream\nendobj\n'));
  }

  final content = zlib.encode(latin1.encode('BT (Packed) Tj ET'));
  object(4, '<< /Length ${content.length} /Filter /FlateDecode >>', content);
  final bodies = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 50 60] /Contents 4 0 R >>',
  ];
  final header = StringBuffer();
  final objects = StringBuffer();
  for (final (index, body) in bodies.indexed) {
    header.write('${index + 1} ${objects.length} ');
    objects.write('$body\n');
  }
  final packed = zlib.encode(latin1.encode('$header$objects'));
  object(
    5,
    '<< /Type /ObjStm /N 3 /First ${header.length} '
    '/Length ${packed.length} /Filter /FlateDecode >>',
    packed,
  );
  offsets[6] = out.length;
  final rows = <List<int>>[
    [0, 0, 0, 0],
    [2, 0, 5, 0],
    [2, 0, 5, 1],
    [2, 0, 5, 2],
    [1, offsets[4]! >> 8, offsets[4]! & 0xff, 0],
    [1, offsets[5]! >> 8, offsets[5]! & 0xff, 0],
    [1, offsets[6]! >> 8, offsets[6]! & 0xff, 0],
  ];
  final predicted = <int>[];
  for (final (index, row) in rows.indexed) {
    predicted.add(2);
    for (final (column, value) in row.indexed) {
      final above = index == 0 ? 0 : rows[index - 1][column];
      predicted.add((value - above) & 0xff);
    }
  }
  final xref = zlib.encode(predicted);
  out
    ..add(
      latin1.encode(
        '6 0 obj\n<< /Type /XRef /Size 7 /W [1 2 1] /Root 1 0 R '
        '/Filter /FlateDecode /DecodeParms << /Predictor 12 /Columns 4 >> '
        '/Length ${xref.length} >>\nstream\n',
      ),
    )
    ..add(xref)
    ..add(
      latin1.encode('\nendstream\nendobj\nstartxref\n${offsets[6]}\n%%EOF\n'),
    );
  return out.takeBytes();
}

String _data(PdfDocument document, PdfValue? reference) =>
    latin1.decode((document.resolve(reference)! as PdfStream).data);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('reader', () {
    test('reads values, references and inherited page attributes', () {
      final document = PdfDocument.read(_report());
      final pages = document.pages();
      expect(pages, hasLength(2));
      final first = pages.first.dict;
      expect(pages.first.number, 3);
      expect((first['Rotate']! as PdfNumber).integer, 90);
      expect(
        (first['MediaBox']! as PdfArray).items.map(
          (n) => (n as PdfNumber).text,
        ),
        ['0', '0', '200', '300'],
      );
      expect((first['Resources']! as PdfRef).number, 7);
      expect(_data(document, first['Contents']), contains(r'(Report \(one\))'));
      final second = pages.last.dict;
      expect(
        (second['MediaBox']! as PdfArray).items.map(
          (n) => (n as PdfNumber).text,
        ),
        ['0', '0', '400', '100'],
      );
      final font = document.object(9)! as PdfDict;
      expect(font.name('BaseFont'), 'Helv Bold');
      expect(font.entries.containsKey('Extra'), isFalse);
      expect(document.object(30), isNull);
    });

    test('reads object streams through a predicted xref stream', () {
      final document = PdfDocument.read(_compressed(), strict: true);
      final pages = document.pages();
      expect(pages.single.number, 3);
      final content = document.resolve(pages.single.dict['Contents']);
      expect(
        latin1.decode(decodeStream(content! as PdfStream, document)),
        'BT (Packed) Tj ET',
      );
    });

    test('the newest section of an updated file wins', () {
      final original = _report();
      final text = latin1.decode(original);
      final oldXref = RegExp(r'startxref\n(\d+)').firstMatch(text)![1];
      final update = StringBuffer(text);
      final offset = update.length;
      update.write('6 0 obj\n${_stream('BT (Updated) Tj ET')}\nendobj\n');
      final xref = update.length;
      update.write(
        'xref\n6 1\n${offset.toString().padLeft(10, '0')} 00000 n \n'
        'trailer\n<< /Size 10 /Root 1 0 R /Prev $oldXref >>\n'
        'startxref\n$xref\n%%EOF\n',
      );
      final document = PdfDocument.read(latin1.encode(update.toString()));
      expect(_data(document, const PdfRef(6)), 'BT (Updated) Tj ET');
      expect(_data(document, const PdfRef(4)), contains('Report'));
    });

    test('rebuilds wrong offsets and trusts endstream over Length', () {
      final shifted = PdfDocument.read(_report(junk: '%junk\n'));
      expect(shifted.pages(), hasLength(2));
      expect(_data(shifted, const PdfRef(6)), contains('48656C6C6F'));
      expect(
        () => PdfDocument.read(_report(junk: '%junk\n'), strict: true),
        throwsA(PdfStructureError.damaged),
      );
      final length = PdfDocument.read(
        _classic({
          1: '<< /Type /Catalog /Pages 2 0 R >>',
          2: '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
          3: '<< /Type /Page /Contents 4 0 R >>',
          4: '<< /Length 999 >>\nstream\nshort\nendstream',
        }),
      );
      expect(_data(length, const PdfRef(4)), 'short');
    });

    test('refuses encrypted, foreign and page-less files', () {
      expect(
        () => PdfDocument.read(
          _report(trailer: ' /Encrypt << /Filter /Standard >>'),
        ),
        throwsA(PdfStructureError.encrypted),
      );
      expect(
        () => PdfDocument.read(latin1.encode('PK\u0003\u0004 not a pdf')),
        throwsA(PdfStructureError.damaged),
      );
      expect(
        () => PdfDocument.read(latin1.encode('%PDF-1.4\nnothing here\n')),
        throwsA(PdfStructureError.damaged),
      );
      final empty = PdfDocument.read(
        _classic({
          1: '<< /Type /Catalog /Pages 2 0 R >>',
          2: '<< /Type /Pages /Kids [] /Count 0 >>',
        }),
      );
      expect(empty.pages(), isEmpty);
    });

    test('a page tree that loops lists each page once', () {
      final document = PdfDocument.read(
        _classic({
          1: '<< /Type /Catalog /Pages 2 0 R >>',
          2: '<< /Type /Pages /Kids [3 0 R 2 0 R 3 0 R] /Count 1 >>',
          3: '<< /Type /Page /MediaBox [0 0 1 1] >>',
        }),
      );
      expect(document.pages(), hasLength(1));
    });
  });

  group('merger', () {
    late Directory root;
    setUp(() async => root = await Directory.systemTemp.createTemp('merge-'));
    tearDown(() => root.delete(recursive: true));

    String write(String name, Uint8List bytes) {
      final file = File(p.join(root.path, name))..writeAsBytesSync(bytes);
      return file.path;
    }

    test('copies pages in order with their objects and bookmarks', () {
      final output = p.join(root.path, 'merged.pdf');
      final done = <int>[];
      final pages = mergePdfs(
        [
          (path: write('a.pdf', _report()), title: 'التقرير'),
          (path: write('b.pdf', _compressed()), title: 'Packed'),
          (path: write('c.pdf', _report()), title: 'Again'),
        ],
        output,
        done.add,
      );
      expect(pages, 5);
      expect(done, [1, 2, 3]);
      expect(checkMergedPdf(output), 5);

      final merged = PdfDocument.open(output, strict: true);
      final list = merged.pages();
      expect(list, hasLength(5));
      expect(
        [for (final page in list) _data(merged, page.dict['Contents'])],
        [
          contains('Report'),
          contains('48656C6C6F'),
          isNotEmpty,
          contains('Report'),
          contains('48656C6C6F'),
        ].map((matcher) => matcher),
      );
      // Inherited attributes are now on the page itself.
      expect((list.first.dict['Rotate']! as PdfNumber).integer, 90);
      final text = latin1.decode(File(output).readAsBytesSync());
      expect(
        RegExp('<< /Type /Page /Parent 2 0 R ').allMatches(text),
        hasLength(5),
      );
      // The compressed content stream is copied still compressed.
      final packed = merged.resolve(list[2].dict['Contents'])! as PdfStream;
      expect(packed.dict.name('Filter'), 'FlateDecode');
      expect(packed.data, zlib.encode(latin1.encode('BT (Packed) Tj ET')));
      expect((packed.dict['Length']! as PdfNumber).integer, packed.data.length);

      // Links follow the copied pages, the old tree and catalog do not leak.
      final link =
          merged.resolve(
                (merged.resolve(list[1].dict['Annots'])! as PdfArray)
                    .items
                    .first,
              )!
              as PdfDict;
      expect((link['P']! as PdfRef).number, list[1].number);
      expect(
        ((link['Dest']! as PdfArray).items.first as PdfRef).number,
        list[0].number,
      );
      expect(link['Back'], isNull);
      expect((link['Tree']! as PdfRef).number, 2);
      expect(link['Gone'], isNull);
      // The shared font is copied once per source file.
      expect(RegExp('/BaseFont /Helv#20Bold').allMatches(text), hasLength(2));

      final catalog = merged.object(1)! as PdfDict;
      expect(catalog.name('PageMode'), 'UseOutlines');
      final outlines = merged.resolve(catalog['Outlines'])! as PdfDict;
      expect((outlines['Count']! as PdfNumber).integer, 3);
      final first = merged.resolve(outlines['First'])! as PdfDict;
      expect(
        latin1.decode((first['Title']! as PdfString).raw),
        '<FEFF${'التقرير'.codeUnits.map((u) => u.toRadixString(16).padLeft(4, '0').toUpperCase()).join()}>',
      );
      final second = merged.resolve(first['Next'])! as PdfDict;
      expect(
        ((second['Dest']! as PdfArray).items.first as PdfRef).number,
        list[2].number,
      );
      final third = merged.resolve(outlines['Last'])! as PdfDict;
      expect(third['Next'], isNull);
      expect(
        (third['Prev']! as PdfRef).number,
        (first['Next']! as PdfRef).number,
      );
    });

    test('names the file that cannot be read', () {
      final output = p.join(root.path, 'merged.pdf');
      expect(
        () => mergePdfs(
          [
            (path: write('a.pdf', _report()), title: 'a'),
            (
              path: write(
                'b.pdf',
                _report(trailer: ' /Encrypt << /Filter /Standard >>'),
              ),
              title: 'b',
            ),
          ],
          output,
          (_) {},
        ),
        throwsA(
          isA<PdfMergeSourceError>()
              .having((e) => e.index, 'index', 1)
              .having((e) => e.reason, 'reason', PdfStructureError.encrypted),
        ),
      );
    });

    test('never overwrites, and the check catches damage', () {
      final output = write('taken.pdf', Uint8List(1));
      expect(
        () => mergePdfs(
          [(path: write('a.pdf', _report()), title: 'a')],
          output,
          (_) {},
        ),
        throwsA(isA<FileSystemException>()),
      );
      final merged = p.join(root.path, 'merged.pdf');
      mergePdfs(
        [(path: write('b.pdf', _report()), title: 'b')],
        merged,
        (_) {},
      );
      final bytes = File(merged).readAsBytesSync();
      File(merged).writeAsBytesSync(bytes.sublist(0, bytes.length - 10));
      expect(() => checkMergedPdf(merged), throwsFormatException);
      final moved = Uint8List.fromList(bytes)..[20] = 0x20;
      final text = latin1.decode(moved);
      File(merged).writeAsBytesSync(
        latin1.encode(text.replaceFirst('1 0 obj', '1 0 obk')),
      );
      expect(() => checkMergedPdf(merged), throwsFormatException);
    });
  });

  group('repository', () {
    late Directory root;
    late Directory temporary;
    late Directory documents;
    late HistoryStore history;
    late LocalPdfMerge pdfs;
    late List<({String name, String? path})> picks;

    setUpAll(sqfliteFfiInit);
    setUp(() async {
      root = await Directory.systemTemp.createTemp('toolix-merge-');
      temporary = await Directory(p.join(root.path, 'tmp')).create();
      documents = await Directory(p.join(root.path, 'docs')).create();
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      history = HistoryStore(db);
      final paths = TestPaths(documents, temporary: temporary);
      pdfs = LocalPdfMerge(LocalFiles(paths, history), history, paths)
        ..choose = () async => picks;
    });
    tearDown(() async {
      await history.close();
      await root.delete(recursive: true);
    });

    ({String name, String? path}) pick(String name, List<int> bytes) {
      final file = File(p.join(temporary.path, name))..writeAsBytesSync(bytes);
      return (name: name, path: file.path);
    }

    test('counts pages and refuses files that cannot be merged', () async {
      final big = File(p.join(temporary.path, 'big.pdf'));
      final handle = big.openSync(mode: FileMode.write)
        ..truncateSync(pdfMergeFileBytes + 1);
      handle.closeSync();
      picks = [
        pick('Report.pdf', _report()),
        pick('photo.pdf', latin1.encode('GIF89a')),
        pick(
          'locked.pdf',
          _report(trailer: ' /Encrypt << /Filter /Standard >>'),
        ),
        (name: 'big.pdf', path: big.path),
        (name: 'lost.pdf', path: null),
        pick('Packed.pdf', _compressed()),
        pick('extra.pdf', _report()),
      ];
      final selection = await pdfs.pickMany(limit: 2);
      expect(selection.files.map((f) => (f.name, f.pages)), [
        ('Report.pdf', 2),
        ('Packed.pdf', 1),
      ]);
      expect(selection.failed, 4);
      expect(selection.failure, PdfMergeFailure.unsupported);
      expect(selection.limited, isTrue);
      // Refused and extra copies are released at once.
      expect(
        temporary.listSync().map((e) => p.basename(e.path)),
        unorderedEquals(['Report.pdf', 'Packed.pdf']),
      );
      picks = [pick('locked.pdf', _report(trailer: ' /Encrypt 9 0 R'))];
      expect((await pdfs.pickMany(limit: 5)).failure, PdfMergeFailure.locked);
    });

    test('merges in another isolate and saves under a generic name', () async {
      picks = [pick('a.pdf', _report()), pick('b.pdf', _compressed())];
      final files = (await pdfs.pickMany(limit: 20)).files;
      final progress = <double>[];
      var committed = false;
      final result = await pdfs.merge(
        files,
        cancelled: () => false,
        progress: progress.add,
        committing: () => committed = true,
      );
      expect(result.pages, 3);
      expect(result.pdf.name, matches(RegExp(r'^toolix-\d+\.pdf$')));
      expect(progress.take(2), [1 / 3, 2 / 3]);
      expect(progress.last, 1);
      expect(committed, isTrue);
      expect(checkMergedPdf(result.pdf.path), 3);
      expect(result.pdf.bytes, File(result.pdf.path).lengthSync());
      expect(await pdfs.recent(), [result.pdf]);
      expect(
        temporary.listSync().where(
          (e) => p.basename(e.path).startsWith('toolix-work-'),
        ),
        isEmpty,
      );
      for (final file in files) {
        expect(File(file.path).existsSync(), isTrue);
      }
    });

    test('a file that changed since it was added is named', () async {
      picks = [pick('a.pdf', _report()), pick('b.pdf', _report())];
      final files = (await pdfs.pickMany(limit: 20)).files;
      File(
        files.last.path,
      ).writeAsBytesSync(_report(trailer: ' /Encrypt << /Filter /Standard >>'));
      await expectLater(
        pdfs.merge(
          files,
          cancelled: () => false,
          progress: (_) {},
          committing: () {},
        ),
        throwsA(const PdfFileFailure(1, PdfMergeFailure.locked)),
      );
      expect(await history.recent(), isEmpty);
      expect(documents.listSync(), isEmpty);
    });

    test('cancelling stops the merge and saves nothing', () async {
      picks = [for (var i = 0; i < 4; i++) pick('$i.pdf', _report())];
      final files = (await pdfs.pickMany(limit: 20)).files;
      var calls = 0;
      await expectLater(
        pdfs.merge(
          files,
          cancelled: () => ++calls > 1,
          progress: (_) {},
          committing: () {},
        ),
        throwsA(PdfMergeFailure.cancelled),
      );
      expect(documents.listSync(), isEmpty);
      expect(
        temporary.listSync().where(
          (e) => p.basename(e.path).startsWith('toolix-work-'),
        ),
        isEmpty,
      );
    });

    test('one file is not a merge, and discard releases the copy', () async {
      picks = [pick('a.pdf', _report())];
      final files = (await pdfs.pickMany(limit: 20)).files;
      await expectLater(
        pdfs.merge(
          files,
          cancelled: () => false,
          progress: (_) {},
          committing: () {},
        ),
        throwsA(PdfMergeFailure.merge),
      );
      await pdfs.discard(files.single);
      expect(File(files.single.path).existsSync(), isFalse);
    });
  });

  group('cubit', () {
    late TestPdfMerge pdfs;
    late MergePdfCubit cubit;

    setUp(() async {
      pdfs = TestPdfMerge();
      cubit = MergePdfCubit(pdfs);
      await cubit.initialize();
    });
    tearDown(() => cubit.close());

    test('adds files up to the limit and reports refused ones', () async {
      pdfs.picked = (_) async => pdfSelection(
        [testPdfDocument(1), testPdfDocument(2, pages: 5)],
        failed: 1,
        failure: PdfMergeFailure.locked,
      );
      await cubit.add();
      expect(cubit.state.files, hasLength(2));
      expect(cubit.state.pages, 7);
      expect(
        cubit.state.notice,
        const MergeNotice(failure: PdfMergeFailure.locked, failed: 1),
      );
      expect(cubit.state.canMerge, isTrue);
      pdfs.picked = (limit) async => pdfSelection([
        for (var i = 0; i < limit; i++) testPdfDocument(10 + i),
      ], limited: true);
      await cubit.add();
      expect(pdfs.limits, [pdfMergeLimit, pdfMergeLimit - 2]);
      expect(cubit.state.files, hasLength(pdfMergeLimit));
      expect(cubit.state.notice, const MergeNotice(limited: true));
      expect(cubit.state.canAdd, isFalse);
      await cubit.add();
      expect(pdfs.limits, hasLength(2));
    });

    test('a failed pick keeps the list', () async {
      pdfs.picked = (_) async => pdfSelection([testPdfDocument(1)]);
      await cubit.add();
      pdfs.picked = (_) async => throw PdfMergeFailure.read;
      await cubit.add();
      expect(cubit.state.files, [testPdfDocument(1)]);
      expect(cubit.state.notice?.failure, PdfMergeFailure.read);
      expect(cubit.state.phase, PdfPhase.idle);
      expect(cubit.state.canMerge, isFalse);
    });

    test('merges in order; moving or removing clears the copy', () async {
      pdfs.picked = (_) async =>
          pdfSelection([for (var i = 1; i <= 3; i++) testPdfDocument(i)]);
      await cubit.add();
      cubit.move(2, 0);
      await cubit.merge();
      expect(pdfs.calls.single.files.map((f) => f.name), [
        'doc3.pdf',
        'doc1.pdf',
        'doc2.pdf',
      ]);
      expect(cubit.state.copy, (pdf: testPdf, pages: 6));
      expect(cubit.state.recent, [testPdf]);
      expect(cubit.state.canMerge, isFalse);
      cubit.move(0, 2);
      expect(cubit.state.copy, isNull);
      await cubit.merge();
      cubit.remove(testPdfDocument(1));
      expect(cubit.state.copy, isNull);
      expect(pdfs.discarded, [testPdfDocument(1)]);
    });

    test('progress, cancelling and locking while merging', () async {
      pdfs.picked = (_) async =>
          pdfSelection([testPdfDocument(1), testPdfDocument(2)]);
      await cubit.add();
      final release = Completer<void>();
      pdfs.work = (call) async {
        call.progress(.5);
        await release.future;
        if (call.cancelled()) throw PdfMergeFailure.cancelled;
        call.committing();
        return (pdf: testPdf, pages: 4);
      };
      final merging = cubit.merge();
      await pumpEventQueue();
      expect(cubit.state.phase, PdfPhase.creating);
      expect(cubit.state.progress, .5);
      cubit
        ..move(1, 0)
        ..remove(testPdfDocument(1));
      await cubit.add();
      expect(cubit.state.files, [testPdfDocument(1), testPdfDocument(2)]);
      cubit.cancel();
      expect(cubit.state.phase, PdfPhase.cancelling);
      release.complete();
      await merging;
      expect(cubit.state.failure, PdfMergeFailure.cancelled);
      expect(cubit.state.copy, isNull);
    });

    test('a file failure is kept with its index', () async {
      pdfs.picked = (_) async =>
          pdfSelection([testPdfDocument(1), testPdfDocument(2)]);
      await cubit.add();
      pdfs.work = (_) async =>
          throw const PdfFileFailure(1, PdfMergeFailure.unsupported);
      await cubit.merge();
      expect(
        cubit.state.failure,
        const PdfFileFailure(1, PdfMergeFailure.unsupported),
      );
      pdfs.work = (_) async => throw StateError('boom');
      await cubit.merge();
      expect(cubit.state.failure, PdfMergeFailure.merge);
    });

    test('closing while merging releases the files afterwards', () async {
      pdfs.picked = (_) async =>
          pdfSelection([testPdfDocument(1), testPdfDocument(2)]);
      await cubit.add();
      final release = Completer<void>();
      pdfs.work = (call) async {
        await release.future;
        throw PdfMergeFailure.cancelled;
      };
      final merging = cubit.merge();
      await pumpEventQueue();
      await cubit.close();
      expect(pdfs.discarded, isEmpty);
      release.complete();
      await merging;
      expect(pdfs.discarded, [testPdfDocument(1), testPdfDocument(2)]);
    });

    test('clearing releases every file; closing releases the rest', () async {
      pdfs.picked = (_) async =>
          pdfSelection([testPdfDocument(1), testPdfDocument(2)]);
      await cubit.add();
      cubit.clear();
      expect(cubit.state.files, isEmpty);
      expect(pdfs.discarded, hasLength(2));
      await cubit.add();
      await cubit.close();
      expect(pdfs.discarded, hasLength(4));
    });

    test('shares only documents it knows', () async {
      const origin = (x: 0.0, y: 0.0, width: 1.0, height: 1.0);
      expect(await cubit.share(testPdf, origin), isFalse);
      pdfs.picked = (_) async =>
          pdfSelection([testPdfDocument(1), testPdfDocument(2)]);
      await cubit.add();
      await cubit.merge();
      expect(await cubit.share(testPdf, origin), isTrue);
      expect(pdfs.shared, [testPdf]);
    });

    test('unreadable history is a hint', () async {
      pdfs.history = () async => throw const FileSystemException();
      final other = MergePdfCubit(pdfs);
      await other.initialize();
      expect(
        other.state.notice,
        const MergeNotice(failure: PdfMergeFailure.history),
      );
      await other.close();
    });
  });

  group('page', () {
    test('the tool is listed under PDF', () {
      expect(ToolCategory.pdf.tools, [
        Tool.imagesToPdf,
        Tool.pdfToImages,
        Tool.mergePdf,
        Tool.compressPdf,
        Tool.reorderPdf,
        Tool.extractPdf,
        Tool.protectPdf,
        Tool.unlockPdf,
      ]);
      expect(Tool.mergePdf.path, '/pdf/merge');
    });

    for (final language in [AppLanguage.en, AppLanguage.ar]) {
      for (final appearance in [Appearance.light, Appearance.dark]) {
        testWidgets(
          'choose, reorder and merge in ${language.name} ${appearance.name}',
          (tester) async {
            await tester.binding.setSurfaceSize(const Size(360, 780));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final pdfs = TestPdfMerge()
              ..picked = (_) async => pdfSelection([
                testPdfDocument(1),
                testPdfDocument(2, pages: 4),
              ]);
            final release = Completer<void>();
            final work = pdfs.work;
            pdfs.work = (call) async {
              call.progress(.4);
              await release.future;
              return work(call);
            };
            await launch(
              tester,
              pdfMerge: pdfs,
              initial: Preferences(language: language, appearance: appearance),
            );
            final s = lookupAppLocalizations(Locale(language.name));
            await tapVisible(tester, find.text(s.categoryPdf));
            await tapVisible(tester, find.text(s.toolMergePdf));
            expect(find.text(s.mergePdfHelp(pdfMergeLimit)), findsOneWidget);

            await tapVisible(tester, find.text(s.pdfChooseFiles));
            expect(
              find.text('${s.pdfFiles(2)} · ${s.pdfSummary(6)}'),
              findsOneWidget,
            );
            expect(find.text('doc1.pdf'), findsOneWidget);
            expect(find.text(s.pdfMergeNeedsTwo), findsNothing);

            await tester.timedDrag(
              find.byIcon(Icons.drag_handle_rounded).last,
              const Offset(0, -120),
              const Duration(milliseconds: 600),
            );
            await tester.pumpAndSettle();
            expect(
              tester.getTopLeft(find.text('doc2.pdf')).dy,
              lessThan(tester.getTopLeft(find.text('doc1.pdf')).dy),
            );

            await tapVisible(
              tester,
              find.widgetWithText(AppButton, s.pdfMerge),
            );
            expect(find.byType(ProcessingProgress), findsOneWidget);
            expect(find.text(s.pdfMerging), findsOneWidget);
            expect(pdfs.calls.single.files.map((f) => f.name), [
              'doc2.pdf',
              'doc1.pdf',
            ]);
            release.complete();
            await tester.pumpAndSettle();
            expect(find.text(s.savedInApp), findsOneWidget);
            await tapVisible(tester, find.text(s.pdfShare));
            expect(pdfs.shared, [testPdf]);
            expect(tester.takeException(), isNull);

            await tapVisible(tester, find.text(s.pdfMergeNew));
            expect(find.text(s.pdfRecent), findsOneWidget);
            expect(pdfs.discarded, hasLength(2));
          },
        );
      }
    }

    testWidgets('one file asks for another; a failed file is named', (
      tester,
    ) async {
      final pdfs = TestPdfMerge()
        ..picked = (_) async => pdfSelection(
          [testPdfDocument(1)],
          failed: 1,
          failure: PdfMergeFailure.locked,
        );
      await launch(tester, pdfMerge: pdfs);
      final s = lookupAppLocalizations(const Locale('en'));
      await tapVisible(tester, find.text(s.categoryPdf));
      await tapVisible(tester, find.text(s.toolMergePdf));
      await tapVisible(tester, find.text(s.pdfChooseFiles));
      expect(
        find.text('${s.batchNotAdded(1)} ${s.pdfMergeLocked}'),
        findsOneWidget,
      );
      expect(find.text(s.pdfMergeNeedsTwo), findsOneWidget);
      final button = tester.widget<AppButton>(
        find.widgetWithText(AppButton, s.pdfMerge),
      );
      expect(button.onPressed, isNull);

      pdfs
        ..picked = ((_) async => pdfSelection([testPdfDocument(2)]))
        ..work = (_) async =>
            throw const PdfFileFailure(1, PdfMergeFailure.unsupported);
      await tapVisible(tester, find.text(s.pdfAddFiles));
      await tapVisible(tester, find.widgetWithText(AppButton, s.pdfMerge));
      expect(
        find.text('${s.pdfMergeFileFailed(2)} ${s.pdfUnsupported}'),
        findsOneWidget,
      );
    });
  });
}
