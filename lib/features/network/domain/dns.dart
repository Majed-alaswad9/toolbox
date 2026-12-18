import 'dart:io' show InternetAddress, InternetAddressType;

import 'package:equatable/equatable.dart';

/// Record types offered for lookup, with their wire codes.
enum DnsType {
  a(1),
  aaaa(28),
  cname(5),
  mx(15),
  txt(16),
  ns(2),
  soa(6),
  caa(257),
  srv(33),
  ptr(12);

  const DnsType(this.code);
  final int code;

  String get label => name.toUpperCase();

  static DnsType? fromCode(int code) =>
      values.where((type) => type.code == code).firstOrNull;
}

/// Public resolvers reached over DNS-over-HTTPS.
enum DnsResolver {
  cloudflare('Cloudflare'),
  google('Google'),
  adguard('AdGuard');

  const DnsResolver(this.label);
  final String label;
}

/// The answer's response code, as far as the user needs it.
enum DnsStatus {
  /// Records were found.
  found,

  /// The name exists without records of this type.
  empty,

  /// The name does not exist (NXDOMAIN).
  missing,

  /// The resolver could not answer (SERVFAIL and others).
  failed,

  /// The resolver refused the query.
  refused,
}

final class DnsRecord extends Equatable {
  const DnsRecord({
    required this.name,
    required this.type,
    required this.ttl,
    required this.value,
  });

  final String name;

  /// The wire code, so record types outside [DnsType] can still be shown.
  final int type;

  /// Seconds the answer may be cached.
  final int ttl;

  /// The record in zone-file form, such as `10 mail.example.com`.
  final String value;

  String get typeLabel => DnsType.fromCode(type)?.label ?? 'TYPE$type';

  @override
  List<Object?> get props => [name, type, ttl, value];
}

final class DnsAnswer extends Equatable {
  const DnsAnswer({
    required this.query,
    required this.type,
    required this.resolver,
    required this.status,
    required this.elapsed,
    this.records = const [],
    this.authenticated = false,
  });

  /// The name that was asked for, in its ASCII form.
  final String query;
  final DnsType type;
  final DnsResolver resolver;
  final DnsStatus status;
  final Duration elapsed;

  /// Answer records in the order received. A CNAME chain comes first.
  final List<DnsRecord> records;

  /// Whether the resolver validated the answer with DNSSEC.
  final bool authenticated;

  /// [records] with MX and SRV records by priority, lowest first. Other
  /// records, such as a CNAME chain, keep the order received.
  List<DnsRecord> get ordered {
    if (type != DnsType.mx && type != DnsType.srv) return records;
    int priority(DnsRecord record) =>
        int.tryParse(record.value.split(' ').first) ?? 0;
    final ranked = records.where((r) => r.type == type.code).toList()
      ..sort((a, b) => priority(a).compareTo(priority(b)));
    return [...records.where((r) => r.type != type.code), ...ranked];
  }

  @override
  List<Object?> get props => [
    query,
    type,
    resolver,
    status,
    elapsed,
    records,
    authenticated,
  ];
}

/// Why no answer arrived.
enum DnsFailure implements Exception {
  /// The resolver could not be reached.
  offline,

  /// The resolver answered with something that is not a DNS answer.
  server,
}

/// Why the typed text cannot be looked up.
enum DnsNameError { empty, invalid, tooLong }

/// What the user typed, ready to send.
final class DnsQuery extends Equatable {
  const DnsQuery(this.name, {this.reverse = false});

  /// ASCII name, lowercase, without a trailing dot.
  final String name;

  /// Whether [name] was made from an IP address for a PTR lookup.
  final bool reverse;

