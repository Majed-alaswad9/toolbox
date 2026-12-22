import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/features/network/data/https_probe.dart';
import 'package:toolix/features/network/data/monitor_history_store.dart';
import 'package:toolix/features/network/domain/monitor.dart';
import 'package:toolix/features/network/domain/network_info.dart';
import 'package:toolix/features/network/presentation/monitor_cubit.dart';
import 'package:toolix/features/network/presentation/monitor_screen.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

final t0 = DateTime.utc(2026, 12, 19, 9);
DateTime at(int seconds) => t0.add(Duration(seconds: seconds));
ProbeResult ok(int seconds, int ms) =>
    ProbeResult.ok(at(seconds), Duration(milliseconds: ms));
ProbeResult miss(int seconds, [ProbeFailure failure = ProbeFailure.timeout]) =>
    ProbeResult.failed(at(seconds), failure);

MonitorSession run(List<ProbeResult> results, [MonitorSession? from]) =>
    results.fold(
      from ?? MonitorSession.start(t0, Connection.wifi),
      (session, result) => session.withProbe(result),
    );

const onWifi = NetworkSnapshot(connection: Connection.wifi, online: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('session', () {
    test('latency, jitter and a single miss', () {
      final session = run([ok(0, 40), ok(2, 60), miss(4), ok(6, 50)]);
      expect(session.probes, 4);
      expect(session.failures, 1);
      expect(session.loss, .25);
      expect(session.averageLatency, const Duration(milliseconds: 50));
      expect(session.fastest, const Duration(milliseconds: 40));
      expect(session.slowest, const Duration(milliseconds: 60));
      // The miss breaks the chain: only 40 → 60 counts.
      expect(session.jitter, const Duration(milliseconds: 20));
      expect(session.outages, isEmpty);
      expect(session.uptimeAt(at(8)), 1);
      expect(session.events.single.kind, MonitorEventKind.started);
      expect(session.events.single.connection, Connection.wifi);
    });

    test('two misses in a row make an outage from the first', () {
      final down = run([ok(0, 40), miss(2, ProbeFailure.blocked), miss(4)]);
      expect(down.down, isTrue);
      expect(down.openOutage, Outage(at(2), failure: ProbeFailure.blocked));
      expect(down.events.last.kind, MonitorEventKind.lost);
      expect(down.events.last.at, at(2));
      expect(down.events.last.failure, ProbeFailure.blocked);
      expect(down.uptimeAt(at(10)), closeTo(.2, 1e-9));

      final back = run([miss(6), ok(12, 45)], down);
      expect(back.down, isFalse);
      expect(back.outages.single.end, at(12));
      expect(back.events.last.kind, MonitorEventKind.restored);
      expect(back.events.last.duration, const Duration(seconds: 10));
      expect(back.longestAt(at(20)), const Duration(seconds: 10));
      expect(back.uptimeAt(at(20)), closeTo(.5, 1e-9));
      expect(back.loss, 3 / 5);
    });

    test('the system reporting no connection is an outage at once', () {
      final lost = MonitorSession.start(
        t0,
        Connection.wifi,
      ).withProbe(ok(0, 40)).withConnection(Connection.none, at(3));
      expect(lost.down, isTrue);
      expect(lost.openOutage, Outage(at(3)));
      expect(lost.events.map((e) => e.kind), [
        MonitorEventKind.started,
        MonitorEventKind.connection,
        MonitorEventKind.lost,
      ]);
      // Failed checks during it don't open a second one.
      final still = run([miss(4, ProbeFailure.offline), miss(6)], lost);
      expect(still.outages, hasLength(1));
      final back = run([
        ok(9, 70),
      ], still.withConnection(Connection.cellular, at(8)));
      expect(back.changes, 2);
      expect(back.connection, Connection.cellular);
      expect(back.outages.single.lengthAt(at(99)), const Duration(seconds: 6));
      expect(back.withConnection(Connection.cellular, at(10)), same(back));
    });

    test('pausing stops the clock and ends an outage', () {
      final down = run([miss(0), miss(2)]);
      final paused = down.pause(at(5));
      expect(paused.paused, isTrue);
      expect(paused.down, isFalse);
      expect(paused.outages.single.end, at(5));
      expect(paused.withProbe(ok(6, 40)), same(paused));
      expect(paused.pause(at(7)), same(paused));
      final resumed = paused.resume(at(65));
      expect(resumed.monitoredAt(at(75)), const Duration(seconds: 15));
      expect(resumed.events.map((e) => e.kind).skip(1), [
        MonitorEventKind.lost,
        MonitorEventKind.paused,
        MonitorEventKind.resumed,
      ]);
      // The run of misses starts over after a pause.
      final once = run([miss(66)], resumed);
      expect(once.outages, hasLength(1));
      expect(once.resume(at(70)), same(once));
    });

    test('keeps the latest samples and events', () {
      final busy = run([
        for (var i = 0; i < MonitorSession.sampleLimit + 10; i++) ok(i, i),
      ]);
      expect(busy.samples, hasLength(MonitorSession.sampleLimit));
      expect(busy.samples.first.at, at(10));
      var flapping = MonitorSession.start(t0, Connection.wifi);
      for (var i = 0; i < MonitorSession.eventLimit; i++) {
        flapping = flapping.withConnection(
          i.isEven ? Connection.cellular : Connection.wifi,
          at(i),
        );
      }
      expect(flapping.events, hasLength(MonitorSession.eventLimit));
      expect(flapping.events.first.kind, MonitorEventKind.connection);
      expect(flapping.changes, MonitorSession.eventLimit);
    });

    test('summary', () {
      final session = run([ok(0, 40), miss(2), miss(4), ok(6, 60)]);
      expect(
        session.summaryAt(at(10)),
        MonitorSummary(
          started: t0,
          duration: const Duration(seconds: 10),
          uptime: .6,
          outages: 1,
          longest: const Duration(seconds: 4),
          latency: const Duration(milliseconds: 50),
          loss: .5,
          probes: 4,
          changes: 0,
        ),
      );
      final empty = MonitorSession.start(t0, Connection.none);
      expect(empty.uptimeAt(t0), isNull);
      expect(empty.loss, isNull);
      expect(empty.averageLatency, isNull);
      expect(empty.longestAt(t0), isNull);
    });
  });

  group('HTTPS probe', () {
    HttpOverrides? mocked;
    setUp(() {
      // The widget test binding answers every request with 400.
      mocked = HttpOverrides.current;
      HttpOverrides.global = null;
    });
    tearDown(() => HttpOverrides.global = mocked);

    Future<(HttpServer, List<int>)> serve(
      FutureOr<void> Function(HttpRequest request) answer,
    ) async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0)
        ..autoCompress = true;
      final ports = <int>[];
      server.listen((request) {
        ports.add(request.connectionInfo!.remotePort);
        expect(
          request.headers.value(HttpHeaders.acceptEncodingHeader),
          'identity',
        );
        answer(request);
      });
      addTearDown(() => server.close(force: true));
      return (server, ports);
    }

    HttpsProbe probeOf(HttpServer server, {Duration? timeout}) => HttpsProbe(
      Uri.http('127.0.0.1:${server.port}', '/cdn-cgi/trace'),
      timeout: timeout ?? const Duration(seconds: 5),
      now: () => t0,
    );

    test('answers over one kept-alive connection', () async {
      final (server, ports) = await serve(
        (request) => request.response
          ..write('fl=1\nip=203.0.113.7\ncolo=AMS\n')
          ..close(),
      );
      final probe = probeOf(server);
      addTearDown(probe.close);
      final results = [for (var i = 0; i < 3; i++) await probe.probe()];
      expect(results.every((r) => r.ok), isTrue);
      expect(results.first.at, t0);
      expect(results.first.latency, isNotNull);
      // The first check warms the connection up before it measures.
      expect(ports, hasLength(4));
      expect(ports.toSet(), hasLength(1));
    });

    test('a login page or redirect is blocked', () async {
      final (redirect, _) = await serve(
        (request) => request.response
          ..statusCode = HttpStatus.found
          ..headers.set(HttpHeaders.locationHeader, 'http://login.example/')
          ..close(),
      );
      final first = probeOf(redirect);
      addTearDown(first.close);
      expect((await first.probe()).failure, ProbeFailure.blocked);
      final (portal, _) = await serve(
        (request) => request.response
          ..write('<html>Sign in to Wi-Fi</html>')
          ..close(),
      );
      final second = probeOf(portal);
      addTearDown(second.close);
      expect((await second.probe()).failure, ProbeFailure.blocked);
    });

    test('offline and timeouts, then recovery', () async {
      final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = closed.port;
      await closed.close();
      final unreachable = HttpsProbe(Uri.http('127.0.0.1:$port'));
      addTearDown(unreachable.close);
      expect((await unreachable.probe()).failure, ProbeFailure.offline);

      var stall = true;
      final (server, ports) = await serve((request) {
        if (stall) return;
        request.response
          ..write('ip=1')
          ..close();
      });
      final probe = probeOf(server, timeout: const Duration(milliseconds: 300));
      addTearDown(probe.close);
      expect((await probe.probe()).failure, ProbeFailure.timeout);
      stall = false;
      // The stalled connection was dropped, so this one is new and warms up
      // again.
      expect((await probe.probe()).ok, isTrue);
      expect(ports, hasLength(3));
      expect(ports.toSet(), hasLength(2));
    });
  });

  group('history store', () {
    late Directory root;
    late MonitorHistoryStore store;
    setUpAll(sqfliteFfiInit);
    setUp(() async {
      root = await Directory.systemTemp.createTemp('toolix-monitor-');
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      store = MonitorHistoryStore(db);
    });
    tearDown(() async {
      await store.close();
      await root.delete(recursive: true);
    });

    test('keeps the newest summaries and clears them', () async {
      for (var i = 0; i < monitorHistoryLimit + 2; i++) {
        await store.record(
          MonitorSummary(
            // Read back in local time.
            started: at(i * 60).toLocal(),
            duration: Duration(seconds: i),
            outages: i,
            probes: i * 10,
            changes: 1,
            uptime: i.isEven ? .95 : null,
            longest: i.isEven ? const Duration(seconds: 4) : null,
            latency: i.isEven ? const Duration(microseconds: 42500) : null,
            loss: i.isEven ? .02 : null,
          ),
        );
      }
      await store.close();
      final recent = await store.recent();
      expect(recent, hasLength(monitorHistoryLimit));
      expect(recent.first.outages, monitorHistoryLimit + 1);
      expect(recent.first.uptime, isNull);
      expect(recent.last.outages, 2);
      expect(
        recent.last,
        MonitorSummary(
          started: at(120).toLocal(),
          duration: const Duration(seconds: 2),
          outages: 2,
          probes: 20,
          changes: 1,
          uptime: .95,
          longest: const Duration(seconds: 4),
          latency: const Duration(microseconds: 42500),
          loss: .02,
        ),
      );
      await store.clear();
      expect(await store.recent(), isEmpty);
    });
  });

  group('cubit', () {
    testWidgets('checks every 2 seconds and records the session', (
      tester,
    ) async {
      final probe = TestProbe();
      final history = MemoryMonitorHistory();
      final cubit = MonitorCubit(probe, TestNetwork(snapshot: onWifi), history);
      await cubit.initialize();
      await cubit.start();
      await tester.pump();
      expect(cubit.state.active, isTrue);
      expect(cubit.state.session!.connection, Connection.wifi);
      expect(probe.probes, 1);
      await tester.pump(MonitorCubit.interval);
      await tester.pump(MonitorCubit.interval);
      expect(probe.probes, 3);
      await cubit.start();
      expect(probe.probes, 3);

      await cubit.stop();
      expect(cubit.state.active, isFalse);
      expect(history.saved.single.probes, 3);
      expect(cubit.state.history, history.saved);
      await tester.pump(MonitorCubit.interval * 3);
      expect(probe.probes, 3);
      await cubit.close();
      expect(probe.closed, isTrue);
      expect(history.saved, hasLength(1));
    });

    testWidgets('pauses in the background', (tester) async {
      final probe = TestProbe();
      final cubit = MonitorCubit(
        probe,
        TestNetwork(snapshot: onWifi),
        MemoryMonitorHistory(),
      );
      await cubit.initialize();
      await cubit.start();
      await tester.pump();
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      expect(cubit.state.paused, isTrue);
      await tester.pump(MonitorCubit.interval * 5);
      expect(probe.probes, 1);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(cubit.state.paused, isFalse);
      expect(probe.probes, 2);
      expect(
        cubit.state.session!.events.map((e) => e.kind),
        containsAllInOrder([MonitorEventKind.paused, MonitorEventKind.resumed]),
      );
      await cubit.close();
    });

    testWidgets('follows connection changes', (tester) async {
      final network = TestNetwork(snapshot: onWifi);
      final cubit = MonitorCubit(TestProbe(), network, MemoryMonitorHistory());
      await cubit.start();
      network.snapshot = const NetworkSnapshot(connection: Connection.none);
      network.changed
        ..add(null)
        ..add(null);
      await tester.pump(MonitorCubit.settle);
      await tester.pump();
      expect(cubit.state.session!.connection, Connection.none);
      expect(cubit.state.session!.down, isTrue);
      expect(network.reads, 2);
      await cubit.close();
    });

    testWidgets('history failures still show the session', (tester) async {
      final history = MemoryMonitorHistory()..fail = true;
      final cubit = MonitorCubit(
        TestProbe(),
        TestNetwork()..readError = StateError('channel'),
        history,
      );
      await cubit.initialize();
      await cubit.start();
      await tester.pump();
      expect(cubit.state.session!.connection, Connection.none);
      await cubit.stop();
      expect(cubit.state.history, hasLength(1));
      await cubit.clearHistory();
      expect(cubit.state.history, isEmpty);
      await cubit.close();
    });
  });

  test('clock and percent text', () {
    final s = lookupAppLocalizations(const Locale('en'));
    expect(s.clock(const Duration(seconds: 42)), '0:42');
    expect(s.clock(const Duration(minutes: 12, seconds: 5)), '12:05');
    expect(
      s.clock(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1:02:03',
    );
    expect(s.percent(1), '100%');
    expect(s.percent(.9876), '98.8%');
    expect(s.percent(0), '0%');
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets(
        'connection monitor in ${language.name} / ${appearance.name}',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 780));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final probe = TestProbe();
          final history = MemoryMonitorHistory();
          await launch(
            tester,
            probe: probe,
            monitorHistory: history,
            network: TestNetwork(snapshot: onWifi),
            initial: Preferences(language: language, appearance: appearance),
          );
          final s = lookupAppLocalizations(Locale(language.name));
          await tapVisible(tester, find.text(s.categoryNetwork));
          await tapVisible(tester, find.text(s.toolMonitor));
          expect(find.byType(MonitorScreen), findsOneWidget);
          expect(find.text(s.monIdle), findsOneWidget);
          expect(probe.probes, 0);

          await tester.tap(find.text(s.monStart));
          await tester.pump();
          await tester.pump();
          expect(find.text(s.monOnline), findsOneWidget);
          expect(find.text(s.monChart), findsOneWidget);
          expect(find.text(s.monEventStarted(s.netWifi)), findsOneWidget);

          probe.queue.addAll([ProbeFailure.timeout, ProbeFailure.timeout]);
          await tester.pump(MonitorCubit.interval);
          await tester.pump(MonitorCubit.interval);
          expect(find.text(s.monDown), findsOneWidget);
          expect(
            find.text(s.monEventLostReason(s.monReasonTimeout)),
            findsOneWidget,
          );
          await tester.pump(MonitorCubit.interval);
          expect(find.text(s.monOnline), findsOneWidget);
          expect(find.textContaining(s.monEventRestored('')), findsOneWidget);
          expect(find.text(s.monUptime), findsOneWidget);
          // Two of four checks missed. Uptime follows the real clock here,
          // so only its label is checked.
          expect(find.text(s.percent(.5)), findsWidgets);

          await tester.ensureVisible(find.text(s.monStop));
          await tester.tap(find.text(s.monStop));
          await tester.pump();
          expect(find.text(s.monStopped), findsOneWidget);
          expect(history.saved.single.outages, 1);
          expect(history.saved.single.loss, .5);
          await tester.pump(MonitorCubit.interval * 2);
          expect(probe.probes, 4);
          await tapVisible(tester, find.text(s.monSessions));
          expect(find.textContaining(s.monOutageCount(1)), findsOneWidget);
          await tapVisible(tester, find.text(s.monClear));
          expect(find.text(s.monSessions), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
