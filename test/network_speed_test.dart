import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/network/data/cloudflare_speed_tester.dart';
import 'package:toolix/features/network/data/speed_history_store.dart';
import 'package:toolix/features/network/domain/speed_test.dart';
import 'package:toolix/features/network/presentation/speed_cubit.dart';
import 'package:toolix/features/network/presentation/speed_gauge.dart';
import 'package:toolix/features/network/presentation/speed_screen.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

final result = SpeedResult(
  ping: 18.4,
  jitter: 2.35,
  download: 94.2e6,
  upload: 12.1e6,
  bytes: 180000000,
  created: DateTime.utc(2026, 12, 18, 9, 30),
  server: 'AMS',
);

/// A stand-in for the speed service on this machine. Each answer claims
/// [serverMs] of processing in the same Server-Timing form Cloudflare uses.
class _Service {
  _Service._(this.server);
  final HttpServer server;
  var downStatus = HttpStatus.ok;
  var latencyDelay = Duration.zero;
  var serverMs = 0;
  var uploaded = 0;
  var requests = 0;

  static Future<_Service> start() async {
    final service = _Service._(
      // Compresses whenever the client allows it, as Cloudflare does.
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0)
        ..autoCompress = true,
    );
    service.server.listen(service._answer);
    return service;
  }

  Uri get base => Uri.http('127.0.0.1:${server.port}');

  Future<void> _answer(HttpRequest request) async {
    requests++;
    final response = request.response;
    try {
      switch (request.uri.path) {
        case '/cdn-cgi/trace':
          response.write('fl=1\nip=192.0.2.1\ncolo=AMS\nloc=NL\n');
        case '/__down':
          final bytes = int.parse(request.uri.queryParameters['bytes']!);
          if (bytes == 0) await Future<void>.delayed(latencyDelay);
          response
            ..statusCode = downStatus
            ..headers.set(
              'server-timing',
              'cfSpeedEdge;dur=${serverMs ~/ 2}, '
                  'cfSpeedWorker;dur=${serverMs - serverMs ~/ 2}',
            )
            ..headers.add('server-timing', 'cfL4;desc="?rtt=1"')
            ..contentLength = bytes;
          // Small pieces with pauses, like a real link.
          final piece = List.filled(16 << 10, 7);
          for (var left = bytes; left > 0; left -= piece.length) {
            response.add(left >= piece.length ? piece : piece.sublist(0, left));
            await response.flush();
            await Future<void>.delayed(const Duration(milliseconds: 1));
          }
        case '/__up':
          await for (final chunk in request) {
            uploaded += chunk.length;
          }
      }
      await response.close();
    } catch (_) {
      // The tester closed the connection.
    }
  }

  Future<void> close() => server.close(force: true);
}

const _quick = SpeedBudget(
  pings: 6,
  phase: Duration(milliseconds: 700),
  download: 1 << 30,
  upload: 1 << 30,
  streams: 2,
  tick: Duration(milliseconds: 50),
  timeout: Duration(seconds: 3),
);

