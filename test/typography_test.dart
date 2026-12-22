import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/core/design/design.dart';

List<TextStyle?> _styles(TextTheme type) => [
  type.displayLarge,
  type.displayMedium,
  type.displaySmall,
  type.headlineLarge,
  type.headlineMedium,
  type.headlineSmall,
  type.titleLarge,
  type.titleMedium,
  type.titleSmall,
  type.bodyLarge,
  type.bodyMedium,
  type.bodySmall,
  type.labelLarge,
  type.labelMedium,
  type.labelSmall,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every text style uses a bundled Tajawal weight', () async {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    final family = manifest.cast<Map<String, dynamic>>().singleWhere(
      (entry) => entry['family'] == AppTypography.family,
    );
    final weights = <int>{};
    for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
      weights.add(font['weight'] as int);
      expect(
        (await rootBundle.load(font['asset'] as String)).lengthInBytes,
        greaterThan(0),
      );
    }
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      // Material merges sizes and weights per script when a theme is used.
      for (final geometry in [
        theme.typography.englishLike,
        theme.typography.tall,
      ]) {
        final type = ThemeData.localize(theme, geometry).textTheme;
        for (final style in _styles(type)) {
          expect(style!.fontFamily, AppTypography.family);
          expect(style.letterSpacing, 0);
          expect(weights, contains(style.fontWeight!.value));
        }
      }
    }
  });

  testWidgets('capital letters sit in the middle of a line', (tester) async {
    final loader = FontLoader('TajawalMetrics')
      ..addFont(rootBundle.load('assets/fonts/tajawal/Tajawal-Regular.ttf'));
    await tester.runAsync(loader.load);
    final painter = TextPainter(
      text: const TextSpan(
        text: 'H',
        style: TextStyle(fontFamily: 'TajawalMetrics', fontSize: 100),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    addTearDown(painter.dispose);
    // Tajawal capitals are 63.3% of the font size.
    final baseline = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    expect(baseline - 63.3 / 2, closeTo(painter.height / 2, 3));
  });

  test('the font license is listed', () async {
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);
    AppTypography.registerLicense();
    final entry = await LicenseRegistry.licenses.firstWhere(
      (entry) => entry.packages.contains(AppTypography.family),
    );
    expect(
      entry.paragraphs.map((paragraph) => paragraph.text).join(),
      contains('SIL Open Font License'),
    );
  });
}
