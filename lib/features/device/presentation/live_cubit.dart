import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../domain/motion.dart';

enum LiveStatus {
  waiting,
  live,

  /// The device doesn't have the sensor.
  missing,

  /// The sensor is there but sends nothing.
  silent,
}

final class LiveState<T extends Object> extends Equatable {
  const LiveState(this.status, [this.value]);
  final LiveStatus status;

  /// Null until the first reading.
  final T? value;

  @override
  List<Object?> get props => [status, value];
}

/// Follows one sensor while its page is open and the app is in front.
abstract class LiveCubit<T extends Object> extends Cubit<LiveState<T>> {
  LiveCubit(this._readings) : super(LiveState<T>(LiveStatus.waiting));
  final Stream<T> Function() _readings;

  /// How long a sensor may take to send its first reading.
  static const patience = Duration(seconds: 5);

  AppLifecycleListener? _lifecycle;
  StreamSubscription<T>? _listening;
  Timer? _silence;

  void initialize() {
    _lifecycle = AppLifecycleListener(onHide: _stop, onShow: listen);
    listen();
  }

  void listen() {
    _stop();
    if (state.value == null) emit(LiveState(LiveStatus.waiting));
    _silence = Timer(patience, _quiet);
    _listening = _readings().listen(
      (value) {
        _silence?.cancel();
        emit(LiveState(LiveStatus.live, value));
      },
      onError: (Object error) {
        if (error is! MissingSensor) return _quiet();
        _stop();
        emit(LiveState(LiveStatus.missing));
      },
    );
  }

  void _quiet() {
    _silence?.cancel();
    emit(LiveState(LiveStatus.silent));
  }

  void _stop() {
    _silence?.cancel();
    // Nothing arrives after this, so its end needs no wait.
    unawaited(_listening?.cancel());
    _listening = null;
  }

  @override
  Future<void> close() {
    _lifecycle?.dispose();
    _stop();
    return super.close();
  }
}

@injectable
class AccelerometerCubit extends LiveCubit<MotionReading> {
  AccelerometerCubit(DeviceMotion motion) : super(motion.accelerometer);
}

@injectable
class GyroscopeCubit extends LiveCubit<MotionReading> {
  GyroscopeCubit(DeviceMotion motion) : super(motion.gyroscope);
}

@injectable
class CompassCubit extends LiveCubit<Heading> {
  CompassCubit(DeviceMotion motion) : super(motion.compass);
}
