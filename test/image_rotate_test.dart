import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/features/image_rotate/domain/rotation.dart';
import 'package:toolix/features/image_rotate/presentation/rotate_cubit.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/image_rotate/presentation/rotation_editor.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

void main() {
  test('rotation limits the longest side and preserves PNG', () {
    final photo = testPhoto(null, const PixelSize(5000, 2500));
    for (final turns in [1, 2, 3]) {
      final angle = PhotoRotation(turns);
      final job = rotationJob(photo, angle);
      expect(job.format, PhotoFormat.png);
      expect(
        job.size,
        angle == const PhotoRotation(2)
            ? const PixelSize(4096, 2048)
            : const PixelSize(2048, 4096),
      );
      expect(job.rotation, angle);
    }
    expect(
      rotationJob(photo, const PhotoRotation(3)),
      isNot(rotationJob(photo, const PhotoRotation(1))),
    );
    final heic = testPhoto(null, const PixelSize(1, 17), PhotoFormat.heif);
    final job = rotationJob(heic, const PhotoRotation(3));
    expect(job.size, const PixelSize(17, 1));
    expect(job.format, PhotoFormat.jpeg);
    expect(job.quality, 92);
  });

  test('automatic zoom covers both axes and is symmetric', () {
    const landscape = PixelSize(600, 400);
    const portrait = PixelSize(400, 600);
    expect(const PhotoRotation(1).zoom(landscape), 1);
    expect(
      const PhotoRotation(0, 450).zoom(landscape),
      closeTo(1.76777, .00001),
    );
    expect(
      const PhotoRotation(1, -450).zoom(portrait),
      const PhotoRotation(0, 450).zoom(landscape),
    );
  });

  test('flips toggle, follow a turn and reset for a new photo', () async {
    final cubit = RotateCubit(TestPhotos());
    addTearDown(cubit.close);
    await cubit.initialize();
    await cubit.pick();
    expect(cubit.canRun, isFalse);
    cubit.flipHorizontal(true);
    expect(cubit.canRun, isTrue);
    cubit.flipVertical(true);
    expect(cubit.canRun, isTrue);
    cubit.turn();
    cubit.turn();
    expect(cubit.canRun, isFalse);
    expect(cubit.state.settings.atDefault, isFalse);
    cubit.reset();
    cubit.flipVertical(true);
    cubit.adjust(25);
    cubit.turn();
    expect(
      cubit.state.settings,
      const PhotoRotation.edit(quarterTurns: 1, tenths: 25, flipX: true),
    );
    await cubit.pick();
    expect(cubit.state.settings.atDefault, isTrue);
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets(
        'preview, retry and save in ${language.name} / ${appearance.name}',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 780));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final photos = TestPhotos()
            ..next = () async =>
                testPhoto(null, const PixelSize(600, 400), PhotoFormat.jpeg);
          final jobs = <PhotoJob>[];
          photos.work = (call) async {
            jobs.add(call.job);
            if (jobs.length == 1) throw PhotoFailure.storageFull;
            return testCopy;
          };
          await launch(
            tester,
            photos: photos,
            initial: Preferences(language: language, appearance: appearance),
          );
          final strings = lookupAppLocalizations(Locale(language.name));
          await tapVisible(tester, find.text(strings.categoryImages));
          await tapVisible(tester, find.text(strings.toolRotate));
          await tapVisible(tester, find.text(strings.choosePhoto));
          final horizontal = find.widgetWithText(
            FilterChip,
            strings.flipHorizontal,
          );
          final vertical = find.widgetWithText(
            FilterChip,
            strings.flipVertical,
          );
          await tapVisible(tester, horizontal);
          expect(tester.widget<FilterChip>(horizontal).selected, isTrue);
          await tapVisible(tester, horizontal);
          expect(tester.widget<FilterChip>(horizontal).selected, isFalse);
          await tapVisible(tester, vertical);
          await tapVisible(tester, find.byTooltip(strings.quarterTurn));
          expect(tester.widget<FilterChip>(horizontal).selected, isTrue);
          expect(tester.widget<FilterChip>(vertical).selected, isFalse);
          await tapVisible(tester, find.byTooltip(strings.resetRotation));
          expect(tester.widget<FilterChip>(horizontal).selected, isFalse);
          final ruler = find.byType(RotationRuler);
          expect(find.text('0.0°'), findsOneWidget);
          await tester.ensureVisible(ruler);
          await tester.pumpAndSettle();
          final center = tester.getCenter(ruler);
          await tester.tapAt(center + const Offset(30, 0));
          await tester.pumpAndSettle();
          expect(find.text('0.1°'), findsOneWidget);
          await tester.tapAt(center - const Offset(30, 0));
          await tester.pumpAndSettle();
          expect(find.text('0.0°'), findsOneWidget);
          final drag = await tester.startGesture(tester.getCenter(ruler));
          await drag.moveBy(const Offset(-37, 0));
          await tester.pumpAndSettle();
          expect(find.text('3.7°'), findsOneWidget);
          expect(tester.widget<RotationRuler>(ruler).dragging.value, isTrue);
          await drag.up();
          await tester.pumpAndSettle();
          expect(tester.widget<RotationRuler>(ruler).dragging.value, isFalse);
          await tapVisible(tester, find.byTooltip(strings.quarterTurn));
          expect(find.text('93.7°'), findsOneWidget);
          await tapVisible(tester, find.byTooltip(strings.resetRotation));
          expect(find.text('0.0°'), findsOneWidget);
          await tester.drag(ruler, const Offset(51, 0));
          await tester.pumpAndSettle();
          expect(find.text('-5.1°'), findsOneWidget);
          for (var i = 0; i < 3; i++) {
            await tapVisible(tester, find.byTooltip(strings.quarterTurn));
          }
          expect(find.text('264.9°'), findsOneWidget);
          await tapVisible(tester, vertical);
          await tapVisible(tester, find.text(strings.rotateAction));
          expect(find.text(strings.storageFull), findsOneWidget);
          await tapVisible(tester, find.text(strings.rotateAction));
          expect(
            jobs.last.rotation,
            const PhotoRotation.edit(quarterTurns: 3, tenths: -51, flipY: true),
          );
          expect(jobs.last.size, const PixelSize(400, 600));
          expect(jobs.last.operation, rotateOperation);
          expect(jobs.first, jobs.last);
          await tapVisible(tester, find.text(strings.shareCopy));
          expect(photos.shared, [testCopy]);
        },
      );
    }
  }
}
