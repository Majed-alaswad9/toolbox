import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';

import '../core/design/design.dart';
import '../core/services/file_selection.dart';
import '../features/downloads/domain/download.dart';
import '../features/downloads/presentation/download_screen.dart';
import '../features/home/domain/catalog.dart';
import '../features/settings/domain/preferences.dart';
import '../features/utilities/data/json_files.dart';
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
    this.downloads,
    this.galleryFiles,
    this.onDispose,
    this.receiveJson = false,
  });
  final SettingsCubit settings;
  final ToolFactories tools;

  /// Picked up at launch, because downloads outlive the app.
  final Downloads? downloads;
  final FileSelection? galleryFiles;
  final Future<void> Function()? onDispose;
  final bool receiveJson;
  @override
  State<ToolixApp> createState() => _ToolixAppState();
}

class _ToolixAppState extends State<ToolixApp> {
  late final _router = createRouter(widget.galleryFiles, widget.tools);

  static const _jsonInbox = MethodChannel('com.ma.toolix/json_inbox');
  bool _draining = false;
  bool _drainAgain = false;

  @override
  void initState() {
    super.initState();
    if (widget.receiveJson) {
      _jsonInbox.setMethodCallHandler((call) async {
        if (call.method == 'available') await _takeJson();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_takeJson());
      });
    }
  }

  /// Pulling a pending value handles both launch and shares while running.
  Future<void> _takeJson() async {
    if (_draining) {
      _drainAgain = true;
      return;
    }
    _draining = true;
    try {
      do {
        _drainAgain = false;
        final message = await _jsonInbox.invokeMapMethod<Object?, Object?>(
          'take',
        );
        if (!mounted) return;
        if (message != null) {
          final file = SharedJson.fromMessage(message);
          if (_router.state.matchedLocation == Tool.json.path) {
            unawaited(_router.pushReplacement(Tool.json.path, extra: file));
          } else {
            unawaited(_router.push(Tool.json.path, extra: file));
          }
        }
      } while (_drainAgain);
    } on PlatformException {
      // The inbox passes read failures as data for the JSON screen.
    } on MissingPluginException {
      // Tests and non-mobile hosts have no document inbox.
    } finally {
      _draining = false;
    }
  }

  /// Shows the tool whose notification was tapped, unless it is on screen.
  void _open(DownloadKind kind) {
    final path = switch (kind) {
      DownloadKind.file => Tool.fileDownload,
      DownloadKind.video => Tool.videoDownload,
    }.path;
    if (_router.state.matchedLocation != path) unawaited(_router.push(path));
  }

  @override
  void dispose() {
    if (widget.receiveJson) _jsonInbox.setMethodCallHandler(null);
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
        builder: (_, child) => switch (widget.downloads) {
          final downloads? => _DownloadHost(
            downloads: downloads,
            onOpen: _open,
            child: child!,
          ),
          null => child!,
        },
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

/// Picks up earlier downloads once the app's language is known, and keeps
/// their notifications in it.
class _DownloadHost extends StatefulWidget {
  const _DownloadHost({
    required this.downloads,
    required this.onOpen,
    required this.child,
  });
  final Downloads downloads;
  final ValueChanged<DownloadKind> onOpen;
  final Widget child;
  @override
  State<_DownloadHost> createState() => _DownloadHostState();
}

class _DownloadHostState extends State<_DownloadHost> {
  late final _opened = widget.downloads.opened.listen(widget.onOpen);
  Locale? _locale;

  @override
  void initState() {
    super.initState();
    _opened;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context);
    if (locale == _locale) return;
    _locale = locale;
    unawaited(_prepare(context.l10n.downloadNotices));
  }

  Future<void> _prepare(DownloadNotices notices) async {
    try {
      await widget.downloads.localize(notices);
      await widget.downloads.initialize();
    } on Exception {
      // The download tools report a failure when they are opened.
    }
  }

  @override
  void dispose() {
    unawaited(_opened.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
