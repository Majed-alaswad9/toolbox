import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/image_compression/presentation/compression_screen.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

Future<AppLocalizations> open(
  WidgetTester tester,
  TestPhotos repository, {
  AppLanguage language = AppLanguage.en,
  Appearance appearance = Appearance.light,
}) async {
  await tester.binding.setSurfaceSize(const Size(360, 780));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await launch(
    tester,
    photos: repository,
    initial: Preferences(language: language, appearance: appearance),
  );
  final strings = lookupAppLocalizations(Locale(language.name));
  await tapVisible(tester, find.text(strings.imageCompression));
  return strings;
}

void main() {
  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets(
        'choose, compress and share in ${language.name} / ${appearance.name}',
        (tester) async {
          final repository = TestPhotos();
          final strings = await open(
            tester,
            repository,
            language: language,
            appearance: appearance,
          );
          expect(find.text(strings.photoHelp), findsOneWidget);
          expect(find.text(strings.recentCopies), findsNothing);
          await tapVisible(tester, find.text(strings.choosePhoto));
          expect(find.text('holiday.png'), findsOneWidget);
          expect(find.text(strings.percentValue(80)), findsOneWidget);
          expect(find.textContaining('/picked'), findsNothing);
          expect(tester.takeException(), isNull);

          await tapVisible(tester, find.text(strings.compressAction));
          expect(find.text(strings.savedInApp), findsOneWidget);
          expect(
            find.text(strings.savedBytes(strings.megabytes(1.8))),
            findsOneWidget,
          );
          expect(find.byType(BeforeAfterPreview), findsOneWidget);
          await tapVisible(tester, find.text(strings.shareCopy));
          expect(repository.shared, [testCopy]);

          await tapVisible(tester, find.text(strings.anotherPhoto));
          expect(find.text(strings.recentCopies), findsOneWidget);
          expect(find.text(testCopy.name), findsOneWidget);
          expect(
            Directionality.of(tester.element(find.byType(CompressionScreen))),
            language == AppLanguage.ar ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('a photo without a name gets a localized label', (tester) async {
    final repository = TestPhotos()..next = () async => testPhoto(null);
    final strings = await open(tester, repository);
    await tapVisible(tester, find.text(strings.choosePhoto));
    expect(find.text(strings.selectedPhoto), findsOneWidget);
  });

  testWidgets('quality slider drives the encoder quality', (tester) async {
    final repository = TestPhotos();
    var quality = 0;
    repository.work = (call) async {
      quality = call.job.quality;
      return testCopy;
    };
    final strings = await open(tester, repository);
    await tapVisible(tester, find.text(strings.choosePhoto));
    await tester.ensureVisible(find.byType(Slider));
    await tester.drag(find.byType(Slider), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(find.text(strings.percentValue(10)), findsOneWidget);
    await tapVisible(tester, find.text(strings.compressAction));
    expect(quality, 10);
  });

  testWidgets('progress can be cancelled until the copy is recorded', (
    tester,
  ) async {
    final repository = TestPhotos();
    late ProcessCall call;
    var result = Completer<SavedPhoto>();
    repository.work = (next) {
      call = next;
      return result.future;
    };
    final strings = await open(tester, repository);
    await tapVisible(tester, find.text(strings.choosePhoto));
    Future<void> start() async {
      await tester.ensureVisible(find.text(strings.compressAction));
      await tester.tap(find.text(strings.compressAction));
      await tester.pump();
    }

    await start();
    expect(find.text(strings.encodingPhoto), findsOneWidget);
    expect(find.byTooltip(strings.remove), findsNothing);
    await tester.ensureVisible(find.text(strings.cancel));
    await tester.tap(find.text(strings.cancel));
    await tester.pump();
    expect(find.text(strings.cancellingPhoto), findsOneWidget);
    expect(find.text(strings.cancel), findsNothing);
    expect(call.cancelled(), isTrue);
    result.completeError(PhotoFailure.cancelled);
    await tester.pumpAndSettle();
    expect(find.text(strings.cancelledPhoto), findsOneWidget);
    expect(find.byType(AppErrorView), findsNothing);

    result = Completer();
    await start();
    call.saving(0.5);
    await tester.pump();
    expect(find.text(strings.savingPhoto), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    call.committing();
    await tester.pump();
    expect(find.text(strings.finishingPhoto), findsOneWidget);
    expect(find.text(strings.cancel), findsNothing);
    result.complete(testCopy);
    await tester.pumpAndSettle();
    expect(find.text(strings.savedInApp), findsOneWidget);
  });

  testWidgets('failures are explained and the photo stays selected', (
    tester,
  ) async {
    final repository = TestPhotos();
    final strings = await open(tester, repository);
    await tapVisible(tester, find.text(strings.choosePhoto));
    for (final (failure, message) in [
      (PhotoFailure.noReduction, strings.photoNotSmaller),
      (PhotoFailure.storageFull, strings.storageFull),
      (PhotoFailure.tooLarge, strings.photoTooLarge),
      (PhotoFailure.busy, strings.photoBusy),
      (PhotoFailure.process, strings.photoProcessFailed),
    ]) {
      repository.work = (_) async => throw failure;
      await tapVisible(tester, find.text(strings.compressAction));
      expect(find.text(message), findsOneWidget);
      expect(find.text('holiday.png'), findsOneWidget);
    }
    await tapVisible(tester, find.byTooltip(strings.remove));
    expect(find.text(strings.choosePhoto), findsOneWidget);
  });

  testWidgets('a copy that cannot be shared reports the failure', (
    tester,
  ) async {
    final repository = TestPhotos()
      ..history = (() async => [testCopy])
      ..sharing = () async => throw StateError('gone');
    final strings = await open(tester, repository);
    await tapVisible(tester, find.byTooltip(strings.shareCopy));
    expect(find.text(strings.photoShareFailed), findsOneWidget);
  });

  testWidgets('layout holds with enlarged text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final strings = await open(tester, TestPhotos(), language: AppLanguage.ar);
    await tapVisible(tester, find.text(strings.choosePhoto));
    await tapVisible(tester, find.text(strings.compressAction));
    expect(find.text(strings.savedInApp), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
