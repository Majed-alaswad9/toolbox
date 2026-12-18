import 'dart:math';

import 'package:equatable/equatable.dart';

import 'network_info.dart';

/// Why one check of the internet failed.
enum ProbeFailure {
  /// No route or the connection was refused or reset.
  offline,

  /// No answer within the time limit.
  timeout,

  /// Something other than the expected page answered, such as a Wi-Fi
  /// login page.
  blocked,
}

/// One check of the internet.
final class ProbeResult extends Equatable {
  const ProbeResult.ok(this.at, Duration this.latency) : failure = null;
  const ProbeResult.failed(this.at, ProbeFailure this.failure) : latency = null;

  final DateTime at;
  final Duration? latency;
  final ProbeFailure? failure;

  bool get ok => failure == null;

  @override
  List<Object?> get props => [at, latency, failure];
}

/// Checks once that the internet answers.
abstract interface class ConnectionProbe {
  Future<ProbeResult> probe();

  /// Releases kept-alive connections.
  void close();
}

/// A stretch without internet.
final class Outage extends Equatable {
  const Outage(this.start, {this.end, this.failure});
  final DateTime start;

  /// Null while it lasts.
  final DateTime? end;

  /// Null when the system reported no connection at all.
  final ProbeFailure? failure;

  Duration lengthAt(DateTime now) => (end ?? now).difference(start);

  Outage endAt(DateTime at) => Outage(start, end: at, failure: failure);

  @override
  List<Object?> get props => [start, end, failure];
}

enum MonitorEventKind { started, connection, lost, restored, paused, resumed }

final class MonitorEvent extends Equatable {
  const MonitorEvent(
    this.kind,
    this.at, {
    this.connection,
    this.failure,
    this.duration,
  });

  final MonitorEventKind kind;
  final DateTime at;

  /// The connection after a change, or when monitoring started.
  final Connection? connection;
  final ProbeFailure? failure;

  /// How long the outage lasted, for [MonitorEventKind.restored].
  final Duration? duration;

  @override
  List<Object?> get props => [kind, at, connection, failure, duration];
}

/// One monitoring session. Every change returns a new session.
final class MonitorSession extends Equatable {
  const MonitorSession._({
    required this.started,
    required this.connection,
    this.activeSince,
    this.monitored = Duration.zero,
    this.probes = 0,
    this.failures = 0,
    this.latencyTotal = Duration.zero,
    this.fastest,
    this.slowest,
    this.jitterTotal = Duration.zero,
    this.jitterCount = 0,
    this.previous,
    this.streak = 0,
    this.firstMiss,
    this.outages = const [],
    this.events = const [],
    this.samples = const [],
    this.changes = 0,
  });

  factory MonitorSession.start(DateTime at, Connection connection) =>
      MonitorSession._(
        started: at,
        connection: connection,
        activeSince: at,
        events: [
          MonitorEvent(MonitorEventKind.started, at, connection: connection),
        ],
      );

  /// Failed checks in a row that make an outage. A single miss only counts
  /// as loss.
  static const outageAfter = 2;

  /// Samples kept for the chart: five minutes at one every two seconds.
  static const sampleLimit = 150;

  /// Events kept for the timeline.
  static const eventLimit = 100;

  final DateTime started;
  final Connection connection;

  /// When monitoring last resumed. Null while paused.
  final DateTime? activeSince;

  /// Time monitored before [activeSince].
  final Duration monitored;
  final int probes;
  final int failures;
  final Duration latencyTotal;
  final Duration? fastest;
  final Duration? slowest;
  final Duration jitterTotal;
  final int jitterCount;

  /// The last successful latency, for jitter.
  final Duration? previous;

  /// Failed checks in a row.
  final int streak;

  /// The check that began the current run of failures.
  final ProbeResult? firstMiss;

  /// Oldest first. The last may still be open.
  final List<Outage> outages;

  /// Oldest first.
  final List<MonitorEvent> events;

