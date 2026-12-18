import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:injectable/injectable.dart';

import '../domain/speed_test.dart';

/// Measures against Cloudflare's speed test service over HTTPS. Only random
/// test data is sent. Nothing about the device or its files is uploaded.
@Injectable(as: SpeedTester)
class CloudflareSpeedTester implements SpeedTester {
  CloudflareSpeedTester(this.base, {this.budget = const SpeedBudget()});

  @factoryMethod
  CloudflareSpeedTester.cloudflare() : this(Uri.https('speed.cloudflare.com'));

  final Uri base;
  final SpeedBudget budget;

  @override
  Stream<SpeedProgress> run() {
    late final _Run run;
    final output = StreamController<SpeedProgress>(
      onListen: () => unawaited(run.start()),
      onCancel: () => run.cancel(),
    );
    run = _Run(base, budget, output);
    return output.stream;
  }
}

final class _Cancelled implements Exception {
  const _Cancelled();
}

class _Run {
  _Run(this.base, this.budget, this.output);
  final Uri base;
  final SpeedBudget budget;
  final StreamController<SpeedProgress> output;
  final _clients = <HttpClient>{};
  var _cancelled = false;
  var _bytes = 0;

  /// Requests of the largest size the service accepts with room to spare.
  static const _largest = 32 << 20;
  static const _chunk = 64 << 10;

  Future<void> start() async {
    try {
      final server = await _locate();
      if (server != null) _emit(SpeedServerFound(server));
      final (:ping, :jitter) = await _latency();
      final download = await _transfer(SpeedPhase.download);
      _emit(SpeedMeasured(SpeedPhase.download, download));
      final upload = await _transfer(SpeedPhase.upload);
      _emit(SpeedMeasured(SpeedPhase.upload, upload));
      _emit(
        SpeedDone(
          SpeedResult(
            ping: ping,
            jitter: jitter,
            download: download,
            upload: upload,
            bytes: _bytes,
            created: DateTime.now().toUtc(),
            server: server,
          ),
        ),
      );
    } on _Cancelled {
      // The listener is gone.
    } catch (error) {
      if (!_cancelled) output.addError(_failure(error));
    } finally {
      _closeAll();
      if (!_cancelled) await output.close();
    }
  }

  Future<void> cancel() async {
    _cancelled = true;
    _closeAll();
  }

  void _emit(SpeedProgress progress) {
    if (_cancelled) throw const _Cancelled();
    output.add(progress);
  }

  void _check() {
    if (_cancelled) throw const _Cancelled();
  }

  HttpClient _client(int connections) {
    _check();
    final client = HttpClient()
      ..maxConnectionsPerHost = connections
      ..connectionTimeout = budget.timeout
      ..autoUncompress = false
      ..userAgent = 'Toolix';
    _clients.add(client);
    return client;
  }

  void _close(HttpClient client) {
    _clients.remove(client);
    client.close(force: true);
  }

  void _closeAll() {
    for (final client in [..._clients]) {
      _close(client);
    }
  }

  /// Asks for the body as sent, so compression cannot change the count.
  static Future<HttpClientRequest> _get(HttpClient client, Uri uri) async =>
      (await client.getUrl(uri))
        ..headers.set(HttpHeaders.acceptEncodingHeader, 'identity');

  Uri _download(int bytes) =>
      base.replace(path: '/__down', queryParameters: {'bytes': '$bytes'});

  /// The serving location's airport code. Errors here mean the service
  /// cannot be reached, so the test reports the device as offline.
  Future<String?> _locate() async {
    final client = _client(1);
    try {
      final request = await _get(client, base.replace(path: '/cdn-cgi/trace'));
      final response = await request.close().timeout(budget.timeout);
      final body = await response
          .transform(const SystemEncoding().decoder)
          .join()
          .timeout(budget.timeout);
      if (response.statusCode != HttpStatus.ok) return null;
      // The trace also lists the device's address, which is not kept.
      final colo = RegExp(r'^colo=(\w+)$', multiLine: true).firstMatch(body);
      return colo?.group(1);
    } on IOException {
      // Includes failed lookups, refused connections, TLS and timeouts.
      _check();
      throw SpeedFailure.offline;
    } on TimeoutException {
      _check();
      throw SpeedFailure.offline;
    } finally {
      _close(client);
    }
  }

