import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/home/domain/catalog.dart';
import 'package:toolix/features/pdf/data/local_pdf_protect.dart';
import 'package:toolix/features/pdf/data/pdf_protector.dart';
import 'package:toolix/features/pdf/data/pdf_reader.dart';
import 'package:toolix/features/pdf/data/pdf_security.dart';
import 'package:toolix/features/pdf/domain/pdf_protect.dart';
import 'package:toolix/features/pdf/presentation/images_to_pdf_cubit.dart'
    show PdfPhase;
import 'package:toolix/features/pdf/presentation/protect_pdf_cubit.dart';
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

List<int> _drawing(String page) =>
    latin1.encode('BT /F1 12 Tf 20 20 Td (page $page) Tj ET');

/// Two pages, a cropped and turned one, with a bookmark, page labels,
/// a link, document information with escapes, and a string in a stream's
/// dictionary.
Uint8List _document({String trailer = ''}) => _pdf({
  1:
      '<< /Type /Catalog /Pages 2 0 R /Outlines 8 0 R '
      '/PageLabels << /Nums [0 << /S /r >>] >> >>',
  2:
      '<< /Type /Pages /Kids [3 0 R 4 0 R] /Count 2 '
      '/MediaBox [0 0 400 300] /Resources << /Font << /F1 7 0 R >> >> >>',
  3: '<< /Type /Page /Parent 2 0 R /Contents 5 0 R /Annots [10 0 R] >>',
  4:
      '<< /Type /Page /Parent 2 0 R /Contents 6 0 R /Rotate 90 '
      '/CropBox [10 10 390 290] >>',
  5: ('/Note (first page)', _drawing('A')),
  6: ('', _drawing('B')),
  7: '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  8: '<< /Type /Outlines /First 9 0 R /Last 9 0 R /Count 1 >>',
  9: '<< /Title (Intro \\(one\\)) /Parent 8 0 R /Dest [4 0 R /Fit] >>',
  10:
      '<< /Type /Annot /Subtype /Link /Rect [0 0 50 50] '
      '/Dest [4 0 R /Fit] >>',
  11: '<< /Title (Plan\\n2026) /Author <48 69> >>',
}, trailer: ' /Info 11 0 R /ID [<0102> <0304>]$trailer');

String _text(PdfDocument document, PdfValue? value) =>
    switch (document.resolve(value)) {
      final PdfString string => latin1.decode(pdfStringBytes(string)),
      PdfStream(:final data) => latin1.decode(data),
      _ => '',
    };

