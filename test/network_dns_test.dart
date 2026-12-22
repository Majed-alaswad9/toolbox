import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/features/network/data/dns_over_https.dart';
import 'package:toolix/features/network/domain/dns.dart';
import 'package:toolix/features/network/presentation/dns_cubit.dart';
import 'package:toolix/features/network/presentation/dns_screen.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

/// Builds DNS responses for the decoder. Names in records are written in
/// full unless given as a pointer.
class _Message {
  _Message({this.code = 0, this.ad = false, this.response = true});
  final int code;
  final bool ad;
  final bool response;
  final _records = BytesBuilder();
  int _count = 0;

  static List<int> name(String name) => [
    for (final label in name.split('.').where((l) => l.isNotEmpty)) ...[
      label.length,
      ...label.codeUnits,
    ],
    0,
  ];

  /// Points at the question's name, right after the header.
  static const question = [0xc0, 0x0c];

  void add(List<int> owner, int type, int ttl, List<int> data) {
    _count++;
    _records
      ..add(owner)
      ..add([type >> 8, type & 0xff, 0, 1])
      ..add([ttl >> 24 & 0xff, ttl >> 16 & 0xff, ttl >> 8 & 0xff, ttl & 0xff])
      ..add([data.length >> 8, data.length & 0xff])
      ..add(data);
  }

  Uint8List bytes(String query, DnsType type) {
    final flags = (response ? 0x8000 : 0) | 0x0180 | (ad ? 0x20 : 0) | code;
    return (BytesBuilder()
          ..add([0, 0, flags >> 8, flags & 0xff, 0, 1, 0, _count, 0, 0, 0, 0])
          ..add(name(query))
          ..add([type.code >> 8, type.code & 0xff, 0, 1])
          ..add(_records.takeBytes()))
        .takeBytes();
  }
}

List<int> u16(int value) => [value >> 8, value & 0xff];
List<int> u32(int value) => [...u16(value >> 16), ...u16(value & 0xffff)];

DnsAnswer decode(Uint8List bytes, String query, DnsType type) => decodeAnswer(
  bytes,
  query: query,
  type: type,
  resolver: DnsResolver.cloudflare,
  elapsed: Duration.zero,
);

