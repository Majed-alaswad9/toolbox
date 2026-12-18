import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/home/domain/catalog.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/pdf/data/local_pdf_pages.dart';
import 'package:toolix/features/pdf/data/pdf_renderer.dart';
import 'package:toolix/features/pdf/domain/pdf.dart';
import 'package:toolix/features/pdf/domain/pdf_pages.dart';
import 'package:toolix/features/pdf/presentation/pdf_to_images_cubit.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

const _a4 = (width: 595.0, height: 842.0);
const _channel = MethodChannel('com.ma.toolix/pdf');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('sizes', () {
    test('resolution scales points and stays within the codec limit', () {
      PixelSize at(PdfResolution resolution, PdfSize page) =>
          PdfPagesOptions(resolution: resolution).pixels(page);
      expect(at(PdfResolution.screen, _a4), const PixelSize(595, 842));
      expect(at(PdfResolution.standard, _a4), const PixelSize(1240, 1754));
      expect(at(PdfResolution.high, _a4), const PixelSize(2479, 3508));
      final wide = at(PdfResolution.high, (width: 2000, height: 1000));
      expect(wide.width, photoEdgeLimit);
      expect(wide.height, photoEdgeLimit ~/ 2);
      // A hairline page still gets a pixel.
      expect(
        at(PdfResolution.screen, (width: 600, height: .1)),
        const PixelSize(600, 1),
      );
    });

    test('thumbnails are drawn small on their long edge', () {
      expect(thumbnailPixels(_a4), const PixelSize(170, pdfThumbnailEdge));
      expect(
        thumbnailPixels((width: 842, height: 595)),
        const PixelSize(pdfThumbnailEdge, 170),
      );
    });

    test('content decides what is a PDF and a PNG', () async {
      final root = await Directory.systemTemp.createTemp('pdf-sniff-');
      addTearDown(() => root.delete(recursive: true));
      final pdf = File(p.join(root.path, 'a.bin'))
        ..writeAsStringSync('\n%PDF-1.7\n');
      final text = File(p.join(root.path, 'b.pdf'))..writeAsStringSync('hi');
      expect(await isPdf(pdf), isTrue);
      expect(await isPdf(text), isFalse);
      final png = File(p.join(root.path, 'c.png'))
        ..writeAsBytesSync(img.encodePng(img.Image(width: 7, height: 3)));
      expect(await readPngSize(png), (width: 7, height: 3));
      await expectLater(readPngSize(text), throwsFormatException);
    });
  });

  group('repository', () {
    late Directory root;
    late Directory temporary;
    late Directory documents;
    late HistoryStore history;
    late LocalPdfPages pdfs;
    late File source;
    late List<MethodCall> calls;
    late Future<Object?> Function(MethodCall call) native;

    /// Writes an image of the requested size, as the platforms do.
    Future<Object?> draw(MethodCall call, {int grow = 0}) async {
      final args = call.arguments as Map;
      final image = img.Image(
        width: args['width'] as int,
        height: (args['height'] as int) + grow,
      );
      final bytes = args['format'] == 'png'
          ? img.encodePng(image)
          : img.encodeJpg(image);
      final target = args['target'] as String?;
      if (target == null) return Uint8List.fromList(bytes);
      if (File(target).existsSync()) throw PlatformException(code: 'io');
      await File(target).writeAsBytes(bytes);
      return null;
    }

    Future<Object?> answer(MethodCall call) async => switch (call.method) {
      'open' => {
        'sizes': Float64List.fromList([100, 140, 140, 100, 100, 140]),
      },
      'render' => draw(call),
      _ => null,
    };

    setUpAll(sqfliteFfiInit);
    setUp(() async {
      root = await Directory.systemTemp.createTemp('toolix-pages-');
      temporary = await Directory(p.join(root.path, 'tmp')).create();
      documents = await Directory(p.join(root.path, 'docs')).create();
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      history = HistoryStore(db);
      final paths = TestPaths(documents, temporary: temporary);
      source = File(p.join(temporary.path, 'Board minutes.pdf'))
        ..writeAsStringSync('%PDF-1.4\n%test\n');
      calls = [];
      native = answer;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, (call) {
            calls.add(call);
            return native(call);
          });
      pdfs = LocalPdfPages(LocalFiles(paths, history), PdfPageRenderer())
        ..choose = () async => (name: 'Board minutes.pdf', path: source.path);
    });
    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, null);
      await history.close();
      await root.delete(recursive: true);
    });

    Future<List<SavedPhoto>> render(
      PdfFile file,
      List<int> pages, {
      PdfPagesOptions options = const PdfPagesOptions(
        resolution: PdfResolution.screen,
      ),
      bool Function()? cancelled,
      List<double>? progress,
    }) async {
      final saved = <SavedPhoto>[];
      await pdfs.render(
        file,
        pages,
        options,
        cancelled: cancelled ?? () => false,
        progress: (value) => progress?.add(value),
        saved: saved.add,
      );
      return saved;
    }

    test('opens a PDF with each page size', () async {
      final file = (await pdfs.pick())!;
      expect(file.name, 'Board minutes.pdf');
      expect(file.bytes, await source.length());
      expect(file.pages, [
        (width: 100.0, height: 140.0),
        (width: 140.0, height: 100.0),
        (width: 100.0, height: 140.0),
      ]);
      expect(calls.single.arguments, {'source': source.path});
    });

    test('cancelling the picker opens nothing', () async {
      pdfs.choose = () async => null;
      expect(await pdfs.pick(), isNull);
      expect(calls, isEmpty);
    });

    for (final (name, setup, failure) in [
      (
        'another file named .pdf',
        () => source.writeAsStringSync('PK\u0003\u0004'),
        PdfPagesFailure.unsupported,
      ),
      ('a locked PDF', () {}, PdfPagesFailure.locked),
      ('a PDF without pages', () {}, PdfPagesFailure.empty),
    ]) {
      test('$name is refused and its copy released', () async {
        setup();
        native = (call) async => switch ((call.method, failure)) {
          ('open', PdfPagesFailure.locked) => throw PlatformException(
            code: 'locked',
          ),
          ('open', _) => {'sizes': Float64List(0)},
          _ => null,
        };
        await expectLater(pdfs.pick(), throwsA(failure));
        expect(source.existsSync(), isFalse);
        expect(calls.last.method, 'close');
      });
    }

    test('saves chosen pages in order under generic names', () async {
      final file = (await pdfs.pick())!;
      final progress = <double>[];
      final saved = await render(file, [0, 1], progress: progress);
      expect(progress, [.5, 1]);
      expect(saved.map((copy) => copy.name), [
        matches(RegExp(r'^toolix-\d+-page-1\.jpg$')),
        matches(RegExp(r'^toolix-\d+-page-2\.jpg$')),
      ]);
      final renders = calls.where((call) => call.method == 'render').toList();
      expect(renders.map((call) => (call.arguments as Map)['page']), [0, 1]);
      expect(renders.first.arguments, containsPair('width', 100));
      expect(renders.first.arguments, containsPair('height', 140));
      expect(renders.last.arguments, containsPair('width', 140));
      expect(renders.last.arguments, containsPair('format', 'jpg'));
      for (final (index, copy) in saved.indexed) {
        expect(p.isWithin(documents.path, copy.path), isTrue);
        final bytes = File(copy.path).readAsBytesSync();
        expect(copy.bytes, bytes.length);
        final image = img.decodeJpg(bytes)!;
        expect((image.width, image.height), [(100, 140), (140, 100)][index]);
      }
      final entries = await history.recent(operation: pdfPagesOperation);
      expect(entries, hasLength(2));
      expect(await temporary.list().map((e) => e.path).toList(), [source.path]);
      expect(source.existsSync(), isTrue, reason: 'The PDF is never changed');
    });

    test('PNG pages are saved as PNG at the chosen resolution', () async {
      final file = (await pdfs.pick())!;
      final saved = await render(
        file,
        [2],
        options: const PdfPagesOptions(
          format: PdfImageFormat.png,
          resolution: PdfResolution.high,
        ),
      );
      expect(saved.single.name, endsWith('-page-3.png'));
      final image = img.decodePng(File(saved.single.path).readAsBytesSync())!;
      expect((image.width, image.height), (417, 583));
    });

    test('an image at the wrong size is refused', () async {
      final file = (await pdfs.pick())!;
      native = (call) async =>
          call.method == 'render' ? draw(call, grow: 1) : answer(call);
      await expectLater(render(file, [0]), throwsA(PdfPagesFailure.render));
      expect(await documents.list().isEmpty, isTrue);
      expect(await history.recent(), isEmpty);
    });

    test('full storage on a later page keeps the earlier copies', () async {
      final file = (await pdfs.pick())!;
      native = (call) async =>
          call.method == 'render' && (call.arguments as Map)['page'] == 1
          ? throw PlatformException(code: 'ENOSPC')
          : answer(call);
      final saved = <SavedPhoto>[];
      await expectLater(
        pdfs.render(
          file,
          [0, 1, 2],
          const PdfPagesOptions(),
          cancelled: () => false,
          progress: (_) {},
          saved: saved.add,
        ),
        throwsA(PdfPagesFailure.storageFull),
      );
      expect(saved, hasLength(1));
      expect(File(saved.single.path).existsSync(), isTrue);
      expect(await history.recent(), hasLength(1));
    });

    test('cancelling stops between pages', () async {
      final file = (await pdfs.pick())!;
      final saved = <SavedPhoto>[];
      await expectLater(
        pdfs.render(
          file,
          [0, 1, 2],
          const PdfPagesOptions(resolution: PdfResolution.screen),
          cancelled: () => saved.isNotEmpty,
          progress: (_) {},
          saved: saved.add,
        ),
        throwsA(PdfPagesFailure.cancelled),
      );
      expect(saved, hasLength(1));
      expect(calls.where((call) => call.method == 'render'), hasLength(1));
    });

    test('refuses an empty or oversized run', () async {
      final file = (await pdfs.pick())!;
      await expectLater(render(file, []), throwsA(PdfPagesFailure.unsupported));
      await expectLater(
        render(file, List.filled(pdfPageLimit + 1, 0)),
        throwsA(PdfPagesFailure.unsupported),
      );
    });

    test('thumbnails are small PNGs and nothing is saved', () async {
      final file = (await pdfs.pick())!;
      final bytes = await pdfs.thumbnail(file, 1);
      final image = img.decodePng(bytes)!;
      expect((image.width, image.height), (pdfThumbnailEdge, 171));
      expect(calls.last.arguments, isNot(contains('target')));
      expect(await documents.list().isEmpty, isTrue);
    });

    test('discarding closes the document and deletes the copy', () async {
      final file = (await pdfs.pick())!;
      await pdfs.discard(file);
      expect(calls.last.method, 'close');
      expect(source.existsSync(), isFalse);
    });
  });

  group('cubit', () {
    late TestPdfPages pdfs;
    late TestPhotos photos;
    late PdfToImagesCubit cubit;

    setUp(() async {
      pdfs = TestPdfPages();
      photos = TestPhotos();
      cubit = PdfToImagesCubit(pdfs, photos);
      await cubit.initialize();
    });
    tearDown(() => cubit.close());

    test('opening a PDF selects every page', () async {
      expect(cubit.state.phase, PdfPagesPhase.idle);
      await cubit.pick();
      expect(cubit.state.file, testPdfFile());
      expect(cubit.state.selected, {0, 1, 2});
      expect(cubit.state.canRun, isTrue);
    });

    test('long PDFs select the first pages up to the limit', () async {
      pdfs.next = () async => testPdfFile(pages: pdfPageLimit + 10);
      await cubit.pick();
      expect(cubit.state.selected, hasLength(pdfPageLimit));
      expect(cubit.state.selected, isNot(contains(pdfPageLimit)));
      cubit.toggle(pdfPageLimit);
      expect(cubit.state.limited, isTrue);
      expect(cubit.state.selected, hasLength(pdfPageLimit));
      cubit
        ..toggle(0)
        ..toggle(pdfPageLimit);
      expect(cubit.state.limited, isFalse);
      expect(cubit.state.selected, contains(pdfPageLimit));
      expect(cubit.state.selected, isNot(contains(0)));
      cubit.selectNone();
      expect(cubit.state.selected, isEmpty);
      expect(cubit.state.canRun, isFalse);
      cubit.selectAll();
      expect(cubit.state.pages, List.generate(pdfPageLimit, (i) => i));
    });

    test('a cancelled or failed pick keeps the open PDF', () async {
      await cubit.pick();
      cubit.toggle(1);
      pdfs.next = () async => null;
      await cubit.pick();
      expect(cubit.state.selected, {0, 2});
      pdfs.next = () async => throw PdfPagesFailure.locked;
      await cubit.pick();
      expect(cubit.state.failure, PdfPagesFailure.locked);
      expect(cubit.state.file, testPdfFile());
      expect(cubit.state.phase, PdfPagesPhase.idle);
      expect(pdfs.discarded, isEmpty);
    });

    test('another PDF releases the first and resets its pages', () async {
      await cubit.pick();
      cubit.requestThumbnail(0);
      await pumpEventQueue();
      final other = testPdfFile(pages: 1);
      pdfs.next = () async => other;
      await cubit.pick();
      expect(pdfs.discarded, [testPdfFile()]);
      expect(cubit.state.file, other);
      expect(cubit.state.selected, {0});
      expect(cubit.state.thumbnails.images, isEmpty);
    });

    test('each thumbnail is drawn once, newest request first', () async {
      await cubit.pick();
      final waiting = Completer<void>();
      pdfs.drawn = (page) async {
        if (page == 0) await waiting.future;
        if (page == 2) throw PdfPagesFailure.render;
        return pixel;
      };
      cubit
        ..requestThumbnail(0)
        ..requestThumbnail(1)
        ..requestThumbnail(2)
        ..requestThumbnail(1)
        ..requestThumbnail(9);
      waiting.complete();
      await pumpEventQueue();
      expect(pdfs.thumbnails, [0, 1, 2]);
      expect(cubit.state.thumbnails.images.keys, unorderedEquals([0, 1]));
      expect(cubit.state.thumbnails.failed, {2});
      cubit
        ..requestThumbnail(1)
        ..requestThumbnail(2);
      await pumpEventQueue();
      expect(pdfs.thumbnails, hasLength(3));
    });

    test('saves selected pages in document order', () async {
      photos.history = () async => [testCopy];
      await cubit.initialize();
      await cubit.pick();
      cubit
        ..toggle(0)
        ..toggle(0)
        ..setFormat(PdfImageFormat.png)
        ..setResolution(PdfResolution.high);
      final states = <PdfToImagesState>[];
      final listening = cubit.stream.listen(states.add);
      await cubit.run();
      await pumpEventQueue();
      await listening.cancel();
      final call = pdfs.calls.single;
      expect(call.pages, [0, 1, 2]);
      expect(
        call.options,
        const PdfPagesOptions(
          format: PdfImageFormat.png,
          resolution: PdfResolution.high,
        ),
      );
      expect(states.first.phase, PdfPagesPhase.running);
      expect(states.map((s) => s.progress), containsAllInOrder([0, 1 / 3, 1]));
      final saved = [
        for (final page in [0, 1, 2]) testPageCopy(page, 'png'),
      ];
      expect(cubit.state.saved, saved);
      expect(cubit.state.requested, 3);
      expect(cubit.state.failure, isNull);
      expect(cubit.state.recent, [...saved.reversed, testCopy].take(5));
      cubit.setFormat(PdfImageFormat.jpeg);
      expect(cubit.state.saved, isEmpty);
    });

    test('a failed page is named and earlier copies kept', () async {
      await cubit.pick();
      cubit.toggle(0);
      pdfs.work = (call) async {
        call.saved(testPageCopy(1));
        throw PdfPagesFailure.tooLarge;
      };
      await cubit.run();
      expect(cubit.state.saved, [testPageCopy(1)]);
      expect(cubit.state.failure, PdfPagesFailure.tooLarge);
      expect(cubit.state.failedPage, 2);
      expect(cubit.state.phase, PdfPagesPhase.idle);
    });

    test('cancelling locks options and keeps saved copies', () async {
      await cubit.pick();
      final next = Completer<void>();
      pdfs.work = (call) async {
        call.saved(testPageCopy(0));
        await next.future;
        if (call.cancelled()) throw PdfPagesFailure.cancelled;
      };
      final running = cubit.run();
      await pumpEventQueue();
      expect(cubit.state.running, isTrue);
      cubit
        ..toggle(1)
        ..setFormat(PdfImageFormat.png)
        ..selectNone();
      unawaited(cubit.pick());
      expect(cubit.state.selected, {0, 1, 2});
      cubit.cancel();
      expect(cubit.state.phase, PdfPagesPhase.cancelling);
      next.complete();
      await running;
      expect(cubit.state.failure, PdfPagesFailure.cancelled);
      expect(cubit.state.failedPage, isNull);
      expect(cubit.state.saved, [testPageCopy(0)]);
    });

    test('closing while saving releases the PDF afterwards', () async {
      await cubit.pick();
      final next = Completer<void>();
      pdfs.work = (call) async {
        await next.future;
        if (call.cancelled()) throw PdfPagesFailure.cancelled;
      };
      final running = cubit.run();
      await pumpEventQueue();
      await cubit.close();
      expect(pdfs.discarded, isEmpty);
      next.complete();
      await running;
      expect(pdfs.discarded, [testPdfFile()]);
    });

    test('closing releases an open PDF', () async {
      await cubit.pick();
      await cubit.close();
      expect(pdfs.discarded, [testPdfFile()]);
    });

    test('shares only copies it knows', () async {
      await cubit.pick();
      await cubit.run();
      const origin = (x: 0.0, y: 0.0, width: 1.0, height: 1.0);
      expect(await cubit.share([testCopy], origin), isFalse);
      expect(await cubit.share(cubit.state.saved, origin), isTrue);
      expect(photos.shared, cubit.state.saved);
    });

    test('unreadable history is a hint', () async {
      photos.history = () async => throw const FileSystemException();
      final other = PdfToImagesCubit(pdfs, photos);
      await other.initialize();
      expect(other.state.failure, PdfPagesFailure.history);
      expect(other.state.phase, PdfPagesPhase.idle);
      await other.close();
    });
  });

  group('page', () {
    test('the tool is listed under PDF', () {
      expect(ToolCategory.pdf.tools, [Tool.imagesToPdf, Tool.pdfToImages]);
      expect(Tool.pdfToImages.path, '/pdf/pages');
    });

    for (final language in [AppLanguage.en, AppLanguage.ar]) {
      for (final appearance in [Appearance.light, Appearance.dark]) {
        testWidgets(
          'choose, select and save in ${language.name} ${appearance.name}',
          (tester) async {
            await tester.binding.setSurfaceSize(const Size(360, 780));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final photos = TestPhotos();
            final pdfs = TestPdfPages();
            final release = Completer<void>();
            final work = pdfs.work;
            pdfs.work = (call) async {
              call.progress(.5);
              await release.future;
              await work(call);
            };
            await launch(
              tester,
              photos: photos,
              pdfPages: pdfs,
              initial: Preferences(language: language, appearance: appearance),
            );
            final s = lookupAppLocalizations(Locale(language.name));
            await tapVisible(tester, find.text(s.categoryPdf));
            await tapVisible(tester, find.text(s.toolPdfToImages));
            expect(find.text(s.pdfToImagesHelp), findsOneWidget);

            await tapVisible(tester, find.text(s.pdfChoose));
            expect(find.text('report.pdf'), findsOneWidget);
            expect(find.text(s.pdfSelected(3, 3)), findsOneWidget);
            expect(pdfs.thumbnails, containsAll([0, 1, 2]));
            expect(find.byType(Image), findsNWidgets(3));
            expect(
              find.text(
                s.pdfPixelHint(1, '\u2066${s.dimensions(1240, 1754)}\u2069'),
              ),
              findsOneWidget,
            );

            await tapVisible(tester, find.text('2'));
            expect(find.text(s.pdfSelected(2, 3)), findsOneWidget);
            await tapVisible(tester, find.text(s.pdfJpegOption));
            await tapVisible(tester, find.text(s.pdfPngOption).last);

            await tapVisible(
              tester,
              find.widgetWithText(AppButton, s.pdfSaveImages(2)),
            );
            expect(find.byType(ProcessingProgress), findsOneWidget);
            expect(find.text(s.pdfRendering(1, 2)), findsOneWidget);
            expect(pdfs.calls.single.pages, [0, 2]);
            expect(pdfs.calls.single.options.format, PdfImageFormat.png);
            release.complete();
            await tester.pumpAndSettle();
            expect(find.text(s.pdfImagesSaved(2)), findsOneWidget);
            await tapVisible(tester, find.text(s.shareAll));
            expect(photos.shared, [
              testPageCopy(0, 'png'),
              testPageCopy(2, 'png'),
            ]);
            expect(find.text(s.recentCopies), findsOneWidget);
            expect(tester.takeException(), isNull);

            // pageBack only finds the English tooltip.
            await tester.tap(find.byType(BackButton));
            await tester.pumpAndSettle();
            expect(pdfs.discarded, [testPdfFile()]);
          },
        );
      }
    }

    testWidgets('a locked PDF explains what to do', (tester) async {
      final pdfs = TestPdfPages()
        ..next = () async => throw PdfPagesFailure.locked;
      await launch(tester, pdfPages: pdfs);
      final s = lookupAppLocalizations(const Locale('en'));
      await tapVisible(tester, find.text(s.categoryPdf));
      await tapVisible(tester, find.text(s.toolPdfToImages));
      await tapVisible(tester, find.text(s.pdfChoose));
      expect(find.text(s.pdfLocked), findsOneWidget);
      expect(find.text(s.pdfChoose), findsOneWidget);
    });

    testWidgets('a long PDF names the page limit and a failed page', (
      tester,
    ) async {
      final pdfs = TestPdfPages()
        ..next = (() async => testPdfFile(pages: pdfPageLimit + 5))
        ..work = (call) async {
          call.saved(testPageCopy(0));
          throw PdfPagesFailure.storageFull;
        };
      await launch(tester, pdfPages: pdfs);
      final s = lookupAppLocalizations(const Locale('en'));
      await tapVisible(tester, find.text(s.categoryPdf));
      await tapVisible(tester, find.text(s.toolPdfToImages));
      await tapVisible(tester, find.text(s.pdfChoose));
      expect(
        find.text(s.pdfSelected(pdfPageLimit, pdfPageLimit + 5)),
        findsOneWidget,
      );
      expect(find.text(s.pdfPageLimit(pdfPageLimit)), findsOneWidget);
      await tapVisible(
        tester,
        find.widgetWithText(AppButton, s.pdfSaveImages(pdfPageLimit)),
      );
      await tester.scrollUntilVisible(
        find.text('${s.pdfRenderFailed(2)} ${s.storageFull}'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(s.pdfImagesPartial(1, pdfPageLimit)), findsOneWidget);
      expect(
        find.text('${s.pdfRenderFailed(2)} ${s.storageFull}'),
        findsOneWidget,
      );
    });
  });
}
