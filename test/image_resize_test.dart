import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/image_resize/domain/resize.dart';
import 'package:toolix/features/image_resize/presentation/resize_cubit.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/images/presentation/photo_tool_cubit.dart';
import 'package:toolix/features/images/presentation/photo_tool_view.dart';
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
  await tapVisible(tester, find.text(strings.categoryImages));
  await tapVisible(tester, find.text(strings.toolResize));
  await tapVisible(tester, find.text(strings.choosePhoto));
  return strings;
}

void main() {
  group('sizes', () {
    const photo = PixelSize(4000, 3000);

    test('derive the other side and keep the typed value exact', () {
      expect(
        targetFrom(photo, SizeField.width, '1000').size,
        const PixelSize(1000, 750),
      );
      expect(
        targetFrom(photo, SizeField.height, '1001').size,
        const PixelSize(1335, 1001),
      );
      expect(targetFrom(photo, SizeField.width, '4000').size, photo);
    });

    test('reject empty, zero, enlarged and malformed values', () {
      for (final text in ['', '0', '4001', 'x']) {
        expect(
          targetFrom(photo, SizeField.width, text),
          const ResizeTarget.invalid(SizeField.width),
        );
      }
      expect(
        targetFrom(photo, SizeField.height, '3001').invalid,
        SizeField.height,
      );
    });

    test('never exceed the limit or collapse to zero', () {
      for (final source in const [
        PixelSize(8001, 6000),
        PixelSize(6000, 8001),
        PixelSize(20000, 100),
        PixelSize(1, 9000),
        PixelSize(3, 2),
      ]) {
        final limit = largestCopy(source);
        for (final (field, most) in [
          (SizeField.width, limit.width),
          (SizeField.height, limit.height),
        ]) {
          for (final value in {1, most}) {
            final size = targetFrom(source, field, '$value').size!;
            expect(size.longest, lessThanOrEqualTo(resizeLimit));
            expect(size.width, inInclusiveRange(1, source.width));
            expect(size.height, inInclusiveRange(1, source.height));
          }
        }
        expect(defaultTarget(source).size!.longest, inInclusiveRange(1, 4096));
      }
      expect(presetSize(const PixelSize(8064, 6048), 75), isNull);
      expect(
        presetSize(const PixelSize(8064, 6048), 50),
        const PixelSize(4032, 3024),
      );
    });
  });

  test('Cubit starts at half size and only runs a usable size', () async {
    final repository = TestPhotos();
    final cubit = ResizeCubit(repository);
    addTearDown(cubit.close);
    await cubit.initialize();
    expect(cubit.canRun, isFalse);
    await cubit.pick();
    expect(cubit.state.settings.size, const PixelSize(2000, 1500));
    cubit.enter(SizeField.width, '');
    expect(cubit.canRun, isFalse);
    var runs = 0;
    PhotoJob? job;
    repository.work = (call) async {
      runs++;
      job = call.job;
      return testCopy;
    };
    await cubit.run();
    expect(runs, 0);
    cubit.enter(SizeField.height, '300');
    await cubit.run();
    expect(
      job,
      const PhotoJob(
        operation: resizeOperation,
        size: PixelSize(400, 300),
        format: PhotoFormat.png,
        quality: 92,
      ),
    );
    expect(cubit.state.phase, PhotoPhase.done);
    cubit.clear();
    repository.next = () async => testPhoto('b.png', const PixelSize(100, 80));
    await cubit.pick();
    expect(cubit.state.settings.size, const PixelSize(50, 40));
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets('resize a photo in ${language.name} / ${appearance.name}', (
        tester,
      ) async {
        final repository = TestPhotos();
        PixelSize? size;
        repository.work = (call) async {
          size = call.job.size;
          return testCopy;
        };
        final strings = await open(
          tester,
          repository,
          language: language,
          appearance: appearance,
        );
        String text(int index) => tester
            .widget<TextField>(find.byType(TextField).at(index))
            .controller!
            .text;
        expect(
          find.textContaining(strings.photoSize(const PixelSize(4000, 3000))),
          findsOneWidget,
        );
        expect((text(0), text(1)), ('2000', '1500'));

        await tapVisible(tester, find.text(strings.percentValue(25)));
        expect((text(0), text(1)), ('1000', '750'));
        // Arabic digits are accepted and the height follows.
        await tester.enterText(find.byType(TextField).first, '٨٠٠');
        await tester.pumpAndSettle();
        expect((text(0), text(1)), ('800', '600'));
        expect(tester.takeException(), isNull);

        await tapVisible(tester, find.text(strings.resizeAction));
        expect(size, const PixelSize(800, 600));
        expect(find.text(strings.savedInApp), findsOneWidget);
        expect(
          find.text(strings.photoSize(const PixelSize(800, 600))),
          findsOneWidget,
        );
        expect(find.byType(BeforeAfterPreview), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('an unusable size is explained and blocks the action', (
    tester,
  ) async {
    final strings = await open(tester, TestPhotos());
    final fields = find.byType(TextField);
    AppButton action() => tester.widget(
      find.ancestor(
        of: find.text(strings.resizeAction),
        matching: find.byType(AppButton),
      ),
    );
    await tester.enterText(fields.last, '3001');
    await tester.pumpAndSettle();
    expect(find.text(strings.sizeRange(3000)), findsOneWidget);
    expect(tester.widget<TextField>(fields.first).controller!.text, isEmpty);
    expect(action().onPressed, isNull);
    await tester.enterText(fields.last, '1500');
    await tester.pumpAndSettle();
    expect(find.text(strings.sizeRange(3000)), findsNothing);
    expect(tester.widget<TextField>(fields.first).controller!.text, '2000');
    expect(action().onPressed, isNotNull);
  });

  testWidgets('entering a size field selects its number for replacement', (
    tester,
  ) async {
    await open(tester, TestPhotos(), language: AppLanguage.ar);
    final field = find.byType(TextField).first;
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getRect(field).centerLeft + const Offset(20, 0));
    await tester.pumpAndSettle();
    final controller = tester.widget<TextField>(field).controller!;
    expect(controller.selection.textInside(controller.text), '2000');
  });

  testWidgets('layout holds with enlarged text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final strings = await open(tester, TestPhotos(), language: AppLanguage.ar);
    await tester.enterText(find.byType(TextField).first, '0');
    await tester.pumpAndSettle();
    expect(find.text(strings.sizeRange(4000)), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '10');
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text(strings.resizeAction));
    expect(find.text(strings.savedInApp), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
