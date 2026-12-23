import 'dart:math';

import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';

import '../domain/motion.dart';

/// Reads the sensors through the native `com.ma.toolix/device` channels.
@LazySingleton(as: DeviceMotion)
class LocalMotion implements DeviceMotion {
  const LocalMotion();

  static const _name = 'com.ma.toolix/device';
  static const _methods = MethodChannel(_name);

  Future<SensorFacts> _facts(String sensor, [double scale = 1]) async {
    try {
      return parseSensor(
        await _methods.invokeMapMethod<String, Object?>(sensor) ?? const {},
        scale,
      );
    } on PlatformException catch (error) {
      throw error.code == 'missing' ? const MissingSensor() : error;
    }
  }

  Stream<Object?> _events(String sensor) =>
      EventChannel('$_name/$sensor').receiveBroadcastStream();

  Stream<MotionReading> _motion(String sensor, [double scale = 1]) async* {
    final facts = await _facts(sensor, scale);
    yield* _events(sensor).map((event) => parseMotion(event, facts, scale));
  }

  @override
  Stream<MotionReading> accelerometer() => _motion('accelerometer');

  /// The systems count in radians.
  @override
  Stream<MotionReading> gyroscope() => _motion('gyroscope', 180 / pi);

  @override
  Stream<Heading> compass() async* {
    await _facts('compass');
    yield* _events('compass').map(parseHeading);
  }
}

SensorFacts parseSensor(Map<String, Object?> raw, [double scale = 1]) {
  String? text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;
  return SensorFacts(
    name: text(raw['name']),
    maker: text(raw['maker']),
    range: switch (raw['range']) {
      final double range when range > 0 => range * scale,
      _ => null,
    },
  );
}

MotionReading parseMotion(Object? raw, SensorFacts sensor, [double scale = 1]) {
  if (raw case [final double x, final double y, final double z]) {
    return MotionReading(x * scale, y * scale, z * scale, sensor: sensor);
  }
  throw const FormatException('motion');
}

/// Android sends the phone's rotation, and iOS a finished heading.
Heading parseHeading(Object? raw) => switch (raw) {
  {
    'w': final double w,
    'x': final double x,
    'y': final double y,
    'z': final double z,
    'turn': final int turn,
  } =>
    Heading(
      headingOf(w, x, y, z, turn: turn),
      accuracy: switch (raw['accuracy']) {
        0 || 1 => HeadingAccuracy.low,
        2 => HeadingAccuracy.medium,
        3 => HeadingAccuracy.high,
        _ => null,
      },
      field: raw['field'] as double?,
    ),
  {'heading': final double heading, 'margin': final double margin} =>
    margin < 0
        ? Heading(heading % 360, accuracy: HeadingAccuracy.low)
        : Heading(heading % 360, margin: margin),
  _ => throw const FormatException('compass'),
};
