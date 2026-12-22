import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/utilities/domain/url_text.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'utility_screens_test.dart' show codeOf, watchClipboard;
import 'widget_test.dart' show launch, tapVisible;

void main() {
  test('a value escapes every sign that builds links', () {
    for (final (text, code) in [
      ('', ''),
      ('a b', 'a%20b'),
      ('50% & more?', '50%25%20%26%20more%3F'),
      ('a/b=c+d#e', 'a%2Fb%3Dc%2Bd%23e'),
      ('مصر', '%D9%85%D8%B5%D8%B1'),
      ('🙂', '%F0%9F%99%82'),
      ('A-z_0.9~', 'A-z_0.9~'),
    ]) {
      expect(encodeUrl(text), code);
      expect(decodeUrl(code), text);
    }
  });

  test('a whole link keeps its build and what is escaped already', () {
    const link = 'https://ar.wikipedia.org/wiki/مصر?a=1&b=x y#top';
    const code =
        'https://ar.wikipedia.org/wiki/%D9%85%D8%B5%D8%B1?a=1&b=x%20y#top';
    expect(encodeUrl(link, link: true), code);
    expect(encodeUrl(code, link: true), code);
    expect(encodeUrl('/100%', link: true), '/100%25');
    expect(decodeUrl(code), link);
  });

  test('decodes mixed links and says why it cannot', () {
    expect(decodeUrl('https://x.com/مصر%20a+b'), 'https://x.com/مصر a+b');
    expect(decodeUrl('a+b%2Bc', plus: true), 'a b+c');
    expect(decodeUrl('%d9%85'), 'م');
    for (final (code, failure) in [
      ('100%', UrlFailure.percent),
      ('a%2', UrlFailure.percent),
      ('%zz', UrlFailure.percent),
      ('%D9', UrlFailure.notText),
      ('%E3%C7', UrlFailure.notText),
    ]) {
      expect(() => decodeUrl(code), throwsA(failure), reason: code);
    }
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets('encodes and decodes links in ${language.name} / '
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
        await tapVisible(tester, find.text(s.urlTool));
        await tester.enterText(find.byType(TextField), 'https://a.b/مصر');
        await tester.pumpAndSettle();
        expect(codeOf(tester), 'https%3A%2F%2Fa.b%2F%D9%85%D8%B5%D8%B1');
        await tapVisible(tester, find.text(s.urlWhole));
        expect(codeOf(tester), 'https://a.b/%D9%85%D8%B5%D8%B1');
        await tapVisible(tester, find.text(s.base64Copy));
        expect(copied, ['https://a.b/%D9%85%D8%B5%D8%B1']);
        await tapVisible(tester, find.text(s.base64ThenDecode));
        expect(find.text('https://a.b/مصر'), findsOneWidget);

        // Each direction has an option of its own.
        expect(find.text(s.urlWhole), findsNothing);
        await tester.enterText(find.byType(TextField), 'a+b');
        await tester.pumpAndSettle();
        await tapVisible(tester, find.text(s.urlPlus));
        expect(find.text('a b'), findsOneWidget);
        await tester.enterText(find.byType(TextField), '100%');
        await tester.pumpAndSettle();
        expect(find.text(s.urlPercent), findsOneWidget);
        expect(find.text(s.base64Copy), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
