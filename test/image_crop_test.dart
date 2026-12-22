import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/features/image_crop/domain/crop.dart';
import 'package:toolix/features/image_crop/presentation/crop_cubit.dart';
import 'package:toolix/features/image_crop/presentation/crop_editor.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/images/presentation/photo_tool_cubit.dart';
import 'package:toolix/features/images/presentation/photo_tool_view.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

const _photo = PixelSize(1200, 800);

Future<AppLocalizations> _open(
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
  await tapVisible(tester, find.text(strings.imageCrop));
  await tapVisible(tester, find.text(strings.choosePhoto));
  return strings;
}

void main() {
  group('geometry', () {
    test('fitted frames are the largest centered shape', () {
      expect(fittedFrame(_photo, null), const Rect.fromLTWH(0, 0, 1200, 800));
      expect(fittedFrame(_photo, 1), const Rect.fromLTWH(200, 0, 800, 800));
      expect(
        fittedFrame(_photo, 16 / 9),
        const Rect.fromLTWH(0, 62.5, 1200, 675),
      );
      expect(
        fittedFrame(const PixelSize(800, 1200), 4 / 3),
        const Rect.fromLTWH(0, 300, 800, 600),
      );
      expect(
        cropFor(_photo, CropAspect.original).frame,
        const Rect.fromLTWH(0, 0, 1200, 800),
      );
    });

    test('free edges and corners stay inside and never invert', () {
      const full = Rect.fromLTWH(0, 0, 1200, 800);
      Rect drag(CropHandle handle, Offset delta, [Rect start = full]) =>
          dragFrame(start, handle, delta, photo: _photo);
      expect(
        drag(CropHandle.bottomRight, const Offset(-300, -200)),
        const Rect.fromLTWH(0, 0, 900, 600),
      );
      expect(
        drag(CropHandle.left, const Offset(5000, 30)),
        const Rect.fromLTRB(1160, 0, 1200, 800),
      );
      expect(drag(CropHandle.top, const Offset(0, -50)), full);
      const middle = Rect.fromLTWH(100, 100, 400, 300);
      expect(
        drag(CropHandle.move, const Offset(5000, -5000), middle),
        const Rect.fromLTWH(800, 0, 400, 300),
      );
      expect(
        drag(CropHandle.topRight, const Offset(50, -40), middle),
        const Rect.fromLTRB(100, 60, 550, 400),
      );
    });

    test('a fixed shape resizes from corners within the photo', () {
      const square = Rect.fromLTWH(200, 0, 800, 800);
      Rect drag(CropHandle handle, Offset delta) =>
          dragFrame(square, handle, delta, photo: _photo, ratio: 1);
      expect(
        drag(CropHandle.topLeft, const Offset(100, 300)),
        const Rect.fromLTWH(300, 100, 700, 700),
      );
      expect(drag(CropHandle.bottomRight, const Offset(1000, 1000)), square);
      expect(
        drag(CropHandle.bottomLeft, const Offset(2000, -2000)),
        const Rect.fromLTWH(960, 0, 40, 40),
      );
      expect(drag(CropHandle.right, const Offset(-100, 0)), square);
      final wide = dragFrame(
        const Rect.fromLTWH(0, 62.5, 1200, 675),
        CropHandle.topLeft,
        const Offset(300, 0),
        photo: _photo,
        ratio: 16 / 9,
      );
      expect(wide.width / wide.height, closeTo(16 / 9, 1e-9));
      expect(wide.bottomRight, const Offset(1200, 737.5));
    });

    test('regions are whole pixels in the photo and keep the shape', () {
      expect(
        cropRegion(const Rect.fromLTWH(.4, .6, 333.3, 333.3), _photo, 1),
        const PixelRect(0, 1, 333, 333),
      );
      expect(
        cropRegion(fittedFrame(_photo, 16 / 9), _photo, 16 / 9),
        const PixelRect(0, 63, 1200, 675),
      );
      expect(
        cropRegion(const Rect.fromLTWH(1199.7, 799.8, .1, .1), _photo, null),
        const PixelRect(1199, 799, 1, 1),
      );
      for (final region in const [
        PixelRect(0, 0, 1, 1),
        PixelRect(1199, 799, 1, 1),
        PixelRect(0, 0, 1200, 800),
      ]) {
        expect(region.fitsIn(_photo), isTrue);
      }
      expect(const PixelRect(1, 0, 1200, 800).fitsIn(_photo), isFalse);
    });

    test('jobs keep PNG, save others as JPEG and cap the output', () {
      const settings = CropSettings(
        CropAspect.free,
        Rect.fromLTWH(10, 20, 300, 200),
      );
      for (final (format, output) in const [
        (PhotoFormat.png, PhotoFormat.png),
        (PhotoFormat.jpeg, PhotoFormat.jpeg),
        (PhotoFormat.heif, PhotoFormat.jpeg),
      ]) {
        expect(
          cropJob(testPhoto(null, _photo, format), settings),
          PhotoJob(
            operation: 'image.crop',
            size: const PixelSize(300, 200),
            format: output,
            quality: 92,
            crop: const PixelRect(10, 20, 300, 200),
          ),
        );
      }
      const huge = PixelSize(9000, 3000);
      final job = cropJob(
        testPhoto(null, huge),
        CropSettings(CropAspect.free, fittedFrame(huge, null)),
      );
      expect(job.crop, const PixelRect(0, 0, 9000, 3000));
      expect(job.size, const PixelSize(4096, 1365));
    });

    test('handles are found around the displayed frame', () {
      const frame = Rect.fromLTWH(50, 50, 200, 100);
      CropHandle? at(double x, double y, {bool edges = true}) =>
          grabbedHandle(Offset(x, y), frame, edges: edges);
      expect(at(45, 45), CropHandle.topLeft);
      expect(at(255, 155), CropHandle.bottomRight);
      expect(at(150, 52), CropHandle.top);
      expect(at(150, 52, edges: false), CropHandle.move);
      expect(at(150, 30, edges: false), isNull);
      expect(at(150, 100), CropHandle.move);
      expect(at(5, 100), isNull);
    });
  });

  test('a new photo keeps the shape, and shapes reset the frame', () async {
    final repository = TestPhotos()..next = () async => testPhoto(null, _photo);
    final cubit = CropCubit(repository);
    addTearDown(cubit.close);
    await cubit.initialize();
    await cubit.pick();
    expect(cubit.state.settings, cropFor(_photo, CropAspect.free));
    cubit.selectAspect(CropAspect.square);
    expect(cubit.state.settings.frame, const Rect.fromLTWH(200, 0, 800, 800));
    cubit.drag(
      CropHandle.move,
      cubit.state.settings.frame,
      const Offset(-500, 0),
    );
    expect(cubit.state.settings.frame.left, 0);
    cubit.selectAspect(CropAspect.free);
    expect(cubit.state.settings.frame, const Rect.fromLTWH(0, 0, 800, 800));
    cubit.selectAspect(CropAspect.square);
    repository.next = () async =>
        testPhoto(null, const PixelSize(600, 900), PhotoFormat.jpeg);
    await cubit.pick();
    expect(cubit.state.settings.aspect, CropAspect.square);
    expect(cubit.state.settings.frame, const Rect.fromLTWH(0, 150, 600, 600));
    cubit.reset();
    expect(cubit.canRun, isTrue);
  });

  for (final language in [AppLanguage.ar, AppLanguage.en]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets(
        'drag the frame, crop and share in ${language.name} / ${appearance.name}',
        (tester) async {
          final repository = TestPhotos()
            ..next = () async => testPhoto(null, _photo, PhotoFormat.jpeg);
          PhotoJob? job;
          const copy = (
            name: 'cropped.jpg',
            path: '/documents/cropped.jpg',
            bytes: 300000,
          );
          repository.work = (call) async {
            job = call.job;
            return copy;
          };
          final strings = await _open(
            tester,
            repository,
            language: language,
            appearance: appearance,
          );
          final area = tester.getRect(
            find.descendant(
              of: find.byType(CropEditor),
              matching: find.byType(RawGestureDetector),
            ),
          );
          expect(area.width / area.height, closeTo(1.5, .01));
          final scale = area.width / _photo.width;
          expect(
            find.text(
              strings.cropSize(strings.photoSize(const PixelSize(1200, 800))),
            ),
            findsOneWidget,
          );
          // Corners are physical, so the gesture is the same in Arabic.
          await tester.dragFrom(
            area.bottomRight - const Offset(2, 2),
            Offset(-300 * scale, -200 * scale),
          );
          await tester.pumpAndSettle();
          expect(
            find.text(
              strings.cropSize(strings.photoSize(const PixelSize(900, 600))),
            ),
            findsOneWidget,
          );
          await tester.dragFrom(
            area.topLeft + Offset(450 * scale, 300 * scale),
            Offset(100 * scale, 50 * scale),
          );
          await tester.pumpAndSettle();
          await tapVisible(tester, find.text(strings.cropAction));
          expect(job?.crop, const PixelRect(100, 50, 900, 600));
          expect(job?.size, const PixelSize(900, 600));
          expect(job?.format, PhotoFormat.jpeg);
          expect(find.text(strings.photoSize(_photo)), findsOneWidget);
          expect(
            find.text(strings.photoSize(const PixelSize(900, 600))),
            findsOneWidget,
          );
          await tapVisible(tester, find.text(strings.shareCopy));
          expect(repository.shared, [copy]);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('shapes, reset and limits are explained with large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repository = TestPhotos()
      ..next = () async => testPhoto(null, const PixelSize(6000, 3000));
    final strings = await _open(tester, repository, language: AppLanguage.ar);
    final reset = find.widgetWithText(TextButton, strings.resetCrop);
    expect(tester.widget<TextButton>(reset).onPressed, isNull);
    expect(
      find.text(
        strings.limitedDimensions(
          strings.photoSize(const PixelSize(4096, 2048)),
        ),
      ),
      findsOneWidget,
    );
    await tapVisible(tester, find.text('\u20661:1\u2069'));
    expect(
      find.text(
        strings.cropSize(strings.photoSize(const PixelSize(3000, 3000))),
      ),
      findsOneWidget,
    );
    expect(find.text(strings.limitedDimensions('')), findsNothing);
    // Choosing a shape scrolled the page, so bring the photo back.
    await tester.ensureVisible(find.byType(CropEditor));
    await tester.pumpAndSettle();
    final area = tester.getRect(
      find.descendant(
        of: find.byType(CropEditor),
        matching: find.byType(RawGestureDetector),
      ),
    );
    // A fixed shape has no edge handles, so this moves the frame instead.
    await tester.dragFrom(area.center, const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<TextButton>(reset).onPressed, isNotNull);
    await tapVisible(tester, reset);
    expect(tester.widget<TextButton>(reset).onPressed, isNull);
    repository.work = (_) async => throw PhotoFailure.storageFull;
    await tapVisible(tester, find.text(strings.cropAction));
    expect(find.text(strings.storageFull), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the page still scrolls when touched outside the frame', (
    tester,
  ) async {
    final repository = TestPhotos()..next = () async => testPhoto(null, _photo);
    await _open(tester, repository);
    final cubit = BlocProvider.of<CropCubit>(
      tester.element(find.byType(CropEditor)),
    )..selectAspect(CropAspect.wide);
    await tester.pumpAndSettle();
    final frame = cubit.state.settings;
    final area = tester.getRect(
      find.descendant(
        of: find.byType(CropEditor),
        matching: find.byType(RawGestureDetector),
      ),
    );
    final scroll = find.byType(Scrollable).first;
    final before = tester.state<ScrollableState>(scroll).position.pixels;
    // Above the 16:9 frame, which leaves a band at the top of a 3:2 photo.
    await tester.dragFrom(
      area.topCenter + const Offset(0, 1),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(cubit.state.settings, frame);
    expect(
      tester.state<ScrollableState>(scroll).position.pixels,
      greaterThan(before),
    );
    expect(cubit.state.phase, PhotoPhase.ready);
  });
}
