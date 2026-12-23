import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/device/data/local_motion.dart';
import 'package:toolix/features/device/domain/motion.dart';
import 'package:toolix/features/device/presentation/compass_dial.dart';
import 'package:toolix/features/device/presentation/detail_page.dart';
import 'package:toolix/features/device/presentation/live_cubit.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

typedef _Turn = (double w, double x, double y, double z);

/// A turn by [degrees] around an axis, counterclockwise as seen from its tip.
_Turn _around(double x, double y, double z, double degrees) {
  final half = degrees * pi / 360;
  return (cos(half), x * sin(half), y * sin(half), z * sin(half));
}

/// First [b], then [a].
_Turn _then(_Turn a, _Turn b) => (
  a.$1 * b.$1 - a.$2 * b.$2 - a.$3 * b.$3 - a.$4 * b.$4,
  a.$1 * b.$2 + a.$2 * b.$1 + a.$3 * b.$4 - a.$4 * b.$3,
  a.$1 * b.$3 - a.$2 * b.$4 + a.$3 * b.$1 + a.$4 * b.$2,
  a.$1 * b.$4 + a.$2 * b.$3 - a.$3 * b.$2 + a.$4 * b.$1,
);

/// How far [heading] is from [expected], the short way round.
double _off(double heading, double expected) =>
    ((heading - expected + 180) % 360 - 180).abs();

