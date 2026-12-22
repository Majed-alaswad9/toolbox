import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/image_convert/domain/conversion.dart';
import 'package:toolix/features/image_convert/presentation/convert_cubit.dart';
import 'package:toolix/features/image_resize/domain/resize.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/images/presentation/photo_tool_cubit.dart';
import 'package:toolix/features/images/presentation/photo_tool_view.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

const _size = PixelSize(1200, 800);
const _png = (
  name: 'converted.png',
  path: '/documents/converted.png',
  bytes: 3200000,
);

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
  await tapVisible(tester, find.text(strings.imageConvert));
  await tapVisible(tester, find.text(strings.choosePhoto));
  return strings;
}

void main() {
  test('every other writable format can be selected', () {
    for (final input in PhotoFormat.values) {
      for (final heic in [true, false]) {
        final photo = testPhoto(null, _size, input, 1, heic);
        final formats = conversionTargets(photo);
        expect(
          formats.toSet(),
          {...PhotoFormat.values}
              .difference({input, if (!heic) PhotoFormat.heif}),
        );
        for (final format in PhotoFormat.values) {
          final job = conversionJob(photo, format);
          if (!formats.contains(format)) {
            expect(job, isNull);
            continue;
          }
          expect(
            job,
            PhotoJob(
              operation: 'image.convert',
              size: _size,
              format: format,
              quality: 92,
            ),
          );
          expect(job!.mustShrink, isFalse);
        }
      }
    }
  });

  test('drawings are enlarged and long animations are bounded', () {
    PixelSize drawing(PixelSize size) =>
        conversionSize(testPhoto(null, size, PhotoFormat.svg), PhotoFormat.png);
    expect(drawing(const PixelSize(24, 12)), const PixelSize(1024, 512));
    expect(drawing(const PixelSize(1500, 3000)), const PixelSize(1500, 3000));
    expect(drawing(const PixelSize(9000, 3000)), const PixelSize(4096, 1365));

    final clip = testPhoto(
      null,
      const PixelSize(1000, 500),
      PhotoFormat.gif,
      320,
    );
    expect(conversionSize(clip, PhotoFormat.png), clip.size);
    expect(conversionSize(clip, PhotoFormat.webp), const PixelSize(500, 250));
    final short = testPhoto(
      null,
      const PixelSize(1000, 500),
      PhotoFormat.gif,
      9,
    );
    expect(conversionSize(short, PhotoFormat.webp), short.size);
  });

  test('a suggestion keeps the choice but never drops an animation', () {
    Photo photo(PhotoFormat format, [int frames = 1]) =>
        testPhoto(null, _size, format, frames);
    const jpeg = PhotoFormat.jpeg, webp = PhotoFormat.webp;
    expect(suggestedTarget(photo(PhotoFormat.png), webp), webp);
    expect(suggestedTarget(photo(webp), webp), jpeg);
    expect(suggestedTarget(photo(PhotoFormat.gif, 3), jpeg), webp);
    expect(suggestedTarget(photo(webp, 3), jpeg), PhotoFormat.gif);
    // Pages are not an animation.
    expect(suggestedTarget(photo(PhotoFormat.tiff, 3), jpeg), jpeg);
  });

  test('preserves size within bounds, caps the longest side and keeps portrait orientation', () {
    for (final (input, expected) in const [
      (PixelSize(1, 1), PixelSize(1, 1)),
      (PixelSize(4096, 1100), PixelSize(4096, 1100)),
      (PixelSize(6000, 3000), PixelSize(4096, 2048)),
      (PixelSize(1, 12000), PixelSize(1, 4096)),
      (PixelSize(3000, 6000), PixelSize(2048, 4096)),
    ]) {
      expect(
        conversionJob(testPhoto(null, input), PhotoFormat.jpeg)!.size,
        expected,
      );
    }
    final heic = testPhoto(null, _size, PhotoFormat.heif);
    expect(resizeJob(heic, _size).format, PhotoFormat.jpeg);
  });

  test('recovered and replacement photos use the decoded type rather than the filename', () async {
    final repository = TestPhotos()
      ..recovered = () async => testPhoto('wrong.png', _size, PhotoFormat.heif);
    final cubit = ConvertCubit(repository);
    addTearDown(cubit.close);
    await cubit.initialize();
    expect(cubit.state.settings, PhotoFormat.jpeg);
    cubit.selectFormat(PhotoFormat.png);
    repository.next = () async => null;
    await cubit.pick();
    expect(cubit.state.settings, PhotoFormat.png);
    repository.next = () async =>
        testPhoto('wrong.jpg', _size, PhotoFormat.png);
    await cubit.pick();
    cubit.selectFormat(PhotoFormat.png);
    expect(cubit.state.settings, PhotoFormat.jpeg);
    expect(cubit.canRun, isTrue);
    expect(repository.discarded, ['wrong.png']);
  });

  test(
    'cancellation keeps the selected output and a retry records a larger PNG',
    () async {
      final repository = TestPhotos()
        ..next = () async => testPhoto(null, _size, PhotoFormat.heif);
      final cubit = ConvertCubit(repository);
      addTearDown(cubit.close);
      final gate = Completer<SavedPhoto>();
      repository.work = (call) => gate.future;
      await cubit.initialize();
      await cubit.pick();
      cubit.selectFormat(PhotoFormat.png);
      final work = cubit.run();
      cubit.selectFormat(PhotoFormat.jpeg);
      cubit.cancel();
      gate.completeError(PhotoFailure.cancelled);
      await work;
      expect(cubit.state.failure, PhotoFailure.cancelled);
      expect(cubit.state.settings, PhotoFormat.png);
      expect(cubit.state.recent, isEmpty);
      repository.work = (call) async => _png;
      await cubit.run();
      expect(cubit.state.phase, PhotoPhase.done);
      expect(cubit.state.recent.single, _png);
    },
  );

  for (final language in [AppLanguage.ar, AppLanguage.en]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets(
        'convert HEIC to PNG and share in ${language.name} / ${appearance.name}',
        (tester) async {
          final repository = TestPhotos()
            ..next = () async => testPhoto(null, _size, PhotoFormat.heif);
          PhotoJob? job;
          repository.work = (call) async {
            job = call.job;
            return _png;
          };
          final strings = await _open(
            tester,
            repository,
            language: language,
            appearance: appearance,
          );
          expect(
            find.text(strings.inputFormat(strings.heifFormat)),
            findsOneWidget,
          );
          expect(
            find.text(strings.keptDimensions(strings.photoSize(_size))),
            findsOneWidget,
          );
          expect(
            find.textContaining(
              strings.convertJpegInfo(strings.percentValue(92)),
            ),
            findsOneWidget,
          );
          expect(find.byType(ChoiceChip), findsNWidgets(8));
          final preview = find.byType(AppFileCard);
          final selected = tester.widget<AppFileCard>(preview);
          await tapVisible(tester, find.text(strings.pngFormat));
          expect(tester.widget<AppFileCard>(preview), same(selected));
          expect(find.textContaining(strings.convertPngInfo), findsOneWidget);
          await tapVisible(tester, find.text(strings.convertAction));
          expect(job?.format, PhotoFormat.png);
          expect(job?.operation, convertOperation);
          expect(find.byType(BeforeAfterPreview), findsOneWidget);
          expect(find.text(strings.heifFormat), findsOneWidget);
          expect(find.text(strings.pngFormat), findsOneWidget);
          expect(find.text(strings.fileSize(_png.bytes)), findsOneWidget);
          await tapVisible(tester, find.text(strings.shareCopy));
          expect(repository.shared, [_png]);
          await tapVisible(tester, find.text(strings.anotherPhoto));
          expect(find.text(_png.name), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('any output can be chosen and limits are stated before saving', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repository = TestPhotos()
      ..next = () async => testPhoto(null, const PixelSize(6000, 3000));
    final strings = await _open(tester, repository, language: AppLanguage.ar);
    expect(
      find.text(
        strings.limitedDimensions(
          strings.photoSize(const PixelSize(4096, 2048)),
        ),
      ),
      findsOneWidget,
    );
    repository.work = (_) async => throw PhotoFailure.storageFull;
    for (final (name, info) in [
      (strings.gifFormat, strings.convertGifInfo),
      (strings.webpFormat, strings.convertWebpInfo),
      (strings.avifFormat, strings.convertAvifInfo),
      (strings.svgFormat, strings.convertSvgInfo),
      (strings.bmpFormat, strings.convertBmpInfo),
      (strings.tiffFormat, strings.convertTiffInfo),
      (strings.heifFormat, strings.convertHeicInfo(strings.percentValue(92))),
    ]) {
      await tapVisible(tester, find.widgetWithText(ChoiceChip, name));
      expect(find.textContaining(info), findsOneWidget);
    }
    await tapVisible(tester, find.text(strings.convertAction));
    expect(find.text(strings.storageFull), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('animation, pages, drawings and missing HEIC are explained', (
    tester,
  ) async {
    final repository = TestPhotos()
      ..next = () async => testPhoto(null, _size, PhotoFormat.gif, 12, false);
    final strings = await _open(tester, repository);
    expect(find.text(strings.heicUnavailable), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, strings.heifFormat), findsNothing);
    expect(find.text(strings.animationKept(12)), findsOneWidget);
    await tapVisible(tester, find.text(strings.pngFormat));
    expect(find.text(strings.animationLost(12)), findsOneWidget);

    repository.next = () async =>
        testPhoto('scan.tiff', _size, PhotoFormat.tiff, 3);
    await tapVisible(tester, find.text(strings.chooseImageFile));
    expect(repository.picks.last, (fromFiles: true, anyFormat: true));
    expect(find.text(strings.pagesLost(3)), findsOneWidget);
    expect(find.text(strings.heicUnavailable), findsNothing);

    repository.next = () async =>
        testPhoto('icon.svg', const PixelSize(24, 24), PhotoFormat.svg);
    await tapVisible(tester, find.text(strings.chooseImageFile));
    expect(
      find.text(
        strings.drawingDimensions(
          strings.photoSize(const PixelSize(1024, 1024)),
        ),
      ),
      findsOneWidget,
    );

    repository.next = () async => throw PhotoFailure.unsupported;
    await tapVisible(tester, find.text(strings.chooseImageFile));
    expect(find.text(strings.convertUnsupported), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
