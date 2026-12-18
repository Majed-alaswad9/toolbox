import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:injectable/injectable.dart';

import '../domain/monitor.dart';

/// Fetches Cloudflare's small trace page over one kept-alive HTTPS
/// connection. Latency runs from sending the request to the end of the
/// answer, on a connection that is already open. A redirect or a page without the trace fields counts as blocked,
/// which is how a Wi-Fi login page shows up.
@Injectable(as: ConnectionProbe)
class HttpsProbe implements ConnectionProbe {
  HttpsProbe(
    this.target, {
    this.timeout = const Duration(seconds: 5),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  @factoryMethod
  HttpsProbe.cloudflare()
    : this(Uri.https('speed.cloudflare.com', '/cdn-cgi/trace'));

  final Uri target;
  final Duration timeout;
  final DateTime Function() _now;

  late HttpClient _client = _open();

  static const _idle = Duration(seconds: 15);

  HttpClient _open() => HttpClient()
    ..connectionTimeout = timeout
    ..idleTimeout = _idle
    ..userAgent = 'Toolix';

  /// When the kept-alive connection last answered.
  DateTime? _answered;

  @override
  Future<ProbeResult> probe() async {
    final at = _now();
    try {
      final last = _answered;
      if (last == null || DateTime.now().difference(last) >= _idle) {
        // Opening the connection would count the handshake as latency, so
        // the first answer only warms it up.
        if (await _fetch() case final failure?) {
          return ProbeResult.failed(at, failure);
        }
      }
      final watch = Stopwatch()..start();
      final failure = await _fetch();
      watch.stop();
      return failure == null
          ? ProbeResult.ok(at, watch.elapsed)
          : ProbeResult.failed(at, failure);
    } on TimeoutException {
      // A stalled connection would delay every later check.
      _reset();
      return ProbeResult.failed(at, ProbeFailure.timeout);
    } on IOException {
      _reset();
      return ProbeResult.failed(at, ProbeFailure.offline);
    } on FormatException {
      return ProbeResult.failed(at, ProbeFailure.blocked);
    }
  }

  /// Null when the trace page answered.
  Future<ProbeFailure?> _fetch() async {
    final request = await _client.getUrl(target).timeout(timeout)
      ..followRedirects = false
      ..headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
    final response = await request.close().timeout(timeout);
    final body = await response.transform(utf8.decoder).join().timeout(timeout);
    if (response.statusCode != HttpStatus.ok || !body.contains('ip=')) {
      return ProbeFailure.blocked;
    }
    _answered = DateTime.now();
    return null;
  }

  void _reset() {
    _answered = null;
    _client.close(force: true);
    _client = _open();
  }

  @override
  void close() => _client.close(force: true);
}
