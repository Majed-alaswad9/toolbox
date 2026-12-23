import 'package:equatable/equatable.dart';

/// What the device is. Nothing here tells one device of a model from another.
final class DeviceFacts extends Equatable {
  const DeviceFacts({
    required this.model,
    required this.manufacturer,
    required this.system,
    this.code,
    this.api,
    this.patch,
    this.build,
  });
  final String model;

  /// The maker's internal name of the model.
  final String? code;
  final String manufacturer;

  /// Name and version, such as Android 16.
  final String system;

  /// Android's API level.
  final int? api;

  /// The date of Android's security update.
  final DateTime? patch;
  final String? build;

  @override
  List<Object?> get props => [
    model,
    code,
    manufacturer,
    system,
    api,
    patch,
    build,
  ];
}

enum ChargeState {
  charging,
  full,
  unplugged,

  /// Connected without charging, as when a limit protects the battery.
  idle,
}

enum PowerSource { ac, usb, wireless, dock }

enum BatteryHealth { good, hot, cold, dead, voltage, failure }

final class BatteryFacts extends Equatable {
  const BatteryFacts({
    this.level,
    this.state,
    this.source,
    this.saver,
    this.health,
    this.temperature,
    this.untilFull,
    this.rounded = false,
  });

  /// From 0 to 100. Null on a device without a battery.
  final int? level;
  final ChargeState? state;
  final PowerSource? source;

  /// Whether the power saving mode is on.
  final bool? saver;
  final BatteryHealth? health;

  /// In degrees Celsius.
  final double? temperature;
  final Duration? untilFull;

  /// Whether the system gives apps only an approximate [level].
  final bool rounded;

  @override
  List<Object?> get props => [
    level,
    state,
    source,
    saver,
    health,
    temperature,
    untilFull,
    rounded,
  ];
}

/// Sizes in bytes.
final class StorageFacts extends Equatable {
  const StorageFacts({required this.total, required this.available});
  final int total;
  final int available;

  int get used => total - available;

  /// The used part of [total], from 0 to 1.
  double get share => used / total;

  @override
  List<Object?> get props => [total, available];
}

/// A size in pixels, held upright.
typedef Pixels = ({int width, int height});

final class ScreenFacts extends Equatable {
  const ScreenFacts({
    required this.panel,
    required this.drawn,
    required this.ratio,
    this.refresh,
    this.dpi,
  });

  /// The pixels of the screen itself.
  final Pixels panel;

  /// What the system draws and then fits to [panel]. Often the same.
  final Pixels drawn;

  /// Pixels for each logical pixel (point on iOS, dp on Android).
  final double ratio;

  /// The highest refresh rate in Hz.
  final double? refresh;

  /// Android's density of [drawn].
  final int? dpi;

  /// The size apps lay out their pages in.
  Pixels get logical => (
    width: (drawn.width / ratio).round(),
    height: (drawn.height / ratio).round(),
  );

  @override
  List<Object?> get props => [panel, drawn, ratio, refresh, dpi];
}

/// Reads the device. Every call asks the system again.
abstract interface class DeviceDetails {
  Future<DeviceFacts> device();
  Future<BatteryFacts> battery();
  Future<StorageFacts> storage();
  Future<ScreenFacts> screen();

  /// Fires when the battery or the power saving mode may have changed.
  Stream<void> batteryChanges();
}
