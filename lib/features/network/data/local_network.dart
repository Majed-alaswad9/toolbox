import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';

import '../domain/network_info.dart';
import '../domain/speed_test.dart';

typedef InterfaceLister = Future<List<NetworkInterface>> Function();

/// Reads connections through the native `com.ma.toolix/network` channel and
/// the device's own addresses through `dart:io`. Only [publicAddress] uses
/// the internet.
@LazySingleton(as: NetworkRepository)
class LocalNetwork implements NetworkRepository {
  LocalNetwork(
    this._methods,
    this._events, {
    required this.interfaces,
    required this.trace,
  });

  @factoryMethod
  LocalNetwork.device()
    : this(
        const MethodChannel('com.ma.toolix/network'),
        const EventChannel('com.ma.toolix/network/changes'),
        interfaces: () => NetworkInterface.list(includeLoopback: false),
        trace: Uri.https('speed.cloudflare.com', '/cdn-cgi/trace'),
      );

  final MethodChannel _methods;
  final EventChannel _events;

  /// Lists the device's network interfaces.
  final InterfaceLister interfaces;

  /// Answers with the caller's address in plain `key=value` lines.
  final Uri trace;

  @override
  Future<NetworkSnapshot> read() async {
    final (raw, addresses) = await (
      _methods.invokeMapMethod<String, Object?>('snapshot'),
      _addresses(),
    ).wait;
    return parseSnapshot(raw ?? const {}, addresses);
  }

  @override
  Stream<void> changes() => _events.receiveBroadcastStream();

  @override
  Future<String> wifiName({required bool ask}) async {
    try {
      final name = await _methods.invokeMethod<String>('wifiName', {
        'ask': ask,
      });
      if (name == null || name.isEmpty) throw WifiNameFailure.unavailable;
      return name;
    } on PlatformException catch (error) {
      throw switch (error.code) {
        'blocked' => WifiNameFailure.blocked,
        'imprecise' => WifiNameFailure.imprecise,
        'locationOff' => WifiNameFailure.locationOff,
        'unavailable' => WifiNameFailure.unavailable,
        _ => WifiNameFailure.denied,
      };
    }
  }

  @override
  Future<void> openSettings() => _methods.invokeMethod<void>('openSettings');

  @override
  Future<PublicAddress> publicAddress() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..userAgent = 'Toolix';
    try {
      final request = await client.getUrl(trace)
        ..headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      final body = await response
          .transform(const SystemEncoding().decoder)
          .join()
          .timeout(const Duration(seconds: 10));
      final fields = parseTrace(body);
      final ip = fields['ip'];
      if (response.statusCode != HttpStatus.ok || ip == null) {
        throw SpeedFailure.server;
      }
      return PublicAddress(
        ip: ip,
        country: fields['loc'],
        server: fields['colo'],
      );
    } on IOException {
      throw SpeedFailure.offline;
    } on TimeoutException {
      throw SpeedFailure.offline;
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, LocalAddresses>> _addresses() async {
    try {
      return groupAddresses(await interfaces());
    } catch (_) {
      // Addresses are extra detail. The rest of the snapshot still shows.
      return const {};
    }
  }
}

/// The `key=value` lines of a Cloudflare trace.
Map<String, String> parseTrace(String body) => {
  for (final line in body.split('\n'))
    if (line.indexOf('=') case final at when at > 0)
      line.substring(0, at).trim(): line.substring(at + 1).trim(),
};

/// Each interface's addresses. Link-local IPv6 addresses only reach the same
/// network segment, so they come after the others.
Map<String, LocalAddresses> groupAddresses(List<NetworkInterface> interfaces) =>
    {
      for (final interface in interfaces)
        interface.name: LocalAddresses(
          ipv4: [
            for (final address in interface.addresses)
              if (address.type == InternetAddressType.IPv4) address.address,
          ],
          ipv6: [
            for (final address in [
              ...interface.addresses.where((a) => !a.isLinkLocal),
              ...interface.addresses.where((a) => a.isLinkLocal),
            ])
              if (address.type == InternetAddressType.IPv6)
                // The scope suffix (%wlan0) only repeats the interface.
                address.address.split('%').first,
          ],
        ),
    };

/// Turns the channel's map into a snapshot and attaches the local addresses
/// of the Wi-Fi and mobile interfaces.
NetworkSnapshot parseSnapshot(
  Map<String, Object?> raw,
  Map<String, LocalAddresses> addresses,
) {
  final transports = [...?(raw['transports'] as List?)?.cast<String>()];
  final wifi = raw['wifi'] as Map?;
  final cellular = raw['cellular'] as Map?;
  LocalAddresses on(Object? name) => addresses[name] ?? const LocalAddresses();
  List<String> strings(Object? list) => [...?(list as List?)?.cast<String>()];
  return NetworkSnapshot(
    connection: switch (transports.where((t) => t != 'vpn').firstOrNull) {
      'wifi' => Connection.wifi,
      'cellular' => Connection.cellular,
      'ethernet' => Connection.ethernet,
      null when transports.contains('vpn') => Connection.other,
      null => Connection.none,
      _ => Connection.other,
    },
    vpn: transports.contains('vpn'),
    online: raw['online'] as bool?,
    metered: raw['metered'] as bool?,
    lowData: raw['lowData'] as bool?,
    active: on(raw['interface']),
    wifi: wifi == null
        ? null
        : WifiDetails(
            interface: wifi['interface'] as String?,
            addresses: on(wifi['interface']),
            gateway: wifi['gateway'] as String?,
            dns: strings(wifi['dns']),
            rssi: wifi['rssi'] as int?,
            frequency: wifi['frequency'] as int?,
            linkSpeed: wifi['linkSpeed'] as int?,
            standard: wifi['standard'] as int?,
          ),
    cellular: cellular == null
        ? null
        : CellularDetails(
            sim: cellular['sim'] as bool?,
            carrier: cellular['carrier'] as String?,
            dataEnabled: cellular['dataEnabled'] as bool?,
            radio: cellular['radio'] as String?,
            signal: cellular['signal'] as int?,
            roaming: cellular['roaming'] as bool?,
            interface: cellular['interface'] as String?,
            addresses: on(cellular['interface']),
            gateway: cellular['gateway'] as String?,
          ),
  );
}
