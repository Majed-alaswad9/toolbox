import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pointycastle/block/aes.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/api.dart' show KeyParameter;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/home/domain/catalog.dart';
import 'package:toolix/features/pdf/data/local_pdf_unlock.dart';
import 'package:toolix/features/pdf/data/pdf_protector.dart';
import 'package:toolix/features/pdf/data/pdf_reader.dart';
import 'package:toolix/features/pdf/data/pdf_rewriter.dart' show pdfId;
import 'package:toolix/features/pdf/data/pdf_security.dart';
import 'package:toolix/features/pdf/data/pdf_unlocker.dart';
import 'package:toolix/features/pdf/domain/pdf_unlock.dart';
import 'package:toolix/features/pdf/presentation/images_to_pdf_cubit.dart'
    show PdfPhase;
import 'package:toolix/features/pdf/presentation/unlock_pdf_cubit.dart';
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

/// A string's text: UTF-16 with its byte order mark, or Latin-1.
String _text(PdfDocument document, PdfValue? value) {
  final bytes = switch (document.resolve(value)) {
    final PdfString string => pdfStringBytes(string),
    PdfStream(:final data) => data,
    _ => Uint8List(0),
  };
  if (bytes.length >= 2 && bytes[0] == 0xfe && bytes[1] == 0xff) {
    return String.fromCharCodes([
      for (var i = 2; i + 1 < bytes.length; i += 2)
        bytes[i] << 8 | bytes[i + 1],
    ]);
  }
  return latin1.decode(bytes);
}

String _title(PdfDocument document) =>
    switch (document.resolve(document.trailer['Info'])) {
      final PdfDict info => _text(document, info['Title']),
      _ => '',
    };

String _firstBookmark(PdfDocument document) {
  final catalog = document.object(document.catalog!)! as PdfDict;
  final outlines = document.resolve(catalog['Outlines'])! as PdfDict;
  final first = document.resolve(outlines['First'])! as PdfDict;
  return _text(document, first['Title']);
}

/// The decoded first content stream of the first page.
Uint8List _content(PdfDocument document) =>
    switch (document.resolve(document.pages().first.dict['Contents'])) {
      final PdfStream stream => decodeStream(stream, document),
      _ => Uint8List(0),
    };

/// Files made by other writers, in test/fixtures/pdf.
typedef _Fixture = ({
  String name,
  String user,
  String? owner,
  PdfLockCipher cipher,
  int bits,
  String title,
});

const _fixtures = <_Fixture>[
  // pypdf 6.16.1, revision 2 and 3.
  (
    name: 'rc4-40-r2',
    user: 'pyUser',
    owner: 'pyOwner',
    cipher: PdfLockCipher.rc4,
    bits: 40,
    title: 'Plan سر 2026',
  ),
  (
    name: 'rc4-128-r3',
    user: 'pyUser',
    owner: 'pyOwner',
    cipher: PdfLockCipher.rc4,
    bits: 128,
    title: 'Plan سر 2026',
  ),
  (
    name: 'rc4-restricted',
    user: '',
    owner: 'pyOwner',
    cipher: PdfLockCipher.rc4,
    bits: 128,
    title: 'Plan سر 2026',
  ),
  // Apple PDFKit and Core Graphics, revision 4 with AESV2.
  (
    name: 'aes128-r4',
    user: 'userAES',
    owner: 'ownerAES',
    cipher: PdfLockCipher.aes128,
    bits: 128,
    title: 'Plan',
  ),
  (
    name: 'aes128-restricted',
    user: '',
    owner: 'owner',
    cipher: PdfLockCipher.aes128,
    bits: 128,
    title: 'Plan',
  ),
  // Core Graphics, 40-bit RC4 at revision 3. Its owner password opens it
  // neither here nor in PDFKit, so only the user password is checked.
  (
    name: 'rc4-40-r3-apple',
    user: 'user40',
    owner: null,
    cipher: PdfLockCipher.rc4,
    bits: 40,
    title: 'Plan',
  ),
];

String _fixture(String name) => p.join('test', 'fixtures', 'pdf', '$name.pdf');

