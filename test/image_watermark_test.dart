import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/features/image_watermark/domain/watermark_job.dart';
import 'package:toolix/features/image_watermark/presentation/watermark_cubit.dart';
import 'package:toolix/features/images/data/watermark_renderer.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/images/domain/watermark.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

void main() {
  test(
    'empty marks cannot save and all nine positions stay inside the photo',
    () {
      final photo = testPhoto(
        null,
        const PixelSize(8192, 4096),
        PhotoFormat.heif,
      );
      expect(watermarkJob(photo, const Watermark(text: '  ')), isNull);
      expect(
        watermarkJob(photo, const Watermark(text: 'Test', useLogo: true)),
        isNull,
      );
      final job = watermarkJob(photo, const Watermark(text: 'Test'))!;
      expect(job.size, const PixelSize(4096, 2048));
      expect(job.format, PhotoFormat.jpeg);
      for (final position in MarkPosition.values) {
        for (final size in const [
          PixelSize(1, 1),
          PixelSize(4096, 1),
          PixelSize(15, 9),
          PixelSize(13, 17),
        ]) {
          for (final ratio in [.01, 1.0, 12.0]) {
            expect(
              stampBounds(
                size,
                Watermark(position: position, size: 90),
                ratio,
              ).fitsIn(size),
              isTrue,
            );
          }
        }
      }
    },
  );

  test(
    'logo cancellation, failure and closing preserve input ownership',
    () async {
      final repo = TestPhotos();
      final cubit = WatermarkCubit(repo);
      await cubit.initialize();
      await cubit.pick();
      final base = cubit.state.source;
      cubit.mode(true);
      repo.next = () async => null;
      await cubit.pickLogo();
      expect(cubit.canRun, isFalse);
      repo.next = () async => throw PhotoFailure.unsupported;
      await cubit.pickLogo();
      expect(cubit.state.failure, PhotoFailure.unsupported);
      expect(cubit.state.source, same(base));
      final pending = Completer<Photo?>();
      repo.next = () => pending.future;
      final pick = cubit.pickLogo();
      await cubit.close();
      pending.complete(testPhoto('logo.png'));
      await pick;
      expect(repo.discarded, ['holiday.png', 'logo.png']);
    },
  );

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets(
        'watermark ${language.name} ${appearance.name} text, logo, retry and share',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 780));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          if (appearance == Appearance.dark) {
            tester.platformDispatcher.textScaleFactorTestValue = 2;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
          }
          final repo = TestPhotos();
          final jobs = <PhotoJob>[];
          repo.work = (call) async {
            jobs.add(call.job);
            if (jobs.length == 1) throw PhotoFailure.storageFull;
            return testCopy;
          };
          await launch(
            tester,
            photos: repo,
            initial: Preferences(language: language, appearance: appearance),
          );
          final s = lookupAppLocalizations(Locale(language.name));
          await tapVisible(tester, find.text(s.categoryImages));
          await tapVisible(tester, find.text(s.toolWatermark));
          await tapVisible(tester, find.text(s.choosePhoto));
          final preview = find.bySemanticsLabel(s.photoPreview);
          final firstImage = tester.element(find.byType(Image).first);
          await tester.enterText(find.byType(TextFormField), 'حقوق Toolix');
          await tester.pumpAndSettle();
          expect(preview, findsOneWidget);
          await tapVisible(tester, find.text(s.markBlack));
          for (final slider in [
            find.byType(Slider).first,
            find.byType(Slider).last,
          ]) {
            await tester.ensureVisible(slider);
            await tester.pumpAndSettle();
            await tester.tap(slider);
            await tester.pumpAndSettle();
          }
          await tapVisible(tester, find.byTooltip(s.markTopLeft));
          expect(tester.element(find.byType(Image).first), same(firstImage));
          await tapVisible(tester, find.text(s.markLogo));
          repo.next = () async => testPhoto('logo.png');
          await tapVisible(tester, find.text(s.logoPick));
          expect(repo.discarded, ['logo.png']);
          expect(find.text(s.logoChange), findsOneWidget);
          await tapVisible(tester, find.text(s.markText));
          expect(find.text('حقوق Toolix'), findsWidgets);
          final logo = appearance == Appearance.dark;
          if (logo) {
            await tapVisible(tester, find.text(s.markLogo));
          }
          await tapVisible(tester, find.text(s.watermarkAction));
          expect(find.text(s.storageFull), findsOneWidget);
          await tapVisible(tester, find.text(s.watermarkAction));
          expect(jobs.first, jobs.last);
          final mark = jobs.last.watermark!;
          expect(mark.useLogo, logo);
          expect(mark.dark, isTrue);
          expect(mark.size, 50);
          expect(mark.opacity, 55);
          expect(mark.position, MarkPosition.topLeft);
          expect(jobs.last.operation, watermarkOperation);
          expect(jobs.last.format, PhotoFormat.png);
          await tapVisible(tester, find.text(s.shareCopy));
          expect(repo.shared, [testCopy]);
        },
      );
    }
  }
}
