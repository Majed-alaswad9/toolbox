import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/text/domain/text_counts.dart';
import 'package:toolix/features/text/presentation/counter_cubit.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'widget_test.dart' show launch, tapVisible;

void main() {
  test('words in several scripts', () {
    for (final (text, words) in [
      ('', 0),
      ('  \n\t ', 0),
      ('Hello world', 2),
      ('  Hello   world \n again ', 3),
      ('ذهبَ الولدُ إلى المدرسةِ، ثم عاد.', 6),
      // A mark or an emoji alone is no word.
      ('yes - no', 2),
      ('كتاب ، قلم', 2),
      ('! ... 🙂', 0),
      ('It’s a well-known e-mail: a.b@example.com', 5),
      ('one—two', 2),
      ('3.14 و ٢٠٢٦', 3),
      ('no\u00a0break zero\u200bwidth', 4),
      // The invisible joiner inside a Persian word.
      ('می\u200cخواهم', 1),
      ('(quoted) "words"', 2),
      ('你好 world', 3),
      ('abc你好def', 4),
      ('ひらがな', 4),
      ('안녕하세요 세계', 2),
    ]) {
      expect(TextCounts.of(text).words, words, reason: text);
    }
  });

  test('a character is what a reader sees as one', () {
    for (final (text, all, visible) in [
      ('Hello world', 11, 10),
      ('سلام', 4, 4),
      // Vowel marks belong to their letters.
      ('مُحَمَّد', 4, 4),
      ('e\u0301', 1, 1),
      ('👨‍👩‍👧 🇸🇦', 3, 2),
      ('a\tb', 3, 2),
      ('a\r\nb\n', 2, 2),
      ('\u200fنص\u200e', 2, 2),
    ]) {
      final counts = TextCounts.of(text);
      expect((counts.characters, counts.visible), (all, visible), reason: text);
    }
  });

  test('lines with every kind of break', () {
    for (final (text, lines, filled) in [
      ('', 0, 0),
      ('a', 1, 1),
      ('a\n', 2, 1),
      ('a\nb', 2, 2),
      ('a\r\nb\rc', 3, 3),
      ('a\n\n \nb', 4, 2),
      ('a\u2028b\u2029c', 3, 3),
      ('\n', 2, 0),
    ]) {
      final counts = TextCounts.of(text);
      expect((counts.lines, counts.filled), (lines, filled), reason: '$text|');
    }
  });

  testWidgets('long texts wait until typing rests', (tester) async {
    final cubit = CounterCubit();
    final long = 'word ' * 5000;
    cubit.edit('one two');
    expect(cubit.state.counts.words, 2);
    cubit.edit(long);
    await tester.pump(const Duration(milliseconds: 200));
    cubit.edit('$long more');
    await tester.pump(const Duration(milliseconds: 200));
    expect(cubit.state.counts.words, 2);
    await tester.pump(const Duration(milliseconds: 100));
    expect(cubit.state.counts.words, 5001);
    // Clearing is shown at once, and no older count follows it.
    cubit
      ..edit(long)
      ..edit('');
    expect(cubit.state, const CounterState());
    await tester.pump(const Duration(seconds: 1));
    expect(cubit.state, const CounterState());
    cubit.edit(long);
    await cubit.close();
    await tester.pump(const Duration(seconds: 1));
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets('counts while typing in ${language.name} / '
          '${appearance.name}', (tester) async {
        final s = lookupAppLocalizations(Locale(language.name));
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await launch(
          tester,
          initial: Preferences(language: language, appearance: appearance),
        );
        await tapVisible(tester, find.text(s.categoryText));
        await tapVisible(tester, find.text(s.wordCounter));
        expect(find.text('0'), findsNWidgets(3));

        // An empty clipboard says so.
        String? clipboard;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async =>
              call.method == 'Clipboard.getData' && clipboard != null
              ? {'text': clipboard}
              : null,
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await tapVisible(tester, find.text(s.dlPaste));
        expect(find.text(s.dlPasteEmpty), findsOneWidget);
        clipboard = 'مرحبًا بالعالم\n\nHello';
        await tapVisible(tester, find.text(s.dlPaste));
        expect(find.text('3'), findsNWidgets(2));
        expect(find.text('18'), findsOneWidget);
        expect(find.text(s.countVisible(17)), findsOneWidget);
        expect(find.text(s.countFilled(2)), findsOneWidget);
        TextField field() => tester.widget(find.byType(TextField));
        expect(field().textDirection, TextDirection.rtl);

        await tester.enterText(find.byType(TextField), 'word ' * 300);
        await tester.pump();
        expect(find.text('300'), findsOneWidget);
        expect(find.text('1,500'), findsOneWidget);
        expect(field().textDirection, TextDirection.ltr);
        await tapVisible(tester, find.text(s.clear));
        expect(find.text('0'), findsNWidgets(3));
        expect(field().controller!.text, isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('large text stacks the numbers', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await launch(tester);
    await tapVisible(tester, find.text('Text'));
    await tapVisible(tester, find.text('Word counter'));
    await tester.enterText(find.byType(TextField), 'word ' * 3900);
    await tester.pump();
    expect(find.text('19,500'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Characters')).dy,
      greaterThan(tester.getBottomLeft(find.text('3,900')).dy),
    );
    expect(tester.takeException(), isNull);
  });
}
