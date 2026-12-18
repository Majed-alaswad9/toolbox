import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/dns.dart';

/// Keeps recent names and the chosen resolver in SharedPreferences.
@LazySingleton(as: DnsHistory)
class DnsHistoryStore implements DnsHistory {
  static const _names = 'toolix.dns.recent.v1';
  static const _resolver = 'toolix.dns.resolver.v1';
  late final _store = SharedPreferencesAsync();

  @override
  Future<({List<String> names, DnsResolver? resolver})> load() async {
    final (names, resolver) = await (
      _store.getStringList(_names),
      _store.getString(_resolver),
    ).wait;
    return (
      names: [...?names?.take(dnsHistoryLimit)],
      resolver: DnsResolver.values.asNameMap()[resolver],
    );
  }

  @override
  Future<void> saveNames(List<String> names) => names.isEmpty
      ? _store.remove(_names)
      : _store.setStringList(_names, names.take(dnsHistoryLimit).toList());

  @override
  Future<void> saveResolver(DnsResolver resolver) =>
      _store.setString(_resolver, resolver.name);
}
