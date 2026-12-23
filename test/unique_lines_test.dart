import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/text/domain/unique_lines.dart';
import 'package:toolix/features/text/presentation/lines_cubit.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'utility_screens_test.dart' show watchClipboard;
import 'widget_test.dart' show launch, tapVisible;

void main() {
  test('keeps the first of the same lines in its place', () {
    expect(
      UniqueLines.of('b\na\nb\nc\na\nb'),
      const UniqueLines(text: 'b\na\nc', kept: 3, repeated: 3),
    );
    expect(
      UniqueLines.of('تفاح\nموز\nتفاح'),
      const UniqueLines(text: 'تفاح\nموز', kept: 2, repeated: 1),
    );
    expect(UniqueLines.of('a\nab').repeated, 0);
    expect(UniqueLines.of('one'), const UniqueLines(text: 'one', kept: 1));
  });

  test('reads every kind of line break', () {
    for (final end in ['\n', '\r\n', '\r', '\u2028', '\u2029', '\u0085']) {
      expect(
        UniqueLines.of('a${end}b${end}a'),
        const UniqueLines(text: 'a\nb', kept: 2, repeated: 1),
        reason: end.codeUnits.toString(),
      );
    }
  });

  test('spaces at the ends count only if asked, and stay as written', () {
    const text = '  a b \na b\t\n\u00a0a b\na  b';
    expect(
      UniqueLines.of(text),
      const UniqueLines(text: '  a b \na  b', kept: 2, repeated: 2),
    );
    expect(
      UniqueLines.of(text, const LineRules(ignoreEdges: false)),
      const UniqueLines(text: text, kept: 4),
    );
  });

  test('upper and lower case differ unless ignored', () {
    const text = 'Été\nÉTÉ\nété';
    expect(UniqueLines.of(text).repeated, 0);
    expect(
      UniqueLines.of(text, const LineRules(ignoreCase: true)),
      const UniqueLines(text: 'Été', kept: 1, repeated: 2),
    );
  });

  test('signs that cannot be seen never make a difference', () {
    const text = '\u200fمرحبا\nمرحبا\u200e\n\ufeffمرحبا \u200f';
    for (final edges in [true, false]) {
      final result = UniqueLines.of(
        text.replaceAll(' ', ''),
        LineRules(ignoreEdges: edges),
      );
      expect(
        result,
        const UniqueLines(text: '\u200fمرحبا', kept: 1, repeated: 2),
      );
    }
    // A space before a hidden mark is still at the end.
    expect(UniqueLines.of(text).repeated, 2);
    // Joiners change how a word looks, and so do vowel marks.
    expect(UniqueLines.of('می\u200cروم\nمیروم').repeated, 0);
    expect(UniqueLines.of('عَلم\nعلم').repeated, 0);
  });

  test('blank lines stay unless removed, and never count as repeated', () {
    const text = 'a\n\n \nb\n\na\n';
    expect(
      UniqueLines.of(text),
      const UniqueLines(text: 'a\n\n \nb\n\n', kept: 6, repeated: 1),
    );
    expect(
      UniqueLines.of(text, const LineRules(dropBlank: true)),
      const UniqueLines(text: 'a\nb', kept: 2, repeated: 1, blank: 4),
    );
    for (final empty in ['', '\n\n', ' \n\u200f\n']) {
      expect(UniqueLines.of(empty), const UniqueLines());
      expect(
        UniqueLines.of(empty, const LineRules(dropBlank: true)),
        const UniqueLines(),
      );
    }
  });

  test('a long list keeps every different line', () {
    final text = [for (var i = 0; i < 100000; i++) 'line ${i % 40000}'];
    final result = UniqueLines.of(text.join('\n'));
    expect((result.kept, result.repeated), (40000, 60000));
    expect(result.text, text.take(40000).join('\n'));
  });

  test('a changed rule reads the same text again', () {
    final cubit = LinesCubit()..edit('A\na\n');
    expect(cubit.state.result.repeated, 0);
    cubit.setRules(cubit.state.rules.copyWith(ignoreCase: true));
    expect(cubit.state.result.text, 'A\n');
    cubit.setRules(cubit.state.rules.copyWith(dropBlank: true));
    expect(cubit.state.result.text, 'A');
    cubit.edit('');
    expect(cubit.state.result, const UniqueLines());
    expect(
      cubit.state.rules,
      const LineRules(ignoreCase: true, dropBlank: true),
    );
    return cubit.close();
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets('removes repeated lines in ${language.name} / '
          '${appearance.name}', (tester) async {
        final s = lookupAppLocalizations(Locale(language.name));
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await launch(
          tester,
          initial: Preferences(language: language, appearance: appearance),
        );
        final copied = watchClipboard(tester);
        await tapVisible(tester, find.text(s.categoryText));
        await tapVisible(tester, find.text(s.toolLines));
        expect(find.text(s.base64Copy), findsNothing);
        Future<void> type(String text) async {
          await tester.enterText(find.byType(TextField), text);
          await tester.pumpAndSettle();
        }

        TextField field() => tester.widget(find.byType(TextField));
        await type('Tea\n\ntea\nTea ');
        expect(field().textDirection, TextDirection.ltr);
        expect(find.text(s.linesResult), findsOneWidget);
        expect(
          find.text('${s.linesRepeated(1)} · ${s.linesKept(3)}'),
          findsOneWidget,
        );
        await tapVisible(tester, find.text(s.linesCase));
        await tapVisible(tester, find.text(s.linesBlank));
        expect(
          find.text(
            '${s.linesRepeated(2)} · ${s.linesBlankRemoved(1)} · '
            '${s.linesKept(1)}',
          ),
          findsOneWidget,
        );
        await tapVisible(tester, find.text(s.base64Copy));
        expect(copied, ['Tea']);
        expect(find.text(s.base64Copied), findsOneWidget);

        await tapVisible(tester, find.text(s.linesEdges));
        await type('شاي\nشاي ');
        expect(field().textDirection, TextDirection.rtl);
        expect(find.text(s.linesNone), findsOneWidget);
        expect(find.text(s.linesKept(2)), findsOneWidget);
        await tapVisible(tester, find.text(s.clear));
        expect(find.text(s.base64Copy), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('fits a small screen with large text', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await launch(tester);
    await tapVisible(tester, find.text('Text'));
    await tapVisible(tester, find.text('Duplicate lines'));
    await tester.enterText(find.byType(TextField), 'a\n' * 2000);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Copy result'));
    expect(find.textContaining('Duplicates removed: 1,999'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
