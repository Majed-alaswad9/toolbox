import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../settings/domain/preferences.dart';
import '../../settings/presentation/settings_cubit.dart';
import '../domain/catalog.dart';
import 'tool_views.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// Owns only the search field's controller. Results derive from its text.
class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSpacing.contentWidth),
          child: ListView(
            padding: AppSpacing.gutter,
            children: [
              const _Header(),
              const SizedBox(height: AppSpacing.lg),
              AppSearchField(
                controller: _search,
                label: context.l10n.searchTools,
              ),
              const SizedBox(height: AppSpacing.xl),
              ValueListenableBuilder(
                valueListenable: _search,
                builder: (context, value, overview) => value.text.trim().isEmpty
                    ? overview!
                    : _Results(value.text),
                child: const _Overview(),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final colors = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      spacing: AppSpacing.md,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            // The brand color in both modes.
            color: dark ? colors.primaryContainer : colors.primary,
            borderRadius: AppRadius.control,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm + 2),
            child: Icon(
              Icons.layers_rounded,
              color: dark ? colors.onPrimaryContainer : colors.onPrimary,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(strings.appName, role: TextRole.title),
              AppText(strings.tagline, role: TextRole.hint),
            ],
          ),
        ),
        IconButton(
          tooltip: dark ? strings.switchToLight : strings.switchToDark,
          // Shows the mode in use. Choosing it overrides the system setting.
          icon: Icon(
            dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
          ),
          onPressed: () => context.read<SettingsCubit>().setAppearance(
            dark ? Appearance.light : Appearance.dark,
          ),
        ),
      ],
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview();

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: AppText(strings.categories, role: TextRole.title)),
            AppTextButton(
              strings.viewAll,
              onPressed: () => StatefulNavigationShell.of(context).goBranch(1),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        TileGrid(
          children: [
            for (final category in ToolCategory.values) CategoryTile(category),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        AppText(strings.quickTools, role: TextRole.title),
        const SizedBox(height: AppSpacing.sm),
        for (final tool in quickTools) ToolRow(tool),
      ],
    );
  }
}

class _Results extends StatelessWidget {
  const _Results(this.query);
  final String query;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final tools = findTools(query, strings.toolWords);
    if (tools.isEmpty) {
      return AppEmptyView(
        icon: Icons.search_off_rounded,
        message: strings.noToolsFound(query.trim()),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final tool in tools) ToolRow(tool)],
    );
  }
}