void main() {
  group('heading', () {
    test('follows a phone tilted from flat to upright', () {
      for (var facing = 0; facing < 360; facing += 15) {
        for (var tilt = 0; tilt <= 100; tilt += 10) {
          // Tilted up on its lower edge, then turned to face somewhere.
          final (w, x, y, z) = _then(
            _around(0, 0, 1, -facing.toDouble()),
            _around(1, 0, 0, tilt.toDouble()),
          );
          expect(
            _off(headingOf(w, x, y, z), facing.toDouble()),
            lessThan(1e-6),
            reason: '$facing° at a tilt of $tilt°',
          );
        }
      }
    });

    test('follows the screen when it turns', () {
      // Turned a quarter to the left, the phone's right edge is on top.
      for (final (turn, spin) in [
        (0, 0.0),
        (1, 90.0),
        (2, 180.0),
        (3, 270.0),
      ]) {
        final (w, x, y, z) = _around(0, 0, 1, spin);
        expect(_off(headingOf(w, x, y, z, turn: turn), 0), lessThan(1e-6));
        expect(_off(headingOf(w, x, y, z), 360 - spin), lessThan(1e-6));
      }
    });

    test('names the nearest of eight points', () {
      expect(CompassPoint.of(0), CompassPoint.north);
      expect(CompassPoint.of(22.4), CompassPoint.north);
      expect(CompassPoint.of(22.6), CompassPoint.northEast);
      expect(CompassPoint.of(180), CompassPoint.south);
      expect(CompassPoint.of(359.9), CompassPoint.north);
    });

    test('a dial passes north the short way', () {
      expect(nearestTurn(350, 10), 370);
      expect(nearestTurn(370, 350), 350);
      expect(nearestTurn(-10, 20), 20);
      expect(nearestTurn(725, 0), 720);
    });

    test('says when it is not to be trusted', () {
      expect(const Heading(1).doubtful, isFalse);
      expect(const Heading(1, margin: 10).doubtful, isFalse);
      expect(const Heading(1, margin: 30).doubtful, isTrue);
      expect(const Heading(1, accuracy: HeadingAccuracy.low).doubtful, isTrue);
      expect(const Heading(1, field: 48).disturbed, isFalse);
      expect(const Heading(1, field: 300).disturbed, isTrue);
      expect(const Heading(1, field: 5).disturbed, isTrue);
    });
  });

  group('reading', () {
    test('sensors', () {
      const facts = SensorFacts(name: 'LSM6DSO', maker: 'STM', range: 78.5);
      expect(
        parseSensor({'name': 'LSM6DSO', 'maker': 'STM', 'range': 78.5}),
        facts,
      );
      expect(parseSensor({'name': ' ', 'range': 0.0}), const SensorFacts());
      final spin = parseMotion(
        Float64List.fromList([pi, 0, -pi / 2]),
        facts,
        180 / pi,
      );
      expect((spin.x, spin.z), (180, -90));
      expect(const MotionReading(3, 4, 12).total, 13);
      expect(() => parseMotion([1.0], facts), throwsFormatException);
    });

    test('the compass of both systems', () {
      expect(
        parseHeading({'heading': 271.5, 'margin': 12.0}),
        const Heading(271.5, margin: 12),
      );
      expect(parseHeading({'heading': 10.0, 'margin': -1.0}).doubtful, isTrue);
      final android = parseHeading({
        'w': cos(pi / 4),
        'x': 0.0,
        'y': 0.0,
        'z': -sin(pi / 4),
        'turn': 0,
        'accuracy': 3,
        'field': 47.0,
      });
      expect(android.degrees, closeTo(90, 1e-6));
      expect((android.accuracy, android.field), (HeadingAccuracy.high, 47));
      expect(() => parseHeading(null), throwsFormatException);
    });

    test('the native channels', () async {
      const motion = LocalMotion();
      const methods = MethodChannel('com.ma.toolix/device');
      final messenger =
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(methods, (call) async {
        if (call.method == 'gyroscope') {
          throw PlatformException(code: 'missing');
        }
        return {'name': 'A', 'maker': 'B', 'range': 20.0};
      });
      addTearDown(() => messenger.setMockMethodCallHandler(methods, null));
      const events = EventChannel('com.ma.toolix/device/accelerometer');
      messenger.setMockStreamHandler(
        events,
        MockStreamHandler.inline(
          onListen: (_, sink) =>
              sink.success(Float64List.fromList([0, 0, 9.8])),
        ),
      );
      addTearDown(() => messenger.setMockStreamHandler(events, null));
      final reading = await motion.accelerometer().first;
      expect((reading.z, reading.sensor.name), (9.8, 'A'));
      await expectLater(
        motion.gyroscope().first,
        throwsA(isA<MissingSensor>()),
      );
    });
  });

  group('following', () {
    testWidgets('only while the app is in front', (tester) async {
      final motion = TestMotion();
      final cubit = CompassCubit(motion)..initialize();
      expect(motion.heading.hasListener, isTrue);
      motion.heading.add(const Heading(90));
      await tester.pump();
      expect(cubit.state, const LiveState(LiveStatus.live, Heading(90)));
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      expect(motion.heading.hasListener, isFalse);
      // Being away for long is not silence.
      await tester.pump(LiveCubit.patience * 2);
      expect(cubit.state.value, const Heading(90));
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      expect(motion.heading.hasListener, isTrue);
      unawaited(cubit.close());
      expect(motion.heading.hasListener, isFalse);
      await tester.pump(LiveCubit.patience);
    });

    testWidgets('a silent sensor is reported and can recover', (tester) async {
      final motion = TestMotion();
      final cubit = AccelerometerCubit(motion)..initialize();
      await tester.pump(LiveCubit.patience);
      expect(cubit.state.status, LiveStatus.silent);
      motion.force.add(const MotionReading(0, 0, 9.8));
      await tester.pump();
      expect(cubit.state.status, LiveStatus.live);
      await tester.pump(LiveCubit.patience);
      expect(cubit.state.status, LiveStatus.live);
      unawaited(cubit.close());
    });
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      final look = '${language.name} / ${appearance.name}';
      final s = lookupAppLocalizations(Locale(language.name));

      Future<void> open(
        WidgetTester tester,
        String tool,
        TestMotion motion,
      ) async {
        await tester.binding.setSurfaceSize(const Size(360, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await launch(
          tester,
          motion: motion,
          initial: Preferences(language: language, appearance: appearance),
        );
        await tapVisible(tester, find.text(s.categoryDevice));
        await tester.ensureVisible(find.text(tool));
        await tester.tap(find.text(tool));
        // Waiting for a sensor never settles.
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }

      testWidgets('shows live sensors in $look', (tester) async {
        final motion = TestMotion();
        await open(tester, s.toolSensors, motion);
        expect(find.byType(AppLoading), findsNWidgets(2));
        motion.force.add(
          const MotionReading(
            -.01,
            0,
            9.81,
            sensor: SensorFacts(name: 'LSM6DSO', maker: 'STM', range: 78.45),
          ),
        );
        motion.spin.add(const MotionReading(-90, 0, 0));
        await tester.pumpAndSettle();
        expect(
          find.text(isolated(s.sensorAcceleration('9.8'))),
          findsOneWidget,
        );
        expect(find.text(isolated('LSM6DSO')), findsOneWidget);
        expect(find.text(isolated('9.8')), findsOneWidget);
        // Rounded to zero, without a sign.
        expect(find.text(isolated('0.0')), findsNWidgets(2));
        expect(find.text(isolated(s.sensorRotation('90'))), findsOneWidget);
        expect(find.text(s.sensorName), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('turns the compass in $look', (tester) async {
        final motion = TestMotion();
        await open(tester, s.compass, motion);
        motion.heading.add(
          const Heading(350, accuracy: HeadingAccuracy.high, field: 48),
        );
        await tester.pumpAndSettle();
        expect(find.text(isolated(s.compassDegrees('350'))), findsOneWidget);
        expect(find.text(s.compassNorth), findsOneWidget);
        expect(find.text(isolated(s.compassHigh)), findsOneWidget);
        expect(find.text(isolated(s.compassTesla('48'))), findsOneWidget);
        expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
        motion.heading.add(const Heading(359.7, margin: 40));
        await tester.pumpAndSettle();
        expect(find.text(isolated(s.compassDegrees('0'))), findsOneWidget);
        expect(
          find.text(isolated('±${s.compassDegrees('40')}')),
          findsOneWidget,
        );
        expect(find.text(s.compassCalibrate), findsOneWidget);
        motion.heading.add(const Heading(45, field: 400));
        await tester.pumpAndSettle();
        expect(find.text(s.compassNorthEast), findsOneWidget);
        expect(find.text(s.compassDisturbed), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('says what is missing in $look', (tester) async {
        final motion = TestMotion()..error = const MissingSensor();
        await open(tester, s.toolSensors, motion);
        expect(find.text(s.sensorNoAccelerometer), findsOneWidget);
        expect(find.text(s.sensorNoGyroscope), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tapVisible(tester, find.text(s.compass));
        expect(find.text(s.compassMissing), findsOneWidget);
        expect(find.byType(CompassDial), findsNothing);
      });
    }
  }

  testWidgets('retries a silent compass', (tester) async {
    final motion = TestMotion()..error = StateError('compass');
    await launch(tester, motion: motion);
    await tapVisible(tester, find.text('Device'));
    await tapVisible(tester, find.text('Compass'));
    motion.error = null;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    motion.heading.add(const Heading(180));
    await tester.pumpAndSettle();
    expect(find.text('South'), findsOneWidget);
  });

  for (final (tool, shown) in [('Sensors', '-39.2'), ('Compass', '315°')]) {
    testWidgets('$tool fits a small screen with large text', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final motion = TestMotion();
      await launch(tester, motion: motion);
      await tapVisible(tester, find.text('Device'));
      await tester.ensureVisible(find.text(tool));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tool));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      motion.force.add(
        const MotionReading(
          -39.24,
          -19.6,
          9.8,
          sensor: SensorFacts(name: 'lsm6dso Accelerometer', range: 78.5),
        ),
      );
      motion.spin.add(const MotionReading(-2000, 1999, 5));
      motion.heading.add(const Heading(315, margin: 45));
      await tester.pumpAndSettle();
      expect(find.textContaining(shown), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