void main() {
  test('ping is the median round trip and jitter the mean change', () {
    expect(median([30, 10, 20]), 20);
    expect(median([40, 10, 20, 30]), 25);
    expect(() => median([]), throwsArgumentError);
    expect(jitter([10, 14, 12, 12]), 2);
    expect(jitter([10]), 0);
  });

  test('throughput leaves out the ramp-up and smooths the gauge', () {
    // 1 MB per second for two seconds after a slow first second.
    final marks = <ByteMark>[
      (at: Duration.zero, bytes: 0),
      (at: const Duration(seconds: 1), bytes: 100000),
      (at: const Duration(seconds: 2), bytes: 1100000),
      (at: const Duration(seconds: 3), bytes: 2100000),
    ];
    expect(steadyRate(marks, warmUp: 1 / 3), 8e6);
    // A short phase keeps at least half of its marks.
    expect(steadyRate(marks, warmUp: .9), 8e6);
    expect(recentRate(marks), 8e6);
    expect(steadyRate(marks.take(1).toList()), 0);
    expect(recentRate(const []), 0);
  });

  test('the dial spreads slow and fast speeds evenly', () {
    expect(gaugeFraction(0), 0);
    expect(gaugeFraction(double.nan), 0);
    expect(gaugeFraction(1e6), closeTo(1 / 9, 1e-9));
    expect(gaugeFraction(7.5e6), closeTo(2.5 / 9, 1e-9));
    expect(gaugeFraction(1e9), 1);
    expect(gaugeFraction(5e9), 1);
  });

  test('connection uses follow speed, ping and jitter', () {
    expect(ConnectionUse.values.where((use) => use.fits(result)), [
      ConnectionUse.browsing,
      ConnectionUse.hdVideo,
      ConnectionUse.uhdVideo,
      ConnectionUse.videoCalls,
      ConnectionUse.gaming,
    ]);
    final laggy = SpeedResult(
      ping: 90,
      jitter: 40,
      download: 8e6,
      upload: 2e6,
      bytes: 0,
      created: result.created,
    );
    expect(ConnectionUse.values.where((use) => use.fits(laggy)), [
      ConnectionUse.browsing,
      ConnectionUse.hdVideo,
    ]);
  });

  group('Cloudflare tester', () {
    late _Service service;
    HttpOverrides? mocked;
    setUp(() async {
      // Widget tests answer every request with 400. These talk to a real
      // local server instead.
      mocked = HttpOverrides.current;
      HttpOverrides.global = null;
      service = await _Service.start();
    });
    tearDown(() async {
      HttpOverrides.global = mocked;
      await service.close();
    });

    test('measures every phase and subtracts server time from ping', () async {
      service
        ..latencyDelay = const Duration(milliseconds: 60)
        ..serverMs = 55;
      final events = await CloudflareSpeedTester(
        service.base,
        budget: _quick,
      ).run().toList();

      expect(events.first, isA<SpeedServerFound>());
      expect((events.first as SpeedServerFound).server, 'AMS');
      final kinds = events.map((event) => event.runtimeType).toSet();
      expect(
        kinds,
        containsAll([SpeedLatency, SpeedThroughput, SpeedMeasured, SpeedDone]),
      );
      final measured = events.whereType<SpeedMeasured>().toList();
      expect(measured.map((e) => e.phase), [
        SpeedPhase.download,
        SpeedPhase.upload,
      ]);
      final phases = events.whereType<SpeedThroughput>().map((e) => e.phase);
      expect(phases.first, SpeedPhase.download);
      expect(phases.last, SpeedPhase.upload);
      expect(events.last, isA<SpeedDone>());

      final done = (events.last as SpeedDone).result;
      // Each answer waited 60 ms, of which the server claimed 55.
      expect(done.ping, inInclusiveRange(0, 50));
      expect(done.jitter, greaterThanOrEqualTo(0));
      expect(done.download, greaterThan(0));
      expect(done.upload, greaterThan(0));
      expect(service.uploaded, greaterThan(0));
      expect(done.bytes, greaterThan(service.uploaded ~/ 2));
      expect(done.server, 'AMS');
      expect(measured.first.rate, done.download);
      expect(measured.last.rate, done.upload);
    });

    test('stops at the data budget before the time limit', () async {
      final watch = Stopwatch()..start();
      final events = await CloudflareSpeedTester(
        service.base,
        budget: const SpeedBudget(
          pings: 3,
          phase: Duration(seconds: 20),
          download: 1 << 20,
          upload: 1 << 20,
          streams: 2,
          tick: Duration(milliseconds: 50),
        ),
      ).run().toList();
      expect(events.last, isA<SpeedDone>());
      expect(watch.elapsed, lessThan(const Duration(seconds: 15)));
    });

    test('an unreachable server reports the device as offline', () async {
      final port = service.server.port;
      await service.close();
      final run = CloudflareSpeedTester(
        Uri.http('127.0.0.1:$port'),
        budget: _quick,
      ).run();
      await expectLater(run, emitsError(SpeedFailure.offline));
    });

    test('a failing server stops the test', () async {
      service.downStatus = HttpStatus.internalServerError;
      final run = CloudflareSpeedTester(service.base, budget: _quick).run();
      await expectLater(run, emitsThrough(emitsError(SpeedFailure.server)));
    });

    test('cancelling stops the test at once', () async {
      final started = Completer<void>();
      var after = 0;
      final subscription = CloudflareSpeedTester(service.base, budget: _quick)
          .run()
          .listen((event) {
            if (started.isCompleted) after++;
            if (event is SpeedThroughput && !started.isCompleted) {
              started.complete();
            }
          });
      await started.future;
      await subscription.cancel().timeout(const Duration(seconds: 1));
      final asked = service.requests;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      // The connections are closed, so no request follows and nothing more
      // is reported.
      expect(service.requests, asked);
      expect(after, 0);
    });
  });

  group('history store', () {
    late Directory root;
    late SpeedHistoryStore store;
    setUpAll(sqfliteFfiInit);
    setUp(() async {
      root = await Directory.systemTemp.createTemp('toolix-speed-');
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      store = SpeedHistoryStore(db);
    });
    tearDown(() async {
      await store.close();
      await root.delete(recursive: true);
    });

    test('keeps the newest results after reopening', () async {
      for (var i = 0; i < speedHistoryLimit + 2; i++) {
        await store.record(
          SpeedResult(
            ping: i.toDouble(),
            jitter: 1,
            download: 50e6,
            upload: 10e6,
            bytes: i,
            created: result.created.add(Duration(minutes: i)),
            server: i.isEven ? 'AMS' : null,
          ),
        );
      }
      await store.close();
      final recent = await store.recent();
      expect(recent, hasLength(speedHistoryLimit));
      expect(recent.first.bytes, speedHistoryLimit + 1);
      expect(recent.first.server, isNull);
      expect(
        recent.first.created,
        result.created.add(const Duration(minutes: 11)),
      );
      expect(recent.last.bytes, 2);
      expect(recent.last.server, 'AMS');
    });
  });

  group('cubit', () {
    test('runs a test, records it and starts again', () async {
      final tester = TestSpeedTester();
      final history = MemorySpeedHistory();
      final cubit = SpeedTestCubit(tester, history);
      await cubit.initialize();
      cubit.start();
      expect(cubit.state.stage, SpeedStage.latency);
      // A second tap while running is ignored.
      cubit.start();
      expect(tester.runs, hasLength(1));

      tester.current.add(
        const SpeedThroughput(
          SpeedPhase.download,
          rate: 40e6,
          done: .5,
          bytes: 9,
        ),
      );
      await pumpEventQueue();
      expect(cubit.state.stage, SpeedStage.download);
      expect(cubit.state.gauge, 40e6);
      expect(cubit.state.downloadTrace, [40e6]);
      tester.current
        ..add(const SpeedMeasured(SpeedPhase.download, 38e6))
        ..add(
          const SpeedThroughput(
            SpeedPhase.upload,
            rate: 9e6,
            done: .1,
            bytes: 10,
          ),
        );
      await pumpEventQueue();
      // The finished download stays shown while the upload runs.
      expect(cubit.state.download, 38e6);
      expect(cubit.state.gauge, 9e6);
      expect(cubit.state.uploadTrace, [9e6]);

      tester.finish(result);
      await pumpEventQueue();
      expect(cubit.state.stage, SpeedStage.done);
      expect(cubit.state.result, result);
      expect(cubit.state.gauge, result.download);
      expect(cubit.state.server, 'AMS');
      expect(cubit.state.history, [result]);
      expect(history.results, [result]);

      cubit.start();
      expect(cubit.state.stage, SpeedStage.latency);
      expect(cubit.state.download, isNull);
      expect(cubit.state.history, [result]);
      await cubit.close();
      expect(tester.cancelled, 1);
    });

    test('a failure keeps the readings so far and allows a retry', () async {
      final tester = TestSpeedTester();
      final cubit = SpeedTestCubit(tester, MemorySpeedHistory());
      cubit.start();
      tester.current
        ..add(const SpeedLatency(ping: 20, jitter: 1, done: 1))
        ..addError(SpeedFailure.offline);
      await pumpEventQueue();
      expect(cubit.state.stage, SpeedStage.idle);
      expect(cubit.state.failure, SpeedFailure.offline);
      expect(cubit.state.ping, 20);
      cubit.start();
      expect(cubit.state.failure, isNull);
      expect(tester.runs, hasLength(2));
      await cubit.close();
    });

    test('stopping cancels the test and forgets it', () async {
      final tester = TestSpeedTester();
      final cubit = SpeedTestCubit(tester, MemorySpeedHistory([result]));
      await cubit.initialize();
      cubit.start();
      tester.current.add(const SpeedLatency(ping: 20, jitter: 1, done: .5));
      await pumpEventQueue();
      await cubit.cancel();
      expect(tester.cancelled, 1);
      expect(cubit.state, SpeedState(history: [result]));
      await cubit.close();
    });

    test('unreadable history still shows and runs tests', () async {
      final tester = TestSpeedTester();
      final history = MemorySpeedHistory()..fail = true;
      final cubit = SpeedTestCubit(tester, history);
      await cubit.initialize();
      expect(cubit.state.history, isEmpty);
      cubit.start();
      tester.finish(result);
      await pumpEventQueue();
      expect(cubit.state.result, result);
      await cubit.close();
    });
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets('speed test in ${language.name} / ${appearance.name}', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final speed = TestSpeedTester();
        final earlier = SpeedResult(
          ping: 31,
          jitter: 4,
          download: 8.5e6,
          upload: 1.25e6,
          bytes: 50000000,
          created: DateTime.utc(2026, 12, 1, 18),
        );
        await launch(
          tester,
          speed: speed,
          speedHistory: MemorySpeedHistory([earlier]),
          initial: Preferences(language: language, appearance: appearance),
        );
        final s = lookupAppLocalizations(Locale(language.name));
        await tapVisible(tester, find.text(s.categoryNetwork));
        await tapVisible(tester, find.text(s.toolSpeed));
        expect(find.byType(SpeedScreen), findsOneWidget);
        expect(find.text(s.speedIdle), findsOneWidget);
        expect(find.text(s.speedRecent), findsOneWidget);
        expect(
          find.text(s.speedPrivacy(s.fileSize(const SpeedBudget().bytes))),
          findsOneWidget,
        );

        await tapVisible(tester, find.text(s.speedStart));
        await tester.pump();
        expect(find.text(s.speedMeasuringPing), findsOneWidget);
        speed.current.add(const SpeedServerFound('AMS'));
        speed.current.add(
          const SpeedThroughput(
            SpeedPhase.download,
            rate: 52.5e6,
            done: .4,
            bytes: 1,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text(s.speedServer('AMS')), findsOneWidget);
        expect(find.text(s.speedMeasuringDownload), findsOneWidget);
        expect(find.text(s.mbps(52.5e6)), findsWidgets);

        await tapVisible(tester, find.text(s.speedStop));
        expect(find.text(s.speedIdle), findsOneWidget);
        expect(speed.cancelled, 1);

        await tapVisible(tester, find.text(s.speedStart));
        await tester.pump();
        speed.finish(result);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text(s.mbps(result.download)), findsWidgets);
        expect(find.text(s.mbps(result.upload)), findsWidgets);
        expect(find.text(s.millis(result.ping)), findsOneWidget);
        expect(find.text(s.millis(result.jitter, digits: 1)), findsOneWidget);
        expect(find.text(s.useGaming), findsOneWidget);
        expect(find.text(s.speedFits), findsNWidgets(5));
        // The new result is listed above the earlier one.
        expect(
          find.text('${s.mbps(earlier.download)} ${s.speedMbps}'),
          findsOneWidget,
        );
        await tapVisible(tester, find.text(s.speedAgain));
        expect(speed.runs, hasLength(3));
        speed.current.addError(SpeedFailure.offline);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text(s.speedOffline), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