const github = [
  DnsRecord(name: 'www.github.com', type: 5, ttl: 3600, value: 'github.com'),
  DnsRecord(name: 'github.com', type: 1, ttl: 60, value: '140.82.121.3'),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('names', () {
    test('domains, links and ports', () {
      expect(DnsQuery.parse('  Example.COM. ').name, 'example.com');
      expect(
        DnsQuery.parse('https://www.example.com/a?b#c').name,
        'www.example.com',
      );
      expect(DnsQuery.parse('example.com/path').name, 'example.com');
      expect(DnsQuery.parse('example.com:8443').name, 'example.com');
      expect(
        DnsQuery.parse('_sip._tcp.example.com').name,
        '_sip._tcp.example.com',
      );
      expect(DnsQuery.parse('example.com').reverse, isFalse);
    });

    test('international names become punycode', () {
      expect(punycode('bücher'), 'bcher-kva');
      expect(punycode('例え'), 'r8jz45g');
      expect(punycode('テスト'), 'zckzah');
      expect(DnsQuery.parse('münchen.de').name, 'xn--mnchen-3ya.de');
      expect(DnsQuery.parse('مثال.إختبار').name, 'xn--mgbh0fb.xn--kgbechtv');
    });

    test('IP addresses become reverse names', () {
      expect(
        DnsQuery.parse('1.2.3.4'),
        const DnsQuery('4.3.2.1.in-addr.arpa', reverse: true),
      );
      expect(
        DnsQuery.parse('2606:4700:4700::1111').name,
        '1.1.1.1.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.0.7.4.0.0.7.4.6.0.6.2'
        '.ip6.arpa',
      );
    });

    test('invalid names', () {
      for (final (input, error) in [
        ('', DnsNameError.empty),
        ('   ', DnsNameError.empty),
        ('a..b', DnsNameError.invalid),
        ('exa mple.com', DnsNameError.invalid),
        ('-start.com', DnsNameError.invalid),
        ('end-.com', DnsNameError.invalid),
        ('.', DnsNameError.invalid),
        ('${'a' * 64}.com', DnsNameError.tooLong),
        ('${List.filled(51, 'abcd').join('.')}.com', DnsNameError.tooLong),
      ]) {
        expect(() => DnsQuery.parse(input), throwsA(error), reason: input);
      }
    });
  });

  group('messages', () {
    test('query', () {
      expect(encodeQuery('example.com', DnsType.mx), [
        0, 0, 0x01, 0x20, 0, 1, 0, 0, 0, 0, 0, 0, //
        7, ...'example'.codeUnits, 3, ...'com'.codeUnits, 0,
        0, 15, 0, 1,
      ]);
    });

    test('every record type, with compression', () {
      final m = _Message(ad: true)
        ..add(_Message.question, 1, 60, [93, 184, 216, 34])
        ..add(_Message.question, 28, 60, [
          0x26,
          0x06,
          0x47,
          0,
          0x47,
          0,
          0,
          0,
          0,
          0,
          0,
          0,
          0,
          0,
          0x11,
          0x11,
        ])
        ..add(_Message.question, 15, 300, [0, 10, ..._Message.name('mail')])
        ..add(_Message.question, 15, 300, [0, 0, 0])
        ..add(_Message.question, 16, 120, [
          5,
          ...'v=spf'.codeUnits,
          3,
          ...'1 a'.codeUnits,
        ])
        ..add(_Message.question, 16, 120, [0])
        ..add(_Message.question, 6, 3600, [
          ..._Message.name('ns1.example.com'),
          ..._Message.name('admin.example.com'),
          ...u32(2026121801),
          ...u32(7200),
          ...u32(3600),
          ...u32(1209600),
          ...u32(300),
        ])
        ..add(_Message.question, 257, 86400, [
          0,
          5,
          ...'issue'.codeUnits,
          ...'pki.goog'.codeUnits,
        ])
        ..add(_Message.question, 33, 60, [
          ...u16(10),
          ...u16(5),
          ...u16(5269),
          ..._Message.name('xmpp.example.com'),
        ])
        ..add(_Message.question, 2, 60, [0xc0, 0x0c])
        ..add(_Message.question, 99, 60, [0xab, 0x01]);
      final answer = decode(
        m.bytes('example.com', DnsType.txt),
        'example.com',
        DnsType.txt,
      );
      expect(answer.status, DnsStatus.found);
      expect(answer.authenticated, isTrue);
      expect(answer.records.map((r) => (r.typeLabel, r.value)), [
        ('A', '93.184.216.34'),
        ('AAAA', '2606:4700:4700::1111'),
        ('MX', '10 mail'),
        ('MX', '0 .'),
        ('TXT', 'v=spf1 a'),
        ('TXT', ''),
        (
          'SOA',
          'ns1.example.com admin.example.com 2026121801 7200 3600 1209600 300',
        ),
        ('CAA', '0 issue "pki.goog"'),
        ('SRV', '10 5 5269 xmpp.example.com'),
        ('NS', 'example.com'),
        ('TYPE99', r'\# 2 ab01'),
      ]);
      expect(answer.records.first.name, 'example.com');
      expect(answer.records.first.ttl, 60);
    });

    test('UTF-8 text', () {
      final bytes = utf8.encode('مرحبا');
      final m = _Message()
        ..add(_Message.question, 16, 60, [bytes.length, ...bytes]);
      expect(
        decode(
          m.bytes('a.com', DnsType.txt),
          'a.com',
          DnsType.txt,
        ).records.single.value,
        'مرحبا',
      );
    });

    test('MX and SRV by priority, other records as received', () {
      DnsRecord mx(int priority) => DnsRecord(
        name: 'a.com',
        type: 15,
        ttl: 60,
        value: '$priority mx$priority.a.com',
      );
      final answer = DnsAnswer(
        query: 'a.com',
        type: DnsType.mx,
        resolver: DnsResolver.google,
        status: DnsStatus.found,
        elapsed: Duration.zero,
        records: [github.first, mx(30), mx(5), mx(10)],
      );
      expect(answer.ordered, [github.first, mx(5), mx(10), mx(30)]);
      final txt = DnsAnswer(
        query: 'a.com',
        type: DnsType.txt,
        resolver: DnsResolver.google,
        status: DnsStatus.found,
        elapsed: Duration.zero,
        records: [mx(30), mx(5)],
      );
      expect(txt.ordered, [mx(30), mx(5)]);
    });

    test('a CNAME chain', () {
      final m = _Message()
        ..add(_Message.question, 5, 3600, _Message.name('github.com'))
        ..add(_Message.name('github.com'), 1, 60, [140, 82, 121, 3]);
      final answer = decode(
        m.bytes('www.github.com', DnsType.a),
        'www.github.com',
        DnsType.a,
      );
      expect(answer.records, github);
      expect(answer.status, DnsStatus.found);
    });

    test('statuses', () {
      DnsStatus status(_Message m) =>
          decode(m.bytes('a.com', DnsType.a), 'a.com', DnsType.a).status;
      expect(status(_Message()), DnsStatus.empty);
      expect(
        status(_Message()..add(_Message.question, 5, 60, _Message.name('b'))),
        DnsStatus.empty,
      );
      expect(status(_Message(code: 3)), DnsStatus.missing);
      expect(status(_Message(code: 2)), DnsStatus.failed);
      expect(status(_Message(code: 5)), DnsStatus.refused);
    });

    test('broken messages', () {
      expect(
        () => decode(
          _Message(response: false).bytes('a.com', DnsType.a),
          'a.com',
          DnsType.a,
        ),
        throwsFormatException,
      );
      expect(() => decode(Uint8List(5), 'a', DnsType.a), throwsFormatException);
      final truncated =
          (_Message()..add(_Message.question, 1, 60, [1, 2, 3, 4])).bytes(
            'a.com',
            DnsType.a,
          );
      expect(
        () => decode(
          Uint8List.sublistView(truncated, 0, truncated.length - 2),
          'a.com',
          DnsType.a,
        ),
        throwsFormatException,
      );
      // A name that points at itself.
      final loop = (_Message()..add([0xc0, 0x17], 1, 60, [1, 2, 3, 4])).bytes(
        'a.com',
        DnsType.a,
      );
      expect(() => decode(loop, 'a.com', DnsType.a), throwsFormatException);
    });
  });

  group('DNS-over-HTTPS', () {
    HttpOverrides? mocked;
    setUp(() {
      // The widget test binding answers every request with 400.
      mocked = HttpOverrides.current;
      HttpOverrides.global = null;
    });
    tearDown(() => HttpOverrides.global = mocked);

    Future<(HttpServer, List<HttpHeaders>, List<List<int>>)> serve(
      FutureOr<void> Function(HttpResponse response) answer,
    ) async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0)
        ..autoCompress = true;
      final headers = <HttpHeaders>[];
      final bodies = <List<int>>[];
      server.listen((request) async {
        headers.add(request.headers);
        bodies.add(await request.expand((chunk) => chunk).toList());
        expect(request.method, 'POST');
        await answer(request.response);
      });
      addTearDown(() => server.close(force: true));
      return (server, headers, bodies);
    }

    DnsOverHttps at(HttpServer server, {Duration? timeout}) => DnsOverHttps({
      for (final resolver in DnsResolver.values)
        resolver: Uri.http('127.0.0.1:${server.port}', '/dns-query'),
    }, timeout: timeout ?? const Duration(seconds: 5));

    test('posts a DNS message and reads the answer', () async {
      final message =
          (_Message()..add(_Message.question, 15, 300, [
                0,
                10,
                ..._Message.name('mx.a.com'),
              ]))
              .bytes('a.com', DnsType.mx);
      final (server, headers, bodies) = await serve(
        (response) => response
          ..headers.contentType = ContentType('application', 'dns-message')
          ..add(message)
          ..close(),
      );
      final answer = await at(server)
          .lookup(DnsQuery.parse('a.com'), DnsType.mx, DnsResolver.google);
      expect(answer.records.single.value, '10 mx.a.com');
      expect(answer.resolver, DnsResolver.google);
      expect(answer.query, 'a.com');
      expect(bodies.single, encodeQuery('a.com', DnsType.mx));
      expect(headers.single.contentType?.mimeType, 'application/dns-message');
      expect(
        headers.single.value(HttpHeaders.acceptEncodingHeader),
        'identity',
      );
      expect(
        headers.single.value(HttpHeaders.acceptHeader),
        'application/dns-message',
      );
    });

    test('errors from the resolver', () async {
      final (failing, _, _) = await serve(
        (response) => response
          ..statusCode = 500
          ..close(),
      );
      await expectLater(
        at(failing)
            .lookup(const DnsQuery('a.com'), DnsType.a, DnsResolver.cloudflare),
        throwsA(DnsFailure.server),
      );
      final (garbage, _, _) = await serve(
        (response) => response
          ..write('<html>')
          ..close(),
      );
      await expectLater(
        at(garbage)
            .lookup(const DnsQuery('a.com'), DnsType.a, DnsResolver.cloudflare),
        throwsA(DnsFailure.server),
      );
    });

    test('unreachable or silent resolvers', () async {
      final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = closed.port;
      await closed.close();
      await expectLater(
        DnsOverHttps({
          DnsResolver.cloudflare: Uri.http('127.0.0.1:$port', '/dns-query'),
        }).lookup(const DnsQuery('a.com'), DnsType.a, DnsResolver.cloudflare),
        throwsA(DnsFailure.offline),
      );
      final silent = Completer<void>();
      final (server, _, _) = await serve((_) => silent.future);
      await expectLater(
        at(
          server,
          timeout: const Duration(milliseconds: 300),
        ).lookup(const DnsQuery('a.com'), DnsType.a, DnsResolver.cloudflare),
        throwsA(DnsFailure.offline),
      );
      silent.complete();
    });
  });

  group('cubit', () {
    test('restores the resolver and recent names', () async {
      final cubit = DnsCubit(
        TestDns(),
        MemoryDnsHistory(names: ['a.com'], resolver: DnsResolver.adguard),
      );
      await cubit.initialize();
      expect(cubit.state.recent, ['a.com']);
      expect(cubit.state.resolver, DnsResolver.adguard);
      await cubit.close();
    });

    test('looks up and remembers the name', () async {
      final dns = TestDns({DnsType.a: github});
      final history = MemoryDnsHistory(
        names: [for (var i = 0; i < 10; i++) 'n$i.com'],
      );
      final cubit = DnsCubit(dns, history);
      await cubit.initialize();
      await cubit.lookUp(' www.github.com ');
      expect(cubit.state.answer!.records, github);
      expect(cubit.state.loading, isFalse);
      expect(cubit.state.recent.first, 'www.github.com');
      expect(cubit.state.recent, hasLength(10));
      expect(history.names, cubit.state.recent);
      await cubit.lookUp('n5.com');
      expect(cubit.state.recent.take(2), ['n5.com', 'www.github.com']);
      expect(cubit.state.recent, hasLength(10));
      await cubit.clearRecent();
      expect(history.names, isEmpty);
      await cubit.close();
    });

    test('a bad name is reported without a lookup', () async {
      final dns = TestDns();
      final cubit = DnsCubit(dns, MemoryDnsHistory());
      await cubit.lookUp('a..b');
      expect(cubit.state.nameError, DnsNameError.invalid);
      expect(dns.asked, isEmpty);
      cubit.edited();
      expect(cubit.state.nameError, isNull);
      await cubit.close();
    });

    test('an IP address switches to PTR', () async {
      final dns = TestDns();
      final cubit = DnsCubit(dns, MemoryDnsHistory());
      await cubit.lookUp('1.1.1.1');
      expect(cubit.state.type, DnsType.ptr);
      expect(dns.asked.single.$1.name, '1.1.1.1.in-addr.arpa');
      await cubit.close();
    });

    test('changing the type or resolver repeats the lookup', () async {
      final dns = TestDns();
      final history = MemoryDnsHistory();
      final cubit = DnsCubit(dns, history);
      await cubit.selectType(DnsType.mx);
      expect(dns.asked, isEmpty);
      await cubit.lookUp('a.com');
      await cubit.selectType(DnsType.txt);
      await cubit.selectResolver(DnsResolver.google);
      expect(history.resolver, DnsResolver.google);
      expect(dns.asked.map((a) => (a.$2, a.$3)), [
        (DnsType.mx, DnsResolver.cloudflare),
        (DnsType.txt, DnsResolver.cloudflare),
        (DnsType.txt, DnsResolver.google),
      ]);
      await cubit.close();
    });

    test('failures clear the old answer', () async {
      final dns = TestDns({DnsType.a: github});
      final cubit = DnsCubit(dns, MemoryDnsHistory()..fail = true);
      await cubit.initialize();
      await cubit.lookUp('github.com');
      expect(cubit.state.answer, isNotNull);
      dns.error = DnsFailure.offline;
      await cubit.lookUp('github.com');
      expect(cubit.state.failure, DnsFailure.offline);
      expect(cubit.state.answer, isNull);
      dns.error = StateError('bad');
      await cubit.lookUp('github.com');
      expect(cubit.state.failure, DnsFailure.server);
      await cubit.close();
    });

    test('only the latest lookup is shown', () async {
      final dns = TestDns({DnsType.a: github})..hold = Completer<void>();
      final cubit = DnsCubit(dns, MemoryDnsHistory());
      final first = cubit.lookUp('first.com');
      final second = cubit.lookUp('second.com');
      dns.hold!.complete();
      await Future.wait([first, second]);
      expect(cubit.state.answer!.query, 'second.com');
      expect(cubit.state.recent, ['second.com']);
      await cubit.close();
    });
  });

  test('TTL in the largest unit', () {
    final s = lookupAppLocalizations(const Locale('en'));
    expect(s.ttl(45), 'TTL 45 s');
    expect(s.ttl(300), 'TTL 5 min');
    expect(s.ttl(90), 'TTL 1.5 min');
    expect(s.ttl(3600), 'TTL 1 h');
    expect(s.ttl(86400), 'TTL 1 d');
    expect(s.ttl(0), 'TTL 0 s');
    expect(s.ttl(2365), 'TTL 39 min');
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets('DNS lookup in ${language.name} / ${appearance.name}', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final dns = TestDns({
          DnsType.a: github,
          DnsType.mx: const [
            DnsRecord(
              name: 'github.com',
              type: 15,
              ttl: 300,
              value: '1 aspmx.l.google.com',
            ),
          ],
        });
        final history = MemoryDnsHistory(names: ['example.com']);
        await launch(
          tester,
          dns: dns,
          dnsHistory: history,
          initial: Preferences(language: language, appearance: appearance),
        );
        final s = lookupAppLocalizations(Locale(language.name));
        await tapVisible(tester, find.text(s.categoryNetwork));
        await tapVisible(tester, find.text(s.toolDns));
        expect(find.byType(DnsScreen), findsOneWidget);
        expect(find.text(s.dnsIdle), findsOneWidget);
        expect(find.text('example.com'), findsOneWidget);

        await tapVisible(tester, find.text(s.dnsLookUp));
        expect(find.text(s.dnsEmptyName), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'www.github.com');
        await tester.pump();
        expect(find.text(s.dnsEmptyName), findsNothing);
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(find.text('140.82.121.3'), findsOneWidget);
        expect(find.text(s.dnsRecords(1)), findsNothing);
        expect(find.textContaining(s.dnsRecords(1)), findsOneWidget);
        expect(find.text(s.dnsDnssec), findsOneWidget);
        expect(find.text('github.com · ${s.ttl(60)}'), findsOneWidget);

        await tapVisible(tester, find.text('MX'));
        expect(dns.asked.last.$2, DnsType.mx);
        expect(find.text('1 aspmx.l.google.com'), findsOneWidget);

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
        await tapVisible(tester, find.byTooltip(s.netCopy('MX')));
        expect(copied, {'text': '1 aspmx.l.google.com'});

        await tapVisible(tester, find.text('AdGuard'));
        expect(dns.asked.last.$3, DnsResolver.adguard);
        expect(history.resolver, DnsResolver.adguard);

        await tapVisible(tester, find.text('example.com'));
        expect(dns.asked.last.$1.name, 'example.com');
        // The field, the recent chip and the answer's title.
        expect(find.text('example.com'), findsNWidgets(3));
        expect(history.names, ['example.com', 'www.github.com']);
        expect(find.text(s.dnsPrivacy), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('missing names and unreachable resolvers', (tester) async {
    final dns = TestDns()..status = DnsStatus.missing;
    await launch(tester, dns: dns);
    final s = lookupAppLocalizations(const Locale('en'));
    await tapVisible(tester, find.text(s.categoryNetwork));
    await tapVisible(tester, find.text(s.toolDns));
    await tester.enterText(find.byType(TextField), 'nothing.example');
    await tapVisible(tester, find.text(s.dnsLookUp));
    expect(find.text(s.dnsMissing('nothing.example')), findsOneWidget);
    dns.error = DnsFailure.offline;
    await tapVisible(tester, find.text(s.dnsLookUp));
    expect(find.text(s.dnsOffline('Cloudflare')), findsOneWidget);
    await tester.enterText(find.byType(TextField), '8.8.8.8');
    dns.error = null;
    dns.status = null;
    await tapVisible(tester, find.text(s.dnsLookUp));
    expect(dns.asked.last.$2, DnsType.ptr);
    expect(
      find.text(s.dnsEmpty('8.8.8.8.in-addr.arpa', 'PTR')),
      findsOneWidget,
    );
  });
}
