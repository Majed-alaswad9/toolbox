import 'dart:async';
import 'dart:convert';
import 'dart:io';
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
import 'package:toolix/features/home/presentation/tool_views.dart';
import 'package:toolix/features/images/data/image_codec.dart';
import 'package:toolix/features/images/data/photo_transcoder.dart';
import 'package:toolix/features/images/data/watermark_renderer.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/images/presentation/photo_batch_cubit.dart';
import 'package:toolix/features/pdf/data/local_pdfs.dart';
import 'package:toolix/features/pdf/data/pdf_writer.dart';
import 'package:toolix/features/pdf/domain/pdf.dart';
import 'package:toolix/features/pdf/presentation/images_to_pdf_cubit.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

Uint8List jpeg(int width, int height, {int quality = 80}) => img.encodeJpg(
  img.Image(width: width, height: height)..clear(img.ColorRgb8(200, 60, 30)),
  quality: quality,
);

/// Writes a real JPEG at the requested size instead of calling platform code.
class _Codec extends ImageCodec {
  final encoded = <(PixelSize, PhotoFormat, int)>[];
  int? failAt;
  Object failure = PhotoFailure.unsupported;
  int? wrongAt;
  void Function()? during;

  @override
  Future<void> encode({
    required String source,
    required String target,
    required PixelSize size,
    required PhotoFormat format,
    required int quality,
    PixelRect? crop,
    PhotoRotation? rotation,
    Stamp? stamp,
  }) async {
    final index = encoded.length;
    encoded.add((size, format, quality));
    during?.call();
    if (index == failAt) throw failure;
    if (await File(target).exists()) throw StateError('Target exists');
    final written = index == wrongAt
        ? PixelSize(size.height, size.width)
        : size;
    await File(target)
        .writeAsBytes(jpeg(written.width, written.height, quality: quality));
  }
}

Photo photo(int index, [PixelSize size = const PixelSize(300, 200)]) => Photo(
  path: '/picked/photo$index.jpg',
  name: 'photo$index.jpg',
  bytes: 1000 + index,
  size: size,
  format: PhotoFormat.jpeg,
  preview: pixel,
);

PhotoSelection selection(List<Photo> photos, {int failed = 0}) => (
  photos: photos,
  failed: failed,
  failure: failed > 0 ? PhotoFailure.read : null,
  limited: false,
);

bool containsBytes(List<int> haystack, List<int> needle) {
  outer:
  for (var i = 0; i <= haystack.length - needle.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) continue outer;
    }
    return true;
  }
  return false;
}

