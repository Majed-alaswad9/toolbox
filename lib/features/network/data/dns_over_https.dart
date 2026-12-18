import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:injectable/injectable.dart';

import '../domain/dns.dart';

/// Looks up records with DNS-over-HTTPS (RFC 8484): a DNS message POSTed as
/// `application/dns-message`, encrypted by HTTPS.
@Injectable(as: DnsLookup)
class DnsOverHttps implements DnsLookup {
  DnsOverHttps(this.endpoints, {this.timeout = const Duration(seconds: 8)});

  @factoryMethod
  DnsOverHttps.public()
    : this({
        DnsResolver.cloudflare: Uri.https('cloudflare-dns.com', '/dns-query'),
        DnsResolver.google: Uri.https('dns.google', '/dns-query'),
        // The unfiltered service, so answers are not altered. Quad9 needs
        // HTTP/2, which HttpClient does not speak.
        DnsResolver.adguard: Uri.https(
          'unfiltered.adguard-dns.com',
          '/dns-query',
        ),
      });

  final Map<DnsResolver, Uri> endpoints;
  final Duration timeout;

  static const _type = 'application/dns-message';

  @override
  Future<DnsAnswer> lookup(
    DnsQuery query,
    DnsType type,
    DnsResolver resolver,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = 'Toolix';
    final watch = Stopwatch()..start();
    try {
      final body = encodeQuery(query.name, type);
      final request = await client.postUrl(endpoints[resolver]!)
        ..headers.set(HttpHeaders.contentTypeHeader, _type)
        ..headers.set(HttpHeaders.acceptHeader, _type)
        ..headers.set(HttpHeaders.acceptEncodingHeader, 'identity')
        ..contentLength = body.length
        ..add(body);
      final response = await request.close().timeout(timeout);
      final bytes = await response
          .fold(BytesBuilder(copy: false), (all, chunk) => all..add(chunk))
          .timeout(timeout);
      watch.stop();
      if (response.statusCode != HttpStatus.ok) throw DnsFailure.server;
      return decodeAnswer(
        bytes.takeBytes(),
        query: query.name,
        type: type,
        resolver: resolver,
        elapsed: watch.elapsed,
      );
    } on IOException {
      throw DnsFailure.offline;
    } on TimeoutException {
      throw DnsFailure.offline;
    } on FormatException {
      throw DnsFailure.server;
    } on RangeError {
      throw DnsFailure.server;
    } finally {
      client.close(force: true);
    }
  }
}

/// A recursive query with ID 0, as RFC 8484 suggests for caching. The AD
/// bit asks the resolver to say whether it validated the answer.
Uint8List encodeQuery(String name, DnsType type) {
  final bytes = BytesBuilder()..add([0, 0, 0x01, 0x20, 0, 1, 0, 0, 0, 0, 0, 0]);
  for (final label in name.split('.')) {
    bytes
      ..addByte(label.length)
      ..add(ascii.encode(label));
  }
  bytes
    ..addByte(0)
    ..add([type.code >> 8, type.code & 0xff, 0, 1]);
  return bytes.takeBytes();
}

/// Reads the answer section of a DNS response. Throws [FormatException] for
/// a message that is not a response to a standard query.
DnsAnswer decodeAnswer(
  Uint8List message, {
  required String query,
  required DnsType type,
  required DnsResolver resolver,
  required Duration elapsed,
}) {
  final reader = _Reader(message);
  if (message.length < 12) throw const FormatException('short message');
  final flags = reader.u16(2);
  if (flags & 0x8000 == 0) throw const FormatException('not a response');
  final questions = reader.u16(4);
  final answers = reader.u16(6);
  reader.offset = 12;
  for (var i = 0; i < questions; i++) {
    reader.name();
    reader.offset += 4;
  }
  final records = <DnsRecord>[
    for (var i = 0; i < answers; i++) reader.record(),
  ];
  final code = flags & 0xf;
  return DnsAnswer(
    query: query,
    type: type,
    resolver: resolver,
    elapsed: elapsed,
    records: records,
    authenticated: flags & 0x20 != 0,
    status: switch (code) {
      0 when records.any((r) => r.type == type.code) => DnsStatus.found,
      0 => DnsStatus.empty,
      3 => DnsStatus.missing,
      5 => DnsStatus.refused,
      _ => DnsStatus.failed,
    },
  );
}

