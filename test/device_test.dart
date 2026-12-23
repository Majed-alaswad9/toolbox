import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/device/data/local_device.dart';
import 'package:toolix/features/device/domain/device_details.dart';
import 'package:toolix/features/device/presentation/battery_screen.dart';
import 'package:toolix/features/device/presentation/detail_cubit.dart';
import 'package:toolix/features/device/presentation/detail_page.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'utility_screens_test.dart' show watchClipboard;
import 'widget_test.dart' show launch, tapVisible;

void main() {
  group('reading', () {
    test('the device on both systems', () {
      expect(
        parseDevice({
          'model': 'iPhone',
          'code': 'iPhone18,2',
          'manufacturer': 'Apple',
          'system': 'iOS',
          'version': '26.2',
        }),
        const DeviceFacts(
          model: 'iPhone 17 Pro Max',
          code: 'iPhone18,2',
          manufacturer: 'Apple',
          system: 'iOS 26.2',
        ),
      );
      final android = parseDevice({
        'model': 'SM-S918B',
        'code': 'dm3q',
        'manufacturer': 'samsung',
        'system': 'Android',
        'version': '16',
        'api': 36,
        'patch': '2026-12-05',
        'build': 'BP2A.1',
      });
      expect(android.manufacturer, 'Samsung');
      expect(android.system, 'Android 16');
      expect(android.patch, DateTime(2026, 12, 5));
      expect((android.api, android.build), (36, 'BP2A.1'));
    });

    test('a model Toolix does not know keeps its code', () {
      final facts = parseDevice({
        'model': 'iPhone',
        'code': 'iPhone99,1',
        'manufacturer': 'Apple',
        'system': 'iOS',
        'version': '30',
        'patch': '',
        'build': ' ',
      });
      expect((facts.model, facts.code), ('iPhone', 'iPhone99,1'));
      expect((facts.patch, facts.build), (null, null));
      expect(() => parseDevice({}), throwsFormatException);
    });

    test('the battery, and one that is missing', () {
      expect(
        parseBattery({
          'level': 64,
          'state': 'charging',
          'source': 'usb',
          'saver': true,
          'health': 'good',
          'temperature': 315,
          'untilFull': 3600000,
        }),
        const BatteryFacts(
          level: 64,
          state: ChargeState.charging,
          source: PowerSource.usb,
          saver: true,
          health: BatteryHealth.good,
          temperature: 31.5,
          untilFull: Duration(hours: 1),
        ),
      );
      expect(
        parseBattery({'state': 'new', 'level': null}),
        const BatteryFacts(),
      );
    });

    test('storage', () {
      final facts = parseStorage({'total': 1000, 'available': 250});
      expect((facts.used, facts.share), (750, .75));
      // Space the system can clear may exceed the total on a small disk.
      expect(parseStorage({'total': 1000, 'available': 2000}).used, 0);
      for (final broken in [
        <String, Object?>{},
        {'total': 0, 'available': 0},
      ]) {
        expect(() => parseStorage(broken), throwsFormatException);
      }
    });

    test('the screen', () {
      final facts = parseScreen({
        'width': 1440,
        'height': 3088,
        'drawnWidth': 1080,
        'drawnHeight': 2316,
        'ratio': 2.8125,
        'dpi': 450,
        'refresh': 120.00001,
      });
      expect(facts.panel, (width: 1440, height: 3088));
      expect(facts.logical, (width: 384, height: 823));
      expect((facts.dpi, facts.refresh!.round()), (450, 120));
      expect(() => parseScreen({'width': 1}), throwsFormatException);
    });
  });

  group('following', () {
    testWidgets('the battery reads again on each change', (tester) async {
      final details = TestDetails();
      final cubit = BatteryCubit(details);
      await cubit.initialize();
      expect(cubit.state.value!.level, 80);
      details
        ..power = const BatteryFacts(level: 81, state: ChargeState.charging)
        ..changed.add(null);
      await tester.pump();
      expect(cubit.state.value!.level, 81);
      details.changed.addError(StateError('stream'));
      await tester.pump();
      expect(cubit.state.value!.level, 81);
      // Cancelling a stream needs real time.
      await tester.runAsync(cubit.close);
      expect(details.changed.hasListener, isFalse);
      final reads = details.reads;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(details.reads, reads);
    });

    testWidgets('details stay when a later read fails', (tester) async {
      final details = TestDetails();
      final cubit = StorageCubit(details);
      addTearDown(cubit.close);
      await cubit.initialize();
      details.error = PlatformException(code: 'unavailable');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(details.reads, 2);
      expect(cubit.state, DetailState(value: details.space));
    });

    testWidgets('the screen reads again when the window changes', (
      tester,
    ) async {
      final details = TestDetails();
      final cubit = ScreenCubit(details);
      addTearDown(cubit.close);
      await cubit.initialize();
      tester.binding.handleMetricsChanged();
      await tester.pump();
      expect(details.reads, 2);
    });

    test('an old answer never replaces a newer one', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final answers = [Completer<StorageFacts>(), Completer<StorageFacts>()];
      var next = 0;
      final cubit = _Slow(() => answers[next++].future);
      final first = cubit.refresh(), second = cubit.refresh();
      const newer = StorageFacts(total: 10, available: 1);
      answers[1].complete(newer);
      answers[0].complete(const StorageFacts(total: 10, available: 5));
      await Future.wait([first, second]);
      expect(cubit.state.value, newer);
      await cubit.close();
    });
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      final look = '${language.name} / ${appearance.name}';
      final s = lookupAppLocalizations(Locale(language.name));
      String percent(double share) =>
          NumberFormat.percentPattern(s.localeName).format(share);

      Future<void> open(
        WidgetTester tester,
        String tool,
        TestDetails details,
      ) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await launch(
          tester,
          facts: details,
          initial: Preferences(language: language, appearance: appearance),
        );
        await tapVisible(tester, find.text(s.categoryDevice));
        await tapVisible(tester, find.text(tool));
      }

      testWidgets('shows and copies the device in $look', (tester) async {
        final copied = watchClipboard(tester);
        final details = TestDetails()
          ..facts = DeviceFacts(
            model: 'BRP-NX1',
            manufacturer: 'HONOR',
            system: 'Android 16',
            api: 36,
            patch: DateTime(2026, 12, 5),
          );
        await open(tester, s.toolDevice, details);
        final date = DateFormat.yMMMMd(s.localeName)
            .format(DateTime(2026, 12, 5));
        expect(find.text(isolated('BRP-NX1')), findsNWidgets(2));
        expect(find.text(isolated(date)), findsOneWidget);
        expect(find.text(s.deviceCode), findsNothing);
        await tapVisible(tester, find.text(s.deviceCopy));
        expect(copied, [
          '${s.deviceModel}: BRP-NX1\n${s.deviceMaker}: HONOR\n'
              '${s.deviceSystem}: Android 16\n${s.deviceApi}: 36\n'
              '${s.devicePatch}: $date',
        ]);
        expect(tester.takeException(), isNull);
      });

      testWidgets('follows the battery in $look', (tester) async {
        final details = TestDetails();
        await open(tester, s.toolBattery, details);
        expect(find.text(isolated(percent(.8))), findsOneWidget);
        expect(find.text(isolated(s.batteryUnplugged)), findsOneWidget);
        expect(find.text(s.batterySource), findsNothing);
        details
          ..power = const BatteryFacts(
            level: 81,
            state: ChargeState.charging,
            source: PowerSource.wireless,
            health: BatteryHealth.good,
            temperature: 31.5,
            untilFull: Duration(minutes: 64, seconds: 10),
            rounded: true,
          )
          ..changed.add(null);
        await tester.pumpAndSettle();
        for (final text in [
          percent(.81),
          s.batteryCharging,
          s.batteryWireless,
          s.batteryGood,
          s.batteryCelsius(31.5),
          s.batteryHours(1, 5),
        ]) {
          expect(find.text(isolated(text)), findsOneWidget, reason: text);
        }
        expect(find.text(s.batteryRounded), findsOneWidget);
        expect(
          tester
              .widget<AppProgressIndicator>(find.byType(AppProgressIndicator))
              .value,
          .81,
        );
        // Nothing to show without a battery.
        details
          ..power = const BatteryFacts()
          ..changed.add(null);
        await tester.pumpAndSettle();
        expect(find.text(isolated(s.batteryUnknown)), findsOneWidget);
        expect(find.text(s.batteryMissing), findsOneWidget);
        expect(find.byType(DetailCard), findsNothing);
        expect(find.byType(AppProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('shows storage after a failed read in $look', (tester) async {
        final details = TestDetails()..error = StateError('storage');
        await open(tester, s.toolStorage, details);
        expect(find.text(s.deviceReadFailed), findsOneWidget);
        details.error = null;
        await tapVisible(tester, find.text(s.retry));
        final free = s.gigabytes(32);
        expect(
          find.text(isolated(s.storageFree(isolated(free)))),
          findsOneWidget,
        );
        expect(
          find.text(isolated(s.storageShare(percent(.75)))),
          findsOneWidget,
        );
        for (final size in [s.gigabytes(128), s.gigabytes(96), free]) {
          expect(find.text(isolated(size)), findsOneWidget, reason: size);
        }
        details.space = const StorageFacts(total: 1000, available: 500);
        await tapVisible(tester, find.byTooltip(s.netRefresh));
        expect(find.text(isolated(s.bytes(1000))), findsNothing);
        expect(find.text(isolated(s.fileSize(1000))), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('shows the screen in $look', (tester) async {
        final details = TestDetails();
        await open(tester, s.toolScreen, details);
        expect(find.text(isolated('1080 × 2340')), findsNWidgets(2));
        expect(find.text(isolated('1125 × 2436')), findsOneWidget);
        expect(find.text(isolated('375 × 812')), findsOneWidget);
        expect(find.text(isolated('3.0')), findsOneWidget);
        expect(find.text(isolated(s.screenHertz(60))), findsOneWidget);
        expect(find.text(s.screenDensity), findsNothing);
        details.display = const ScreenFacts(
          panel: (width: 1080, height: 2400),
          drawn: (width: 1080, height: 2400),
          ratio: 2.625,
          dpi: 420,
        );
        await tapVisible(tester, find.byTooltip(s.netRefresh));
        expect(find.text(s.screenDrawn), findsNothing);
        expect(find.text(isolated('2.625')), findsOneWidget);
        expect(find.text(isolated(s.screenDpi(420))), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('every page fits a small screen with large text', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await launch(tester);
    await tapVisible(tester, find.text('Device'));
    for (final tool in ['Device info', 'Battery', 'Storage', 'Screen']) {
      await tapVisible(tester, find.text(tool));
      await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tool);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
  });

  test('time until full reads in hours and minutes', () {
    final s = lookupAppLocalizations(const Locale('en'));
    expect(s.aboutTime(const Duration(seconds: 61)), 'About 2 min');
    expect(s.aboutTime(const Duration(minutes: 120)), 'About 2 h 0 min');
    expect(s.fileSize(999949999), '999.9 MB');
    expect(s.fileSize(1000000000), '1.0 GB');
  });
}

class _Slow extends DetailCubit<StorageFacts> {
  _Slow(super.read);
}
