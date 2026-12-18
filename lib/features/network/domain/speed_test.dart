import 'dart:math';

import 'package:equatable/equatable.dart';

/// The parts of a speed test, in the order they run.
enum SpeedPhase { latency, download, upload }

enum SpeedFailure implements Exception {
  /// The server could not be reached at all.
  offline,

  /// The server was reached but stopped answering or answered too little.
  server,
}

/// One finished test. Speeds are in bits per second, times in milliseconds.
final class SpeedResult extends Equatable {
  const SpeedResult({
    required this.ping,
    required this.jitter,
    required this.download,
    required this.upload,
    required this.bytes,
    required this.created,
    this.server,
  });

  final double ping;
  final double jitter;
  final double download;
  final double upload;

  /// Data sent and received by the whole test.
  final int bytes;
  final DateTime created;

  /// The test server's location, such as an airport code.
  final String? server;

  @override
  List<Object?> get props => [
    ping,
    jitter,
    download,
    upload,
    bytes,
    created,
    server,
  ];
}

/// What a running test reports. [SpeedDone] is always last.
sealed class SpeedProgress {
  const SpeedProgress();
}

final class SpeedServerFound extends SpeedProgress {
  const SpeedServerFound(this.server);
  final String server;
}

final class SpeedLatency extends SpeedProgress {
  const SpeedLatency({
    required this.ping,
    required this.jitter,
    required this.done,
  });

  /// Running median and jitter of the samples so far.
  final double ping;
  final double jitter;

  /// Share of the latency samples taken, from 0 to 1.
  final double done;
}

final class SpeedThroughput extends SpeedProgress {
  const SpeedThroughput(
    this.phase, {
    required this.rate,
    required this.done,
    required this.bytes,
  });
  final SpeedPhase phase;

  /// Bits per second over the last second.
  final double rate;

  /// Share of the phase's time or data budget used, from 0 to 1.
  final double done;

  /// Data moved by the whole test so far.
  final int bytes;
}

/// The steady rate of a finished download or upload, in bits per second.
final class SpeedMeasured extends SpeedProgress {
  const SpeedMeasured(this.phase, this.rate);
  final SpeedPhase phase;
  final double rate;
}

final class SpeedDone extends SpeedProgress {
  const SpeedDone(this.result);
  final SpeedResult result;
}

/// How much a test may measure. Fast connections end on the data budget,
/// slow ones on the time limit.
final class SpeedBudget {
  const SpeedBudget({
    this.pings = 20,
    this.phase = const Duration(seconds: 10),
    this.download = 250000000,
    this.upload = 120000000,
    this.streams = 4,
    this.tick = const Duration(milliseconds: 200),
    this.timeout = const Duration(seconds: 10),
  });

  /// Round trips timed for ping and jitter.
  final int pings;

  /// Longest download or upload.
  final Duration phase;

  /// Most bytes received, then sent.
  final int download;
  final int upload;

  /// Parallel connections, so one TCP stream does not limit the result.
  final int streams;

  /// How often the gauge moves.
  final Duration tick;

  /// Longest wait for the server to answer.
  final Duration timeout;

  /// The most data one test can use.
  int get bytes => download + upload;
}

/// Measures the connection. Cancelling the subscription stops the test and
/// closes its connections. Errors are [SpeedFailure]s.
abstract interface class SpeedTester {
  Stream<SpeedProgress> run();
}

/// Results kept on the device. Older ones are deleted.
const speedHistoryLimit = 10;

/// Finished tests, newest first.
abstract interface class SpeedHistory {
  Future<void> record(SpeedResult result);
  Future<List<SpeedResult>> recent();
}

/// The middle value, which ignores the occasional slow round trip.
double median(List<double> values) {
  if (values.isEmpty) throw ArgumentError.value(values, 'values');
  final sorted = [...values]..sort();
  final middle = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[middle]
      : (sorted[middle - 1] + sorted[middle]) / 2;
}

/// Mean difference between consecutive round trips, as in RFC 3550.
double jitter(List<double> samples) {
  if (samples.length < 2) return 0;
  var sum = 0.0;
  for (var i = 1; i < samples.length; i++) {
    sum += (samples[i] - samples[i - 1]).abs();
  }
  return sum / (samples.length - 1);
}

/// Transfer progress as total bytes at a time since the phase started.
typedef ByteMark = ({Duration at, int bytes});

/// Bits per second after the connections have ramped up.
///
/// TCP starts slowly, so the first [warmUp] share of the phase is left out.
/// A short phase, such as one that hit its data budget, keeps at least
/// half of its marks.
double steadyRate(List<ByteMark> marks, {double warmUp = .3}) {
  if (marks.length < 2) return 0;
  final last = marks.last;
  final cut = last.at * warmUp;
  final from = min(
    max(0, marks.lastIndexWhere((mark) => mark.at <= cut)),
    marks.length ~/ 2,
  );
  final first = marks[from];
  final seconds = (last.at - first.at).inMicroseconds / 1e6;
  if (seconds <= 0) return 0;
  return (last.bytes - first.bytes) * 8 / seconds;
}

/// Bits per second over roughly the last [window], for a steady live gauge.
double recentRate(
  List<ByteMark> marks, {
  Duration window = const Duration(seconds: 1),
}) {
  if (marks.length < 2) return 0;
  final last = marks.last;
  final start = marks.lastWhere(
    (mark) => last.at - mark.at >= window,
    orElse: () => marks.first,
  );
  final seconds = (last.at - start.at).inMicroseconds / 1e6;
  if (seconds <= 0) return 0;
  return (last.bytes - start.bytes) * 8 / seconds;
}

/// Everyday uses and the connection each one needs. The speeds follow the
/// common streaming and video call guidance, and the delays what fast games
/// tolerate. They are a guide, not a promise.
enum ConnectionUse {
  browsing(download: 1e6, upload: .5e6, ping: 300, jitter: 100),
  hdVideo(download: 5e6, upload: 0, ping: 300, jitter: 100),
  uhdVideo(download: 25e6, upload: 0, ping: 300, jitter: 100),
  videoCalls(download: 3e6, upload: 3e6, ping: 150, jitter: 30),
  gaming(download: 3e6, upload: 1e6, ping: 60, jitter: 15);

  const ConnectionUse({
    required this.download,
    required this.upload,
    required this.ping,
    required this.jitter,
  });
  final double download;
  final double upload;
  final double ping;
  final double jitter;

  bool fits(SpeedResult result) =>
      result.download >= download &&
      result.upload >= upload &&
      result.ping <= ping &&
      result.jitter <= jitter;
}