class _Reader {
  _Reader(this.bytes) : data = ByteData.sublistView(bytes);
  final Uint8List bytes;
  final ByteData data;
  int offset = 0;

  int u16(int at) => data.getUint16(at);

  /// A possibly compressed name starting at [offset], which moves past it.
  String name() {
    final (text, end) = _nameAt(offset, 0);
    offset = end;
    return text;
  }

  (String, int) _nameAt(int at, int jumps) {
    final labels = <String>[];
    var position = at;
    while (true) {
      final length = bytes[position];
      if (length == 0) return (labels.join('.'), position + 1);
      if (length & 0xc0 == 0xc0) {
        // A pointer can only go back, and only so often.
        if (jumps > 30) throw const FormatException('pointer loop');
        final target = data.getUint16(position) & 0x3fff;
        final (rest, _) = _nameAt(target, jumps + 1);
        labels.add(rest);
        return (labels.where((l) => l.isNotEmpty).join('.'), position + 2);
      }
      if (length > 63) throw const FormatException('bad label');
      labels.add(
        latin1.decode(bytes.sublist(position + 1, position + 1 + length)),
      );
      position += 1 + length;
    }
  }

  DnsRecord record() {
    final owner = name();
    final type = u16(offset);
    final ttl = data.getUint32(offset + 4);
    final length = u16(offset + 8);
    final start = offset + 10;
    final end = start + length;
    if (end > bytes.length) throw const FormatException('truncated record');
    offset = start;
    final value = _value(type, start, end);
    offset = end;
    return DnsRecord(name: owner, type: type, ttl: ttl, value: value);
  }

  String _value(int type, int start, int end) {
    String nameAt(int at) => _shown(_nameAt(at, 0).$1);
    switch (DnsType.fromCode(type)) {
      case DnsType.a when end - start == 4:
        return InternetAddress.fromRawAddress(bytes.sublist(start, end))
            .address;
      case DnsType.aaaa when end - start == 16:
        return InternetAddress.fromRawAddress(bytes.sublist(start, end))
            .address;
      case DnsType.cname || DnsType.ns || DnsType.ptr:
        return nameAt(start);
      case DnsType.mx:
        return '${u16(start)} ${nameAt(start + 2)}';
      case DnsType.srv:
        return '${u16(start)} ${u16(start + 2)} ${u16(start + 4)} '
            '${nameAt(start + 6)}';
      case DnsType.txt:
        final parts = <String>[];
        var at = start;
        while (at < end) {
          final length = bytes[at];
          parts.add(_text(at + 1, at + 1 + length));
          at += 1 + length;
        }
        return parts.join();
      case DnsType.soa:
        offset = start;
        final primary = _shown(name());
        final contact = _shown(name());
        final numbers = [
          for (var i = 0; i < 5; i++) data.getUint32(offset + i * 4),
        ];
        return '$primary $contact ${numbers.join(' ')}';
      case DnsType.caa:
        final flags = bytes[start];
        final tagLength = bytes[start + 1];
        final tag = latin1.decode(
          bytes.sublist(start + 2, start + 2 + tagLength),
        );
        return '$flags $tag "${_text(start + 2 + tagLength, end)}"';
      default:
        // RFC 3597's form for data of an unknown type.
        final hex = bytes
            .sublist(start, end)
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        return '\\# ${end - start} $hex';
    }
  }

  /// The root, as in a null MX record, is written as a dot.
  static String _shown(String name) => name.isEmpty ? '.' : name;

  /// Text as UTF-8 where it decodes, byte for byte otherwise.
  String _text(int start, int end) {
    final slice = bytes.sublist(start, end);
    try {
      return utf8.decode(slice);
    } on FormatException {
      return latin1.decode(slice);
    }
  }
}
