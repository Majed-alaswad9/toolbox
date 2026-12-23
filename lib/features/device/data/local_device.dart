import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';

import '../domain/device_details.dart';
import 'apple_models.dart';

/// Reads the device through the native `com.ma.toolix/device` channel.
@LazySingleton(as: DeviceDetails)
class LocalDevice implements DeviceDetails {
  const LocalDevice();

  static const _methods = MethodChannel('com.ma.toolix/device');
  static const _battery = EventChannel('com.ma.toolix/device/battery');

  Future<Map<String, Object?>> _read(String what) async =>
      await _methods.invokeMapMethod<String, Object?>(what) ?? const {};

  @override
  Future<DeviceFacts> device() async => parseDevice(await _read('device'));

  @override
  Future<BatteryFacts> battery() async => parseBattery(await _read('battery'));

  @override
  Future<StorageFacts> storage() async => parseStorage(await _read('storage'));

  @override
  Future<ScreenFacts> screen() async => parseScreen(await _read('screen'));

  @override
  Stream<void> batteryChanges() => _battery.receiveBroadcastStream();
}

DeviceFacts parseDevice(Map<String, Object?> raw) {
  final code = _text(raw['code']);
  final model = appleModels[code] ?? _text(raw['model']);
  final maker = _text(raw['manufacturer']);
  if (model == null || maker == null) throw const FormatException('device');
  return DeviceFacts(
    model: model,
    code: code == model ? null : code,
    // Some makers write their name in lower case.
    manufacturer: maker[0].toUpperCase() + maker.substring(1),
    system: '${raw['system']} ${raw['version']}',
    api: raw['api'] as int?,
    patch: DateTime.tryParse(_text(raw['patch']) ?? ''),
    build: _text(raw['build']),
  );
}

BatteryFacts parseBattery(Map<String, Object?> raw) => BatteryFacts(
  level: raw['level'] as int?,
  state: ChargeState.values.asNameMap()[raw['state']],
  source: PowerSource.values.asNameMap()[raw['source']],
  saver: raw['saver'] as bool?,
  health: BatteryHealth.values.asNameMap()[raw['health']],
  temperature: switch (raw['temperature']) {
    final int tenths => tenths / 10,
    _ => null,
  },
  untilFull: switch (raw['untilFull']) {
    final int milliseconds => Duration(milliseconds: milliseconds),
    _ => null,
  },
  rounded: raw['rounded'] == true,
);

StorageFacts parseStorage(Map<String, Object?> raw) {
  final total = raw['total'], available = raw['available'];
  if (total is! int || available is! int || total <= 0) {
    throw const FormatException('storage');
  }
  return StorageFacts(total: total, available: available.clamp(0, total));
}

ScreenFacts parseScreen(Map<String, Object?> raw) {
  if (raw
      case {
        'width': final int width,
        'height': final int height,
        'drawnWidth': final int drawnWidth,
        'drawnHeight': final int drawnHeight,
        'ratio': final double ratio,
      }
      when width > 0 && height > 0 && ratio > 0) {
    return ScreenFacts(
      panel: (width: width, height: height),
      drawn: (width: drawnWidth, height: drawnHeight),
      ratio: ratio,
      refresh: switch (raw['refresh']) {
        final double refresh when refresh > 0 => refresh,
        _ => null,
      },
      dpi: raw['dpi'] as int?,
    );
  }
  throw const FormatException('screen');
}

String? _text(Object? value) => switch (value) {
  final String text when text.trim().isNotEmpty => text.trim(),
  _ => null,
};
