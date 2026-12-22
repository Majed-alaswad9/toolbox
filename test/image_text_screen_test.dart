import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'utility_screens_test.dart' show watchClipboard;
import 'widget_test.dart' show launch, tapVisible;

void main() {
  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      final look = '${language.name} / ${appearance.name}';
      final s = lookupAppLocalizations(Locale(language.name));

      Future<void> open(
        WidgetTester tester,
        TestImageTexts texts, [
        TestPhotos? photos,
      ]) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await launch(
          tester,
          texts: texts,
          photos: photos,
          initial: Preferences(language: language, appearance: appearance),
        );
        await tapVisible(tester, find.text(s.categoryText));
        await tapVisible(tester, find.text(s.imageText));
      }

      testWidgets('reads, corrects, copies, shares and saves in $look', (
        tester,
      ) async {
        final copied = watchClipboard(tester), texts = TestImageTexts();
        await open(tester, texts);
        expect(find.text(s.imageTextHelp), findsOneWidget);
        await tapVisible(tester, find.text(s.choosePhoto));
        expect(find.text(s.imageTextFound), findsOneWidget);
        expect(find.text(s.imageTextCheck), findsOneWidget);
        final field = find.byType(TextField);
        // Five Arabic letters and five Latin ones read from the right.
        expect(
          tester.widget<TextField>(field).textDirection,
          TextDirection.rtl,
        );
        await tester.enterText(field, 'corrected');
        await tester.pumpAndSettle();
        await tapVisible(tester, find.text(s.imageTextCopy));
        expect(copied, ['corrected']);
        expect(find.text(s.imageTextCopied), findsOneWidget);
        await tapVisible(tester, find.text(s.imageTextShare));
        expect(texts.sharedTexts, ['corrected']);
        await tapVisible(tester, find.text(s.imageTextSave));
        expect(texts.saved, ['corrected']);
        expect(find.text(s.savedInApp), findsOneWidget);
        // The message covers the last button for a moment.
        await tester.pump(AppDurations.message);
        await tester.pumpAndSettle();
        await tapVisible(tester, find.text(s.anotherPhoto));
        expect(find.text(s.imageTextRecent), findsOneWidget);
        await tapVisible(tester, find.byTooltip(s.shareCopy));
        expect(texts.shared.single.name, 'toolix-1.txt');
        expect(tester.takeException(), isNull);
      });

      testWidgets('shows progress, cancelling and errors in $look', (
        tester,
      ) async {
        final gate = Completer<String>();
        final texts = TestImageTexts(), photos = TestPhotos();
        texts.work = (call) {
          call.progress(.4);
          return gate.future;
        };
        await open(tester, texts, photos);
        await tapVisible(tester, find.text(s.takePhoto));
        expect(photos.captures, 1);
        expect(find.text(s.imageTextReading), findsOneWidget);
        expect(find.byType(ProcessingProgress), findsOneWidget);
        // The bar keeps moving while the current step ends.
        await tester.tap(find.text(s.cancel));
        await tester.pump();
        expect(find.text(s.cancellingPhoto), findsOneWidget);
        gate.completeError(PhotoFailure.cancelled);
        await tester.pumpAndSettle();
        expect(find.text(s.cancelledPhoto), findsOneWidget);
        texts.work = (_) async => throw PhotoFailure.noText;
        await tapVisible(tester, find.text(s.imageTextRead));
        expect(find.text(s.ocrNoText), findsOneWidget);
        expect(find.byType(AppErrorView), findsOneWidget);
        // The same photo would give the same answer, so only a new one helps.
        expect(find.text(s.imageTextRead), findsNothing);
        await tapVisible(tester, find.text(s.anotherPhoto));
        expect(find.text(s.choosePhoto), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('an emptied field turns its actions off', (tester) async {
    final s = lookupAppLocalizations(const Locale('en'));
    await launch(tester, initial: const Preferences(language: AppLanguage.en));
    await tapVisible(tester, find.text(s.categoryText));
    await tapVisible(tester, find.text(s.imageText));
    await tapVisible(tester, find.text(s.choosePhoto));
    await tester.enterText(find.byType(TextField), ' ');
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });
}
