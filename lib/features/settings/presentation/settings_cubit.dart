import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../domain/preferences.dart';

enum SettingsIssue { read, write }

final class SettingsState extends Equatable {
  const SettingsState(this.preferences, {this.issue});
  final Preferences preferences;
  final SettingsIssue? issue;
  @override
  List<Object?> get props => [preferences, issue];
}

@injectable
class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit(this._repository) : super(const SettingsState(Preferences()));
  final PreferencesRepository _repository;
  Future<void> _writes = Future.value();

  /// Hydrate before the first frame to avoid flashing the wrong theme.
  Future<void> restore() async {
    try {
      final preferences = await _repository.load();
      if (!isClosed) emit(SettingsState(preferences));
    } catch (_) {
      if (!isClosed) {
        emit(SettingsState(state.preferences, issue: SettingsIssue.read));
      }
    }
  }

  Future<void> setAppearance(Appearance appearance) => _update(
    Preferences(appearance: appearance, language: state.preferences.language),
  );
  Future<void> setLanguage(AppLanguage language) => _update(
    Preferences(appearance: state.preferences.appearance, language: language),
  );
  Future<void> retrySave() => _update(state.preferences);

  Future<void> _update(Preferences next) {
    if (isClosed || state == SettingsState(next)) return _writes;
    emit(SettingsState(next));
    // Apply immediately, serialize disk writes, and ignore obsolete failures.
    return _writes = _writes.then((_) async {
      try {
        await _repository.save(next);
      } catch (_) {
        if (!isClosed && identical(state.preferences, next)) {
          emit(SettingsState(next, issue: SettingsIssue.write));
        }
      }
    });
  }

  @override
  Future<void> close() async {
    await super.close();
    await _writes;
  }
}