bool _contains(Uint8List bytes, String text) =>
    latin1.decode(bytes, allowInvalid: true).contains(text);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('toolix-protect-');
  });
  tearDown(() => root.delete(recursive: true));

  String write(String name, List<int> bytes) {
    final file = File(p.join(root.path, name))..writeAsBytesSync(bytes);
    return file.path;
  }

  group('security', () {
    test('passwords need six characters, the same twice', () {
      expect(checkPdfPassword('', ''), PdfPasswordProblem.tooShort);
      expect(checkPdfPassword('12345', '12345'), PdfPasswordProblem.tooShort);
      expect(checkPdfPassword('123456', '12345'), PdfPasswordProblem.mismatch);
      expect(checkPdfPassword('123456', '123456'), isNull);
      // Letters of any language and spaces count, one character each.
      expect(checkPdfPassword('سر ٢٠٢٦', 'سر ٢٠٢٦'), isNull);
      expect(checkPdfPassword('😀😀😀', '😀😀😀'), PdfPasswordProblem.tooShort);
      expect(
        checkPdfPassword('one\ttwo', 'one\ttwo'),
        PdfPasswordProblem.invisible,
      );
      final long = 'ك' * 64; // 128 bytes.
      expect(checkPdfPassword(long, long), PdfPasswordProblem.tooLong);
      expect(pdfPasswordBytes('a' * 200), hasLength(127));
    });

    test('the key opens only with the password and its permissions', () {
      for (final password in ['secret123', 'كلمة سر ٢٠٢٦']) {
        final encryption = PdfEncryption.aes256(password, random: Random(7));
        final dictionary = encryption.dictionary;
        expect(dictionary.name('Filter'), 'Standard');
        expect(dictionary['R'], isA<PdfNumber>());
        expect(unlockPdf(dictionary, password), encryption.key);
        expect(unlockPdf(dictionary, '${password}x'), isNull);
        expect(unlockPdf(dictionary, ''), isNull);
        // Permissions that differ from Perms are refused.
        expect(
          unlockPdf(
            PdfDict({...dictionary.entries, 'P': PdfNumber.integer(-3904)}),
            password,
          ),
          isNull,
        );
        // Only revision 6 is read.
        expect(
          unlockPdf(
            PdfDict({...dictionary.entries, 'R': PdfNumber.integer(4)}),
            password,
          ),
          isNull,
        );
      }
      // Fresh salts and keys every time.
      final a = PdfEncryption.aes256('secret123');
      final b = PdfEncryption.aes256('secret123');
      expect(a.key, isNot(b.key));
    });

    test('data round-trips with a fresh IV and padding is checked', () {
      final encryption = PdfEncryption.aes256('secret123');
      for (final length in [0, 1, 15, 16, 17, 1000]) {
        final data = Uint8List.fromList([
          for (var i = 0; i < length; i++) i % 256,
        ]);
        final encrypted = encryption.encrypt(data);
        expect(encrypted.length, 16 + (length ~/ 16 + 1) * 16);
        expect(decryptPdfData(encryption.key, encrypted), data);
        expect(encryption.encrypt(data), isNot(encrypted));
      }
      // Another key never gives the text back. It usually fails the
      // padding check, but may pass it by chance; the password check is
      // what refuses wrong passwords.
      final other = PdfEncryption.aes256('other1');
      for (var i = 0; i < 50; i++) {
        final sealed = encryption.encrypt(
          Uint8List.fromList(utf8.encode('hello')),
        );
        Uint8List? opened;
        try {
          opened = decryptPdfData(other.key, sealed);
        } on FormatException {
          opened = null;
        }
        expect(opened, isNot(utf8.encode('hello')));
      }
      expect(
        () => decryptPdfData(encryption.key, Uint8List(20)),
        throwsFormatException,
      );
    });

    test('string tokens give their bytes', () {
      Uint8List bytes(String token) =>
          pdfStringBytes(PdfString(Uint8List.fromList(latin1.encode(token))));
      expect(bytes(r'(a\(b\)c\\)'), latin1.encode(r'a(b)c\'));
      expect(bytes(r'(\n\r\t\b\f)'), [10, 13, 9, 8, 12]);
      expect(bytes(r'(\101\7\0613)'), latin1.encode('A\x07\x313'));
      expect(bytes('(one\\\ntwo)'), latin1.encode('onetwo'));
      expect(bytes('(a\r\nb\rc)'), latin1.encode('a\nb\nc'));
      expect(bytes('<48 65 6C6c 6>'), latin1.encode('Hell`'));
      expect(bytes('()'), isEmpty);
      expect(pdfStringBytes(pdfHexString([0, 171, 255])), [0, 171, 255]);
    });
  });

  group('protector', () {
    test('writes an AES-256 copy that opens only with the password', () {
      final source = write('plan.pdf', _document());
      final output = p.join(root.path, 'protected.pdf');
      final progress = <double>[];
      final pages = protectPdf(
        source,
        output,
        'كلمة سر ٢٠٢٦',
        progress.add,
        random: Random(1),
      );
      expect(pages, 2);
      expect(progress.last, 1);
      expect(progress, orderedEquals([...progress]..sort()));
      final bytes = File(output).readAsBytesSync();
      expect(latin1.decode(bytes.sublist(0, 8)), '%PDF-1.7');
      // Nothing readable is left in the file.
      for (final secret in ['page A', 'first page', 'Plan', 'Intro']) {
        expect(_contains(bytes, secret), isFalse, reason: secret);
      }
      expect(
        () => PdfDocument.read(bytes),
        throwsA(PdfStructureError.encrypted),
      );
      expect(
        () => PdfDocument.read(bytes, password: 'wrong-password'),
        throwsA(PdfStructureError.encrypted),
      );

      final copy = PdfDocument.read(
        bytes,
        strict: true,
        password: 'كلمة سر ٢٠٢٦',
      );
      final copied = copy.pages();
      expect(
        [for (final page in copied) _text(copy, page.dict['Contents'])],
        [for (final page in 'AB'.split('')) latin1.decode(_drawing(page))],
      );
      expect(
        _text(
          copy,
          (copy.resolve(copied[0].dict['Contents'])! as PdfStream).dict['Note'],
        ),
        'first page',
      );
      expect(copy.integer(copied[1].dict['Rotate']), 90);
      final catalog = copy.object(copy.catalog!)! as PdfDict;
      expect(catalog['PageLabels'], isNotNull);
      final adobe =
          (copy.resolve(catalog['Extensions'])! as PdfDict)['ADBE']! as PdfDict;
      expect(copy.integer(adobe['ExtensionLevel']), 8);
      final outline = copy.resolve(catalog['Outlines'])! as PdfDict;
      final item = copy.resolve(outline['First'])! as PdfDict;
      expect(_text(copy, item['Title']), 'Intro (one)');
      final info = copy.resolve(copy.trailer['Info'])! as PdfDict;
      expect(_text(copy, info['Title']), 'Plan\n2026');
      expect(_text(copy, info['Author']), 'Hi');
      expect(
        pdfStringBytes(
          (copy.trailer['ID']! as PdfArray).items.first as PdfString,
        ),
        [1, 2],
      );
      // The source is untouched.
      expect(File(source).readAsBytesSync(), _document());
    });

    test('refuses protected, empty and damaged files and never overwrites', () {
      final source = write('plan.pdf', _document());
      final first = p.join(root.path, 'first.pdf');
      protectPdf(source, first, 'secret123', (_) {});
      expect(
        () => protectPdf(first, p.join(root.path, 'again.pdf'), 'x', (_) {}),
        throwsA(PdfStructureError.encrypted),
      );
      final empty = write(
        'empty.pdf',
        _pdf({
          1: '<< /Type /Catalog /Pages 2 0 R >>',
          2: '<< /Type /Pages /Kids [] /Count 0 >>',
        }),
      );
      expect(
        () => protectPdf(empty, p.join(root.path, 'e.pdf'), 'x', (_) {}),
        throwsA(PdfStructureError.empty),
      );
      expect(
        () => protectPdf(source, first, 'secret123', (_) {}),
        throwsA(isA<FileSystemException>()),
      );
    });
  });

  group('repository', () {
    late HistoryStore history;
    late LocalPdfProtect pdfs;
    late Directory temporary;
    ({String name, String? path})? picked;

    setUpAll(sqfliteFfiInit);
    setUp(() async {
      temporary = await Directory(p.join(root.path, 'tmp')).create();
      final documents = await Directory(p.join(root.path, 'docs')).create();
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      history = HistoryStore(db);
      final paths = TestPaths(documents, temporary: temporary);
      pdfs = LocalPdfProtect(LocalFiles(paths, history), history, paths)
        ..choose = () async => picked;
    });
    tearDown(() => history.close());

    ({String name, String? path}) pick(String name, List<int> bytes) {
      final file = File(p.join(temporary.path, name))..writeAsBytesSync(bytes);
      return (name: name, path: file.path);
    }

    test('opens PDFs and refuses what it cannot protect', () async {
      picked = null;
      expect(await pdfs.pick(), isNull);
      picked = pick('Plan.pdf', _document());
      final file = (await pdfs.pick())!;
      expect((file.name, file.pages, file.signed), ('Plan.pdf', 2, false));

      Future<void> refused(
        ({String name, String? path}) entry,
        PdfProtectFailure failure,
      ) async {
        picked = entry;
        await expectLater(pdfs.pick(), throwsA(failure));
        expect(File(entry.path!).existsSync(), isFalse);
      }

      await refused(
        pick('photo.pdf', latin1.encode('GIF89a')),
        PdfProtectFailure.unsupported,
      );
      await refused(
        pick('locked.pdf', _document(trailer: ' /Encrypt << >>')),
        PdfProtectFailure.locked,
      );
      final big = File(p.join(temporary.path, 'big.pdf'));
      big.openSync(mode: FileMode.write)
        ..truncateSync(pdfProtectFileBytes + 1)
        ..closeSync();
      await refused((
        name: 'big.pdf',
        path: big.path,
      ), PdfProtectFailure.tooBig);
      picked = (name: 'lost.pdf', path: null);
      await expectLater(pdfs.pick(), throwsA(PdfProtectFailure.read));
    });

    test('saves the protected copy under a generic name', () async {
      picked = pick('Plan.pdf', _document());
      final file = (await pdfs.pick())!;
      final progress = <double>[];
      var committed = false;
      final result = await pdfs.protect(
        file,
        'secret123',
        cancelled: () => false,
        progress: progress.add,
        committing: () => committed = true,
      );
      expect(result.pages, 2);
      expect(result.pdf.name, matches(RegExp(r'^toolix-\d+\.pdf$')));
      expect(result.pdf.bytes, File(result.pdf.path).lengthSync());
      expect(
        PdfDocument.open(result.pdf.path, password: 'secret123').pages(),
        hasLength(2),
      );
      expect(progress.last, 1);
      expect(committed, isTrue);
      expect(await pdfs.recent(), [result.pdf]);

      // A protected copy can't be protected again.
      picked = (name: 'again.pdf', path: result.pdf.path);
      final copy = File(p.join(temporary.path, 'again.pdf'));
      File(result.pdf.path).copySync(copy.path);
      picked = (name: 'again.pdf', path: copy.path);
      await expectLater(pdfs.pick(), throwsA(PdfProtectFailure.locked));
      expect(
        temporary.listSync().where(
          (e) => p.basename(e.path).startsWith('toolix-work-'),
        ),
        isEmpty,
      );
    });

    test('cancelling stops the work and saves nothing', () async {
      picked = pick('Plan.pdf', _document());
      final file = (await pdfs.pick())!;
      await expectLater(
        pdfs.protect(
          file,
          'secret123',
          cancelled: () => true,
          progress: (_) {},
          committing: () {},
        ),
        throwsA(PdfProtectFailure.cancelled),
      );
      expect(await pdfs.recent(), isEmpty);
      await pdfs.discard(file);
      expect(File(file.path).existsSync(), isFalse);
    });
  });

  group('cubit', () {
    test('checks the password and protects with it', () async {
      final pdfs = TestPdfProtect()..picked = () async => testProtectFile();
      final cubit = ProtectPdfCubit(pdfs);
      await cubit.initialize();
      cubit.typePassword('ignored');
      expect(cubit.state.password, '');
      await cubit.pick();
      expect(cubit.state.canProtect, isFalse);
      expect(cubit.state.passwordProblem, isNull);

      cubit.typePassword('abc');
      expect(cubit.state.passwordProblem, PdfPasswordProblem.tooShort);
      cubit.typePassword('abcdef');
      expect(cubit.state.passwordProblem, isNull);
      expect(cubit.state.mismatch, isFalse);
      cubit.typeConfirmation('abcde');
      expect(cubit.state.mismatch, isTrue);
      expect(cubit.state.canProtect, isFalse);
      cubit.typeConfirmation('abcdef');
      expect(cubit.state.canProtect, isTrue);

      final phases = <PdfPhase>[];
      pdfs.work = (call) async {
        call.progress(.5);
        phases.add(cubit.state.phase);
        call.committing();
        phases.add(cubit.state.phase);
        return (pdf: testPdf, pages: 3);
      };
      await cubit.protect();
      expect(pdfs.calls.single.password, 'abcdef');
      expect(phases, [PdfPhase.creating, PdfPhase.committing]);
      expect(cubit.state.copy, (pdf: testPdf, pages: 3));
      expect(cubit.state.recent, [testPdf]);
      // The password is forgotten once the copy is saved.
      expect((cubit.state.password, cubit.state.confirmation), ('', ''));
      expect(cubit.state.canProtect, isFalse);
      expect(
        await cubit.share(testPdf, (x: 0, y: 0, width: 1, height: 1)),
        isTrue,
      );
      expect(pdfs.shared, [testPdf]);

      cubit.clear();
      expect(cubit.state.file, isNull);
      expect(pdfs.discarded, hasLength(1));
      await cubit.close();
    });

    test('cancelling, failures and refused files', () async {
      final pdfs = TestPdfProtect()..picked = () async => testProtectFile();
      final cubit = ProtectPdfCubit(pdfs);
      await cubit.initialize();
      await cubit.pick();
      cubit
        ..typePassword('secret123')
        ..typeConfirmation('secret123');
      pdfs.work = (call) async {
        while (!call.cancelled()) {
          await Future<void>.delayed(Duration.zero);
        }
        throw PdfProtectFailure.cancelled;
      };
      final running = cubit.protect();
      cubit.typePassword('changed');
      expect(cubit.state.password, 'secret123');
      cubit.cancel();
      await running;
      expect(cubit.state.failure, PdfProtectFailure.cancelled);
      expect(cubit.state.phase, PdfPhase.idle);
      // The password stays after a failure, to try again.
      expect(cubit.state.canProtect, isTrue);

      pdfs.work = (_) async => throw PdfProtectFailure.storageFull;
      await cubit.protect();
      expect(cubit.state.failure, PdfProtectFailure.storageFull);

      pdfs.picked = () async => throw PdfProtectFailure.locked;
      await cubit.pick();
      expect(cubit.state.failure, PdfProtectFailure.locked);
      expect(cubit.state.file?.name, 'report.pdf');
      pdfs.picked = () async => testProtectFile(name: 'other.pdf');
      await cubit.pick();
      expect(cubit.state.file?.name, 'other.pdf');
      expect(cubit.state.password, 'secret123');
      expect(pdfs.discarded.single.name, 'report.pdf');
      await cubit.close();
      expect(pdfs.discarded.last.name, 'other.pdf');

      final broken = TestPdfProtect()..history = () async => throw Exception();
      final next = ProtectPdfCubit(broken);
      await next.initialize();
      expect(next.state.failure, PdfProtectFailure.history);
      await next.close();
    });

    test('closing while protecting releases the file afterwards', () async {
      final release = Completer<void>();
      final pdfs = TestPdfProtect()
        ..picked = (() async => testProtectFile())
        ..work = (call) async {
          await release.future;
          return (pdf: testPdf, pages: 3);
        };
      final cubit = ProtectPdfCubit(pdfs);
      await cubit.initialize();
      await cubit.pick();
      cubit
        ..typePassword('secret123')
        ..typeConfirmation('secret123');
      final running = cubit.protect();
      await cubit.close();
      expect(pdfs.discarded, isEmpty);
      release.complete();
      await running;
      expect(pdfs.discarded, hasLength(1));
    });
  });

  group('page', () {
    test('the tool is listed under PDF', () {
      expect(ToolCategory.pdf.tools, contains(Tool.protectPdf));
      expect(Tool.protectPdf.path, '/pdf/protect');
    });

    for (final language in [AppLanguage.en, AppLanguage.ar]) {
      for (final appearance in [Appearance.light, Appearance.dark]) {
        testWidgets('set a password and protect in '
            '${language.name} ${appearance.name}', (tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 1600));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final pdfs = TestPdfProtect()
            ..picked = () async => testProtectFile(signed: true);
          final release = Completer<void>();
          final work = pdfs.work;
          pdfs.work = (call) async {
            call.progress(.4);
            await release.future;
            return work(call);
          };
          await launch(
            tester,
            pdfProtect: pdfs,
            initial: Preferences(language: language, appearance: appearance),
          );
          final s = lookupAppLocalizations(Locale(language.name));
          await tapVisible(tester, find.text(s.categoryPdf));
          await tapVisible(tester, find.text(s.toolProtectPdf));
          expect(find.text(s.protectPdfHelp), findsOneWidget);

          await tapVisible(tester, find.text(s.pdfChoose));
          expect(find.text('report.pdf'), findsOneWidget);
          expect(find.text(s.pdfProtectSigned), findsOneWidget);
          expect(find.text(s.pdfPasswordWarning), findsOneWidget);
          AppButton button() => tester.widget<AppButton>(
            find.widgetWithText(AppButton, s.pdfProtectSave),
          );
          expect(button().onPressed, isNull);

          final fields = find.byType(TextField);
          bool hidden() => tester.widget<TextField>(fields.first).obscureText;
          expect(hidden(), isTrue);
          await tester.enterText(fields.first, 'abc');
          await tester.pump();
          expect(
            find.text(s.pdfPasswordTooShort(pdfPasswordMinLength)),
            findsOneWidget,
          );
          await tester.enterText(fields.first, 'سر ٢٠٢٦ ok');
          await tester.enterText(fields.last, 'سر ٢٠٢٦');
          await tester.pump();
          expect(find.text(s.pdfPasswordMismatch), findsOneWidget);
          expect(button().onPressed, isNull);
          await tester.enterText(fields.last, 'سر ٢٠٢٦ ok');
          await tester.pump();
          expect(find.text(s.pdfPasswordMismatch), findsNothing);

          await tapVisible(tester, find.byTooltip(s.pdfPasswordShow));
          expect(hidden(), isFalse);
          await tapVisible(tester, find.byTooltip(s.pdfPasswordHide));
          expect(hidden(), isTrue);
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();

          await tapVisible(
            tester,
            find.widgetWithText(AppButton, s.pdfProtectSave),
          );
          expect(find.byType(ProcessingProgress), findsOneWidget);
          expect(find.text(s.pdfProtectSaving), findsOneWidget);
          expect(pdfs.calls.single.password, 'سر ٢٠٢٦ ok');
          release.complete();
          await tester.pumpAndSettle();
          expect(find.text(s.savedInApp), findsOneWidget);
          expect(find.text(s.pdfProtectDone), findsOneWidget);
          // The fields are emptied with the password.
          expect(
            tester.widget<TextField>(fields.first).controller!.text,
            isEmpty,
          );
          await tapVisible(tester, find.text(s.pdfShare));
          expect(pdfs.shared, [testPdf]);
          expect(tester.takeException(), isNull);

          await tapVisible(tester, find.text(s.pdfProtectNew));
          expect(find.text(s.protectPdfHelp), findsOneWidget);
          expect(find.text(s.pdfRecent), findsOneWidget);
          expect(pdfs.discarded, hasLength(1));
        });
      }
    }

    testWidgets('refused files keep the open one', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final pdfs = TestPdfProtect()..picked = () async => testProtectFile();
      await launch(tester, pdfProtect: pdfs);
      final s = lookupAppLocalizations(const Locale('en'));
      await tapVisible(tester, find.text(s.categoryPdf));
      await tapVisible(tester, find.text(s.toolProtectPdf));
      await tapVisible(tester, find.text(s.pdfChoose));
      pdfs.picked = () async => throw PdfProtectFailure.locked;
      await tapVisible(tester, find.text(s.pdfChooseAnother));
      expect(find.text(s.pdfProtectLocked), findsOneWidget);
      expect(find.text('report.pdf'), findsOneWidget);
      pdfs.picked = () async => throw PdfProtectFailure.tooBig;
      await tapVisible(tester, find.text(s.pdfChooseAnother));
      expect(
        find.text(s.pdfProtectTooBig(s.fileSize(pdfProtectFileBytes))),
        findsOneWidget,
      );
    });
  });
}
