import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../domain/preferences.dart';
import 'settings_cubit.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.openCompression,
    required this.openResize,
    required this.openConvert,
    this.openGallery,
  });
  final VoidCallback openCompression;
  final VoidCallback openResize;
  final VoidCallback openConvert;
  final VoidCallback? openGallery;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return AppScaffold(
      title: strings.appName,
      body: ListView(
        padding: AppSpacing.gutter,
        children: [
          const _Welcome(),
          const SizedBox(height: AppSpacing.xl),
          AppText(strings.imageTools, role: TextRole.title),
          const SizedBox(height: AppSpacing.md),
          _Shortcut(
            icon: Icons.compress_rounded,
            title: strings.imageCompression,
            hint: strings.compressionHint,
            onTap: openCompression,
          ),
          const SizedBox(height: AppSpacing.md),
          _Shortcut(
            icon: Icons.photo_size_select_large_rounded,
            title: strings.imageResize,
            hint: strings.resizeHint,
            onTap: openResize,
          ),
          const SizedBox(height: AppSpacing.md),
          _Shortcut(
            icon: Icons.swap_horiz_rounded,
            title: strings.imageConvert,
            hint: strings.convertHint,
            onTap: openConvert,
          ),
          const SizedBox(height: AppSpacing.xl),
          AppText(strings.settings, role: TextRole.title),
          const SizedBox(height: AppSpacing.md),
          const PreferencesPanel(),
          if (openGallery != null) ...[
            const SizedBox(height: AppSpacing.xl),
            AppText(strings.development, role: TextRole.title),
            const SizedBox(height: AppSpacing.md),
            _Shortcut(
              icon: Icons.dashboard_customize_outlined,
              title: strings.showcase,
              hint: strings.showcaseHint,
              onTap: openGallery,
            ),
          ],
        ],
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.title,
    required this.hint,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    child: Row(
      spacing: AppSpacing.md,
      children: [
        AppGlyph(icon),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(title, role: TextRole.title),
              AppText(hint, role: TextRole.hint),
            ],
          ),
        ),
        const Icon(Icons.arrow_forward_ios_rounded, size: AppSpacing.lg),
      ],
    ),
  );
}

class _Welcome extends StatelessWidget {
  const _Welcome();
  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadius.card,
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [scheme.primaryContainer, scheme.tertiaryContainer],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            Icon(
              Icons.handyman_rounded,
              color: scheme.onPrimaryContainer,
              size: AppSpacing.xxl,
            ),
            AppText(
              context.l10n.personalize,
              role: TextRole.headline,
              color: scheme.onPrimaryContainer,
            ),
            AppText(
              context.l10n.settingsHint,
              color: scheme.onPrimaryContainer,
            ),
          ],
        ),
      ),
    );
  }
}

class PreferencesPanel extends StatelessWidget {
  const PreferencesPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<SettingsCubit>();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.lg,
        children: [
          AppText(strings.appearance, role: TextRole.label),
          BlocSelector<SettingsCubit, SettingsState, Appearance>(
            selector: (state) => state.preferences.appearance,
            builder: (context, current) => Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (final mode in Appearance.values)
                  ChoiceChip(
                    selected: current == mode,
                    showCheckmark: false,
                    avatar: Icon(switch (mode) {
                      Appearance.system => Icons.brightness_auto_outlined,
                      Appearance.light => Icons.light_mode_outlined,
                      Appearance.dark => Icons.dark_mode_outlined,
                    }),
                    label: Text(switch (mode) {
                      Appearance.system => strings.system,
                      Appearance.light => strings.light,
                      Appearance.dark => strings.dark,
                    }),
                    onSelected: (_) => cubit.setAppearance(mode),
                  ),
              ],
            ),
          ),
          BlocSelector<SettingsCubit, SettingsState, AppLanguage>(
            selector: (state) => state.preferences.language,
            builder: (context, current) => AppDropdown(
              label: strings.language,
              value: current,
              onChanged: cubit.setLanguage,
              options: {
                AppLanguage.system: strings.system,
                AppLanguage.en: strings.english,
                AppLanguage.ar: strings.arabic,
              },
            ),
          ),
          const _SettingsWarning(),
        ],
      ),
    );
  }
}

class _SettingsWarning extends StatelessWidget {
  const _SettingsWarning();
  @override
  Widget build(BuildContext context) {
    final issue = context.select((SettingsCubit cubit) => cubit.state.issue);
    return switch (issue) {
      null => const SizedBox.shrink(),
      SettingsIssue.read => AppErrorView(message: context.l10n.readFailed),
      SettingsIssue.write => AppErrorView(
        message: context.l10n.saveFailed,
        onRetry: context.read<SettingsCubit>().retrySave,
      ),
    };
  }
}