  /// The latest checks, oldest first.
  final List<ProbeResult> samples;

  /// Connection type changes.
  final int changes;

  bool get paused => activeSince == null;
  Outage? get openOutage =>
      outages.isNotEmpty && outages.last.end == null ? outages.last : null;
  bool get down => openOutage != null;
  int get successes => probes - failures;

  Duration? get averageLatency =>
      successes == 0 ? null : latencyTotal ~/ successes;

  /// Mean change between consecutive successful checks.
  Duration? get jitter => jitterCount == 0 ? null : jitterTotal ~/ jitterCount;

  /// Share of checks that failed, from 0 to 1.
  double? get loss => probes == 0 ? null : failures / probes;

  Duration monitoredAt(DateTime now) =>
      monitored +
      (activeSince == null ? Duration.zero : now.difference(activeSince!));

  Duration downtimeAt(DateTime now) => outages.fold(
    Duration.zero,
    (total, outage) => total + outage.lengthAt(now),
  );

  /// Share of monitored time with internet, from 0 to 1.
  double? uptimeAt(DateTime now) {
    final total = monitoredAt(now);
    if (total <= Duration.zero) return null;
    final down = downtimeAt(now).inMicroseconds / total.inMicroseconds;
    return max(0, 1 - down);
  }

  Duration? longestAt(DateTime now) => outages.isEmpty
      ? null
      : outages.map((o) => o.lengthAt(now)).reduce((a, b) => a > b ? a : b);

  MonitorSession withProbe(ProbeResult result) {
    if (paused) return this;
    final samples = _keep([...this.samples, result], sampleLimit);
    if (result.latency case final latency?) {
      final change = previous == null ? null : (latency - previous!).abs();
      final open = openOutage;
      return _copy(
        probes: probes + 1,
        latencyTotal: latencyTotal + latency,
        fastest: fastest == null || latency < fastest! ? latency : fastest,
        slowest: slowest == null || latency > slowest! ? latency : slowest,
        jitterTotal: change == null ? jitterTotal : jitterTotal + change,
        jitterCount: change == null ? jitterCount : jitterCount + 1,
        previous: () => latency,
        streak: 0,
        firstMiss: () => null,
        samples: samples,
        outages: open == null
            ? outages
            : [...outages.take(outages.length - 1), open.endAt(result.at)],
        events: open == null
            ? events
            : _event(
                MonitorEvent(
                  MonitorEventKind.restored,
                  result.at,
                  duration: open.lengthAt(result.at),
                ),
              ),
      );
    }
    final streak = this.streak + 1;
    final first = firstMiss ?? result;
    final opens = !down && streak >= outageAfter;
    return _copy(
      probes: probes + 1,
      failures: failures + 1,
      streak: streak,
      firstMiss: () => first,
      // A gap breaks the jitter chain.
      previous: () => null,
      samples: samples,
      outages: opens
          ? [...outages, Outage(first.at, failure: first.failure)]
          : outages,
      events: opens
          ? _event(
              MonitorEvent(
                MonitorEventKind.lost,
                first.at,
                failure: first.failure,
              ),
            )
          : events,
    );
  }

  /// Records a change of connection type reported by the system.
  MonitorSession withConnection(Connection connection, DateTime at) {
    if (connection == this.connection) return this;
    final lost = connection == Connection.none && !down && !paused;
    return _copy(
      connection: connection,
      changes: changes + 1,
      outages: lost ? [...outages, Outage(at)] : outages,
      events: _event(
        MonitorEvent(MonitorEventKind.connection, at, connection: connection),
        then: lost ? MonitorEvent(MonitorEventKind.lost, at) : null,
      ),
    );
  }

