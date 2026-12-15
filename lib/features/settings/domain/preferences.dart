import 'package:equatable/equatable.dart';

enum Appearance { system, light, dark }

enum AppLanguage { system, en, ar }

final class Preferences extends Equatable {
  const Preferences({
    this.appearance = Appearance.system,
    this.language = AppLanguage.system,
  });
  final Appearance appearance;
  final AppLanguage language;
  @override
  List<Object> get props => [appearance, language];
}

abstract interface class PreferencesRepository {
  Future<Preferences> load();
  Future<void> save(Preferences preferences);
}
