import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../domain/speed_test.dart';

enum SpeedStage { idle, latency, download, upload, done }

final class SpeedState extends Equatable {
  const SpeedState({
    this.stage = SpeedStage.idle,
    this.ping,
    this.jitter,
    this.download,
    this.upload,
    this.rate = 0,
    this.done = 0,
    this.downloadTrace = const [],
    this.uploadTrace = const [],
    this.server,
    this.bytes = 0,
    this.result,
    this.failure,
    this.history = const [],
  });

  final SpeedStage stage;

  /// Milliseconds, live while the latency is measured.
  final double? ping;
  final double? jitter;

  /// Final bits per second of each direction.
  final double? download;
  final double? upload;

  /// Live bits per second of the running direction.
  final double rate;

  /// Share of the running stage done, from 0 to 1.
  final double done;

  /// Live rates of each direction, one per gauge update.
  final List<double> downloadTrace;
  final List<double> uploadTrace;
  final String? server;
  final int bytes;
  final SpeedResult? result;
  final SpeedFailure? failure;
  final List<SpeedResult> history;

  bool get running =>
      stage == SpeedStage.latency ||
      stage == SpeedStage.download ||
      stage == SpeedStage.upload;

  /// What the gauge shows: the live rate while measuring, then the download.
  double get gauge => switch (stage) {
    SpeedStage.download || SpeedStage.upload => rate,
    SpeedStage.done => download ?? 0,
    _ => 0,
  };

  @override
  List<Object?> get props => [
    stage,
    ping,
    jitter,
    download,
    upload,
    rate,
    done,
    downloadTrace,
    uploadTrace,
    server,
    bytes,
    result,
    failure,
    history,
  ];
}

/// Runs one speed test at a time and keeps the recent results.
@injectable
class SpeedTestCubit extends Cubit<SpeedState> {
  SpeedTestCubit(this._tester, this._history) : super(const SpeedState());
  final SpeedTester _tester;
  final SpeedHistory _history;
  StreamSubscription<SpeedProgress>? _test;

  Future<void> initialize() async {
    final history = await _recent();
    if (!isClosed && history.isNotEmpty) {
      emit(_with(state, history: history));
    }
  }

  void start() {
    if (state.running) return;
    emit(
      SpeedState(
        stage: SpeedStage.latency,
        server: state.server,
        history: state.history,
      ),
    );
    _test = _tester.run().listen(
      _progress,
      onError: (Object error) {
        _test = null;
        emit(
          _with(
            state,
            stage: SpeedStage.idle,
            rate: 0,
            failure: error is SpeedFailure ? error : SpeedFailure.server,
          ),
        );
      },
      cancelOnError: true,
    );
  }

  /// Stops the test and forgets its partial results.
  Future<void> cancel() async {
    final test = _test;
    _test = null;
    if (!isClosed) {
      emit(SpeedState(server: state.server, history: state.history));
    }
    await test?.cancel();
  }

  void _progress(SpeedProgress progress) => switch (progress) {
    SpeedServerFound(:final server) => emit(_with(state, server: server)),
    SpeedLatency(:final ping, :final jitter, :final done) => emit(
      _with(state, ping: ping, jitter: jitter, done: done),
    ),
    SpeedThroughput(:final phase, :final rate, :final done, :final bytes) =>
      _throughput(phase, rate, done, bytes),
    SpeedMeasured(phase: SpeedPhase.download, :final rate) => emit(
      _with(state, download: rate),
    ),
    SpeedMeasured(phase: SpeedPhase.upload, :final rate) => emit(
      _with(state, upload: rate),
    ),
    SpeedMeasured(phase: SpeedPhase.latency) => null,
    SpeedDone(:final result) => unawaited(_finish(result)),
  };

  void _throughput(SpeedPhase phase, double rate, double done, int bytes) {
    final upload = phase == SpeedPhase.upload;
    emit(
      _with(
        state,
        stage: upload ? SpeedStage.upload : SpeedStage.download,
        rate: rate,
        done: done,
        bytes: bytes,
        downloadTrace: upload ? null : [...state.downloadTrace, rate],
        uploadTrace: upload ? [...state.uploadTrace, rate] : null,
      ),
    );
  }

  Future<void> _finish(SpeedResult result) async {
    _test = null;
    emit(
      _with(
        state,
        stage: SpeedStage.done,
        ping: result.ping,
        jitter: result.jitter,
        download: result.download,
        upload: result.upload,
        bytes: result.bytes,
        rate: 0,
        done: 1,
        result: result,
        history: [result, ...state.history.take(speedHistoryLimit - 1)],
      ),
    );
    try {
      await _history.record(result);
    } catch (_) {
      // The result stays on screen. Only its later listing is lost.
    }
  }

  Future<List<SpeedResult>> _recent() async {
    try {
      return await _history.recent();
    } catch (_) {
      return const [];
    }
  }

  static SpeedState _with(
    SpeedState state, {
    SpeedStage? stage,
    double? ping,
    double? jitter,
    double? download,
    double? upload,
    double? rate,
    double? done,
    List<double>? downloadTrace,
    List<double>? uploadTrace,
    String? server,
    int? bytes,
    SpeedResult? result,
    SpeedFailure? failure,
    List<SpeedResult>? history,
  }) => SpeedState(
    stage: stage ?? state.stage,
    ping: ping ?? state.ping,
    jitter: jitter ?? state.jitter,
    download: download ?? state.download,
    upload: upload ?? state.upload,
    rate: rate ?? state.rate,
    done: done ?? state.done,
    downloadTrace: downloadTrace ?? state.downloadTrace,
    uploadTrace: uploadTrace ?? state.uploadTrace,
    server: server ?? state.server,
    bytes: bytes ?? state.bytes,
    result: result ?? state.result,
    failure: failure ?? state.failure,
    history: history ?? state.history,
  );

  @override
  Future<void> close() async {
    await _test?.cancel();
    return super.close();
  }
}