  /// Turns a domain, a pasted link or an IP address into a query name.
  /// Non-ASCII labels are converted to punycode. Throws [DnsNameError].
  static DnsQuery parse(String input) {
    var text = input.trim().toLowerCase();
    if (text.isEmpty) throw DnsNameError.empty;
    if (_reverseName(text) case final reverse?) {
      return DnsQuery(reverse, reverse: true);
    }
    // A pasted link: keep only the host.
    if (text.contains('://')) {
      text = Uri.tryParse(text)?.host ?? text;
    } else {
      text = text.split(RegExp('[/?#]')).first;
      // A port, but not part of an IPv6 address.
      if (':'.allMatches(text).length == 1) text = text.split(':').first;
    }
    text = text.replaceAll('。', '.');
    if (text.endsWith('.')) text = text.substring(0, text.length - 1);
    if (text.isEmpty) throw DnsNameError.invalid;
    final labels = [
      for (final label in text.split('.'))
        if (label.isEmpty)
          throw DnsNameError.invalid
        else if (label.codeUnits.every((c) => c < 0x80))
          label
        else
          'xn--${punycode(label)}',
    ];
    for (final label in labels) {
      if (label.length > 63) throw DnsNameError.tooLong;
      if (!_label.hasMatch(label)) throw DnsNameError.invalid;
    }
    final name = labels.join('.');
    if (name.length > 253) throw DnsNameError.tooLong;
    return DnsQuery(name);
  }

  static final _label = RegExp(r'^[a-z0-9_]([a-z0-9_-]*[a-z0-9_])?$');

  /// The `in-addr.arpa` or `ip6.arpa` name of an IP address.
  static String? _reverseName(String text) {
    final address = InternetAddress.tryParse(text.split('%').first);
    if (address == null) return null;
    final bytes = address.rawAddress;
    if (address.type == InternetAddressType.IPv4) {
      return '${bytes.reversed.join('.')}.in-addr.arpa';
    }
    final nibbles = [
      for (final byte in bytes) ...[byte >> 4, byte & 0xf],
    ];
    return '${nibbles.reversed.map((n) => n.toRadixString(16)).join('.')}'
        '.ip6.arpa';
  }

  @override
  List<Object?> get props => [name, reverse];
}

/// Punycode (RFC 3492) of one label, without the `xn--` prefix.
String punycode(String label) {
  const base = 36, tMin = 1, tMax = 26, skew = 38, damp = 700;
  final input = label.runes.toList();
  final output = StringBuffer();
  for (final rune in input) {
    if (rune < 0x80) output.writeCharCode(rune);
  }
  final basic = output.length;
  var handled = basic;
  if (basic > 0) output.write('-');
  int digit(int d) => d < 26 ? d + 0x61 : d - 26 + 0x30;
  int adapt(int delta, int points, bool first) {
    delta = first ? delta ~/ damp : delta ~/ 2;
    delta += delta ~/ points;
    var k = 0;
    while (delta > ((base - tMin) * tMax) ~/ 2) {
      delta ~/= base - tMin;
      k += base;
    }
    return k + (base - tMin + 1) * delta ~/ (delta + skew);
  }

  var n = 0x80, delta = 0, bias = 72;
  while (handled < input.length) {
    final m = input.where((rune) => rune >= n).reduce((a, b) => a < b ? a : b);
    delta += (m - n) * (handled + 1);
    n = m;
    for (final rune in input) {
      if (rune < n) delta++;
      if (rune != n) continue;
      var q = delta;
      for (var k = base; ; k += base) {
        final t = k <= bias
            ? tMin
            : k >= bias + tMax
            ? tMax
            : k - bias;
        if (q < t) break;
        output.writeCharCode(digit(t + (q - t) % (base - t)));
        q = (q - t) ~/ (base - t);
      }
      output.writeCharCode(digit(q));
      bias = adapt(delta, handled + 1, handled == basic);
      delta = 0;
      handled++;
    }
    delta++;
    n++;
  }
  return output.toString();
}

/// Sends one question to a resolver.
abstract interface class DnsLookup {
  /// Throws [DnsFailure] when no answer arrives.
  Future<DnsAnswer> lookup(DnsQuery query, DnsType type, DnsResolver resolver);
}

/// Recently looked-up names and the chosen resolver, kept on the device.
abstract interface class DnsHistory {
  Future<({List<String> names, DnsResolver? resolver})> load();
  Future<void> saveNames(List<String> names);
  Future<void> saveResolver(DnsResolver resolver);
}

const dnsHistoryLimit = 10;