  /// Stops the clock. An outage in progress ends here, because nothing is
  /// known about the time in the background.
  MonitorSession pause(DateTime at) {
    if (paused) return this;
    final open = openOutage;
    return _copy(
      activeSince: () => null,
      monitored: monitored + at.difference(activeSince!),
      streak: 0,
      firstMiss: () => null,
      previous: () => null,
      outages: open == null
          ? outages
          : [...outages.take(outages.length - 1), open.endAt(at)],
      events: _event(MonitorEvent(MonitorEventKind.paused, at)),
    );
  }

  MonitorSession resume(DateTime at) {
    if (!paused) return this;
    return _copy(
      activeSince: () => at,
      events: _event(MonitorEvent(MonitorEventKind.resumed, at)),
    );
  }

  MonitorSummary summaryAt(DateTime now) => MonitorSummary(
    started: started,
    duration: monitoredAt(now),
    uptime: uptimeAt(now),
    outages: outages.length,
    longest: longestAt(now),
    latency: averageLatency,
    loss: loss,
    probes: probes,
    changes: changes,
  );

  List<MonitorEvent> _event(MonitorEvent event, {MonitorEvent? then}) =>
      _keep([...events, event, ?then], eventLimit);

  static List<T> _keep<T>(List<T> items, int limit) =>
      items.length <= limit ? items : items.sublist(items.length - limit);

  MonitorSession _copy({
    Connection? connection,
    DateTime? Function()? activeSince,
    Duration? monitored,
    int? probes,
    int? failures,
    Duration? latencyTotal,
    Duration? fastest,
    Duration? slowest,
    Duration? jitterTotal,
    int? jitterCount,
    Duration? Function()? previous,
    int? streak,
    ProbeResult? Function()? firstMiss,
    List<Outage>? outages,
    List<MonitorEvent>? events,
    List<ProbeResult>? samples,
    int? changes,
  }) => MonitorSession._(
    started: started,
    connection: connection ?? this.connection,
    activeSince: activeSince == null ? this.activeSince : activeSince(),
    monitored: monitored ?? this.monitored,
    probes: probes ?? this.probes,
    failures: failures ?? this.failures,
    latencyTotal: latencyTotal ?? this.latencyTotal,
    fastest: fastest ?? this.fastest,
    slowest: slowest ?? this.slowest,
    jitterTotal: jitterTotal ?? this.jitterTotal,
    jitterCount: jitterCount ?? this.jitterCount,
    previous: previous == null ? this.previous : previous(),
    streak: streak ?? this.streak,
    firstMiss: firstMiss == null ? this.firstMiss : firstMiss(),
    outages: outages ?? this.outages,
    events: events ?? this.events,
    samples: samples ?? this.samples,
    changes: changes ?? this.changes,
  );

  @override
  List<Object?> get props => [
    started,
    connection,
    activeSince,
    monitored,
    probes,
    failures,
    latencyTotal,
    fastest,
    slowest,
    jitterTotal,
    jitterCount,
    previous,
    streak,
    firstMiss,
    outages,
    events,
    samples,
    changes,
  ];
}

/// What is kept of a finished session.
final class MonitorSummary extends Equatable {
  const MonitorSummary({
    required this.started,
    required this.duration,
    required this.outages,
    required this.probes,
    required this.changes,
    this.uptime,
    this.longest,
    this.latency,
    this.loss,
  });

  final DateTime started;

  /// Time monitored, without pauses.
  final Duration duration;
  final double? uptime;
  final int outages;
  final Duration? longest;
  final Duration? latency;
  final double? loss;
  final int probes;
  final int changes;

  @override
  List<Object?> get props => [
    started,
    duration,
    uptime,
    outages,
    longest,
    latency,
    loss,
    probes,
    changes,
  ];
}

abstract interface class MonitorHistory {
  Future<void> record(MonitorSummary summary);

  /// Newest first.
  Future<List<MonitorSummary>> recent();
  Future<void> clear();
}

const monitorHistoryLimit = 10;

/// Measured: about 970 bytes a check over 151 checks, plus packet headers,
/// at one check every two seconds.
const monitorBytesPerHour = 2100000;
