import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/utilities/domain/calendar_date.dart';
import 'package:toolix/features/utilities/presentation/color_area.dart';
import 'package:toolix/features/utilities/presentation/utility_views.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

/// Records what reaches the ordinary clipboard.
List<Object?> watchClipboard(WidgetTester tester) {
  final copied = <Object?>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      copied.add((call.arguments as Map)['text']);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return copied;
}

String codeOf(WidgetTester tester, [int index = 0]) => tester
    .widgetList<AppText>(
      find.byWidgetPredicate(
        (widget) => widget is AppText && widget.role == TextRole.code,
      ),
    )
    .elementAt(index)
    .text;

void main() {
  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      final look = '${language.name} / ${appearance.name}';
      final s = lookupAppLocalizations(Locale(language.name));

      Future<void> open(
        WidgetTester tester,
        String name, {
        TestDevice? device,
        TestClipboard? clipboard,
      }) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await launch(
          tester,
          device: device,
          clipboard: clipboard,
          initial: Preferences(language: language, appearance: appearance),
        );
        await tapVisible(tester, find.text(s.categoryUtilities));
        await tapVisible(tester, find.text(name));
      }

      testWidgets('password generator in $look', (tester) async {
        final clipboard = TestClipboard(), plain = watchClipboard(tester);
        await open(tester, s.toolPassword, clipboard: clipboard);
        final first = codeOf(tester);
        expect(find.text(s.pwLength(20)), findsOneWidget);
        expect(find.textContaining(s.pwExcellent), findsOneWidget);
        await tapVisible(tester, find.text(s.pwCopy));
        expect(clipboard.copied, [first]);
        expect(plain, isEmpty);
        expect(find.text(s.pwCopied), findsOneWidget);
        await tapVisible(tester, find.text(s.pwNew));
        expect(codeOf(tester), isNot(first));
        await tapVisible(tester, find.text(s.pwSymbols));
        await tapVisible(tester, find.text(s.pwUpper));
        await tapVisible(tester, find.text(s.pwLower));
        final last = tester.widget<SwitchListTile>(
          find.ancestor(
            of: find.text(s.pwDigits),
            matching: find.byType(SwitchListTile),
          ),
        );
        expect(last.onChanged, isNull);
        expect(int.tryParse(codeOf(tester).substring(0, 10)), isNotNull);
        await tester.drag(find.byType(Slider), const Offset(-600, 0));
        await tester.pumpAndSettle();
        clipboard.fails = true;
        await tapVisible(tester, find.text(s.pwCopy));
        expect(find.text(s.pwCopyFailed), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('color picker in $look', (tester) async {
        final copied = watchClipboard(tester);
        await open(tester, s.colorTool);
        await tester.scrollUntilVisible(
          find.byType(TextField),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(find.byType(TextField), 'hsl(180, 100%, 25%)');
        await tester.pumpAndSettle();
        for (final (name, code) in [
          ('HEX', '#008080'),
          ('RGB', 'rgb(0, 128, 128)'),
          ('HSL', 'hsl(180, 100%, 25%)'),
        ]) {
          await tapVisible(tester, find.byTooltip(s.netCopy(name)));
          expect(copied.last, code);
        }
        await tester.enterText(find.byType(TextField), 'teal');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.text(s.colorInvalid), findsOneWidget);

        // A drag down the page's own direction moves the color, not the page.
        await tester.ensureVisible(find.byType(ColorArea));
        await tester.pumpAndSettle();
        final area = tester.getRect(find.byType(ColorArea));
        await tester.dragFrom(area.center, Offset(0, area.height));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byType(ColorArea)), area);
        expect(find.text('${s.colorBrightnessName}: 0%'), findsOneWidget);
        await tester.tapAt(area.topLeft + const Offset(1, 1));
        await tester.pumpAndSettle();
        expect(find.text('${s.colorHueName}: 180°'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byType(TextField),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        // The field follows the area once it isn't being typed in.
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.controller!.text, startsWith('#F'));
        expect(tester.takeException(), isNull);
      });

      testWidgets('date calculator in $look', (tester) async {
        await open(tester, s.dateTool);
        final years = find.descendant(
          of: find.byType(AppNumberField),
          matching: find.byType(TextField),
        );
        await tester.enterText(years.first, '2024');
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text(s.dateDifference),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(s.dateDays(730)), findsOneWidget);
        expect(find.text(s.dateYears(2)), findsWidgets);
        await tapVisible(tester, find.text(s.dateInclude));
        expect(find.text(s.dateDays(731)), findsOneWidget);
        await tester.ensureVisible(find.text(s.dateFrom));
        await tapVisible(tester, find.text(s.dateHijri).first);
        expect(find.text(s.monthName(CalendarKind.hijri, 6)), findsWidgets);
        expect(
          find.textContaining(s.dateText(CalendarDate.gregorian(2024, 12, 22))),
          findsOneWidget,
        );
        await tester.enterText(years.first, '99');
        await tester.pumpAndSettle();
        expect(find.text(s.dateYearRange(1300, 1600)), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text(s.dateEmpty),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tapVisible(tester, find.text(s.dateToday).first);
        expect(find.text(s.dateYearRange(1300, 1600)), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('age calculator in $look', (tester) async {
        final device = TestDevice(DateTime(2027, 1, 1));
        await open(tester, s.ageTool, device: device);
        expect(find.text(s.ageEmpty), findsOneWidget);
        await tester.enterText(find.byType(AppNumberField), '٢٠٢٨');
        await tester.pumpAndSettle();
        expect(find.text(s.ageFuture), findsOneWidget);
        await tester.enterText(find.byType(AppNumberField), '2000');
        await tester.pumpAndSettle();
        expect(find.text(s.dateYears(27)), findsOneWidget);
        // 1 January 2000 was a Saturday and 24 Ramadan 1420.
        await tester.scrollUntilVisible(
          find.text(s.ageBorn(s.weekdayName(DateTime.saturday))),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.text(
            s.dateText(const CalendarDate(CalendarKind.hijri, 1420, 9, 24)),
          ),
          findsWidgets,
        );
        await tester.scrollUntilVisible(
          find.text(s.ageToday),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        device.time = DateTime(2027, 1, 2);
        tester.binding
          ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
          ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(find.text(s.ageToday), findsNothing);
        expect(find.text(s.ageIn(364)), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('UUID generator in $look', (tester) async {
        final copied = watchClipboard(tester);
        await open(tester, s.uuidTool);
        await tapVisible(tester, find.byTooltip(s.netCopy('UUID')));
        expect(copied.single, codeOf(tester));
        await tapVisible(tester, find.text(s.uuidV7));
        expect(find.text(s.uuidV7Hint), findsOneWidget);
        await tapVisible(tester, find.text('10'));
        await tapVisible(tester, find.text(s.uuidUpper));
        await tapVisible(tester, find.text(s.uuidCopyAll));
        final ids = '${copied.last}'.split('\n');
        expect(ids, hasLength(10));
        expect(ids.first, ids.first.toUpperCase());
        expect(find.text(s.uuidCopied(10)), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('large text fits on a narrow screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final s = lookupAppLocalizations(const Locale('ar'));
    await launch(tester, initial: const Preferences(language: AppLanguage.ar));
    await tapVisible(tester, find.text(s.categoryUtilities));
    for (final name in [
      s.toolPassword,
      s.colorTool,
      s.dateTool,
      s.ageTool,
      s.uuidTool,
    ]) {
      await tapVisible(tester, find.text(name));
      await tester.drag(find.byType(ListView).last, const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: name);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
  });
}
