import 'dart:math';

import 'package:equatable/equatable.dart';

/// What the maker says about a sensor. iOS says nothing.
final class SensorFacts extends Equatable {
  const SensorFacts({this.name, this.maker, this.range});
  final String? name;
  final String? maker;

  /// The highest value it measures, in the unit of its [MotionReading].
  final double? range;

  @override
  List<Object?> get props => [name, maker, range];
}

/// One reading along the phone's own axes, held upright: [x] to the right,
/// [y] to the top and [z] out of the screen. In m/s² for the accelerometer
/// and degrees per second for the gyroscope.
final class MotionReading extends Equatable {
  const MotionReading(
    this.x,
    this.y,
    this.z, {
    this.sensor = const SensorFacts(),
  });
  final double x;
  final double y;
  final double z;
  final SensorFacts sensor;

  double get total => sqrt(x * x + y * y + z * z);

  @override
  List<Object?> get props => [x, y, z, sensor];
}

enum HeadingAccuracy { low, medium, high }

enum CompassPoint {
  north,
  northEast,
  east,
  southEast,
  south,
  southWest,
  west,
  northWest;

  /// The nearest of the eight points.
  static CompassPoint of(double degrees) =>
      values[(degrees / 45).round() % values.length];
}

/// Where the phone points, clockwise from magnetic north.
final class Heading extends Equatable {
  const Heading(this.degrees, {this.accuracy, this.margin, this.field});

  /// From 0 up to 360.
  final double degrees;
  final HeadingAccuracy? accuracy;

  /// How far off the heading may be, in degrees.
  final double? margin;

  /// The strength of the magnetic field in µT.
  final double? field;

  /// Whether something magnetic is likely close. The earth's own field stays
  /// within 22 to 67 µT everywhere.
  bool get disturbed => switch (field) {
    final field? => field < 20 || field > 70,
    null => false,
  };

  /// Whether the compass should be calibrated before it is trusted.
  bool get doubtful =>
      accuracy == HeadingAccuracy.low || (margin != null && margin! > 25);

  @override
  List<Object?> get props => [degrees, accuracy, margin, field];
}

/// The heading of a phone turned by the unit quaternion [w], [x], [y], [z]
/// from lying flat with its top to the north. [turn] counts the quarter turns
/// of the screen from the way the phone is made.
///
/// Lying flat, the top of the screen points. Held upright, the back of the
/// phone does, as with a camera. Adding both keeps the change between them
/// smooth, because both point the same way when the phone is tilted.
double headingOf(double w, double x, double y, double z, {int turn = 0}) {
  final (right, top) = switch (turn) {
    1 => (1, 0),
    2 => (0, -1),
    3 => (-1, 0),
    _ => (0, 1),
  };
  final east =
      right * (1 - 2 * (y * y + z * z)) +
      top * 2 * (x * y - z * w) -
      2 * (x * z + y * w);
  final north =
      right * 2 * (x * y + z * w) +
      top * (1 - 2 * (x * x + z * z)) -
      2 * (y * z - x * w);
  return atan2(east, north) * 180 / pi % 360;
}

/// The angle that shows [heading] and is closest to [from], so a dial passes
/// north without spinning all the way round.
double nearestTurn(double from, double heading) =>
    from + (heading - from + 180) % 360 - 180;

/// The device doesn't have this sensor.
final class MissingSensor implements Exception {
  const MissingSensor();
}

/// Reads the sensors while someone listens. The streams throw [MissingSensor]
/// on a device without the sensor.
abstract interface class DeviceMotion {
  Stream<MotionReading> accelerometer();
  Stream<MotionReading> gyroscope();
  Stream<Heading> compass();
}
