import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/settings/presentation/settings_cubit.dart';

import 'fakes.dart';

void main() {
  test(
    'injected Cubits restore persisted preferences and handle unknown values',
    () async {
      final old = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = old);
      final services = configureDependencies();
      addTearDown(services.reset);
      final first = services<SettingsCubit>();
      await first.restore();
      expect(first.state.preferences, const Preferences());
      await first.setLanguage(AppLanguage.ar);
      await first.setAppearance(Appearance.dark);
      await first.close();

      final second = services<SettingsCubit>();
      addTearDown(second.close);
      await second.restore();
      expect(
        second.state.preferences,
        const Preferences(
          appearance: Appearance.dark,
          language: AppLanguage.ar,
        ),
      );
      await SharedPreferencesAsync().setStringList('toolix.settings.v1', [
        'removed',
        'en',
      ]);
      await second.restore();
      expect(
        second.state.preferences,
        const Preferences(language: AppLanguage.en),
      );
      await SharedPreferencesAsync().setStringList('toolix.settings.v1', []);
      await second.restore();
      expect(second.state.preferences, const Preferences());
    },
  );

  test(
    'read failure falls back to system and write failure is retryable',
    () async {
      final repository = MemoryPreferences()..fail = true;
      final cubit = SettingsCubit(repository);
      addTearDown(cubit.close);
      await cubit.restore();
      expect(cubit.state.issue, SettingsIssue.read);
      await cubit.setLanguage(AppLanguage.en);
      expect(cubit.state.issue, SettingsIssue.write);
      expect(cubit.state.preferences.language, AppLanguage.en);
      repository.fail = false;
      await cubit.retrySave();
      expect(cubit.state.issue, isNull);
      expect(repository.value, cubit.state.preferences);
    },
  );

  test(
    'updates are immediate, writes are serialized and stale failures ignored',
    () async {
      final repository = _BlockedRepository();
      final cubit = SettingsCubit(repository);
      final first = cubit.setAppearance(Appearance.dark);
      final second = cubit.setLanguage(AppLanguage.ar);
      final third = cubit.setLanguage(AppLanguage.ar);
      expect(cubit.state.preferences.language, AppLanguage.ar);
      await Future<void>.delayed(Duration.zero);
      expect(repository.started, 1);
      repository.gate.complete();
      await Future.wait([first, second, third]);
      expect(repository.started, 2);
      expect(cubit.state.issue, isNull);
      expect(repository.value, cubit.state.preferences);
      await cubit.close();
    },
  );
}

class _BlockedRepository extends MemoryPreferences {
  final gate = Completer<void>();
  int started = 0;
  @override
  Future<void> save(Preferences preferences) async {
    if (++started == 1) {
      await gate.future;
      throw StateError('first write failed');
    }
    await super.save(preferences);
  }
}
