import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/utilities/domain/base64_text.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'utility_screens_test.dart' show codeOf, watchClipboard;
import 'widget_test.dart' show launch, tapVisible;

/// Written by Python's base64 module.
const _arabic = 'مرحبًا بالعالم 🙂';
const _arabicCode = '2YXYsdit2KjZi9inINio2KfZhNi52KfZhNmFIPCfmYI=';

void main() {
  test('the examples of RFC 4648 and Arabic go both ways', () {
    for (final (text, code) in [
      ('', ''),
      ('f', 'Zg=='),
      ('fo', 'Zm8='),
      ('foo', 'Zm9v'),
      ('foob', 'Zm9vYg=='),
      ('fooba', 'Zm9vYmE='),
      ('foobar', 'Zm9vYmFy'),
      (_arabic, _arabicCode),
    ]) {
      expect(encodeBase64(text), code);
      expect(decodeBase64(code), text);
    }
  });

  test('the alphabet for links has no signs that links escape', () {
    const text = '???>>>~~';
    expect(encodeBase64(text), 'Pz8/Pj4+fn4=');
    expect(encodeBase64(text, url: true), 'Pz8_Pj4-fn4');
    expect(decodeBase64('Pz8_Pj4-fn4'), text);
  });

  test('codes are read as people copy them', () {
    for (final code in [
      ' Zm9v\r\nYmFy\n',
      '\u200fZm9vYmFy\u200e',
      'data:text/plain;charset=utf-8;base64,Zm9vYmFy',
      'DATA:;base64, Zm9vYmFy',
    ]) {
      expect(decodeBase64(code), 'foobar', reason: code);
    }
    expect(decodeBase64('Zg'), 'f');
    expect(decodeBase64('Zg='), 'f');
  });

  test('says why a code cannot be read', () {
    for (final (code, failure) in [
      ('Zm9v!', Base64Failure.character),
      ('مرحبا', Base64Failure.character),
      ('Zm9vY', Base64Failure.damaged),
      ('Zg==Zg==', Base64Failure.damaged),
      ('Zm9v===', Base64Failure.damaged),
      // Bits after the last byte.
      ('Zh==', Base64Failure.damaged),
      // Arabic in Windows-1256, a PNG and text in UTF-16.
      ('49HNyMc=', Base64Failure.notText),
      ('iVBORw0KGgoAAAANSUhEUg==', Base64Failure.notText),
      ('aABpAA==', Base64Failure.notText),
    ]) {
      expect(() => decodeBase64(code), throwsA(failure), reason: code);
    }
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets('encodes and decodes in ${language.name} / '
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
        await tapVisible(tester, find.text(s.base64Tool));
        expect(find.text(s.base64Copy), findsNothing);

        TextField field() => tester.widget(find.byType(TextField));
        await tester.enterText(find.byType(TextField), _arabic);
        await tester.pumpAndSettle();
        expect(codeOf(tester), _arabicCode);
        expect(field().textDirection, TextDirection.rtl);
        await tapVisible(tester, find.text(s.base64Copy));
        expect(copied, [_arabicCode]);
        expect(find.text(s.base64Copied), findsOneWidget);

        await tapVisible(tester, find.text(s.base64ThenDecode));
        expect(field().controller!.text, _arabicCode);
        expect(field().textDirection, TextDirection.ltr);
        expect(find.text(_arabic), findsOneWidget);
        expect(find.text(s.base64Url), findsNothing);

        await tester.enterText(find.byType(TextField), 'Zm9v!');
        await tester.pumpAndSettle();
        expect(find.text(s.base64Character), findsOneWidget);
        expect(find.text(s.base64Copy), findsNothing);
        await tester.enterText(find.byType(TextField), 'Pz8_Pj4-fn4');
        await tester.pumpAndSettle();
        expect(find.text('???>>>~~'), findsOneWidget);

        await tapVisible(tester, find.text(s.base64ThenEncode));
        await tapVisible(tester, find.text(s.base64Url));
        expect(codeOf(tester), 'Pz8_Pj4-fn4');
        await tapVisible(tester, find.text(s.clear));
        expect(find.text(s.base64Copy), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a long result is shortened on screen only', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await launch(tester);
    final copied = watchClipboard(tester);
    await tapVisible(tester, find.text('Utilities'));
    await tapVisible(tester, find.text('Base64'));
    await tester.enterText(find.byType(TextField), 'foo' * 1000);
    await tester.pumpAndSettle();
    expect(codeOf(tester).length, 2001);
    await tapVisible(tester, find.text('Copy result'));
    expect(copied, ['Zm9v' * 1000]);
    expect(find.byType(AppCard), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