  /// Times empty requests on one kept-alive connection. The server's own
  /// processing time is subtracted, which leaves the network round trip.
  Future<({double ping, double jitter})> _latency() async {
    final client = _client(1);
    try {
      final samples = <double>[];
      int? port;
      for (var tries = 0; tries < budget.pings * 2; tries++) {
        if (samples.length == budget.pings) break;
        _check();
        final watch = Stopwatch()..start();
        final request = await _get(client, _download(0));
        final response = await request.close().timeout(budget.timeout);
        final elapsed = watch.elapsedMicroseconds / 1000;
        await response.drain<void>().timeout(budget.timeout);
        if (response.statusCode != HttpStatus.ok) throw SpeedFailure.server;
        // The first request and any reconnection also time a handshake.
        final local = response.connectionInfo?.localPort;
        if (tries == 0 || local != port) {
          port = local;
          continue;
        }
        samples.add(max(0, elapsed - serverTime(response.headers)));
        _emit(
          SpeedLatency(
            ping: median(samples),
            jitter: jitter(samples),
            done: samples.length / budget.pings,
          ),
        );
      }
      if (samples.length < max(2, budget.pings ~/ 4)) {
        throw SpeedFailure.server;
      }
      return (ping: median(samples), jitter: jitter(samples));
    } finally {
      _close(client);
    }
  }

  /// Downloads or uploads over several connections until the time limit or
  /// the data budget, and returns the steady rate in bits per second.
  Future<double> _transfer(SpeedPhase phase) async {
    final upload = phase == SpeedPhase.upload;
    final limit = upload ? budget.upload : budget.download;
    final client = _client(budget.streams);
    final watch = Stopwatch()..start();
    final marks = <ByteMark>[(at: Duration.zero, bytes: 0)];
    final payload = upload ? _randomBytes(_chunk) : null;
    // Bytes on the wire, for the data budget.
    var moved = 0;
    // Bytes known to have arrived, for the rate.
    var counted = 0;
    var stop = false;
    var running = budget.streams;
    var dropped = false;
    Object? failure;

    Future<void> receive() async {
      var size = 1 << 20;
      while (!stop) {
        final started = watch.elapsed;
        final request = await _get(client, _download(size));
        final response = await request.close();
        if (response.statusCode != HttpStatus.ok) throw SpeedFailure.server;
        await for (final chunk in response) {
          moved += chunk.length;
          counted += chunk.length;
          if (stop) break;
        }
        size = _next(size, watch.elapsed - started, _downloadTarget);
      }
    }

    Future<void> send() async {
      var size = 64 << 10;
      while (!stop) {
        final started = watch.elapsed;
        final request = await client.postUrl(base.replace(path: '/__up'))
          ..contentLength = size
          ..headers.contentType = ContentType.binary;
        for (var left = size; left > 0;) {
          if (stop) return;
          final count = min(left, _chunk);
          request.add(
            count == _chunk
                ? payload!
                : Uint8List.sublistView(payload!, 0, count),
          );
          await request.flush();
          moved += count;
          left -= count;
        }
        final response = await request.close();
        await response.drain<void>();
        if (response.statusCode != HttpStatus.ok) throw SpeedFailure.server;
        // Counted once the server confirms it. The device's send buffers
        // take data early and grow during the test, so counting what the
        // socket accepts would overstate the speed.
        counted += size;
        size = _next(size, watch.elapsed - started, _uploadTarget);
      }
    }

    final streams = [
      for (var i = 0; i < budget.streams; i++)
        (upload ? send() : receive())
            .catchError((Object error) {
              if (!stop) failure ??= error;
            })
            .whenComplete(() => running--),
    ];

    try {
      while (true) {
        await Future<void>.delayed(budget.tick);
        _check();
        marks.add((at: watch.elapsed, bytes: counted));
        final done = min(
          1.0,
          max(
            watch.elapsedMicroseconds / budget.phase.inMicroseconds,
            moved / limit,
          ),
        );
        _emit(
          SpeedThroughput(
            phase,
            rate: recentRate(marks),
            done: done,
            bytes: _bytes + moved,
          ),
        );
        if (done >= 1) break;
        if (running == 0) {
          dropped = true;
          break;
        }
      }
    } finally {
      stop = true;
      _close(client);
      await Future.wait(streams);
      _bytes += moved;
    }
    // Every connection failing before the end means the link dropped.
    if (failure case final error? when dropped) throw error;
    if (counted == 0) throw SpeedFailure.server;
    return steadyRate(marks);
  }

  /// Requests grow until they take about [target], so fast connections
  /// are not held back by waiting for each answer.
  static int _next(int size, Duration took, Duration target) =>
      took < target && size < _largest ? size * 2 : size;

  static const _downloadTarget = Duration(milliseconds: 1500);

  /// Short uploads keep the confirmed count close to the live one.
  static const _uploadTarget = Duration(milliseconds: 500);

  static Uint8List _randomBytes(int length) {
    final random = Random();
    return Uint8List.fromList([
      for (var i = 0; i < length; i++) random.nextInt(256),
    ]);
  }

  static SpeedFailure _failure(Object error) =>
      error is SpeedFailure ? error : SpeedFailure.server;
}

/// Milliseconds the server reports spending on the request.
double serverTime(HttpHeaders headers) {
  var total = 0.0;
  for (final value in headers['server-timing'] ?? const <String>[]) {
    for (final match in RegExp(r'dur=([\d.]+)').allMatches(value)) {
      total += double.tryParse(match.group(1)!) ?? 0;
    }
  }
  return total;
}