void main() {
  group('layout', () {
    test('paper turns to match the photo and keeps a margin', () {
      const options = PdfOptions();
      final portrait = options.place(const PixelSize(1000, 2000));
      expect(portrait.page, (width: 595.28, height: 841.89));
      // Height limits the photo: 841.89 - 2 × 28.35.
      expect(portrait.height, closeTo(785.19, .01));
      expect(portrait.width, closeTo(392.6, .01));
      expect(portrait.y, closeTo(28.35, .01));
      expect(portrait.x, closeTo((595.28 - 392.6) / 2, .01));

      final landscape = options.place(const PixelSize(4000, 3000));
      expect(landscape.page, (width: 841.89, height: 595.28));
      expect(landscape.width / landscape.height, closeTo(4 / 3, 1e-9));
    });

    test('without a margin the photo reaches the edge of Letter paper', () {
      final placed = const PdfOptions(
        pageSize: PdfPageSize.letter,
        margin: false,
      ).place(const PixelSize(612, 792));
      expect(placed.page, (width: 612.0, height: 792.0));
      expect(
        (placed.x, placed.y, placed.width, placed.height),
        (0.0, 0.0, 612.0, 792.0),
      );
    });

    test('fitted pages match the photo and stay inside PDF limits', () {
      const options = PdfOptions(pageSize: PdfPageSize.fit);
      final placed = options.place(const PixelSize(1200, 800));
      expect(placed.page, (width: 1200.0, height: 800.0));
      expect((placed.x, placed.y), (0.0, 0.0));

      final thin = options.place(const PixelSize(1, 2));
      expect(thin.page, (width: 3.0, height: 6.0));
      final long = options.place(const PixelSize(2, 20000));
      expect(long.page.height, PdfOptions.maxPage);
      expect(long.page.width, PdfOptions.minPage);
      expect(long.width / long.height, closeTo(2 / 20000, 1e-9));
    });

    test('quality caps the long edge and never enlarges', () {
      final large = photo(1, const PixelSize(8064, 6048));
      final small = photo(2, const PixelSize(640, 480));
      expect(
        const PdfOptions(quality: PdfQuality.high).jobFor(large).size,
        const PixelSize(4096, 3072),
      );
      expect(
        const PdfOptions().jobFor(large).size,
        const PixelSize(2480, 1860),
      );
      final job = const PdfOptions(quality: PdfQuality.small).jobFor(large);
      expect(
        (job.size, job.format, job.quality),
        (const PixelSize(1600, 1200), PhotoFormat.jpeg, 70),
      );
      expect(const PdfOptions().jobFor(small).size, small.size);
    });
  });

  group('writer', () {
    late Directory root;
    setUp(() async => root = await Directory.systemTemp.createTemp('pdf-'));
    tearDown(() => root.delete(recursive: true));

    Future<File> write(String name, List<int> bytes) =>
        File(p.join(root.path, name)).writeAsBytes(bytes);

    test('reads frame headers after other segments and fill bytes', () async {
      final file = await write('a.jpg', jpeg(37, 21));
      expect(await readJpegInfo(file), (width: 37, height: 21, components: 3));
      final progressive = await write('b.jpg', [
        0xff, 0xd8, //
        0xff, 0xe1, 0x00, 0x04, 0x45, 0x78, //
        0xff, 0xff, 0xc4, 0x00, 0x03, 0x00, //
        0xff, 0xc2, 0x00, 0x0b, 0x08, 0x00, 0x10, 0x00, 0x20, 0x01, //
        0x01, 0x11, 0x00,
      ]);
      expect(await readJpegInfo(progressive), (
        width: 32,
        height: 16,
        components: 1,
      ));
    });

    test('refuses files PDF readers cannot show as JPEG', () async {
      final cases = {
        'png': [0x89, 0x50, 0x4e, 0x47],
        'lossless': [0xff, 0xd8, 0xff, 0xc3, 0, 11, 8, 0, 1, 0, 1, 1, 1, 0x11],
        'twelve-bit': [0xff, 0xd8, 0xff, 0xc1, 0, 11, 12, 0, 1, 0, 1, 1, 1, 0],
        'empty': [0xff, 0xd8, 0xff, 0xc0, 0, 11, 8, 0, 0, 0, 1, 1, 1, 0x11],
        'no frame': [0xff, 0xd8, 0xff, 0xda, 0, 2],
        'truncated': [0xff, 0xd8, 0xff, 0xe0, 0, 16, 0],
      };
      for (final MapEntry(:key, :value) in cases.entries) {
        await expectLater(
          readJpegInfo(await write(key, value)),
          throwsFormatException,
          reason: key,
        );
      }
    });

    test('embeds each JPEG unchanged on its own page', () async {
      final first = jpeg(400, 300);
      final second = jpeg(200, 500);
      final document = File(p.join(root.path, 'out.pdf'));
      final writer = await PdfWriter.create(document);
      const options = PdfOptions();
      for (final (bytes, size) in [
        (first, const PixelSize(400, 300)),
        (second, const PixelSize(200, 500)),
      ]) {
        final file = await write('${size.width}.jpg', bytes);
        await writer.addJpegPage(
          file,
          await readJpegInfo(file),
          options.place(size),
        );
      }
      final length = await writer.finish();
      await writer.close();

      expect(await document.length(), length);
      expect(await checkPdf(document), 2);
      final bytes = await document.readAsBytes();
      expect(containsBytes(bytes, first), isTrue);
      expect(containsBytes(bytes, second), isTrue);
      final text = latin1.decode(bytes);
      expect(text, startsWith('%PDF-1.4\n%'));
      expect(text, contains('/MediaBox [0 0 841.89 595.28]'));
      expect(text, contains('/MediaBox [0 0 595.28 841.89]'));
      expect(text, contains('/Width 400 /Height 300 /ColorSpace /DeviceRGB'));
      expect(text, contains('/Filter /DCTDecode /Length ${first.length} '));
      expect(text, endsWith('%%EOF\n'));
    });

    test('the check catches a moved object and a cut file', () async {
      final document = File(p.join(root.path, 'out.pdf'));
      final writer = await PdfWriter.create(document);
      final file = await write('a.jpg', jpeg(10, 10));
      await writer.addJpegPage(
        file,
        await readJpegInfo(file),
        const PdfOptions().place(const PixelSize(10, 10)),
      );
      await writer.finish();
      await writer.close();
      final good = await document.readAsBytes();
      expect(await checkPdf(document), 1);

      final text = latin1.decode(good);
      final entry = text.indexOf(' 00000 n \n') - 10;
      final moved = [...good];
      moved[entry + 9] = moved[entry + 9] == 0x30 ? 0x31 : 0x30;
      await document.writeAsBytes(moved);
      await expectLater(checkPdf(document), throwsFormatException);

      await document.writeAsBytes(good.sublist(0, good.length - 20));
      await expectLater(checkPdf(document), throwsFormatException);
    });

    test('a document needs at least one page', () async {
      final writer = await PdfWriter.create(File(p.join(root.path, 'x.pdf')));
      await expectLater(writer.finish(), throwsStateError);
      await writer.close();
    });
  });

  group('repository', () {
    late Directory root;
    late Directory temporary;
    late Directory documents;
    late HistoryStore history;
    late _Codec codec;
    late LocalPdfs pdfs;

    setUpAll(sqfliteFfiInit);
    setUp(() async {
      root = await Directory.systemTemp.createTemp('toolix-pdf-');
      temporary = await Directory(p.join(root.path, 'tmp')).create();
      documents = await Directory(p.join(root.path, 'docs')).create();
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      history = HistoryStore(db);
      final paths = TestPaths(documents, temporary: temporary);
      codec = _Codec();
      pdfs = LocalPdfs(
        LocalFiles(paths, history),
        history,
        paths,
        PhotoTranscoder(codec),
      );
    });
    tearDown(() async {
      await history.close();
      await root.delete(recursive: true);
    });

    Future<({SavedPdf pdf, int pages})> create(
      List<Photo> photos, {
      PdfOptions options = const PdfOptions(),
      bool Function()? cancelled,
      void Function(double)? progress,
      void Function()? committing,
    }) => pdfs.create(
      photos,
      options,
      cancelled: cancelled ?? () => false,
      progress: progress ?? (_) {},
      committing: committing ?? () {},
    );

    Future<void> expectNothingSaved() async {
      expect(await documents.list().isEmpty, isTrue);
      expect(await temporary.list().isEmpty, isTrue);
      expect(await history.recent(), isEmpty);
    }

    test('saves one page per photo under a generic name', () async {
      final events = <Object>[];
      final result = await create(
        [photo(1), photo(2, const PixelSize(3000, 4000)), photo(3)],
        options: const PdfOptions(quality: PdfQuality.small),
        progress: events.add,
        committing: () => events.add('commit'),
      );
      expect(result.pages, 3);
      expect(codec.encoded, [
        (const PixelSize(300, 200), PhotoFormat.jpeg, 70),
        (const PixelSize(1200, 1600), PhotoFormat.jpeg, 70),
        (const PixelSize(300, 200), PhotoFormat.jpeg, 70),
      ]);
      final file = File(result.pdf.path);
      expect(p.isWithin(documents.path, file.path), isTrue);
      expect(result.pdf.name, matches(RegExp(r'^toolix-\d+\.pdf$')));
      expect(await file.length(), result.pdf.bytes);
      expect(await checkPdf(file), 3);
      expect(await temporary.list().isEmpty, isTrue);
      expect(await pdfs.recent(), [result.pdf]);
      expect((await history.recent()).single.operation, imagesToPdfOperation);

      final fractions = events.whereType<double>().toList();
      expect(fractions.take(3), [.25, .5, .75]);
      expect(fractions.last, 1);
      for (var i = 1; i < fractions.length; i++) {
        expect(fractions[i], greaterThanOrEqualTo(fractions[i - 1]));
      }
      expect(events.last, 'commit');
    });

    test('names the photo that cannot be added and saves nothing', () async {
      codec.failAt = 1;
      await expectLater(
        create([photo(1), photo(2), photo(3)]),
        throwsA(const PdfPageFailure(1, PhotoFailure.unsupported)),
      );
      expect(codec.encoded, hasLength(2));
      await expectNothingSaved();
    });

    test('a page at the wrong size is refused', () async {
      codec.wrongAt = 0;
      await expectLater(
        create([photo(1)]),
        throwsA(const PdfPageFailure(0, PhotoFailure.process)),
      );
      await expectNothingSaved();
    });

    test('full storage stops the whole document', () async {
      codec
        ..failAt = 0
        ..failure = PhotoFailure.storageFull;
      await expectLater(
        create([photo(1), photo(2)]),
        throwsA(PhotoFailure.storageFull),
      );
      await expectNothingSaved();
    });

    test('cancelling stops between pages and saves nothing', () async {
      var cancelled = false;
      codec.during = () => cancelled = codec.encoded.length == 2;
      await expectLater(
        create([photo(1), photo(2), photo(3)], cancelled: () => cancelled),
        throwsA(PhotoFailure.cancelled),
      );
      expect(codec.encoded, hasLength(2));
      await expectNothingSaved();
    });

    test('recent skips documents that no longer exist', () async {
      final first = await create([photo(1)]);
      final second = await create([photo(2)]);
      await File(first.pdf.path).delete();
      expect(await pdfs.recent(), [second.pdf]);
    });
  });

  group('cubit', () {
    late TestPhotos photos;
    late TestPdfs pdfs;
    late ImagesToPdfCubit cubit;

    setUp(() async {
      photos = TestPhotos()
        ..many = (_) async => selection([photo(1), photo(2), photo(3)]);
      pdfs = TestPdfs();
      cubit = ImagesToPdfCubit(photos, pdfs);
      await cubit.initialize();
    });
    tearDown(() => cubit.close());

    List<String> names() => [for (final p in cubit.state.photos) p.name!];

    test('adds every readable format and skips a repeated copy', () async {
      await cubit.add(fromFiles: true);
      expect(photos.picks.single, (fromFiles: true, anyFormat: true));
      expect(photos.limits.single, batchLimit);
      expect(names(), ['photo1.jpg', 'photo2.jpg', 'photo3.jpg']);

      photos.many = (_) async => selection([photo(2), photo(4)], failed: 1);
      await cubit.add();
      expect(photos.limits.last, batchLimit - 3);
      expect(names(), ['photo1.jpg', 'photo2.jpg', 'photo3.jpg', 'photo4.jpg']);
      expect(
        cubit.state.notice,
        const BatchNotice(failure: PhotoFailure.read, failed: 2),
      );
      // The repeated copy belongs to the listed photo and stays.
      expect(photos.discarded, isEmpty);
    });

    test('a full document accepts no more photos', () async {
      photos.many = (limit) async =>
          selection([for (var i = 0; i < limit; i++) photo(i)]);
      await cubit.add();
      expect(cubit.state.photos, hasLength(batchLimit));
      expect(cubit.state.canAdd, isFalse);
      await cubit.add();
      expect(photos.picks, hasLength(1));
    });

    test('moving, removing and new options clear a finished copy', () async {
      await cubit.add();
      cubit.move(2, 0);
      expect(names(), ['photo3.jpg', 'photo1.jpg', 'photo2.jpg']);
      await cubit.create();
      expect(cubit.state.copy, (pdf: testPdf, pages: 3));
      expect(cubit.state.recent, [testPdf]);
      expect(pdfs.calls.single.photos.map((p) => p.name), names());

      cubit.setPageSize(PdfPageSize.fit);
      expect(cubit.state.copy, isNull);
      expect(cubit.state.options.pageSize, PdfPageSize.fit);
      await cubit.create();
      cubit.remove(cubit.state.photos.first);
      expect(cubit.state.copy, isNull);
      expect(photos.discarded, ['photo3.jpg']);
      await cubit.create();
      cubit.move(0, 1);
      expect(cubit.state.copy, isNull);
      cubit
        ..setMargin(false)
        ..setQuality(PdfQuality.high);
      await cubit.create();
      expect(
        pdfs.calls.last.options,
        const PdfOptions(
          pageSize: PdfPageSize.fit,
          margin: false,
          quality: PdfQuality.high,
        ),
      );
    });

    test('a failed page keeps the photos and names the page', () async {
      await cubit.add();
      pdfs.work = (_) async =>
          throw const PdfPageFailure(1, PhotoFailure.tooLarge);
      await cubit.create();
      expect(cubit.state.phase, PdfPhase.idle);
      expect(
        cubit.state.failure,
        const PdfPageFailure(1, PhotoFailure.tooLarge),
      );
      expect(cubit.state.photos, hasLength(3));
      pdfs.work = (_) async => throw StateError('unknown');
      await cubit.create();
      expect(cubit.state.failure, PhotoFailure.process);
    });

    test('progress, cancelling and locking while creating', () async {
      await cubit.add();
      final release = Completer<void>();
      pdfs.work = (call) async {
        call.progress(.5);
        await release.future;
        if (call.cancelled()) throw PhotoFailure.cancelled;
        return (pdf: testPdf, pages: 3);
      };
      final running = cubit.create();
      await Future<void>.delayed(Duration.zero);
      expect(
        (cubit.state.phase, cubit.state.progress),
        (PdfPhase.creating, .5),
      );
      cubit
        ..move(0, 2)
        ..setQuality(PdfQuality.small)
        ..remove(cubit.state.photos.first);
      expect(names(), ['photo1.jpg', 'photo2.jpg', 'photo3.jpg']);
      expect(cubit.state.options, const PdfOptions());
      await cubit.add();
      expect(photos.picks, hasLength(1));

      cubit.cancel();
      expect(cubit.state.phase, PdfPhase.cancelling);
      release.complete();
      await running;
      expect(cubit.state.failure, PhotoFailure.cancelled);
      expect(cubit.state.copy, isNull);
      expect(cubit.state.photos, hasLength(3));
    });

    test('closing while creating releases the photos afterwards', () async {
      await cubit.add();
      final release = Completer<void>();
      pdfs.work = (call) async {
        await release.future;
        expect(call.cancelled(), isTrue);
        throw PhotoFailure.cancelled;
      };
      final running = cubit.create();
      await cubit.close();
      expect(photos.discarded, isEmpty);
      release.complete();
      await running;
      expect(photos.discarded, ['photo1.jpg', 'photo2.jpg', 'photo3.jpg']);
    });

    test('clearing releases every photo and keeps the options', () async {
      await cubit.add();
      cubit.setPageSize(PdfPageSize.letter);
      cubit.clear();
      expect(cubit.state.photos, isEmpty);
      expect(cubit.state.options.pageSize, PdfPageSize.letter);
      expect(photos.discarded, ['photo1.jpg', 'photo2.jpg', 'photo3.jpg']);
    });

    test('shares only documents it knows', () async {
      const origin = (x: 0.0, y: 0.0, width: 1.0, height: 1.0);
      expect(await cubit.share(testPdf, origin), isFalse);
      await cubit.add();
      await cubit.create();
      expect(await cubit.share(testPdf, origin), isTrue);
      expect(pdfs.shared, [testPdf]);
    });

    test('unreadable history is a hint, and recent documents load', () async {
      final failing = ImagesToPdfCubit(
        photos,
        TestPdfs()..history = () async => throw StateError('db'),
      );
      await failing.initialize();
      expect(
        failing.state.notice,
        const BatchNotice(failure: PhotoFailure.history),
      );
      await failing.close();
      final loaded = ImagesToPdfCubit(
        photos,
        TestPdfs()..history = () async => [testPdf],
      );
      await loaded.initialize();
      expect(loaded.state.recent, [testPdf]);
      await loaded.close();
    });

    test('recovers photos the system returned after a restart', () async {
      final recovered = ImagesToPdfCubit(
        TestPhotos()..recoveredMany = () async => selection([photo(9)]),
        pdfs,
      );
      await recovered.initialize();
      expect(recovered.state.photos.single.name, 'photo9.jpg');
      await recovered.close();
    });
  });

  group('page', () {
    test('the tool is listed under PDF and found by search', () {
      expect(ToolCategory.pdf.tools, contains(Tool.imagesToPdf));
      for (final locale in const [Locale('en'), Locale('ar')]) {
        final s = lookupAppLocalizations(locale);
        for (final query in ['pdf', 'jpg to pdf']) {
          expect(
            findTools(query, s.toolWords),
            contains(Tool.imagesToPdf),
            reason: '$locale $query',
          );
        }
      }
      final en = lookupAppLocalizations(const Locale('en'));
      expect(findTools('scan', en.toolWords), [
        Tool.imagesToPdf,
        Tool.imageText,
      ]);
      final ar = lookupAppLocalizations(const Locale('ar'));
      expect(findTools('صور', ar.toolWords), contains(Tool.imagesToPdf));
      expect(findTools('مستند', ar.toolWords), [
        Tool.imagesToPdf,
        Tool.imageText,
      ]);
    });

    for (final language in [AppLanguage.en, AppLanguage.ar]) {
      for (final appearance in [Appearance.light, Appearance.dark]) {
        testWidgets(
          'create, reorder and share in ${language.name} ${appearance.name}',
          (tester) async {
            await tester.binding.setSurfaceSize(const Size(360, 780));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final photos = TestPhotos()
              ..many = (_) async => selection([photo(1), photo(2)]);
            final release = Completer<void>();
            final pdfs = TestPdfs()
              ..work = (call) async {
                call.progress(.4);
                await release.future;
                call.committing();
                return (pdf: testPdf, pages: call.photos.length);
              };
            await launch(
              tester,
              photos: photos,
              pdfs: pdfs,
              initial: Preferences(language: language, appearance: appearance),
            );
            final s = lookupAppLocalizations(Locale(language.name));
            await tapVisible(tester, find.text(s.categoryPdf));
            await tapVisible(tester, find.text(s.toolImagesToPdf));
            expect(find.text(s.imagesToPdfHelp(batchLimit)), findsOneWidget);

            await tapVisible(tester, find.text(s.choosePhotos));
            expect(find.text(s.pdfSummary(2)), findsOneWidget);
            expect(find.text(s.pdfPage(1)), findsOneWidget);
            expect(find.text(s.pdfPaperHint), findsOneWidget);
            expect(find.text(s.pdfMargin), findsOneWidget);

            // Drag the second photo above the first by its handle.
            await tester.timedDrag(
              find.byIcon(Icons.drag_handle_rounded).last,
              const Offset(0, -120),
              const Duration(milliseconds: 600),
            );
            await tester.pumpAndSettle();
            final second = find.textContaining('photo2.jpg');
            final first = find.textContaining('photo1.jpg');
            expect(
              tester.getTopLeft(second).dy,
              lessThan(tester.getTopLeft(first).dy),
            );

            await tapVisible(tester, find.text(s.pdfA4).first);
            await tapVisible(tester, find.text(s.pdfFit).last);
            expect(find.text(s.pdfFitHint), findsOneWidget);
            expect(find.text(s.pdfMargin), findsNothing);

            await tapVisible(
              tester,
              find.widgetWithText(AppButton, s.pdfCreate),
            );
            expect(find.byType(ProcessingProgress), findsOneWidget);
            expect(find.text(s.savingPhoto), findsNothing);
            expect(pdfs.calls.single.options.pageSize, PdfPageSize.fit);
            expect(pdfs.calls.single.photos.map((p) => p.name), [
              'photo2.jpg',
              'photo1.jpg',
            ]);
            release.complete();
            await tester.pumpAndSettle();
            expect(find.text(s.savedInApp), findsOneWidget);
            expect(find.text(testPdf.name), findsOneWidget);
            await tapVisible(tester, find.text(s.pdfShare));
            expect(pdfs.shared, [testPdf]);
            expect(tester.takeException(), isNull);

            await tapVisible(tester, find.text(s.pdfNew));
            expect(find.text(s.pdfRecent), findsOneWidget);
            expect(photos.discarded, ['photo2.jpg', 'photo1.jpg']);
          },
        );
      }
    }

    testWidgets('a failed page is named with its reason', (tester) async {
      final photos = TestPhotos()
        ..many = (_) async => selection([photo(1), photo(2)]);
      final pdfs = TestPdfs()
        ..work = (_) async =>
            throw const PdfPageFailure(1, PhotoFailure.unsupported);
      await launch(tester, photos: photos, pdfs: pdfs);
      final s = lookupAppLocalizations(const Locale('en'));
      await tapVisible(tester, find.text(s.categoryPdf));
      await tapVisible(tester, find.text(s.toolImagesToPdf));
      await tapVisible(tester, find.text(s.choosePhotos));
      await tapVisible(tester, find.widgetWithText(AppButton, s.pdfCreate));
      expect(
        find.text('${s.pdfPageFailed(2)} ${s.convertUnsupported}'),
        findsOneWidget,
      );
    });
  });
}
