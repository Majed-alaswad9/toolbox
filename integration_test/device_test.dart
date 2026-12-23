import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/features/device/domain/device_details.dart';
import 'package:toolix/features/device/domain/motion.dart';

/// Only reads. Compares the native answers with what Dart and Flutter know.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final services = configureDependencies();
  final details = services<DeviceDetails>();
  final motion = services<DeviceMotion>();
  tearDownAll(services.reset);

  testWidgets('the device names itself', (_) async {
    final facts = await details.device();
    expect(facts.system, startsWith(Platform.isIOS ? 'iOS ' : 'Android '));
    if (Platform.isIOS) {
      expect(facts.manufacturer, 'Apple');
      // The name comes from Toolix's list, so the code was found there.
      expect(facts.model, isNot('iPhone'));
      expect(facts.code, startsWith('iP'));
    } else {
      expect(facts.api, greaterThanOrEqualTo(24));
      expect(facts.patch, isNotNull);
    }
    debugPrint('$facts');
  });

  testWidgets('the battery answers and can be followed', (_) async {
    final changes = details.batteryChanges().listen((_) {});
    final facts = await details.battery();
    // Simulators have no battery.
    if (facts.level case final level?) expect(level, inInclusiveRange(0, 100));
    expect(facts.saver, isNotNull);
    await changes.cancel();
    debugPrint('$facts');
  });

  testWidgets('storage adds up', (_) async {
    final facts = await details.storage();
    expect(facts.total, greaterThan(1000000000));
    expect(facts.available, inInclusiveRange(1, facts.total));
    debugPrint('$facts');
  });

  testWidgets('the screen matches the window', (tester) async {
    final facts = await details.screen();
    expect(facts.ratio, closeTo(tester.view.devicePixelRatio, .01));
    final window = tester.view.physicalSize;
    // An app may get less than the whole screen, but never more.
    expect(window.shortestSide, lessThanOrEqualTo(facts.drawn.width));
    expect(window.longestSide, lessThanOrEqualTo(facts.drawn.height));
    expect(facts.refresh, greaterThanOrEqualTo(30));
    debugPrint('$facts');
  });

  /// The first reading, or null on a device without the sensor. Simulators
  /// have none.
  Future<T?> first<T extends Object>(Stream<T> readings) async {
    try {
      return await readings.first.timeout(const Duration(seconds: 5));
    } on MissingSensor {
      return null;
    }
  }

  testWidgets('the sensors answer or are missing', (_) async {
    // Twice, because leaving a page must free the sensor for the next one.
    for (var i = 0; i < 2; i++) {
      final force = await first(motion.accelerometer());
      // Gravity alone, unless the phone is shaken.
      if (force != null) expect(force.total, inInclusiveRange(8, 12));
      final spin = await first(motion.gyroscope());
      if (spin != null) expect(spin.total, lessThan(90));
      final heading = await first(motion.compass());
      if (heading != null) expect(heading.degrees, inInclusiveRange(0, 360));
      debugPrint('$force $spin $heading');
    }
  });
}
