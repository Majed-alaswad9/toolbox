import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../domain/device_details.dart';

final class DetailState<T extends Object> extends Equatable {
  const DetailState({this.value, this.failed = false});

  /// Null until the first read.
  final T? value;
  final bool failed;

  @override
  List<Object?> get props => [value, failed];
}

/// Shows one kind of detail and keeps it current while its page is open: when
/// the app comes back and when the system reports a change.
abstract class DetailCubit<T extends Object> extends Cubit<DetailState<T>>
    with WidgetsBindingObserver {
  DetailCubit(this._read, {this._changes}) : super(DetailState<T>());
  final Future<T> Function() _read;
  final Stream<void> Function()? _changes;

  StreamSubscription<void>? _listening;
  int _reads = 0;

  Future<void> initialize() async {
    WidgetsBinding.instance.addObserver(this);
    _listening = _changes?.call().listen(
      (_) => refresh(),
      // The page still reads when it opens and when the app comes back.
      onError: (Object _) {},
    );
    await refresh();
  }

  Future<void> refresh() async {
    final read = ++_reads;
    DetailState<T> next;
    try {
      next = DetailState(value: await _read());
    } catch (_) {
      // What was read before stays.
      next = DetailState(value: state.value, failed: state.value == null);
    }
    if (read == _reads && !isClosed) emit(next);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  @override
  Future<void> close() async {
    WidgetsBinding.instance.removeObserver(this);
    await _listening?.cancel();
    return super.close();
  }
}

@injectable
class DeviceInfoCubit extends DetailCubit<DeviceFacts> {
  DeviceInfoCubit(DeviceDetails details) : super(details.device);
}

@injectable
class BatteryCubit extends DetailCubit<BatteryFacts> {
  BatteryCubit(DeviceDetails details)
    : super(details.battery, changes: details.batteryChanges);
}

@injectable
class StorageCubit extends DetailCubit<StorageFacts> {
  StorageCubit(DeviceDetails details) : super(details.storage);
}

@injectable
class ScreenCubit extends DetailCubit<ScreenFacts> {
  ScreenCubit(DeviceDetails details) : super(details.screen);

  /// The app moved to another screen, as when a phone unfolds.
  @override
  void didChangeMetrics() => unawaited(refresh());
}
