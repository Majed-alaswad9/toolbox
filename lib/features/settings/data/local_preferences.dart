import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/preferences.dart';

@LazySingleton(as: PreferencesRepository)
class LocalPreferences implements PreferencesRepository {
  static const _key = 'toolix.settings.v1';
  late final _store = SharedPreferencesAsync();

  @override
  Future<Preferences> load() async {
    final names = await _store.getStringList(_key);
    if (names == null || names.length != 2) return const Preferences();
    return Preferences(
      appearance:
          Appearance.values.asNameMap()[names.first] ?? Appearance.system,
      language:
          AppLanguage.values.asNameMap()[names.last] ?? AppLanguage.system,
    );
  }

  @override
  Future<void> save(Preferences preferences) => _store.setStringList(_key, [
    preferences.appearance.name,
    preferences.language.name,
  ]);
}
