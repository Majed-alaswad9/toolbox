import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/home/domain/catalog.dart';
import 'package:toolix/features/pdf/data/local_pdf_reorder.dart';
import 'package:toolix/features/pdf/data/pdf_reader.dart';
import 'package:toolix/features/pdf/data/pdf_renderer.dart';
import 'package:toolix/features/pdf/data/pdf_reorderer.dart';
import 'package:toolix/features/pdf/domain/pdf_reorder.dart';
import 'package:toolix/features/pdf/presentation/images_to_pdf_cubit.dart'
    show PdfPhase;
import 'package:toolix/features/pdf/presentation/reorder_pdf_cubit.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

const _channel = MethodChannel('com.ma.toolix/pdf');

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

(String, List<int>) _content(String page) =>
    ('', latin1.encode('BT /F1 12 Tf 20 20 Td (page $page) Tj ET'));

/// Four pages, A to D, in a nested tree. The root passes down a MediaBox
/// and resources. The inner node turns B and C a quarter and crops them.
/// A links to C, the catalog opens at C and numbers the pages i, ii, …,
/// and bookmarks lead to every page.
Uint8List _document({String catalog = '', String trailer = ''}) => _pdf({
  1:
      '<< /Type /Catalog /Pages 2 0 R /Outlines 20 0 R '
      '/PageLabels << /Nums [0 << /S /r >>] >> '
      '/OpenAction [5 0 R /Fit]$catalog >>',
  2:
      '<< /Type /Pages /Kids [3 0 R 10 0 R 6 0 R] /Count 4 '
      '/MediaBox [0 0 400 300] /Resources << /Font << /F1 11 0 R >> >> >>',
  3: '<< /Type /Page /Parent 2 0 R /Contents 7 0 R /Annots [12 0 R] >>',
  4: '<< /Type /Page /Parent 10 0 R /Contents 8 0 R >>',
  5: '<< /Type /Page /Parent 10 0 R /Contents 9 0 R >>',
  6: '<< /Type /Page /Parent 2 0 R /Contents 13 0 R /Rotate 270 >>',
  7: _content('A'),
  8: _content('B'),
  9: _content('C'),
  10:
      '<< /Type /Pages /Parent 2 0 R /Kids [4 0 R 5 0 R] /Count 2 '
      '/Rotate 90 /CropBox [10 10 390 290] >>',
  11: '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  12:
      '<< /Type /Annot /Subtype /Link /Rect [0 0 50 50] /P 3 0 R '
      '/Dest [5 0 R /Fit] >>',
  13: _content('D'),
  14: '<< /Title (Plan) >>',
  // Bookmarks: One (A) holds One.a (C); Two (C); Three (D), closed, holds
  // Three.a (B).
  20: '<< /Type /Outlines /First 21 0 R /Last 24 0 R /Count 4 >>',
  21:
      '<< /Title (One) /Parent 20 0 R /Next 23 0 R /First 22 0 R '
      '/Last 22 0 R /Count 1 /Dest [3 0 R /Fit] >>',
  22: '<< /Title (One.a) /Parent 21 0 R /Dest [5 0 R /Fit] >>',
  23:
      '<< /Title (Two) /Parent 20 0 R /Prev 21 0 R /Next 24 0 R '
      '/A << /S /GoTo /D [5 0 R /Fit] >> >>',
  24:
      '<< /Title (Three) /Parent 20 0 R /Prev 23 0 R /First 25 0 R '
      '/Last 25 0 R /Count -1 /Dest [6 0 R /Fit] >>',
  25: '<< /Title (Three.a) /Parent 24 0 R /Dest [4 0 R /Fit] >>',
}, trailer: ' /Info 14 0 R /ID [<0102> <0304>]$trailer');

String _text(PdfDocument document, PdfValue? value) =>
    switch (document.resolve(value)) {
      PdfString(:final raw) => latin1.decode(raw.sublist(1, raw.length - 1)),
      PdfStream(:final data) => latin1.decode(data),
      _ => '',
    };

