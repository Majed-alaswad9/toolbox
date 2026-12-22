import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/features/network/data/local_network.dart';
import 'package:toolix/features/network/domain/network_info.dart';
import 'package:toolix/features/network/domain/speed_test.dart';
import 'package:toolix/features/network/presentation/network_info_cubit.dart';
import 'package:toolix/features/network/presentation/network_info_screen.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

const home = WifiDetails(
  interface: 'wlan0',
  addresses: LocalAddresses(ipv4: ['192.168.1.23'], ipv6: ['2001:db8::23']),
  gateway: '192.168.1.1',
  dns: ['1.1.1.1'],
  rssi: -58,
  frequency: 5180,
  linkSpeed: 866,
  standard: 6,
);

const phone = CellularDetails(
  sim: true,
  carrier: 'Carrier One',
  dataEnabled: true,
  radio: 'android:13',
  signal: 3,
  roaming: false,
  interface: 'rmnet0',
);

const onWifi = NetworkSnapshot(
  connection: Connection.wifi,
  vpn: true,
  online: true,
  metered: false,
  active: LocalAddresses(ipv4: ['10.8.0.2']),
  wifi: home,
  cellular: phone,
);

class _Interface implements NetworkInterface {
  _Interface(this.name, List<String> addresses)
    : addresses = [for (final a in addresses) _Address(InternetAddress(a))];
  @override
  final String name;
  @override
  final List<InterfaceAddress> addresses;
  @override
  int get index => 0;
}

/// The parts of an interface address that are read.
class _Address implements InterfaceAddress {
  _Address(this._inner);
  final InternetAddress _inner;
  @override
  String get address => _inner.address;
  @override
  InternetAddressType get type => _inner.type;
  @override
  bool get isLinkLocal => _inner.isLinkLocal;
  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('details', () {
    test('Wi-Fi band, channel, signal and standard', () {
      expect(home.band, WifiBand.ghz5);
      expect(home.channel, 36);
      expect(home.quality, SignalQuality.good);
      expect(home.standardName, 'Wi-Fi 6 (802.11ax)');
      const low = WifiDetails(frequency: 2437, rssi: -80);
      expect((low.band, low.channel), (WifiBand.ghz2, 6));
      expect(low.quality, SignalQuality.weak);
      expect(const WifiDetails(frequency: 2484).channel, 14);
      const six = WifiDetails(frequency: 5955, rssi: -50);
      expect((six.band, six.channel), (WifiBand.ghz6, 1));
      expect(six.quality, SignalQuality.excellent);
      const unknown = WifiDetails();
      expect(
        (unknown.band, unknown.channel, unknown.quality),
        (null, null, null),
      );
    });

    test('mobile generations from both platforms', () {
      expect(MobileRadio.read('android:20'), MobileRadio.nr);
      expect(
        MobileRadio.read('CTRadioAccessTechnologyNRNSA'),
        MobileRadio.nrNsa,
      );
      expect(MobileRadio.read('CTRadioAccessTechnologyLTE'), MobileRadio.lte);
      expect(MobileRadio.read('android:13')!.name, '4G · LTE');
      expect(MobileRadio.read('android:20')!.name, '5G');
      expect(MobileRadio.read('android:15'), MobileRadio.hspaPlus);
      expect(MobileRadio.read('CTRadioAccessTechnologyEdge')!.generation, '2G');
      expect(MobileRadio.read('android:0'), isNull);
      expect(MobileRadio.read(null), isNull);
      expect(phone.quality, SignalQuality.good);
    });

    test('the local address skips the VPN tunnel', () {
      expect(onWifi.local, home.addresses);
      const cellular = NetworkSnapshot(
        connection: Connection.cellular,
        cellular: CellularDetails(
          addresses: LocalAddresses(ipv4: ['10.1.2.3']),
        ),
      );
      expect(cellular.local.ipv4, ['10.1.2.3']);
      const wired = NetworkSnapshot(
        connection: Connection.ethernet,
        active: LocalAddresses(ipv4: ['192.168.0.9']),
      );
      expect(wired.local.ipv4, ['192.168.0.9']);
    });
  });

