import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/design/design.dart';
import '../core/services/file_selection.dart';
import '../features/settings/domain/preferences.dart';
import '../features/settings/presentation/settings_cubit.dart';
import '../l10n/generated/app_localizations.dart';
import '../l10n/l10n.dart';
import 'router.dart';

/// Takes ownership of the hydrated settings Cubit and app router.
class ToolixApp extends StatefulWidget {
  const ToolixApp({
    super.key,
    required this.settings,
    required this.tools,
    this.galleryFiles,
    this.onDispose,
  });
  final SettingsCubit settings;
  final ToolFactories tools;
  final FileSelection? galleryFiles;
  final Future<void> Function()? onDispose;
  @override
  State<ToolixApp> createState() => _ToolixAppState();
}

class _ToolixAppState extends State<ToolixApp> {
  late final _router = createRouter(widget.galleryFiles, widget.tools);

  @override
  void dispose() {
    _router.dispose();
    unawaited(widget.settings.close().then((_) => widget.onDispose?.call()));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: widget.settings,
    child: BlocSelector<SettingsCubit, SettingsState, Preferences>(
      selector: (state) => state.preferences,
      builder: (context, preferences) => MaterialApp.router(
        debugShowCheckedModeBanner: false,
        routerConfig: _router,
        onGenerateTitle: (context) => context.l10n.appName,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: preferences.language == AppLanguage.system
            ? null
            : Locale(preferences.language.name),
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeAnimationDuration: AppDurations.change,
        themeMode: switch (preferences.appearance) {
          Appearance.system => ThemeMode.system,
          Appearance.light => ThemeMode.light,
          Appearance.dark => ThemeMode.dark,
        },
      ),
    ),
  );
}