/// Each page's drawing, which names it.
List<String> _pages(PdfDocument document) => [
  for (final page in document.pages())
    RegExp(r'\(page (\w)\)')
        .firstMatch(_text(document, page.dict['Contents']))![1]!,
];

/// The bookmarks as titles, nested in brackets, with closed ones marked.
String _outline(PdfDocument document, PdfValue? parent) {
  final titles = <String>[];
  var next = (document.resolve(parent) as PdfDict)['First'];
  for (
    var item = document.resolve(next);
    item is PdfDict;
    item = document.resolve(next)
  ) {
    final count = document.integer(item['Count']);
    final below = item['First'] == null ? '' : '[${_outline(document, next)}]';
    final closed = (count ?? 0) < 0 ? '-' : '';
    titles.add('${_text(document, item['Title'])}$below$closed');
    next = item['Next'];
  }
  return titles.join(' ');
}

/// A page tree of [count] pages sharing one drawing.
Uint8List _long(int count) => _pdf({
  1: '<< /Type /Catalog /Pages 2 0 R >>',
  2:
      '<< /Type /Pages /Count $count /MediaBox [0 0 100 100] /Kids ['
      '${[for (var i = 0; i < count; i++) '${i + 4} 0 R'].join(' ')}] >>',
  3: _content('X'),
  for (var i = 0; i < count; i++)
    i + 4: '<< /Type /Page /Parent 2 0 R /Contents 3 0 R >>',
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('toolix-reorder-');
  });
  tearDown(() => root.delete(recursive: true));

  String write(String name, List<int> bytes) {
    final file = File(p.join(root.path, name))..writeAsBytesSync(bytes);
    return file.path;
  }

  group('reorderer', () {
    test('reorders, turns and deletes pages with what they inherit', () {
      final source = write('in.pdf', _document());
      expect(inspectPdf(source), (pages: 4, signed: false));
      final output = p.join(root.path, 'out.pdf');
      final progress = <double>[];
      // D, B turned right, A. C is deleted.
      expect(
        reorderPdf(source, output, [(3, 0), (1, 1), (0, 3)], progress.add),
        3,
      );
      expect(progress.last, closeTo(1, .02));

      final copy = PdfDocument.open(output, strict: true);
      expect(_pages(copy), ['D', 'B', 'A']);
      final pages = copy.pages();
      List<double?> numbers(PdfValue? value) => switch (copy.resolve(value)) {
        PdfArray(:final items) => [
          for (final item in items) double.tryParse((item as PdfNumber).text),
        ],
        final PdfNumber number => [double.tryParse(number.text)],
        _ => [null],
      };
      expect(numbers(pages[0].dict['Rotate']), [270]);
      expect(numbers(pages[1].dict['Rotate']), [180]);
      expect(numbers(pages[1].dict['CropBox']), [10, 10, 390, 290]);
      expect(numbers(pages[2].dict['Rotate']), [270]);
      for (final page in pages) {
        expect(numbers(page.dict['MediaBox']), [0, 0, 400, 300]);
        expect(copy.resolve(page.dict['Resources']), isA<PdfDict>());
      }
      final catalog = copy.object(copy.catalog!)! as PdfDict;
      final tree = copy.resolve(catalog['Pages'])! as PdfDict;
      expect(copy.integer(tree['Count']), 3);
      expect((copy.resolve(tree['Kids'])! as PdfArray).items, hasLength(3));
      // Labels would no longer match, and the copy no longer opens at C.
      expect(catalog['PageLabels'], isNull);
      expect(catalog['OpenAction'], isNull);
      expect(
        _text(copy, (copy.resolve(copy.trailer['Info'])! as PdfDict)['Title']),
        'Plan',
      );
      expect(copy.trailer['ID'], isA<PdfArray>());

      // A's link to the deleted page leads nowhere, and C is gone.
      final link =
          copy.resolve(
                (copy.resolve(pages[2].dict['Annots'])! as PdfArray)
                    .items
                    .single,
              )!
              as PdfDict;
      expect(
        (copy.resolve(link['Dest'])! as PdfArray).items.first,
        isA<PdfKeyword>().having((value) => value.word, 'word', 'null'),
      );
      expect(
        latin1.decode(File(output).readAsBytesSync()).contains('page C'),
        isFalse,
      );
      expect(File(source).readAsBytesSync(), _document());
    });

    test('bookmarks to deleted pages go, the rest follow their pages', () {
      final source = write('in.pdf', _document());
      final original = PdfDocument.open(source);
      expect(
        _outline(original, (original.object(1)! as PdfDict)['Outlines']),
        'One[One.a] Two Three[Three.a]-',
      );

      final kept = p.join(root.path, 'kept.pdf');
      reorderPdf(source, kept, [(3, 0), (2, 0), (1, 0), (0, 0)], (_) {});
      final reversed = PdfDocument.open(kept, strict: true);
      final outlines =
          (reversed.object(reversed.catalog!)! as PdfDict)['Outlines'];
      expect(_outline(reversed, outlines), 'One[One.a] Two Three[Three.a]-');
      expect(_pages(reversed), ['D', 'C', 'B', 'A']);
      expect(
        (reversed.resolve(outlines)! as PdfDict)['Count'],
        isA<PdfNumber>(),
      );

      // Three led to the deleted D, so it leads to Three.a's page, B.
      final parent = p.join(root.path, 'parent.pdf');
      reorderPdf(source, parent, [(0, 0), (1, 0), (2, 0)], (_) {});
      final kept3 = PdfDocument.open(parent, strict: true);
      final lastItem =
          (kept3.resolve(
                (kept3.object(kept3.catalog!)! as PdfDict)['Outlines'],
              )!
              as PdfDict)['Last'];
      final parentItem = kept3.resolve(lastItem)! as PdfDict;
      expect(_text(kept3, parentItem['Title']), 'Three');
      expect(
        ((kept3.resolve(parentItem['Dest'])! as PdfArray).items.first as PdfRef)
            .number,
        kept3.pages()[1].number,
      );

      final dropped = p.join(root.path, 'dropped.pdf');
      reorderPdf(source, dropped, [(0, 0), (1, 0), (3, 0)], (_) {});
      final copy = PdfDocument.open(dropped, strict: true);
      final top = (copy.object(copy.catalog!)! as PdfDict)['Outlines'];
      expect(_outline(copy, top), 'One Three[Three.a]-');
      // One and Three show; Three is closed.
      expect(copy.integer((copy.resolve(top)! as PdfDict)['Count']), 2);
      final one =
          copy.resolve((copy.resolve(top)! as PdfDict)['First'])! as PdfDict;
      expect(one['Count'], isNull);
      expect(one['Prev'], isNull);
      final three = copy.resolve(one['Next'])! as PdfDict;
      expect(copy.integer(three['Count']), -1);
      expect(copy.resolve(three['Prev']), same(one));
      final destination = copy.resolve(three['Dest'])! as PdfArray;
      expect(
        copy.pages().indexWhere(
          (page) => page.number == (destination.items.first as PdfRef).number,
        ),
        2,
      );
    });

    test('marks signed files and refuses what it cannot write', () {
      expect(
        inspectPdf(
          write(
            'signed.pdf',
            _document(catalog: ' /AcroForm << /SigFlags 3 >>'),
          ),
        ).signed,
        isTrue,
      );
      final source = write('in.pdf', _document());
      final locked = write(
        'locked.pdf',
        _document(trailer: ' /Encrypt 30 0 R'),
      );
      expect(() => inspectPdf(locked), throwsA(PdfStructureError.encrypted));
      expect(
        () => reorderPdf(locked, p.join(root.path, 'a.pdf'), [(0, 0)], (_) {}),
        throwsA(PdfStructureError.encrypted),
      );
      for (final edits in [
        <PageEdit>[],
        [(0, 0), (0, 1)],
        [(4, 0)],
        [(0, 4)],
      ]) {
        expect(
          () => reorderPdf(source, p.join(root.path, 'b.pdf'), edits, (_) {}),
          throwsArgumentError,
        );
      }
      final existing = write('existing.pdf', [1, 2, 3]);
      expect(
        () => reorderPdf(source, existing, [(0, 0)], (_) {}),
        throwsA(isA<FileSystemException>()),
      );
      expect(File(existing).readAsBytesSync(), [1, 2, 3]);
      expect(
        () => inspectPdf(write('empty.pdf', _long(0))),
        throwsA(PdfStructureError.empty),
      );
    });
  });

  group('repository', () {
    late Directory temporary;
    late Directory documents;
    late HistoryStore history;
    late LocalPdfReorder pdfs;
    late List<MethodCall> calls;
    late Future<Object?> Function(MethodCall call) native;
    ({String name, String? path})? picked;

    Future<Object?> answer(MethodCall call) async => switch (call.method) {
      'open' => {
        'sizes': Float64List.fromList([400, 300, 300, 400, 300, 400, 400, 300]),
      },
      'render' => Uint8List.fromList(pixel),
      _ => null,
    };

    setUpAll(sqfliteFfiInit);
    setUp(() async {
      temporary = await Directory(p.join(root.path, 'tmp')).create();
      documents = await Directory(p.join(root.path, 'docs')).create();
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      history = HistoryStore(db);
      final paths = TestPaths(documents, temporary: temporary);
      calls = [];
      native = answer;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, (call) {
            calls.add(call);
            return native(call);
          });
      pdfs = LocalPdfReorder(
        LocalFiles(paths, history),
        history,
        paths,
        PdfPageRenderer(),
      )..choose = () async => picked;
    });
    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, null);
      await history.close();
    });

    ({String name, String? path}) pick(String name, List<int> bytes) {
      final file = File(p.join(temporary.path, name))..writeAsBytesSync(bytes);
      return (name: name, path: file.path);
    }

    test('opens the picked file and refuses what it cannot reorder', () async {
      picked = null;
      expect(await pdfs.pick(), isNull);
      picked = pick('Plan.pdf', _document(catalog: ' /Perms << >>'));
      final file = (await pdfs.pick())!;
      expect(file.name, 'Plan.pdf');
      expect(file.pages, hasLength(4));
      expect(file.pages[1], (width: 300.0, height: 400.0));
      expect(file.signed, isTrue);
      expect(await pdfs.thumbnail(file, 2), pixel);
      expect(calls.last.arguments, containsPair('page', 2));
      expect(calls.last.arguments, containsPair('format', 'png'));

      Future<void> refused(
        ({String name, String? path}) entry,
        PdfReorderFailure failure,
      ) async {
        picked = entry;
        await expectLater(pdfs.pick(), throwsA(failure));
        expect(File(entry.path!).existsSync(), isFalse);
      }

      await refused(
        pick('photo.pdf', latin1.encode('GIF89a')),
        PdfReorderFailure.unsupported,
      );
      final big = File(p.join(temporary.path, 'big.pdf'));
      big.openSync(mode: FileMode.write)
        ..truncateSync(pdfReorderFileBytes + 1)
        ..closeSync();
      await refused((
        name: 'big.pdf',
        path: big.path,
      ), PdfReorderFailure.tooBig);
      await refused(
        pick('locked.pdf', _document(trailer: ' /Encrypt 30 0 R')),
        PdfReorderFailure.locked,
      );
      await refused(
        pick('long.pdf', _long(pdfReorderPageLimit + 1)),
        PdfReorderFailure.tooManyPages,
      );
      // The system sees different pages than the copy would be written from.
      native = (call) async => call.method == 'open'
          ? {
              'sizes': Float64List.fromList([400, 300]),
            }
          : null;
      await refused(
        pick('odd.pdf', _document()),
        PdfReorderFailure.unsupported,
      );
      native = (call) async => throw PlatformException(code: 'locked');
      await refused(
        pick('password.pdf', _document()),
        PdfReorderFailure.locked,
      );
      picked = (name: 'lost.pdf', path: null);
      await expectLater(pdfs.pick(), throwsA(PdfReorderFailure.read));
    });

    test('saves the new order under a generic name', () async {
      picked = pick('Plan.pdf', _document());
      final file = (await pdfs.pick())!;
      final progress = <double>[];
      var committed = false;
      final result = await pdfs.save(
        file,
        const [PdfPageEdit(2, 1), PdfPageEdit(0)],
        cancelled: () => false,
        progress: progress.add,
        committing: () => committed = true,
      );
      expect(result.pages, 2);
      expect(result.pdf.name, matches(RegExp(r'^toolix-\d+\.pdf$')));
      expect(result.pdf.bytes, File(result.pdf.path).lengthSync());
      expect(_pages(PdfDocument.open(result.pdf.path, strict: true)), [
        'C',
        'A',
      ]);
      expect(progress.last, 1);
      expect(progress, orderedEquals([...progress]..sort()));
      expect(committed, isTrue);
      expect(await pdfs.recent(), [result.pdf]);
      expect(File(file.path).readAsBytesSync(), _document());
      expect(
        temporary.listSync().where(
          (e) => p.basename(e.path).startsWith('toolix-work-'),
        ),
        isEmpty,
      );
    });

    test('Extract Pages keeps the chosen pages and its own history', () async {
      final extract = LocalPdfExtract(
        LocalFiles(TestPaths(documents, temporary: temporary), history),
        history,
        TestPaths(documents, temporary: temporary),
        PdfPageRenderer(),
      )..choose = () async => picked;
      picked = pick('Plan.pdf', _document());
      final file = (await extract.pick())!;
      final result = await extract.save(
        file,
        const [PdfPageEdit(1), PdfPageEdit(3)],
        cancelled: () => false,
        progress: (_) {},
        committing: () {},
      );
      final copy = PdfDocument.open(result.pdf.path, strict: true);
      expect(_pages(copy), ['B', 'D']);
      // Bookmarks that led only to pages left out are gone.
      final top = (copy.object(copy.catalog!)! as PdfDict)['Outlines'];
      expect(_outline(copy, top), 'Three[Three.a]-');
      expect(await extract.recent(), [result.pdf]);
      expect(await pdfs.recent(), isEmpty);
      expect(File(file.path).readAsBytesSync(), _document());
    });

    test('cancelling stops the work and saves nothing', () async {
      picked = pick('Plan.pdf', _document());
      final file = (await pdfs.pick())!;
      await expectLater(
        pdfs.save(
          file,
          const [PdfPageEdit(1)],
          cancelled: () => true,
          progress: (_) {},
          committing: () {},
        ),
        throwsA(PdfReorderFailure.cancelled),
      );
      expect(await pdfs.recent(), isEmpty);
      await pdfs.discard(file);
      expect(File(file.path).existsSync(), isFalse);
      expect(calls.last.method, 'close');
    });
  });

  group('cubit', () {
    test('edits pages and knows when there is something to save', () async {
      final pdfs = TestPdfReorder()..picked = () async => testReorderFile();
      final cubit = ReorderPdfCubit(pdfs);
      await cubit.initialize();
      expect(cubit.state.canSave, isFalse);
      await cubit.pick();
      expect(cubit.state.pages, originalPages(4));
      expect(cubit.state.changed, isFalse);
      expect(cubit.state.canSave, isFalse);

      cubit.move(0, 2);
      expect(cubit.state.pages.map((e) => e.page), [1, 2, 0, 3]);
      cubit.move(3, 0);
      expect(cubit.state.pages.map((e) => e.page), [3, 1, 2, 0]);
      cubit.rotate(1, 1);
      cubit.rotate(1, -1);
      cubit.rotate(1, -1);
      expect(cubit.state.pages[1], const PdfPageEdit(1, 3));
      cubit.remove(2);
      expect(cubit.state.pages, const [
        PdfPageEdit(3),
        PdfPageEdit(1, 3),
        PdfPageEdit(0),
      ]);
      expect(cubit.state.canSave, isTrue);
      cubit.reverse();
      expect(cubit.state.pages.map((e) => e.page), [0, 1, 3]);
      cubit.reset();
      expect(cubit.state.pages, originalPages(4));
      expect(cubit.state.changed, isFalse);

      // Out of range moves and the last page are ignored.
      cubit
        ..move(0, 4)
        ..move(-1, 0)
        ..remove(0)
        ..remove(0)
        ..remove(0)
        ..remove(0);
      expect(cubit.state.pages, const [PdfPageEdit(3)]);
      expect(cubit.state.canSave, isTrue);
      await cubit.close();
      expect(pdfs.discarded, hasLength(1));
    });

    test('draws thumbnails once and remembers failures', () async {
      final pdfs = TestPdfReorder()
        ..picked = (() async => testReorderFile())
        ..drawn = (page) async =>
            page == 1 ? throw PdfReorderFailure.unsupported : pixel;
      final cubit = ReorderPdfCubit(pdfs);
      await cubit.initialize();
      await cubit.pick();
      cubit
        ..requestThumbnail(0)
        ..requestThumbnail(1)
        ..requestThumbnail(0)
        ..requestThumbnail(9);
      await pumpEventQueue();
      expect(cubit.state.thumbnails.images.keys, [0]);
      expect(cubit.state.thumbnails.failed, {1});
      cubit
        ..requestThumbnail(0)
        ..requestThumbnail(1);
      await pumpEventQueue();
      expect(pdfs.thumbnails, unorderedEquals([0, 1]));
      await cubit.close();
    });

    test('saves, reports progress and keeps the copy', () async {
      final pdfs = TestPdfReorder()..picked = () async => testReorderFile();
      final release = Completer<void>();
      final work = pdfs.work;
      pdfs.work = (call) async {
        call.progress(.5);
        await release.future;
        call.committing();
        return work(call);
      };
      final cubit = ReorderPdfCubit(pdfs);
      await cubit.initialize();
      await cubit.pick();
      cubit.reverse();
      final saving = cubit.save();
      expect(cubit.state.phase, PdfPhase.creating);
      expect(cubit.state.progress, .5);
      // Editing waits for the save.
      cubit.reset();
      expect(cubit.state.changed, isTrue);
      release.complete();
      await saving;
      expect(cubit.state.phase, PdfPhase.idle);
      expect(cubit.state.copy, (pdf: testPdf, pages: 4));
      expect(cubit.state.recent, [testPdf]);
      expect(pdfs.calls.single.pages.map((e) => e.page), [3, 2, 1, 0]);
      expect(cubit.state.canSave, isFalse);
      expect(
        await cubit.share(testPdf, (x: 0, y: 0, width: 1, height: 1)),
        isTrue,
      );
      expect(pdfs.shared, [testPdf]);

      // A new edit makes a new copy possible.
      cubit.rotate(0, 1);
      expect(cubit.state.copy, isNull);
      expect(cubit.state.canSave, isTrue);
      cubit.clear();
      expect(cubit.state.file, isNull);
      expect(cubit.state.recent, [testPdf]);
      await cubit.close();
    });

    test('failures, cancelling and closing while saving', () async {
      final pdfs = TestPdfReorder()
        ..picked = (() async => testReorderFile())
        ..work = (_) async => throw PdfReorderFailure.storageFull;
      final cubit = ReorderPdfCubit(pdfs);
      await cubit.initialize();
      await cubit.pick();
      cubit.reverse();
      await cubit.save();
      expect(cubit.state.failure, PdfReorderFailure.storageFull);
      expect(cubit.state.changed, isTrue);

      final release = Completer<void>();
      pdfs.work = (call) async {
        await release.future;
        if (call.cancelled()) throw PdfReorderFailure.cancelled;
        return (pdf: testPdf, pages: 4);
      };
      final saving = cubit.save();
      cubit.cancel();
      expect(cubit.state.phase, PdfPhase.cancelling);
      release.complete();
      await saving;
      expect(cubit.state.failure, PdfReorderFailure.cancelled);

      // A failed pick keeps the open file.
      pdfs.picked = () async => throw PdfReorderFailure.tooManyPages;
      await cubit.pick();
      expect(cubit.state.failure, PdfReorderFailure.tooManyPages);
      expect(cubit.state.file, isNotNull);

      final last = Completer<void>();
      pdfs.work = (call) async {
        await last.future;
        return (pdf: testPdf, pages: 4);
      };
      final closing = cubit.save();
      await cubit.close();
      expect(pdfs.discarded, isEmpty);
      last.complete();
      await closing;
      expect(pdfs.discarded, hasLength(1));
    });

    test('unreadable history is a hint', () async {
      final pdfs = TestPdfReorder()..history = () async => throw Exception();
      final cubit = ReorderPdfCubit(pdfs);
      await cubit.initialize();
      expect(cubit.state.failure, PdfReorderFailure.history);
      await cubit.close();
    });
  });

  group('page', () {
    test('the tool is listed under PDF', () {
      expect(ToolCategory.pdf.tools, contains(Tool.reorderPdf));
      expect(Tool.reorderPdf.path, '/pdf/reorder');
    });

    Finder tile(String text) =>
        find.ancestor(of: find.text(text), matching: find.byType(Card)).first;

    for (final language in [AppLanguage.en, AppLanguage.ar]) {
      for (final appearance in [Appearance.light, Appearance.dark]) {
        testWidgets('move, turn, delete and save in '
            '${language.name} ${appearance.name}', (tester) async {
          // Tall enough that the list builds every section.
          await tester.binding.setSurfaceSize(const Size(360, 1600));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final pdfs = TestPdfReorder()
            ..picked = () async => testReorderFile(signed: true);
          final release = Completer<void>();
          final work = pdfs.work;
          pdfs.work = (call) async {
            call.progress(.4);
            await release.future;
            return work(call);
          };
          await launch(
            tester,
            pdfReorder: pdfs,
            initial: Preferences(language: language, appearance: appearance),
          );
          final s = lookupAppLocalizations(Locale(language.name));
          await tapVisible(tester, find.text(s.categoryPdf));
          await tapVisible(tester, find.text(s.toolReorderPdf));
          expect(find.text(s.reorderPdfHelp), findsOneWidget);

          await tapVisible(tester, find.text(s.pdfChoose));
          expect(find.text('report.pdf'), findsOneWidget);
          expect(find.text(s.pdfReorderSigned), findsOneWidget);
          expect(find.text(s.pdfReorderUnchanged), findsOneWidget);
          for (final page in ['1', '2', '3', '4']) {
            expect(find.text(page), findsOneWidget);
          }
          expect(pdfs.thumbnails, unorderedEquals([0, 1, 2, 3]));
          expect(find.byType(Image), findsNWidgets(4));

          // Turn page 2 right, then move page 1 to the end.
          await tapVisible(tester, tile('2'));
          await tapVisible(tester, find.text(s.pdfTurnRight));
          expect(
            tester
                .widget<RotatedBox>(
                  find.descendant(
                    of: tile('2'),
                    matching: find.byType(RotatedBox),
                  ),
                )
                .quarterTurns,
            1,
          );
          await tapVisible(tester, tile('1'));
          await tapVisible(tester, find.text(s.pdfMoveLast));
          expect(find.text(s.pdfPageMoved(4, 1)), findsOneWidget);
          expect(find.text(s.pdfPageMoved(1, 2)), findsOneWidget);

          // Hold the first page, now last, and drop it back on the first.
          final start = tester.getCenter(tile(s.pdfPageMoved(4, 1)));
          final target = tester.getCenter(tile(s.pdfPageMoved(1, 2)));
          final gesture = await tester.startGesture(start);
          await tester.pump(
            kLongPressTimeout + const Duration(milliseconds: 50),
          );
          for (var step = 1; step <= 5; step++) {
            await gesture.moveTo(Offset.lerp(start, target, step / 5)!);
            await tester.pump();
          }
          await gesture.up();
          await tester.pumpAndSettle();
          expect(find.text(s.pdfPageMoved(4, 1)), findsNothing);
          for (final page in ['1', '2', '3', '4']) {
            expect(find.text(page), findsOneWidget);
          }

          // Delete the third page, then save.
          await tapVisible(tester, tile('3'));
          await tapVisible(tester, find.text(s.pdfDeletePage));
          expect(find.text(s.pdfReorderKept(3, 4)), findsOneWidget);
          await tapVisible(
            tester,
            find.widgetWithText(AppButton, s.pdfReorderSave),
          );
          expect(find.byType(ProcessingProgress), findsOneWidget);
          expect(find.text(s.pdfReorderSaving), findsOneWidget);
          expect(pdfs.calls.single.pages, const [
            PdfPageEdit(0),
            PdfPageEdit(1, 1),
            PdfPageEdit(3),
          ]);
          release.complete();
          await tester.pumpAndSettle();
          expect(find.text(s.savedInApp), findsOneWidget);
          await tapVisible(tester, find.text(s.pdfShare));
          expect(pdfs.shared, [testPdf]);
          expect(tester.takeException(), isNull);

          await tapVisible(tester, find.text(s.pdfReorderNew));
          expect(find.text(s.reorderPdfHelp), findsOneWidget);
          expect(find.text(s.pdfRecent), findsOneWidget);
          expect(pdfs.discarded, hasLength(1));
        });
      }
    }

    testWidgets('reverse, reset and refused files', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final pdfs = TestPdfReorder()
        ..picked = (() async => testReorderFile(pages: 2))
        ..drawn = (_) async => throw PdfReorderFailure.unsupported;
      await launch(tester, pdfReorder: pdfs);
      final s = lookupAppLocalizations(const Locale('en'));
      await tapVisible(tester, find.text(s.categoryPdf));
      await tapVisible(tester, find.text(s.toolReorderPdf));
      await tapVisible(tester, find.text(s.pdfChoose));
      expect(find.byTooltip(s.pdfPageFallback), findsNWidgets(2));
      await tapVisible(tester, find.text(s.pdfReverse));
      expect(find.text(s.pdfPageMoved(1, 2)), findsOneWidget);
      await tapVisible(tester, find.text(s.pdfReset));
      expect(find.text('1'), findsOneWidget);
      expect(find.text(s.pdfReorderUnchanged), findsOneWidget);

      pdfs.picked = () async => throw PdfReorderFailure.tooManyPages;
      await tapVisible(tester, find.text(s.pdfChooseAnother));
      expect(
        find.text(s.pdfReorderTooMany(pdfReorderPageLimit)),
        findsOneWidget,
      );
      expect(find.text('report.pdf'), findsOneWidget);
      pdfs.picked = () async => throw PdfReorderFailure.locked;
      await tapVisible(tester, find.text(s.pdfChooseAnother));
      expect(find.text(s.pdfReorderLocked), findsOneWidget);
    });
  });
}
