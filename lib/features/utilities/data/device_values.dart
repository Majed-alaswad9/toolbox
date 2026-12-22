import 'dart:math';

import 'package:injectable/injectable.dart';

import '../domain/calendar_date.dart';

/// The two things the utility tools take from the device.
@injectable
class DeviceValues {
  /// The system's cryptographic generator.
  Random get random => _random;
  static final _random = Random.secure();

  DateTime now() => DateTime.now();

  /// Today where the user is.
  CalendarDate today() {
    final date = now();
    return CalendarDate.gregorian(date.year, date.month, date.day);
  }
}
