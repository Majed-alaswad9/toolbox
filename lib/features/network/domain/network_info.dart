import 'package:equatable/equatable.dart';

/// How the device reaches the internet right now.
enum Connection { none, wifi, cellular, ethernet, other }

/// The device's connections at one moment. A null value means the platform
/// does not report it.
final class NetworkSnapshot extends Equatable {
  const NetworkSnapshot({
    this.connection = Connection.none,
    this.vpn = false,
    this.online,
    this.metered,
    this.lowData,
    this.active = const LocalAddresses(),
    this.wifi,
    this.cellular,
  });

  final Connection connection;
  final bool vpn;

  /// Whether the system confirmed that the internet works.
  final bool? online;

  /// Whether the system treats the connection as paid by the amount used.
  final bool? metered;

  /// Data Saver on Android, Low Data Mode on iOS.
  final bool? lowData;

  /// Addresses of the interface the system routes through, a VPN tunnel's
  /// while one is on.
  final LocalAddresses active;

  /// The device's address on the network it is connected to, under any VPN.
  LocalAddresses get local => switch (connection) {
    Connection.wifi => wifi?.addresses ?? active,
    Connection.cellular => cellular?.addresses ?? active,
    _ => active,
  };

  /// Null when not connected to Wi-Fi.
  final WifiDetails? wifi;

  /// Null when the device has no mobile network.
  final CellularDetails? cellular;

  @override
  List<Object?> get props => [
    connection,
    vpn,
    online,
    metered,
    lowData,
    active,
    wifi,
    cellular,
  ];
}

/// The device's own addresses on one interface.
final class LocalAddresses extends Equatable {
  const LocalAddresses({this.ipv4 = const [], this.ipv6 = const []});
  final List<String> ipv4;
  final List<String> ipv6;

  bool get isEmpty => ipv4.isEmpty && ipv6.isEmpty;

  @override
  List<Object?> get props => [ipv4, ipv6];
}

final class WifiDetails extends Equatable {
  const WifiDetails({
    this.interface,
    this.addresses = const LocalAddresses(),
    this.gateway,
    this.dns = const [],
    this.rssi,
    this.frequency,
    this.linkSpeed,
    this.standard,
  });

  final String? interface;
  final LocalAddresses addresses;
  final String? gateway;
  final List<String> dns;

  /// Signal in dBm.
  final int? rssi;

  /// Channel center in MHz.
  final int? frequency;

  /// Mbps the device and router agreed on, not the internet speed.
  final int? linkSpeed;

  /// Android's Wi-Fi standard code.
  final int? standard;

  WifiBand? get band => switch (frequency) {
    null => null,
    >= 2400 && < 2500 => WifiBand.ghz2,
    >= 4900 && < 5900 => WifiBand.ghz5,
    >= 5925 && <= 7125 => WifiBand.ghz6,
    _ => null,
  };

  int? get channel => switch ((band, frequency)) {
    (WifiBand.ghz2, 2484) => 14,
    (WifiBand.ghz2, final f?) => (f - 2407) ~/ 5,
    (WifiBand.ghz5, final f?) => (f - 5000) ~/ 5,
    (WifiBand.ghz6, final f?) => (f - 5950) ~/ 5,
    _ => null,
  };

  SignalQuality? get quality => switch (rssi) {
    null => null,
    >= -55 => SignalQuality.excellent,
    >= -67 => SignalQuality.good,
    >= -75 => SignalQuality.fair,
    _ => SignalQuality.weak,
  };

  /// The marketing name, such as "Wi-Fi 6 (802.11ax)".
  String? get standardName => switch (standard) {
    4 => 'Wi-Fi 4 (802.11n)',
    5 => 'Wi-Fi 5 (802.11ac)',
    6 => 'Wi-Fi 6 (802.11ax)',
    7 => '802.11ad',
    8 => 'Wi-Fi 7 (802.11be)',
    1 => '802.11a/b/g',
    _ => null,
  };

  WifiDetails withAddresses(LocalAddresses addresses) => WifiDetails(
    interface: interface,
    addresses: addresses,
    gateway: gateway,
    dns: dns,
    rssi: rssi,
    frequency: frequency,
    linkSpeed: linkSpeed,
    standard: standard,
  );

  @override
  List<Object?> get props => [
    interface,
    addresses,
    gateway,
    dns,
    rssi,
    frequency,
    linkSpeed,
    standard,
  ];
}

enum WifiBand { ghz2, ghz5, ghz6 }

/// Four steps, shown as bars.
enum SignalQuality { weak, fair, good, excellent }

final class CellularDetails extends Equatable {
  const CellularDetails({
    this.sim,
    this.carrier,
    this.dataEnabled,
    this.radio,
    this.signal,
    this.roaming,
    this.interface,
    this.addresses = const LocalAddresses(),
    this.gateway,
  });

