import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/home/domain/catalog.dart';
import 'package:toolix/features/pdf/domain/pdf_extract.dart';
import 'package:toolix/features/pdf/domain/pdf_reorder.dart';
import 'package:toolix/features/pdf/presentation/extract_pdf_cubit.dart';
import 'package:toolix/features/pdf/presentation/images_to_pdf_cubit.dart'
    show PdfPhase;
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

void main() {
  group('page ranges', () {
    test('reads pages and ranges in any form people type them', () {
      expect(parsePageRanges('', 10), isEmpty);
      expect(parsePageRanges('  , ', 10), isEmpty);
      expect(parsePageRanges('1-3, 7', 10), {0, 1, 2, 6});
      expect(parsePageRanges('7 1 - 3;9', 10), {6, 0, 1, 2, 8});
      // Backwards, open at either end and overlapping.
      expect(parsePageRanges('4-2', 10), {1, 2, 3});
      expect(parsePageRanges('8-', 10), {7, 8, 9});
      expect(parsePageRanges('-2', 10), {0, 1});
      expect(parsePageRanges('1-3,2-4', 10), {0, 1, 2, 3});
      // Arabic and Persian digits, the Arabic comma and an en dash.
      expect(parsePageRanges('١–٣، ۵', 10), {0, 1, 2, 4});
      expect(parsePageRanges('007', 10), {6});
    });

    test('refuses text that is not pages or names a missing page', () {
      for (final text in ['a', '1-2-3', '-', '1.5', '2x', '1 to 3']) {
        expect(
          () => parsePageRanges(text, 10),
          throwsA(PageRangeError.invalid),
          reason: text,
        );
      }
      for (final text in ['0', '11', '3-11', '11-', '99999999999999999999']) {
        expect(
          () => parsePageRanges(text, 10),
          throwsA(PageRangeError.outOfRange),
          reason: text,
        );
      }
    });

    test('writes the shortest ranges that read back the same', () {
      expect(formatPageRanges(const []), '');
      expect(formatPageRanges(const [6, 0, 2, 1, 9, 8]), '1-3, 7, 9-10');
      expect(formatPageRanges(const [4]), '5');
      final pages = {0, 2, 3, 4, 7, 11, 12};
      expect(parsePageRanges(formatPageRanges(pages), 20), pages);
    });
  });

  group('cubit', () {
    test('selects by tapping, buttons and typing', () async {
      final pdfs = TestPdfExtract()..picked = () async => testReorderFile();
      final cubit = ExtractPdfCubit(pdfs);
      await cubit.initialize();
      expect(cubit.state.canSave, isFalse);
      await cubit.pick();
      expect(cubit.state.selected, isEmpty);
      expect(cubit.state.canSave, isFalse);

      cubit.toggle(2);
      cubit.toggle(0);
      expect(cubit.state.selected, {0, 2});
      expect(cubit.state.ranges, '1, 3');
      expect(cubit.state.canSave, isTrue);
      cubit.toggle(0);
      expect(cubit.state.ranges, '3');
      cubit.toggle(9);
      expect(cubit.state.selected, {2});

      cubit.selectAll();
      expect(cubit.state.ranges, '1-4');
      // Every page would only copy the file.
      expect(cubit.state.everyPage, isTrue);
      expect(cubit.state.canSave, isFalse);
      cubit.selectNone();
      expect(cubit.state.selected, isEmpty);
      expect(cubit.state.ranges, '');

      cubit.typeRanges('2-');
      expect(cubit.state.selected, {1, 2, 3});
      expect(cubit.state.ranges, '2-');
      // A wrong entry keeps the last pages and blocks saving.
      cubit.typeRanges('2-9');
      expect(cubit.state.rangeError, PageRangeError.outOfRange);
      expect(cubit.state.selected, {1, 2, 3});
      expect(cubit.state.canSave, isFalse);
      cubit.typeRanges('2-x');
      expect(cubit.state.rangeError, PageRangeError.invalid);
      // Tapping a page writes the selection over the wrong entry.
      cubit.toggle(1);
      expect(cubit.state.rangeError, isNull);
      expect(cubit.state.ranges, '3-4');
      expect(cubit.state.canSave, isTrue);
      await cubit.close();
    });

    test('saves the chosen pages in their original order', () async {
      final pdfs = TestPdfExtract()..picked = () async => testReorderFile();
      final cubit = ExtractPdfCubit(pdfs);
      await cubit.initialize();
      await cubit.pick();
      cubit.typeRanges('4, 1-2');
      final progress = <double?>[];
      pdfs.work = (call) async {
        progress.add(cubit.state.progress);
        call.progress(.5);
        progress.add(cubit.state.progress);
        call.committing();
        expect(cubit.state.phase, PdfPhase.committing);
        return (pdf: testPdf, pages: call.pages.length);
      };
      await cubit.save();
      progress.add(cubit.state.progress);
      expect(pdfs.calls.single.pages, const [
        PdfPageEdit(0),
        PdfPageEdit(1),
        PdfPageEdit(3),
      ]);
      expect(progress, [0, .5, null]);
      expect(cubit.state.copy, (pdf: testPdf, pages: 3));
      expect(cubit.state.recent, [testPdf]);
      expect(cubit.state.canSave, isFalse);
      // Changing the pages clears the copy, so it can be saved again.
      cubit.toggle(2);
      expect(cubit.state.copy, isNull);
      expect(
        await cubit.share(testPdf, (x: 0, y: 0, width: 1, height: 1)),
        isTrue,
      );
      expect(pdfs.shared, [testPdf]);

      cubit.clear();
      expect(cubit.state.file, isNull);
      expect(cubit.state.selected, isEmpty);
      expect(pdfs.discarded, hasLength(1));
      await cubit.close();
    });

    test('cancelling, failures and refused files', () async {
      final pdfs = TestPdfExtract()..picked = () async => testReorderFile();
      final cubit = ExtractPdfCubit(pdfs);
      await cubit.initialize();
      await cubit.pick();
      cubit.toggle(1);
      pdfs.work = (call) async {
        while (!call.cancelled()) {
          await Future<void>.delayed(Duration.zero);
        }
        throw PdfReorderFailure.cancelled;
      };
      final saving = cubit.save();
      // Taps while saving change nothing.
      cubit.toggle(2);
      cubit.typeRanges('1');
      expect(cubit.state.selected, {1});
      cubit.cancel();
      await saving;
      expect(cubit.state.failure, PdfReorderFailure.cancelled);
      expect(cubit.state.phase, PdfPhase.idle);

      pdfs.work = (_) async => throw PdfReorderFailure.storageFull;
      await cubit.save();
      expect(cubit.state.failure, PdfReorderFailure.storageFull);

      // A refused file keeps the open one and its pages.
      pdfs.picked = () async => throw PdfReorderFailure.locked;
      await cubit.pick();
      expect(cubit.state.failure, PdfReorderFailure.locked);
      expect(cubit.state.file, isNotNull);
      expect(cubit.state.selected, {1});
      // A new file starts with no pages chosen.
      pdfs.picked = () async => testReorderFile(name: 'other.pdf', pages: 2);
      await cubit.pick();
      expect(cubit.state.file?.name, 'other.pdf');
      expect(cubit.state.selected, isEmpty);
      expect(cubit.state.ranges, '');
      expect(pdfs.discarded.single.name, 'report.pdf');
      await cubit.close();
      expect(pdfs.discarded.last.name, 'other.pdf');

      final broken = TestPdfExtract()..history = () async => throw Exception();
      final next = ExtractPdfCubit(broken);
      await next.initialize();
      expect(next.state.failure, PdfReorderFailure.history);
      await next.close();
    });

    test('closing while saving releases the file afterwards', () async {
      final release = Completer<void>();
      final pdfs = TestPdfExtract()
        ..picked = (() async => testReorderFile())
        ..work = (call) async {
          await release.future;
          return (pdf: testPdf, pages: 1);
        };
      final cubit = ExtractPdfCubit(pdfs);
      await cubit.initialize();
      await cubit.pick();
      cubit.toggle(0);
      final saving = cubit.save();
      await cubit.close();
      expect(pdfs.discarded, isEmpty);
      release.complete();
      await saving;
      expect(pdfs.discarded, hasLength(1));
    });
  });

  group('page', () {
    test('the tool is listed under PDF', () {
      expect(ToolCategory.pdf.tools, contains(Tool.extractPdf));
      expect(Tool.extractPdf.path, '/pdf/extract');
    });

    Finder cell(String page) =>
        find.ancestor(of: find.text(page), matching: find.byType(Card)).first;

    bool selected(WidgetTester tester, String page) => tester
        .getSemantics(cell(page))
        .flagsCollection
        .isSelected
        .toBoolOrNull()!;

    for (final language in [AppLanguage.en, AppLanguage.ar]) {
      for (final appearance in [Appearance.light, Appearance.dark]) {
        testWidgets('choose pages and save in '
            '${language.name} ${appearance.name}', (tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 1600));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final semantics = tester.ensureSemantics();
          final pdfs = TestPdfExtract()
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
            pdfExtract: pdfs,
            initial: Preferences(language: language, appearance: appearance),
          );
          final s = lookupAppLocalizations(Locale(language.name));
          await tapVisible(tester, find.text(s.categoryPdf));
          await tapVisible(tester, find.text(s.toolExtractPdf));
          expect(find.text(s.extractPdfHelp), findsOneWidget);

          await tapVisible(tester, find.text(s.pdfChoose));
          expect(find.text('report.pdf'), findsOneWidget);
          expect(find.text(s.pdfReorderSigned), findsOneWidget);
          expect(find.text(s.pdfSelected(0, 4)), findsOneWidget);
          expect(find.text(s.pdfExtractNone), findsOneWidget);
          expect(pdfs.thumbnails, unorderedEquals([0, 1, 2, 3]));
          expect(find.byType(Image), findsNWidgets(4));
          AppButton save() => tester.widget<AppButton>(
            find.widgetWithText(AppButton, s.pdfExtractSave),
          );
          expect(save().onPressed, isNull);

          // Tapping pages writes them in the field.
          await tapVisible(tester, cell('1'));
          await tapVisible(tester, cell('2'));
          await tapVisible(tester, cell('4'));
          final field = find.byType(TextField);
          expect(tester.widget<TextField>(field).controller!.text, '1-2, 4');
          expect(find.text(s.pdfSelected(3, 4)), findsOneWidget);

          // Typing pages selects them in the grid.
          await tester.enterText(field, '٣-');
          await tester.pump();
          expect(selected(tester, '3'), isTrue);
          expect(selected(tester, '4'), isTrue);
          expect(selected(tester, '1'), isFalse);
          await tester.enterText(field, '3-8');
          await tester.pump();
          expect(find.text(s.pdfExtractOutOfRange(4)), findsOneWidget);
          expect(save().onPressed, isNull);
          await tester.enterText(field, 'two');
          await tester.pump();
          expect(find.text(s.pdfExtractInvalid), findsOneWidget);
          await tester.enterText(field, '1-4');
          await tester.pump();
          expect(find.text(s.pdfExtractEvery), findsOneWidget);
          expect(save().onPressed, isNull);
          await tester.enterText(field, '2, 4');
          await tester.pump();
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();

          await tapVisible(
            tester,
            find.widgetWithText(AppButton, s.pdfExtractSave),
          );
          expect(find.byType(ProcessingProgress), findsOneWidget);
          expect(find.text(s.pdfReorderSaving), findsOneWidget);
          expect(pdfs.calls.single.pages, const [
            PdfPageEdit(1),
            PdfPageEdit(3),
          ]);
          release.complete();
          await tester.pumpAndSettle();
          expect(find.text(s.savedInApp), findsOneWidget);
          expect(find.textContaining(s.pdfSummary(2)), findsOneWidget);
          await tapVisible(tester, find.text(s.pdfShare));
          expect(pdfs.shared, [testPdf]);
          expect(tester.takeException(), isNull);

          await tapVisible(tester, find.text(s.pdfExtractNew));
          expect(find.text(s.extractPdfHelp), findsOneWidget);
          expect(find.text(s.pdfRecent), findsOneWidget);
          expect(pdfs.discarded, hasLength(1));
          semantics.dispose();
        });
      }
    }

    testWidgets('select all and none, and refused files', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final pdfs = TestPdfExtract()
        ..picked = (() async => testReorderFile(pages: 2))
        ..drawn = (_) async => throw PdfReorderFailure.unsupported;
      await launch(tester, pdfExtract: pdfs);
      final s = lookupAppLocalizations(const Locale('en'));
      await tapVisible(tester, find.text(s.categoryPdf));
      await tapVisible(tester, find.text(s.toolExtractPdf));
      await tapVisible(tester, find.text(s.pdfChoose));
      expect(find.byTooltip(s.pdfPageFallback), findsNWidgets(2));
      await tapVisible(tester, find.text(s.pdfSelectAll));
      expect(find.text(s.pdfSelected(2, 2)), findsOneWidget);
      expect(find.text('1-2'), findsOneWidget);
      await tapVisible(tester, find.text(s.pdfSelectNone));
      expect(find.text(s.pdfSelected(0, 2)), findsOneWidget);

      pdfs.picked = () async => throw PdfReorderFailure.tooManyPages;
      await tapVisible(tester, find.text(s.pdfChooseAnother));
      expect(
        find.text(s.pdfExtractTooMany(pdfReorderPageLimit)),
        findsOneWidget,
      );
      expect(find.text('report.pdf'), findsOneWidget);
      pdfs.picked = () async => throw PdfReorderFailure.locked;
      await tapVisible(tester, find.text(s.pdfChooseAnother));
      expect(find.text(s.pdfExtractLocked), findsOneWidget);
    });
  });
}
