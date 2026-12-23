import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/text/domain/sort_key.dart';
import 'package:toolix/features/text/domain/sorted_lines.dart';
import 'package:toolix/features/text/presentation/sort_cubit.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'utility_screens_test.dart' show watchClipboard;
import 'widget_test.dart' show launch, tapVisible;

/// Sorts the lines from the last to the first, so nothing is in place already.
List<String> _sorted(
  List<String> lines, {
  LineOrder order = LineOrder.letters,
  bool reverse = false,
}) => SortedLines.of(
  lines.reversed.join('\n'),
  order: order,
  reverse: reverse,
).text.split('\n');

void main() {
  test('letters follow the alphabet, as ICU sorts them', () {
    // Made with Intl.Collator('ar') and ('en') and numeric order.
    for (final list in [
      ['ابن', 'أحمد', 'إيمان', 'بيت', 'تمر', 'ثوب', 'سؤال', 'سبب', 'سماء'],
      ['ملف 9', 'ملف 10'],
      ['مئة', 'مدرسة', 'مدرسي', 'هدى', 'ورد', 'ياسمين'],
      ['apple', 'Éclair', 'eclipse', 'file 9', 'file 10', 'naïve', 'name'],
      ['straße', 'strasse 2', 'Über', 'ultra', 'zebra', 'Zoë', 'zone'],
    ]) {
      expect(_sorted(list), list);
      expect(_sorted(list, reverse: true), list.reversed);
    }
  });

  test('Arabic spellings of a letter stand together', () {
    for (final (a, b) in [
      ('أحمد', 'احمد'),
      ('مَدرسة', 'مدرست'),
      ('على', 'علي'),
      ('کتاب', 'كتاب'),
      ('كتـــاب', 'كتاب'),
      ('می\u200cروم', 'ميروم'),
      ('آدم', 'أادم'),
    ]) {
      expect(sortKey(a), sortKey(b), reason: '$a $b');
    }
    expect(_sorted(['آدم', 'أب', 'باب', 'پدر', 'تين', 'گل', 'لون']), [
      'آدم',
      'أب',
      'باب',
      'پدر',
      'تين',
      'گل',
      'لون',
    ]);
  });

  test('spaces, signs, numbers, Latin and Arabic come in this order', () {
    const list = ['a b', 'a-b', 'a1', 'a٢', 'a۱۰', 'ab', 'яма', 'اب', '日本'];
    expect(_sorted(list), list);
    expect(_sorted(['#1', '1', 'z', 'ي']), ['#1', '1', 'z', 'ي']);
  });

  test('plain comes before accented and lower before upper case', () {
    const list = ['resume', 'Resume', 'résumé', 'Résumé'];
    expect(_sorted(list), list);
    expect(_sorted(['b', 'a', 'A', 'a', 'B']), ['a', 'a', 'A', 'b', 'B']);
  });

  test('sorts by the first number in a line', () {
    const list = [
      '-10',
      'x −2.5',
      '0',
      '.5',
      'v٢٫٢٥',
      '2.5',
      'tea 3 kg 1',
      '10',
      '1,500 SAR',
      '١٬٥٠٠٬٠٠٠',
      '123456789012345678901',
      '123456789012345678902',
    ];
    expect(_sorted(list, order: LineOrder.numbers), list);
    expect(
      _sorted(list, order: LineOrder.numbers, reverse: true),
      list.reversed,
    );
  });

  test('a minus and a comma count only where they belong to a number', () {
    int compare(String a, String b) =>
        LineNumber.find(a)!.compareTo(LineNumber.find(b)!).sign;
    expect(compare('file-5', '5'), 0);
    expect(compare('10-5', '10'), 0);
    expect(compare('\$ -5', '-5'), 0);
    expect(compare('-0', '0'), 0);
    expect(compare('-.5', '-0.5'), 0);
    expect(compare('No.5', '5'), 0);
    expect(compare('...5', '5'), 0);
    expect(compare('1,5', '1.50'), 0);
    expect(compare('1,500', '1500'), 0);
    expect(compare('007', '7'), 0);
    expect(compare('1234,567', '1234.567'), 0);
    expect(LineNumber.find('none'), isNull);
  });

  test('lines without a number come last and equal ones keep their order', () {
    const text = 'b\n2 b\na\n1\n2 a';
    expect(
      SortedLines.of(text, order: LineOrder.numbers).text,
      '1\n2 b\n2 a\nb\na',
    );
    expect(
      SortedLines.of(text, order: LineOrder.numbers, reverse: true).text,
      '2 b\n2 a\n1\nb\na',
    );
    // Enough lines for a sort that is not stable to swap some.
    final same = [for (var i = 0; i < 200; i++) '${i % 2} #$i'];
    expect(
      SortedLines.of(same.join('\n'), order: LineOrder.numbers).text,
      [
        for (var i = 0; i < 200; i += 2) same[i],
        for (var i = 1; i < 200; i += 2) same[i],
      ].join('\n'),
    );
  });

  test('length counts what a reader sees', () {
    const list = ['🙂', 'مَد', 'abc', 'four'];
    expect(_sorted(list, order: LineOrder.length), list);
    expect(
      _sorted(list, order: LineOrder.length, reverse: true),
      list.reversed,
    );
  });

  test('lines stay as written and blank ones are left out', () {
    expect(
      SortedLines.of('  b \r\n\r\n\u200fa\n \n'),
      const SortedLines(text: '\u200fa\n  b ', lines: 2, blank: 3),
    );
    for (final empty in ['', '\n \n', '\u200f']) {
      expect(SortedLines.of(empty), const SortedLines());
    }
  });

  testWidgets('long texts are sorted once typing rests', (tester) async {
    final cubit = SortCubit();
    final long = 'b\na\n' * (SortCubit.instant ~/ 4 + 1);
    cubit.edit('b\na');
    expect(cubit.state.result.text, 'a\nb');
    cubit.edit(long);
    expect(cubit.state.input, long);
    expect(cubit.state.result.lines, 2);
    await tester.pump(SortCubit.rest);
    expect(cubit.state.result.lines, 10002);
    // A changed order does not wait, and a cleared field stays empty.
    cubit
      ..edit('$long\nc')
      ..setReverse(true);
    expect(cubit.state.result.text, startsWith('c\nb'));
    cubit
      ..edit(long)
      ..edit('');
    await tester.pump(const Duration(seconds: 1));
    expect(cubit.state, const SortState(reverse: true));
    cubit.edit(long);
    await cubit.close();
    await tester.pump(const Duration(seconds: 1));
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets('sorts lines in ${language.name} / ${appearance.name}', (
        tester,
      ) async {
        final s = lookupAppLocalizations(Locale(language.name));
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await launch(
          tester,
          initial: Preferences(language: language, appearance: appearance),
        );
        final copied = watchClipboard(tester);
        await tapVisible(tester, find.text(s.categoryText));
        await tapVisible(tester, find.text(s.sortTool));
        expect(find.text(s.base64Copy), findsNothing);
        await tester.enterText(
          find.byType(TextField),
          'موز 3\n\nتفاح 20\nبرتقال 1',
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).textDirection,
          TextDirection.rtl,
        );
        expect(
          find.text('${s.sortCount(3)} · ${s.linesBlankRemoved(1)}'),
          findsOneWidget,
        );
        for (final tap in [
          s.sortLettersReverse,
          s.sortNumbers,
          s.sortNumbersReverse,
          s.sortLength,
        ]) {
          await tapVisible(tester, find.text(s.base64Copy));
          await tapVisible(tester, find.text(tap));
        }
        expect(find.text(s.sortLengthReverse), findsOneWidget);
        await tapVisible(tester, find.text(s.base64Copy));
        expect(copied, [
          'برتقال 1\nتفاح 20\nموز 3',
          'موز 3\nتفاح 20\nبرتقال 1',
          'تفاح 20\nموز 3\nبرتقال 1',
          'برتقال 1\nموز 3\nتفاح 20',
          'موز 3\nتفاح 20\nبرتقال 1',
        ]);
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
    await tapVisible(tester, find.text('Text sorter'));
    await tester.enterText(find.byType(TextField), 'b\na\n' * 1000);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Copy result'));
    expect(find.textContaining('Lines: 2,000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
