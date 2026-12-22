import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/features/image_background/domain/background.dart';
import 'package:toolix/features/images/data/foreground.dart';
import 'package:toolix/features/images/data/raster.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

void main() {
  test('cutout always requests a bounded PNG and never enlarges', () {
    final job = backgroundJob(
      testPhoto(null, const PixelSize(6000, 3000), PhotoFormat.heif),
    );
    expect(job.size, const PixelSize(2560, 1280));
    expect(job.format, PhotoFormat.png);
    expect(job.removeBackground, isTrue);
    expect(
      backgroundJob(testPhoto(null, const PixelSize(20, 40))).size,
      const PixelSize(20, 40),
    );
  });

  test('model normalization uses RGB planes and rejects flat predictions', () {
    final bytes = Uint8List(modelEdge * modelEdge * 4);
    bytes.setAll(0, [200, 100, 0, 255]);
    final input = modelInput(bytes);
    expect(input.first, closeTo((1 - .485) / .229, .0001));
    expect(input[modelEdge * modelEdge], closeTo((.5 - .456) / .224, .0001));
    expect(input[modelEdge * modelEdge * 2], closeTo(-.406 / .225, .0001));
    expect(
      () => normalizeMask(Float32List(modelEdge * modelEdge)),
      throwsA(PhotoFailure.noSubject),
    );
  });

  test('a solid color cannot be separated into subject and background', () {
    final rgba = Uint8List(modelEdge * modelEdge * 4);
    for (var i = 0; i < rgba.length; i += 4) {
      rgba[i] = 128;
      rgba[i + 3] = 255;
    }
    expect(() => modelInput(rgba), throwsA(PhotoFailure.noSubject));
  });

  test('removed RGB is cleared, soft edges multiply existing alpha', () {
    final mask = Float32List(modelEdge * modelEdge);
    for (var i = 0; i < mask.length; i++) {
      mask[i] = i % modelEdge < modelEdge ~/ 2 ? 0 : 1;
    }
    final bytes = Uint8List.fromList([
      20,
      40,
      80,
      255,
      1,
      2,
      3,
      100,
      4,
      5,
      6,
      180,
    ]);
    applyMask(
      Raster(const PixelSize(3, 1), [(rgba: bytes, duration: Duration.zero)]),
      mask,
    );
    expect(bytes, [0, 0, 0, 0, 1, 2, 3, 50, 4, 5, 6, 180]);
  });

  for (final lang in [AppLanguage.ar, AppLanguage.en]) {
    for (final theme in [Appearance.light, Appearance.dark]) {
      testWidgets(
        'background removal in ${lang.name} ${theme.name}, retry and share',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 780));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final repo = TestPhotos();
          final calls = <PhotoJob>[];
          const copy = (
            name: 'cutout.png',
            path: '/documents/cutout.png',
            bytes: 1000,
          );
          repo.work = (call) async {
            calls.add(call.job);
            if (calls.length == 1) throw PhotoFailure.noSubject;
            return copy;
          };
          await launch(
            tester,
            photos: repo,
            initial: Preferences(language: lang, appearance: theme),
          );
          final s = lookupAppLocalizations(Locale(lang.name));
          await tapVisible(tester, find.text(s.categoryImages));
          await tapVisible(tester, find.text(s.toolBackground));
          await tapVisible(tester, find.text(s.choosePhoto));
          expect(find.text(s.backgroundHelp), findsOneWidget);
          await tapVisible(tester, find.text(s.backgroundAction));
          expect(find.text(s.noSubject), findsOneWidget);
          await tapVisible(tester, find.text(s.backgroundAction));
          expect(find.text(s.backgroundResult), findsOneWidget);
          expect(calls.last.operation, backgroundOperation);
          expect(calls.last.removeBackground, isTrue);
          await tapVisible(tester, find.text(s.shareCopy));
          expect(repo.shared, [copy]);
        },
      );
    }
  }
}
