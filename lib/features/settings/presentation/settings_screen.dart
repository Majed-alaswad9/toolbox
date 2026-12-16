import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../domain/preferences.dart';
import 'settings_cubit.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.openGallery});
  final VoidCallback? openGallery;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return AppScaffold(
      title: strings.settings,
      body: ListView(
        padding: AppSpacing.gutter,
        children: [
          const PreferencesPanel(),
          if (openGallery != null) ...[
            const SizedBox(height: AppSpacing.xl),
            AppText(strings.development, role: TextRole.title),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              onTap: openGallery,
              child: Row(
                spacing: AppSpacing.md,
                children: [
                  const AppGlyph(Icons.dashboard_customize_outlined),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(strings.showcase, role: TextRole.title),
                        AppText(strings.showcaseHint, role: TextRole.hint),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ],
        ],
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
