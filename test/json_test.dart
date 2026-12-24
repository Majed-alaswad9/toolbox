import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/utilities/domain/json_text.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'utility_screens_test.dart' show codeOf, watchClipboard;
import 'widget_test.dart' show launch, tapVisible;

JsonProblem? problemOf(String source) {
  try {
    formatJson(source);
    return null;
  } on JsonProblem catch (problem) {
    return problem;
  }
}

void main() {
  test('formats, minifies and keeps every value as written', () {
    // Decoding and encoding again would change these numbers, drop the first
    // "a" and rewrite the escapes.
    const source =
        '\ufeff { "b":[1.0,1E400,12345678901234567890, {}, [ ] ],\r\n'
        '"a":"\\u0645\\/", "a" : {"مصر":"🙂"},"t":true}\n';
    const minified =
        '{"b":[1.0,1E400,12345678901234567890,{},[]],'
        '"a":"\\u0645\\/","a":{"مصر":"🙂"},"t":true}';
    const formatted = '''
{
  "b": [
    1.0,
    1E400,
    12345678901234567890,
    {},
    []
  ],
  "a": "\\u0645\\/",
  "a": {
    "مصر": "🙂"
  },
  "t": true
}''';
    expect(formatJson(source), minified);
    expect(formatJson(source, indent: '  '), formatted);
    expect(formatJson(formatted), minified);
    expect(formatJson(' \n'), '');
    for (final value in ['1', '-0.5e+3', '"x"', 'null', '[]', '{}']) {
      expect(formatJson(' $value ', indent: '  '), value);
    }
  });

  test('says what is wrong and where', () {
    for (final (source, fault, offset) in [
      ('{"a":1', JsonFault.early, 6),
      ('[', JsonFault.early, 1),
      ('{"a":', JsonFault.early, 5),
      ('[1, ]', JsonFault.trailingComma, 2),
      ('{"a":1,}', JsonFault.trailingComma, 6),
      ('[1 2]', JsonFault.missingComma, 3),
      ('{"a":1 "b":2}', JsonFault.missingComma, 7),
      ('{"a" 1}', JsonFault.missingColon, 5),
      ('{a:1}', JsonFault.quotes, 1),
      ("{'a':1}", JsonFault.quotes, 1),
      ('{“a”:1}', JsonFault.quotes, 1),
      ('[True]', JsonFault.quotes, 1),
      ('[مصر]', JsonFault.quotes, 1),
      ('["a]', JsonFault.text, 1),
      ('["a\nb"]', JsonFault.text, 3),
      (r'["C:\new\dir"]', JsonFault.escape, 8),
      (r'["\u12"]', JsonFault.escape, 2),
      ('[01]', JsonFault.number, 1),
      ('[+1]', JsonFault.number, 1),
      ('[1.]', JsonFault.number, 1),
      ('[.5]', JsonFault.number, 1),
      ('[-]', JsonFault.number, 1),
      ('[1] // no', JsonFault.comment, 4),
      ('[1}', JsonFault.bracket, 2),
      ('{"a":]', JsonFault.bracket, 5),
      ('{"a":}', JsonFault.sign, 5),
      ('{}{}', JsonFault.extra, 2),
      ('[,1]', JsonFault.sign, 1),
      (']', JsonFault.sign, 0),
      ('\u200f{}', JsonFault.sign, 0),
      ('${'[' * 201}${']' * 201}', JsonFault.deep, 200),
    ]) {
      expect(problemOf(source), JsonProblem(fault, offset), reason: source);
    }
    expect(problemOf('[' * 200 + ']' * 200), isNull);
  });

  test('places count as editors do', () {
    const source = '{\r\n  "🙂é": x}';
    expect(problemOf(source)!.place(source), (line: 2, column: 9));
    expect(problemOf('x')!.place('x'), (line: 1, column: 1));
  });

  test('agrees with the Dart decoder on changed texts', () {
    const base =
        '{"a":[1,-2.5e3,"x\\n\\u00e9",null,true],"b":{"c":[],"d":{}},"e":""}';
    const signs = '{}[]:,"\\ \n0123456789.-+eEutrfalsn/x\'';
    final random = Random(7);
    var valid = 0;
    for (var i = 0; i < 40000; i++) {
      final codes = base.split('');
      for (var n = random.nextInt(3); n >= 0; n--) {
        final at = random.nextInt(codes.length);
        switch (random.nextInt(3)) {
          case 0:
            codes.removeAt(at);
          case 1:
            codes[at] = signs[random.nextInt(signs.length)];
          default:
            codes.insert(at, signs[random.nextInt(signs.length)]);
        }
      }
      final source = codes.join();
      Object? expected;
      var accepted = true;
      try {
        expected = jsonDecode(source);
      } on FormatException {
        accepted = false;
      }
      expect(problemOf(source) == null, accepted, reason: source);
      if (accepted) {
        valid++;
        expect(jsonDecode(formatJson(source)), expected);
        expect(jsonDecode(formatJson(source, indent: '  ')), expected);
      }
    }
    expect(valid, greaterThan(1000));
  });

  test('a megabyte takes little time', () {
    final source = jsonEncode([
      for (var i = 0; i < 12000; i++)
        {
          'id': i,
          'name': 'Name of item $i',
          'tags': ['a', 'ب'],
          'ok': true,
        },
    ]);
    final watch = Stopwatch()..start();
    formatJson(source, indent: '  ');
    debugPrint('JSON ${source.length} in ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
  });

  testWidgets('a problem far down scrolls into view', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await launch(tester);
    await tapVisible(tester, find.text('Utilities'));
    await tapVisible(tester, find.text('JSON viewer & formatter'));
    final lines = [for (var i = 0; i < 80; i++) '"n$i": $i,'];
    final source = '{\n${lines.join('\n')}\n"x" 1,\n${lines.join('\n')}}';
    await tester.enterText(find.byType(TextField), source);
    await tester.pumpAndSettle();
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    bool shown() {
      final box = field.renderEditable;
      final caret = box.getLocalRectForCaret(
        TextPosition(offset: source.indexOf('1,\n"n0"', 700)),
      );
      return caret.top >= 0 && caret.bottom <= box.size.height;
    }

    // With the keyboard open at the end, and after leaving the field.
    expect(shown(), isFalse);
    await tapVisible(tester, find.text('Show the error'));
    expect(shown(), isTrue);
    field.widget.controller.selection = const TextSelection.collapsed(
      offset: 0,
    );
    field.bringIntoView(const TextPosition(offset: 0));
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(shown(), isFalse);
    await tapVisible(tester, find.text('Show the error'));
    expect(shown(), isTrue);
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets('formats and checks in ${language.name} / '
          '${appearance.name}', (tester) async {
        final s = lookupAppLocalizations(Locale(language.name));
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await launch(
          tester,
          initial: Preferences(language: language, appearance: appearance),
        );
        final copied = watchClipboard(tester);
        await tapVisible(tester, find.text(s.categoryUtilities));
        await tapVisible(tester, find.text(s.jsonTool));
        TextField field() => tester.widget(find.byType(TextField));
        expect(field().smartQuotesType, SmartQuotesType.disabled);
        expect(field().textDirection, TextDirection.ltr);

        await tester.enterText(find.byType(TextField), '{"a":[1,2]}');
        await tester.pumpAndSettle();
        expect(find.text(s.jsonValid), findsOneWidget);
        expect(codeOf(tester), '{\n  "a": [\n    1,\n    2\n  ]\n}');
        await tapVisible(tester, find.text(s.jsonFour));
        expect(codeOf(tester), startsWith('{\n    "a"'));
        await tapVisible(tester, find.text(s.jsonMinify));
        expect(codeOf(tester), '{"a":[1,2]}');
        await tapVisible(tester, find.text(s.base64Copy));
        expect(copied, ['{"a":[1,2]}']);

        await tester.enterText(find.byType(TextField), '{"a":1,\n"b":2,}');
        await tester.pumpAndSettle();
        expect(find.text(s.jsonValid), findsNothing);
        expect(
          find.text(s.jsonProblem(2, 6, s.jsonTrailingComma)),
          findsOneWidget,
        );
        await tapVisible(tester, find.text(s.jsonShow));
        final selection = field().controller!.selection;
        expect(selection.textInside(field().controller!.text), ',');
        expect(field().focusNode!.hasFocus, isTrue);

        // A whole emoji, not half of its code.
        await tester.enterText(find.byType(TextField), '[🙂]');
        await tester.pumpAndSettle();
        await tapVisible(tester, find.text(s.jsonShow));
        expect(field().controller!.selection.textInside('[🙂]'), '🙂');
        expect(tester.takeException(), isNull);
      });
    }
  }
}