/// AES-256 at revision 5, Acrobat 9's deprecated form: plain SHA-256 and
/// no Perms check.
({PdfDict dict, Uint8List key}) _revision5(String user, String owner) {
  final random = Random(3);
  Uint8List bytes(int length) => Uint8List.fromList([
    for (var i = 0; i < length; i++) random.nextInt(256),
  ]);
  Uint8List sha(List<int> data) =>
      SHA256Digest().process(Uint8List.fromList(data));
  Uint8List wrap(Uint8List key, Uint8List data) {
    final aes = AESEngine()..init(true, KeyParameter(key));
    final out = Uint8List(32);
    var previous = Uint8List(16);
    for (var block = 0; block < 2; block++) {
      final input = Uint8List.fromList([
        for (var i = 0; i < 16; i++) data[block * 16 + i] ^ previous[i],
      ]);
      aes.processBlock(input, 0, out, block * 16);
      previous = Uint8List.sublistView(out, block * 16, block * 16 + 16);
    }
    return out;
  }

  final key = bytes(32);
  final userSalts = bytes(16), ownerSalts = bytes(16);
  final u = Uint8List.fromList([
    ...sha([...utf8.encode(user), ...userSalts.sublist(0, 8)]),
    ...userSalts,
  ]);
  final o = Uint8List.fromList([
    ...sha([...utf8.encode(owner), ...ownerSalts.sublist(0, 8), ...u]),
    ...ownerSalts,
  ]);
  final ue = wrap(sha([...utf8.encode(user), ...userSalts.sublist(8)]), key);
  final oe = wrap(
    sha([...utf8.encode(owner), ...ownerSalts.sublist(8), ...u]),
    key,
  );
  final filter = PdfDict({
    'CFM': const PdfName('AESV3'),
    'Length': PdfNumber.integer(32),
  });
  return (
    key: key,
    dict: PdfDict({
      'Filter': const PdfName('Standard'),
      'V': PdfNumber.integer(5),
      'R': PdfNumber.integer(5),
      'Length': PdfNumber.integer(256),
      'CF': PdfDict({'StdCF': filter}),
      'StmF': const PdfName('StdCF'),
      'StrF': const PdfName('StdCF'),
      'P': PdfNumber.integer(-3904),
      'U': pdfHexString(u),
      'O': pdfHexString(o),
      'UE': pdfHexString(ue),
      'OE': pdfHexString(oe),
    }),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('toolix-unlock-');
  });
  tearDown(() => root.delete(recursive: true));

  String write(String name, List<int> bytes) {
    final file = File(p.join(root.path, name))..writeAsBytesSync(bytes);
    return file.path;
  }

  group('reader', () {
    test('opens RC4 and AES-128 files from other writers', () {
      for (final fixture in _fixtures) {
        final bytes = File(_fixture(fixture.name)).readAsBytesSync();
        for (final password in [fixture.user, ?fixture.owner]) {
          final document = PdfDocument.read(
            bytes,
            password: password,
            strict: true,
          );
          final reason = '${fixture.name} "$password"';
          expect(document.encrypted, isTrue, reason: reason);
          expect(document.security?.bits, fixture.bits, reason: reason);
          expect(document.pages(), hasLength(1), reason: reason);
          expect(
            latin1.decode(_content(document).take(5).toList()),
            'q Q q',
            reason: reason,
          );
          expect(_title(document), fixture.title, reason: reason);
        }
        for (final wrong in ['wrong', if (fixture.user.isNotEmpty) '']) {
          expect(
            () => PdfDocument.read(bytes, password: wrong),
            throwsA(PdfStructureError.encrypted),
            reason: '${fixture.name} "$wrong"',
          );
        }
        // Without a password it stays locked, or throws.
        expect(
          () => PdfDocument.read(bytes),
          throwsA(PdfStructureError.encrypted),
        );
        final locked = PdfDocument.read(bytes, allowLocked: true);
        expect(locked.locked, isTrue);
        expect(locked.security, isNull);
      }
    });

    test('AES-256 revision 5 opens with either password', () {
      final (:dict, :key) = _revision5('ab', 'owner');
      expect(PdfSecurity.open(dict, null, 'ab')?.key, key);
      expect(PdfSecurity.open(dict, null, 'owner')?.key, key);
      expect(PdfSecurity.open(dict, null, 'abc'), isNull);
      expect(PdfSecurity.kind(dict), (cipher: PdfCipher.aes256, bits: 256));
      // Toolix's own files are revision 6.
      final own = PdfEncryption.aes256('secret123').dictionary;
      expect(PdfSecurity.open(own, null, 'secret123'), isNotNull);
      expect(PdfSecurity.open(own, null, 'secret12'), isNull);
    });

    test('other handlers and unknown ciphers are not supported', () {
      final aes = PdfEncryption.aes256('secret123').dictionary;
      for (final dict in [
        PdfDict({...aes.entries, 'Filter': const PdfName('Adobe.PubSec')}),
        PdfDict({...aes.entries, 'R': PdfNumber.integer(7)}),
        PdfDict({
          ...aes.entries,
          'CF': PdfDict({
            'StdCF': PdfDict({'CFM': const PdfName('Unknown')}),
          }),
        }),
        PdfDict({
          'Filter': const PdfName('Standard'),
          'V': PdfNumber.integer(2),
          'R': PdfNumber.integer(3),
          'Length': PdfNumber.integer(20),
        }),
      ]) {
        expect(PdfSecurity.kind(dict), isNull);
        expect(PdfSecurity.open(dict, null, 'secret123'), isNull);
      }
    });
  });

  group('unlocker', () {
    test('inspects files without their password', () {
      for (final fixture in _fixtures) {
        final file = inspectLockedPdf(_fixture(fixture.name), name: 'a.pdf');
        final restricted = fixture.user.isEmpty;
        expect(
          (file.cipher, file.bits, file.needsPassword, file.pages),
          (fixture.cipher, fixture.bits, !restricted, restricted ? 1 : null),
          reason: fixture.name,
        );
      }
      final source = write('plan.pdf', _document());
      expect(
        () => inspectLockedPdf(source, name: 'plan.pdf'),
        throwsA(PdfUnlockFailure.notProtected),
      );
      final output = p.join(root.path, 'protected.pdf');
      protectPdf(source, output, 'secret123', (_) {});
      final file = inspectLockedPdf(output, name: 'protected.pdf');
      expect(
        (file.cipher, file.bits, file.needsPassword, file.pages, file.signed),
        (PdfLockCipher.aes256, 256, true, null, false),
      );
      final pubSec = write(
        'certificate.pdf',
        _document(trailer: ' /Encrypt << /Filter /Adobe.PubSec /V 5 /R 5 >>'),
      );
      expect(
        () => inspectLockedPdf(pubSec, name: 'certificate.pdf'),
        throwsA(PdfUnlockFailure.unsupported),
      );
    });

    test('removes Toolix passwords and keeps the document', () {
      final source = write('plan.pdf', _document());
      final protected = p.join(root.path, 'protected.pdf');
      protectPdf(source, protected, 'كلمة سر ٢٠٢٦', (_) {});
      final before = File(protected).readAsBytesSync();

      final wrong = p.join(root.path, 'wrong.pdf');
      expect(
        () => removePdfPassword(protected, wrong, 'كلمة سر', (_) {}),
        throwsA(PdfStructureError.encrypted),
      );
      expect(File(wrong).existsSync(), isFalse);

      final output = p.join(root.path, 'unlocked.pdf');
      final progress = <double>[];
      expect(
        removePdfPassword(protected, output, 'كلمة سر ٢٠٢٦', progress.add),
        2,
      );
      expect(progress.last, 1);
      expect(progress, orderedEquals([...progress]..sort()));
      // The source is untouched.
      expect(File(protected).readAsBytesSync(), before);

      final document = PdfDocument.open(output, strict: true);
      expect(document.encrypted, isFalse);
      expect(document.trailer['Encrypt'], isNull);
      final pages = document.pages();
      expect(pages, hasLength(2));
      expect(document.integer(pages[1].dict['Rotate']), 90);
      expect(
        latin1.decode(_content(document)),
        'BT /F1 12 Tf 20 20 Td (page A) Tj ET',
      );
      final stream =
          document.resolve(pages.first.dict['Contents'])! as PdfStream;
      expect(_text(document, stream.dict['Note']), 'first page');
      expect(_title(document), 'Plan\n2026');
      expect(_firstBookmark(document), 'Intro (one)');
      expect(pdfId(document)?.items, hasLength(2));
      expect(pdfStringBytes(pdfId(document)!.items.first as PdfString), [1, 2]);
      // Readable in the file itself.
      expect(
        latin1.decode(File(output).readAsBytesSync(), allowInvalid: true),
        isNot(contains('/Encrypt')),
      );
    });

    test('removes RC4 and AES-128 encryption and restrictions', () {
      for (final fixture in _fixtures) {
        final output = p.join(root.path, '${fixture.name}.pdf');
        expect(
          removePdfPassword(
            _fixture(fixture.name),
            output,
            fixture.user,
            (_) {},
          ),
          1,
          reason: fixture.name,
        );
        final document = PdfDocument.open(output, strict: true);
        expect(document.encrypted, isFalse, reason: fixture.name);
        expect(_title(document), fixture.title, reason: fixture.name);
        expect(latin1.decode(_content(document).take(5).toList()), 'q Q q');
        if (fixture.title != 'Plan') {
          expect(_firstBookmark(document), 'Intro', reason: fixture.name);
        }
        // The owner password works as well.
        if (fixture.owner case final owner?) {
          final again = p.join(root.path, '${fixture.name}-owner.pdf');
          removePdfPassword(_fixture(fixture.name), again, owner, (_) {});
          expect(PdfDocument.open(again).encrypted, isFalse);
        }
      }
    });

    test('refuses unprotected and empty files', () {
      final source = write('plan.pdf', _document());
      expect(
        () =>
            removePdfPassword(source, p.join(root.path, 'out.pdf'), '', (_) {}),
        throwsA(PdfUnlockFailure.notProtected),
      );
      final empty = write(
        'empty.pdf',
        _pdf({
          1: '<< /Type /Catalog /Pages 2 0 R >>',
          2: '<< /Type /Pages /Kids [] /Count 0 >>',
        }, trailer: ' /ID [<01> <01>]'),
      );
      final protected = p.join(root.path, 'empty-protected.pdf');
      expect(
        () => protectPdf(empty, protected, 'secret123', (_) {}),
        throwsA(PdfStructureError.empty),
      );
    });
  });

  group('repository', () {
    late HistoryStore history;
    late LocalPdfUnlock pdfs;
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
      pdfs = LocalPdfUnlock(LocalFiles(paths, history), history, paths)
        ..choose = () async => picked;
    });
    tearDown(() => history.close());

    ({String name, String? path}) pick(String name, List<int> bytes) {
      final file = File(p.join(temporary.path, name))..writeAsBytesSync(bytes);
      return (name: name, path: file.path);
    }

    ({String name, String? path}) pickFixture(String name) =>
        pick('$name.pdf', File(_fixture(name)).readAsBytesSync());

    test('opens protected PDFs and refuses others', () async {
      picked = null;
      expect(await pdfs.pick(), isNull);
      picked = pickFixture('aes128-r4');
      final file = (await pdfs.pick())!;
      expect(
        (file.name, file.needsPassword, file.cipher, file.pages),
        ('aes128-r4.pdf', true, PdfLockCipher.aes128, null),
      );

      Future<void> refused(
        ({String name, String? path}) entry,
        PdfUnlockFailure failure,
      ) async {
        picked = entry;
        await expectLater(pdfs.pick(), throwsA(failure));
        expect(File(entry.path!).existsSync(), isFalse);
      }

      await refused(
        pick('photo.pdf', latin1.encode('GIF89a')),
        PdfUnlockFailure.unsupported,
      );
      await refused(
        pick('plain.pdf', _document()),
        PdfUnlockFailure.notProtected,
      );
      await refused(
        pick(
          'certificate.pdf',
          _document(trailer: ' /Encrypt << /Filter /Adobe.PubSec >>'),
        ),
        PdfUnlockFailure.unsupported,
      );
      final big = File(p.join(temporary.path, 'big.pdf'));
      big.openSync(mode: FileMode.write)
        ..truncateSync(pdfUnlockFileBytes + 1)
        ..closeSync();
      await refused((name: 'big.pdf', path: big.path), PdfUnlockFailure.tooBig);
      picked = (name: 'lost.pdf', path: null);
      await expectLater(pdfs.pick(), throwsA(PdfUnlockFailure.read));
    });

    test('a wrong password saves nothing, the right one saves', () async {
      picked = pickFixture('rc4-128-r3');
      final file = (await pdfs.pick())!;
      await expectLater(
        pdfs.unlock(
          file,
          'pyuser',
          cancelled: () => false,
          progress: (_) {},
          committing: () {},
        ),
        throwsA(PdfUnlockFailure.wrongPassword),
      );
      expect(await pdfs.recent(), isEmpty);

      final progress = <double>[];
      var committed = false;
      final result = await pdfs.unlock(
        file,
        'pyOwner',
        cancelled: () => false,
        progress: progress.add,
        committing: () => committed = true,
      );
      expect(result.pages, 1);
      expect(result.pdf.name, matches(RegExp(r'^toolix-\d+\.pdf$')));
      expect(result.pdf.bytes, File(result.pdf.path).lengthSync());
      expect(PdfDocument.open(result.pdf.path).encrypted, isFalse);
      expect(progress.last, 1);
      expect(committed, isTrue);
      expect(await pdfs.recent(), [result.pdf]);

      // The unlocked copy is not protected any more.
      final copy = File(p.join(temporary.path, 'again.pdf'));
      File(result.pdf.path).copySync(copy.path);
      picked = (name: 'again.pdf', path: copy.path);
      await expectLater(pdfs.pick(), throwsA(PdfUnlockFailure.notProtected));
      expect(
        temporary.listSync().where(
          (e) => p.basename(e.path).startsWith('toolix-work-'),
        ),
        isEmpty,
      );
    });

    test('restricted files need no password', () async {
      picked = pickFixture('aes128-restricted');
      final file = (await pdfs.pick())!;
      expect((file.needsPassword, file.pages), (false, 1));
      final result = await pdfs.unlock(
        file,
        'typed by mistake',
        cancelled: () => false,
        progress: (_) {},
        committing: () {},
      );
      expect(PdfDocument.open(result.pdf.path).encrypted, isFalse);
    });

    test('cancelling stops the work and saves nothing', () async {
      picked = pickFixture('aes128-r4');
      final file = (await pdfs.pick())!;
      await expectLater(
        pdfs.unlock(
          file,
          'userAES',
          cancelled: () => true,
          progress: (_) {},
          committing: () {},
        ),
        throwsA(PdfUnlockFailure.cancelled),
      );
      expect(await pdfs.recent(), isEmpty);
      await pdfs.discard(file);
      expect(File(file.path).existsSync(), isFalse);
    });
  });

  group('cubit', () {
    test('unlocks with the password and then forgets it', () async {
      final pdfs = TestPdfUnlock()..picked = () async => testUnlockFile();
      final cubit = UnlockPdfCubit(pdfs);
      await cubit.initialize();
      cubit.typePassword('ignored');
      expect(cubit.state.password, '');
      await cubit.pick();
      expect(cubit.state.canUnlock, isFalse);
      cubit.typePassword('x');
      expect(cubit.state.canUnlock, isTrue);

      pdfs.work = (_) async => throw PdfUnlockFailure.wrongPassword;
      await cubit.unlock();
      expect(cubit.state.wrongPassword, isTrue);
      // The wrong password stays to be corrected, and can't be retried as is.
      expect(cubit.state.password, 'x');
      expect(cubit.state.canUnlock, isFalse);
      cubit.typePassword('secret');
      expect(cubit.state.wrongPassword, isFalse);
      expect(cubit.state.failure, isNull);

      final phases = <PdfPhase>[];
      pdfs.work = (call) async {
        call.progress(.5);
        phases.add(cubit.state.phase);
        call.committing();
        phases.add(cubit.state.phase);
        return (pdf: testPdf, pages: 3);
      };
      await cubit.unlock();
      expect(pdfs.calls.last.password, 'secret');
      expect(phases, [PdfPhase.creating, PdfPhase.committing]);
      expect(cubit.state.copy, (pdf: testPdf, pages: 3));
      expect(cubit.state.recent, [testPdf]);
      expect(cubit.state.password, '');
      expect(cubit.state.canUnlock, isFalse);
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

    test('restricted files, cancelling, failures and refused files', () async {
      final pdfs = TestPdfUnlock()
        ..picked = () async => testUnlockFile(needsPassword: false, pages: 2);
      final cubit = UnlockPdfCubit(pdfs);
      await cubit.initialize();
      await cubit.pick();
      // Nothing to type for a file that opens without a password.
      expect(cubit.state.canUnlock, isTrue);
      pdfs.work = (call) async {
        while (!call.cancelled()) {
          await Future<void>.delayed(Duration.zero);
        }
        throw PdfUnlockFailure.cancelled;
      };
      final running = cubit.unlock();
      cubit.typePassword('changed');
      expect(cubit.state.password, '');
      cubit.cancel();
      await running;
      expect(cubit.state.failure, PdfUnlockFailure.cancelled);
      expect(cubit.state.phase, PdfPhase.idle);
      expect(cubit.state.canUnlock, isTrue);

      pdfs.work = (_) async => throw PdfUnlockFailure.storageFull;
      await cubit.unlock();
      expect(cubit.state.failure, PdfUnlockFailure.storageFull);

      pdfs.picked = () async => throw PdfUnlockFailure.notProtected;
      await cubit.pick();
      expect(cubit.state.failure, PdfUnlockFailure.notProtected);
      expect(cubit.state.file?.name, 'locked.pdf');
      // A new file starts without the last file's password.
      pdfs.picked = () async => testUnlockFile();
      await cubit.pick();
      cubit.typePassword('secret');
      pdfs.picked = () async => testUnlockFile(name: 'other.pdf');
      await cubit.pick();
      expect(cubit.state.file?.name, 'other.pdf');
      expect(cubit.state.password, '');
      expect(pdfs.discarded.map((file) => file.name), [
        'locked.pdf',
        'locked.pdf',
      ]);
      await cubit.close();
      expect(pdfs.discarded.last.name, 'other.pdf');

      final broken = TestPdfUnlock()..history = () async => throw Exception();
      final next = UnlockPdfCubit(broken);
      await next.initialize();
      expect(next.state.failure, PdfUnlockFailure.history);
      await next.close();
    });

    test('closing while unlocking releases the file afterwards', () async {
      final release = Completer<void>();
      final pdfs = TestPdfUnlock()
        ..picked = (() async => testUnlockFile())
        ..work = (call) async {
          await release.future;
          return (pdf: testPdf, pages: 3);
        };
      final cubit = UnlockPdfCubit(pdfs);
      await cubit.initialize();
      await cubit.pick();
      cubit.typePassword('secret');
      final running = cubit.unlock();
      await cubit.close();
      expect(pdfs.discarded, isEmpty);
      release.complete();
      await running;
      expect(pdfs.discarded, hasLength(1));
    });
  });

  group('page', () {
    test('the tool is listed under PDF', () {
      expect(ToolCategory.pdf.tools.last, Tool.unlockPdf);
      expect(Tool.unlockPdf.path, '/pdf/unlock');
    });

    for (final language in [AppLanguage.en, AppLanguage.ar]) {
      for (final appearance in [Appearance.light, Appearance.dark]) {
        testWidgets('type a password and unlock in '
            '${language.name} ${appearance.name}', (tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 1600));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final pdfs = TestPdfUnlock()..picked = () async => testUnlockFile();
          final release = Completer<void>();
          await launch(
            tester,
            pdfUnlock: pdfs,
            initial: Preferences(language: language, appearance: appearance),
          );
          final s = lookupAppLocalizations(Locale(language.name));
          await tapVisible(tester, find.text(s.categoryPdf));
          await tapVisible(tester, find.text(s.toolUnlockPdf));
          expect(find.text(s.unlockPdfHelp), findsOneWidget);

          await tapVisible(tester, find.text(s.pdfChoose));
          expect(find.text('locked.pdf'), findsOneWidget);
          expect(
            find.text(s.pdfUnlockNeedsPassword('AES-256')),
            findsOneWidget,
          );
          expect(find.text(s.pdfUnlockPasswordHint), findsOneWidget);
          AppButton button() => tester.widget<AppButton>(
            find.widgetWithText(AppButton, s.pdfUnlockSave),
          );
          expect(button().onPressed, isNull);

          final field = find.byType(TextField);
          bool hidden() => tester.widget<TextField>(field).obscureText;
          expect(hidden(), isTrue);
          await tester.enterText(field, 'خطأ');
          await tester.pump();
          expect(button().onPressed, isNotNull);
          pdfs.work = (_) async => throw PdfUnlockFailure.wrongPassword;
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
          await tapVisible(
            tester,
            find.widgetWithText(AppButton, s.pdfUnlockSave),
          );
          expect(find.text(s.pdfUnlockWrong), findsOneWidget);
          expect(button().onPressed, isNull);

          await tester.enterText(field, 'سر ٢٠٢٦');
          await tester.pump();
          expect(find.text(s.pdfUnlockWrong), findsNothing);
          await tapVisible(tester, find.byTooltip(s.pdfPasswordShow));
          expect(hidden(), isFalse);
          await tapVisible(tester, find.byTooltip(s.pdfPasswordHide));
          expect(hidden(), isTrue);
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();

          pdfs.work = (call) async {
            call.progress(.4);
            await release.future;
            return (pdf: testPdf, pages: 3);
          };
          await tapVisible(
            tester,
            find.widgetWithText(AppButton, s.pdfUnlockSave),
          );
          expect(find.byType(ProcessingProgress), findsOneWidget);
          expect(find.text(s.pdfUnlockSaving), findsOneWidget);
          expect(pdfs.calls.last.password, 'سر ٢٠٢٦');
          release.complete();
          await tester.pumpAndSettle();
          expect(find.text(s.savedInApp), findsOneWidget);
          expect(find.text(s.pdfUnlockDone), findsOneWidget);
          expect(tester.widget<TextField>(field).controller!.text, isEmpty);
          await tapVisible(tester, find.text(s.pdfShare));
          expect(pdfs.shared, [testPdf]);
          expect(tester.takeException(), isNull);

          await tapVisible(tester, find.text(s.pdfUnlockNew));
          expect(find.text(s.unlockPdfHelp), findsOneWidget);
          expect(find.text(s.pdfRecent), findsOneWidget);
          expect(pdfs.discarded, hasLength(1));
        });
      }
    }

    testWidgets('restricted files need no password', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final pdfs = TestPdfUnlock()
        ..picked = () async => testUnlockFile(
          needsPassword: false,
          cipher: PdfLockCipher.rc4,
          bits: 40,
          pages: 2,
          signed: true,
        );
      await launch(tester, pdfUnlock: pdfs);
      final s = lookupAppLocalizations(const Locale('en'));
      await tapVisible(tester, find.text(s.categoryPdf));
      await tapVisible(tester, find.text(s.toolUnlockPdf));
      await tapVisible(tester, find.text(s.pdfChoose));
      expect(
        find.text(s.pdfUnlockRestricted(s.pdfUnlockRc4(40))),
        findsOneWidget,
      );
      expect(find.text(s.pdfUnlockNoPassword), findsOneWidget);
      expect(find.text(s.pdfUnlockSigned), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await tapVisible(
        tester,
        find.widgetWithText(AppButton, s.pdfUnlockSaveRestricted),
      );
      expect(find.text(s.pdfUnlockDone), findsOneWidget);
      expect(pdfs.calls.single.password, '');
    });

    testWidgets('refused files keep the open one', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final pdfs = TestPdfUnlock()..picked = () async => testUnlockFile();
      await launch(tester, pdfUnlock: pdfs);
      final s = lookupAppLocalizations(const Locale('en'));
      await tapVisible(tester, find.text(s.categoryPdf));
      await tapVisible(tester, find.text(s.toolUnlockPdf));
      await tapVisible(tester, find.text(s.pdfChoose));
      for (final (failure, message) in [
        (PdfUnlockFailure.notProtected, s.pdfUnlockNotProtected),
        (PdfUnlockFailure.unsupported, s.pdfUnlockUnsupported),
        (
          PdfUnlockFailure.tooBig,
          s.pdfUnlockTooBig(s.fileSize(pdfUnlockFileBytes)),
        ),
      ]) {
        pdfs.picked = () async => throw failure;
        await tapVisible(tester, find.text(s.pdfChooseAnother));
        expect(find.text(message), findsOneWidget);
        expect(find.text('locked.pdf'), findsOneWidget);
      }
    });
  });
}