  /// Whether a usable SIM is present. iOS does not say.
  final bool? sim;
  final String? carrier;

  /// The system's mobile data switch.
  final bool? dataEnabled;

  /// The radio as reported: "android:13" or "CTRadioAccessTechnologyLTE".
  final String? radio;

  /// Bars from 0 to 4.
  final int? signal;
  final bool? roaming;
  final String? interface;
  final LocalAddresses addresses;
  final String? gateway;

  MobileRadio? get technology => MobileRadio.read(radio);

  SignalQuality? get quality => switch (signal) {
    null => null,
    >= 4 => SignalQuality.excellent,
    3 => SignalQuality.good,
    2 => SignalQuality.fair,
    _ => SignalQuality.weak,
  };

  CellularDetails withAddresses(LocalAddresses addresses) => CellularDetails(
    sim: sim,
    carrier: carrier,
    dataEnabled: dataEnabled,
    radio: radio,
    signal: signal,
    roaming: roaming,
    interface: interface,
    addresses: addresses,
    gateway: gateway,
  );

  @override
  List<Object?> get props => [
    sim,
    carrier,
    dataEnabled,
    radio,
    signal,
    roaming,
    interface,
    addresses,
    gateway,
  ];
}

/// A mobile radio technology and the generation it belongs to.
enum MobileRadio {
  nr('5G', '5G'),
  nrNsa('5G', '5G NSA'),
  lte('4G', 'LTE'),
  hspaPlus('3G', 'HSPA+'),
  hspa('3G', 'HSPA'),
  umts('3G', 'UMTS'),
  cdma3g('3G', 'EV-DO'),
  edge('2G', 'EDGE'),
  gprs('2G', 'GPRS'),
  gsm('2G', 'GSM'),
  cdma('2G', 'CDMA'),
  iwlan('Wi-Fi', 'IWLAN');

  const MobileRadio(this.generation, this.label);
  final String generation;
  final String label;

  /// "5G", or "4G · LTE" when the technology adds something.
  String get name => generation == label ? label : '$generation · $label';

  static MobileRadio? read(String? radio) => switch (radio) {
    null => null,
    'android:20' || 'CTRadioAccessTechnologyNR' => nr,
    'CTRadioAccessTechnologyNRNSA' => nrNsa,
    'android:13' || 'android:19' || 'CTRadioAccessTechnologyLTE' => lte,
    'android:15' => hspaPlus,
    'android:8' ||
    'android:9' ||
    'android:10' ||
    'CTRadioAccessTechnologyHSDPA' ||
    'CTRadioAccessTechnologyHSUPA' => hspa,
    'android:3' || 'android:17' || 'CTRadioAccessTechnologyWCDMA' => umts,
    'android:5' ||
    'android:6' ||
    'android:12' ||
    'android:14' ||
    'CTRadioAccessTechnologyCDMAEVDORev0' ||
    'CTRadioAccessTechnologyCDMAEVDORevA' ||
    'CTRadioAccessTechnologyCDMAEVDORevB' ||
    'CTRadioAccessTechnologyeHRPD' => cdma3g,
    'android:2' || 'CTRadioAccessTechnologyEdge' => edge,
    'android:1' || 'CTRadioAccessTechnologyGPRS' => gprs,
    'android:16' => gsm,
    'android:4' || 'android:7' || 'CTRadioAccessTechnologyCDMA1x' => cdma,
    'android:18' => iwlan,
    _ => null,
  };
}

/// Why the Wi-Fi name could not be read.
enum WifiNameFailure implements Exception {
  /// Location was not allowed, and asking again is possible.
  denied,

  /// Location was refused for good. Only Settings can change it.
  blocked,

  /// Only approximate location was allowed.
  imprecise,

  /// Location services are off for the whole device.
  locationOff,

  /// The system gave no name, for example without Wi-Fi.
  unavailable,
}

/// The address the internet sees, from Cloudflare.
final class PublicAddress extends Equatable {
  const PublicAddress({required this.ip, this.country, this.server});
  final String ip;

  /// Two-letter country code of the address.
  final String? country;

  /// Airport code of the Cloudflare location that answered.
  final String? server;

  bool get ipv6 => ip.contains(':');

  @override
  List<Object?> get props => [ip, country, server];
}

/// The device's connections. [changes] fires when they may have changed.
abstract interface class NetworkRepository {
  Future<NetworkSnapshot> read();
  Stream<void> changes();

  /// Reads the Wi-Fi name. With [ask] the system may ask for location.
  /// Throws [WifiNameFailure].
  Future<String> wifiName({required bool ask});
  Future<void> openSettings();

  /// Asks Cloudflare which address it sees. Throws `SpeedFailure.offline`
  /// when it cannot be reached.
  Future<PublicAddress> publicAddress();
}