  group('reading', () {
    test('trace fields', () {
      expect(parseTrace('fl=1\nip=203.0.113.7\nloc=NL\ncolo=AMS\n\nbad'), {
        'fl': '1',
        'ip': '203.0.113.7',
        'loc': 'NL',
        'colo': 'AMS',
      });
    });

    test('addresses by interface, reachable IPv6 first', () {
      final grouped = groupAddresses([
        _Interface('wlan0', ['fe80::1', '192.168.1.23', '2001:db8::23']),
        _Interface('rmnet0', ['10.1.2.3']),
      ]);
      expect(grouped['wlan0']!.ipv4, ['192.168.1.23']);
      expect(grouped['wlan0']!.ipv6, ['2001:db8::23', 'fe80::1']);
      expect(grouped['rmnet0']!.ipv6, isEmpty);
    });

    test('channel snapshot', () {
      final addresses = {
        'wlan0': const LocalAddresses(ipv4: ['192.168.1.23']),
        'tun0': const LocalAddresses(ipv4: ['10.8.0.2']),
      };
      final snapshot = parseSnapshot({
        'transports': ['wifi', 'vpn'],
        'interface': 'tun0',
        'online': true,
        'metered': false,
        'lowData': false,
        'wifi': {
          'interface': 'wlan0',
          'gateway': '192.168.1.1',
          'dns': ['1.1.1.1'],
          'rssi': -58,
          'frequency': 5180,
          'linkSpeed': 866,
          'standard': 6,
        },
        'cellular': {'sim': true, 'radio': 'android:13', 'signal': 3},
      }, addresses);
      expect(snapshot.connection, Connection.wifi);
      expect(snapshot.vpn, isTrue);
      expect(snapshot.active.ipv4, ['10.8.0.2']);
      expect(snapshot.local.ipv4, ['192.168.1.23']);
      expect(snapshot.wifi!.linkSpeed, 866);
      expect(snapshot.wifi!.dns, ['1.1.1.1']);
      expect(snapshot.cellular!.technology, MobileRadio.lte);
      expect(snapshot.cellular!.addresses.isEmpty, isTrue);

      expect(parseSnapshot(const {}, const {}), const NetworkSnapshot());
      expect(
        parseSnapshot({
          'transports': ['vpn'],
        }, const {}).connection,
        Connection.other,
      );
      expect(
        parseSnapshot({
          'transports': ['cellular'],
        }, const {}).connection,
        Connection.cellular,
      );
    });

    group('platform channel', () {
      const methods = MethodChannel('test/network');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      tearDown(() => messenger.setMockMethodCallHandler(methods, null));

      LocalNetwork network({List<NetworkInterface> interfaces = const []}) =>
          LocalNetwork(
            methods,
            const EventChannel('test/network/changes'),
            interfaces: () async => interfaces,
            trace: Uri.http('localhost'),
          );

      test('snapshot with addresses', () async {
        messenger.setMockMethodCallHandler(methods, (call) async {
          expect(call.method, 'snapshot');
          return {
            'transports': ['wifi'],
            'interface': 'en0',
            'wifi': {'interface': 'en0', 'gateway': '192.168.1.1'},
          };
        });
        final snapshot = await network(
          interfaces: [
            _Interface('en0', ['192.168.1.40']),
          ],
        ).read();
        expect(snapshot.wifi!.addresses.ipv4, ['192.168.1.40']);
        expect(snapshot.local.ipv4, ['192.168.1.40']);
      });

      test('addresses failing still leave the snapshot', () async {
        messenger.setMockMethodCallHandler(
          methods,
          (call) async => {
            'transports': ['cellular'],
          },
        );
        final snapshot = await LocalNetwork(
          methods,
          const EventChannel('test/network/changes'),
          interfaces: () => Future.error(const SocketException('no')),
          trace: Uri.http('localhost'),
        ).read();
        expect(snapshot.connection, Connection.cellular);
      });

      test('Wi-Fi name and its failures', () async {
        Object? answer = 'Home';
        final asked = <Object?>[];
        messenger.setMockMethodCallHandler(methods, (call) async {
          asked.add(call.arguments);
          if (answer case final PlatformException error) throw error;
          return answer;
        });
        expect(await network().wifiName(ask: true), 'Home');
        expect(asked.single, {'ask': true});
        for (final (code, failure) in [
          ('denied', WifiNameFailure.denied),
          ('blocked', WifiNameFailure.blocked),
          ('imprecise', WifiNameFailure.imprecise),
          ('locationOff', WifiNameFailure.locationOff),
          ('unavailable', WifiNameFailure.unavailable),
          ('busy', WifiNameFailure.denied),
        ]) {
          answer = PlatformException(code: code);
          await expectLater(network().wifiName(ask: false), throwsA(failure));
        }
        answer = '';
        await expectLater(
          network().wifiName(ask: false),
          throwsA(WifiNameFailure.unavailable),
        );
      });
    });

    group('public address', () {
      HttpOverrides? mocked;
      setUp(() {
        // The widget test binding answers every request with 400.
        mocked = HttpOverrides.current;
        HttpOverrides.global = null;
      });
      tearDown(() => HttpOverrides.global = mocked);

      Future<(HttpServer, List<String?>)> serve(int status, String body) async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0)
          ..autoCompress = true;
        final encodings = <String?>[];
        server.listen((request) {
          encodings.add(
            request.headers.value(HttpHeaders.acceptEncodingHeader),
          );
          request.response
            ..statusCode = status
            ..write(body)
            ..close();
        });
        return (server, encodings);
      }

      LocalNetwork at(Uri trace) => LocalNetwork(
        const MethodChannel('test/network'),
        const EventChannel('test/network/changes'),
        interfaces: () async => const [],
        trace: trace,
      );

      test('reads the address Cloudflare sees', () async {
        final (server, encodings) = await serve(
          200,
          'fl=1\nip=2001:db8::7\nloc=NL\ncolo=AMS\n',
        );
        addTearDown(() => server.close(force: true));
        final address = await at(
          Uri.http('127.0.0.1:${server.port}', '/cdn-cgi/trace'),
        ).publicAddress();
        expect(
          address,
          const PublicAddress(ip: '2001:db8::7', country: 'NL', server: 'AMS'),
        );
        expect(address.ipv6, isTrue);
        expect(encodings, ['identity']);
      });

      test('server errors and missing addresses', () async {
        final (server, _) = await serve(500, 'ip=203.0.113.7');
        addTearDown(() => server.close(force: true));
        await expectLater(
          at(Uri.http('127.0.0.1:${server.port}')).publicAddress(),
          throwsA(SpeedFailure.server),
        );
        final (empty, _) = await serve(200, 'loc=NL');
        addTearDown(() => empty.close(force: true));
        await expectLater(
          at(Uri.http('127.0.0.1:${empty.port}')).publicAddress(),
          throwsA(SpeedFailure.server),
        );
      });

      test('offline', () async {
        final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        final port = closed.port;
        await closed.close();
        await expectLater(
          at(Uri.http('127.0.0.1:$port')).publicAddress(),
          throwsA(SpeedFailure.offline),
        );
      });
    });
  });

  group('cubit', () {
    test('reads, then checks the name quietly', () async {
      final network = TestNetwork(snapshot: onWifi);
      final cubit = NetworkInfoCubit(network);
      expect(cubit.state.loading, isTrue);
      await cubit.initialize();
      expect(cubit.state.snapshot, onWifi);
      expect(network.asks, [false]);
      expect(cubit.state.wifiName, isNull);
      // A quiet check never shows a reason the user hasn't asked for.
      expect(cubit.state.nameFailure, isNull);
      await cubit.close();
    });

    test('shows a name allowed earlier without asking', () async {
      final network = TestNetwork(snapshot: onWifi, name: 'Office');
      final cubit = NetworkInfoCubit(network);
      await cubit.initialize();
      expect(cubit.state.wifiName, 'Office');
      expect(network.asks, [false]);
      await cubit.close();
    });

    test('asks for the name on a tap', () async {
      final network = TestNetwork(snapshot: onWifi);
      final cubit = NetworkInfoCubit(network);
      await cubit.initialize();
      await cubit.showWifiName();
      expect(network.asks, [false, true]);
      expect(cubit.state.wifiName, 'Home');
      expect(cubit.state.askingName, isFalse);
      await cubit.close();
    });

    test('a refused name explains why and offers Settings', () async {
      final network = TestNetwork(
        snapshot: onWifi,
        nameFailure: WifiNameFailure.blocked,
      )..grantsOnAsk = false;
      final cubit = NetworkInfoCubit(network);
      await cubit.initialize();
      await cubit.showWifiName();
      expect(cubit.state.nameFailure, WifiNameFailure.blocked);
      await cubit.openSettings();
      expect(network.settingsOpened, 1);
      // Allowed in Settings, then back in the app.
      network.name = 'Home';
      await cubit.refresh();
      expect(cubit.state.wifiName, 'Home');
      expect(cubit.state.nameFailure, isNull);
      await cubit.close();
    });

    test('leaving Wi-Fi clears its name', () async {
      final network = TestNetwork(snapshot: onWifi, name: 'Home');
      final cubit = NetworkInfoCubit(network);
      await cubit.initialize();
      network.snapshot = const NetworkSnapshot(
        connection: Connection.cellular,
        cellular: phone,
      );
      await cubit.refresh();
      expect(cubit.state.wifiName, isNull);
      expect(network.asks, [false]);
      await cubit.close();
    });

    test('change events re-read after they settle', () async {
      final network = TestNetwork();
      final cubit = NetworkInfoCubit(network);
      await cubit.initialize();
      expect(network.reads, 1);
      network.snapshot = onWifi;
      network.changed
        ..add(null)
        ..add(null)
        ..add(null);
      await Future<void>.delayed(
        NetworkInfoCubit.settle + const Duration(milliseconds: 100),
      );
      expect(network.reads, 2);
      expect(cubit.state.snapshot, onWifi);
      await cubit.close();
      network.changed.add(null);
      await Future<void>.delayed(
        NetworkInfoCubit.settle + const Duration(milliseconds: 100),
      );
      expect(network.reads, 2);
    });

    test('public address only on request, cleared by a new route', () async {
      final network = TestNetwork(snapshot: onWifi, name: 'Home');
      final cubit = NetworkInfoCubit(network);
      await cubit.initialize();
      expect(network.lookups, 0);
      await cubit.lookUpPublic();
      expect(cubit.state.public, network.public);
      await cubit.refresh();
      expect(cubit.state.public, network.public);
      network.snapshot = const NetworkSnapshot(
        connection: Connection.cellular,
        cellular: phone,
      );
      await cubit.refresh();
      expect(cubit.state.public, isNull);
      expect(network.lookups, 1);
      await cubit.close();
    });

    test('public address failures', () async {
      final network = TestNetwork(snapshot: onWifi)
        ..publicError = SpeedFailure.offline;
      final cubit = NetworkInfoCubit(network);
      await cubit.initialize();
      await cubit.lookUpPublic();
      expect(cubit.state.publicFailure, SpeedFailure.offline);
      expect(cubit.state.lookingUp, isFalse);
      network.publicError = StateError('bad');
      await cubit.lookUpPublic();
      expect(cubit.state.publicFailure, SpeedFailure.server);
      network.publicError = null;
      await cubit.lookUpPublic();
      expect(cubit.state.publicFailure, isNull);
      expect(cubit.state.public, isNotNull);
      await cubit.close();
    });

    test('a failed first read can be retried', () async {
      final network = TestNetwork()..readError = StateError('channel');
      final cubit = NetworkInfoCubit(network);
      await cubit.initialize();
      expect(cubit.state.readFailed, isTrue);
      expect(cubit.state.loading, isFalse);
      network.readError = null;
      await cubit.refresh();
      expect(cubit.state.snapshot, const NetworkSnapshot());
      expect(cubit.state.readFailed, isFalse);
      await cubit.close();
    });
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets('network info in ${language.name} / ${appearance.name}', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final network = TestNetwork(snapshot: onWifi);
        await launch(
          tester,
          network: network,
          initial: Preferences(language: language, appearance: appearance),
        );
        final s = lookupAppLocalizations(Locale(language.name));
        await tapVisible(tester, find.text(s.categoryNetwork));
        await tapVisible(tester, find.text(s.toolNetwork));
        expect(find.byType(NetworkInfoScreen), findsOneWidget);
        expect(find.text(s.netWifi), findsWidgets);
        expect(find.text(s.netOnline), findsOneWidget);
        expect(find.text(s.netVpn), findsOneWidget);
        expect(find.text('192.168.1.23'), findsWidgets);
        expect(find.text('10.8.0.2'), findsOneWidget);
        expect(find.text(s.netNameWhy), findsOneWidget);
        expect(network.lookups, 0);

        await tapVisible(tester, find.text(s.netShowName));
        expect(find.text('Home'), findsNWidgets(2));
        expect(find.text(s.netNameWhy), findsNothing);

        await tapVisible(tester, find.text(s.netShowPublic));
        expect(network.lookups, 1);
        expect(find.text('203.0.113.7'), findsOneWidget);
        Object? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') copied = call.arguments;
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await tapVisible(tester, find.byTooltip(s.netCopy(s.netPublicIp)));
        expect(copied, {'text': '203.0.113.7'});
        expect(find.text(s.netCopied(s.netPublicIp)), findsOneWidget);

        await tapVisible(tester, find.text('Carrier One'));
        expect(find.text('4G · LTE'), findsOneWidget);
        expect(find.text(s.netPrivacy), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('without Wi-Fi or a SIM', (tester) async {
    final network = TestNetwork(
      snapshot: const NetworkSnapshot(
        connection: Connection.ethernet,
        online: false,
        active: LocalAddresses(ipv4: ['192.168.0.9']),
        cellular: CellularDetails(sim: false),
      ),
    );
    await launch(tester, network: network);
    final s = lookupAppLocalizations(const Locale('en'));
    await tapVisible(tester, find.text(s.categoryNetwork));
    await tapVisible(tester, find.text(s.toolNetwork));
    expect(find.text(s.netEthernet), findsOneWidget);
    expect(find.text(s.netNoInternet), findsOneWidget);
    expect(find.text('192.168.0.9'), findsOneWidget);
    expect(find.text(s.netNoWifi), findsOneWidget);
    await tapVisible(tester, find.text(s.netNoSim));
    expect(network.asks, isEmpty);
  });

  testWidgets('a channel failure offers a retry', (tester) async {
    final network = TestNetwork()..readError = StateError('channel');
    await launch(tester, network: network);
    final s = lookupAppLocalizations(const Locale('en'));
    await tapVisible(tester, find.text(s.categoryNetwork));
    await tapVisible(tester, find.text(s.toolNetwork));
    expect(find.text(s.netReadFailed), findsOneWidget);
    network.readError = null;
    await tapVisible(tester, find.text(s.retry));
    expect(find.text(s.netNone), findsWidgets);
    expect(find.text(s.netNoCellular), findsOneWidget);
  });
}
