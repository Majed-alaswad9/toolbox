import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../domain/monitor.dart';
import '../domain/network_info.dart';

final class MonitorState extends Equatable {
  const MonitorState({
    this.session,
    this.active = false,
    this.now,
    this.history = const [],
  });

  /// The running session, or the last one after stopping.
  final MonitorSession? session;

  /// Whether a session is running, paused or not.
  final bool active;

  /// When [session] was last updated, for durations still running.
  final DateTime? now;
  final List<MonitorSummary> history;

  bool get paused => active && (session?.paused ?? false);

  MonitorState copyWith({
    MonitorSession? session,
    bool? active,
    DateTime? now,
    List<MonitorSummary>? history,
  }) => MonitorState(
    session: session ?? this.session,
    active: active ?? this.active,
    now: now ?? this.now,
    history: history ?? this.history,
  );

  @override
  List<Object?> get props => [session, active, now, history];
}

/// Checks the internet every [interval] while the screen is open and the app
/// is in front.
@injectable
class MonitorCubit extends Cubit<MonitorState> {
  MonitorCubit(this._probe, this._network, this._history)
    : super(const MonitorState());

  final ConnectionProbe _probe;
  final NetworkRepository _network;
  final MonitorHistory _history;

  static const interval = Duration(seconds: 2);

  /// Change events settle before the connection is read again.
  static const settle = Duration(milliseconds: 400);

  @visibleForTesting
  DateTime Function() now = DateTime.now;

  AppLifecycleListener? _lifecycle;
  StreamSubscription<void>? _changes;
  Timer? _next;
  Timer? _pause;
  int _run = 0;

  Future<void> initialize() async {
    _lifecycle = AppLifecycleListener(onHide: _hide, onShow: _show);
    try {
      final history = await _history.recent();
      if (!isClosed) emit(state.copyWith(history: history));
    } catch (_) {
      // Monitoring works without history.
    }
  }

  Future<void> start() async {
    if (state.active) return;
    final run = ++_run;
    final connection = await _connection();
    if (run != _run || isClosed) return;
    final at = now();
    emit(
      state.copyWith(
        session: MonitorSession.start(at, connection ?? Connection.none),
        active: true,
        now: at,
      ),
    );
    _changes = _network.changes().listen((_) {
      _pause?.cancel();
      _pause = Timer(settle, _readConnection);
    }, onError: (Object _) {});
    unawaited(_check(run));
  }

  Future<void> stop() async {
    if (!state.active) return;
    _run++;
    _halt();
    final at = now();
    final summary = state.session!.pause(at).summaryAt(at);
    final history = summary.probes == 0
        ? state.history
        : [summary, ...state.history].take(monitorHistoryLimit).toList();
    emit(state.copyWith(active: false, now: at, history: history));
    if (summary.probes == 0) return;
    try {
      await _history.record(summary);
    } catch (_) {
      // The summary still shows for this visit.
    }
  }

  Future<void> clearHistory() async {
    emit(state.copyWith(history: const []));
    try {
      await _history.clear();
    } catch (_) {
      // Nothing more to show.
    }
  }

  Future<void> _check(int run) async {
    final session = state.session;
    if (run != _run || isClosed || session == null || session.paused) return;
    final watch = Stopwatch()..start();
    final result = await _probe.probe();
    if (run != _run || isClosed || state.session!.paused) return;
    emit(state.copyWith(session: state.session!.withProbe(result), now: now()));
    final wait = interval - watch.elapsed;
    _next = Timer(wait.isNegative ? Duration.zero : wait, () => _check(run));
  }

  Future<Connection?> _connection() async {
    try {
      return (await _network.read()).connection;
    } catch (_) {
      return null;
    }
  }

  Future<void> _readConnection() async {
    final run = _run;
    final connection = await _connection();
    if (connection == null || run != _run || isClosed || !state.active) return;
    final at = now();
    emit(
      state.copyWith(
        session: state.session!.withConnection(connection, at),
        now: at,
      ),
    );
  }

  void _hide() {
    if (!state.active || state.paused) return;
    _run++;
    _next?.cancel();
    final at = now();
    emit(state.copyWith(session: state.session!.pause(at), now: at));
  }

  void _show() {
    if (!state.paused) return;
    final run = ++_run;
    final at = now();
    emit(state.copyWith(session: state.session!.resume(at), now: at));
    unawaited(_readConnection());
    unawaited(_check(run));
  }

  void _halt() {
    _next?.cancel();
    _pause?.cancel();
    unawaited(_changes?.cancel());
    _changes = null;
  }

  @override
  Future<void> close() async {
    _lifecycle?.dispose();
    await stop();
    _halt();
    _probe.close();
    return super.close();
  }
}
