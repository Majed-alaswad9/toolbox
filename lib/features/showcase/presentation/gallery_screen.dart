import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../core/services/file_selection.dart';
import '../../../l10n/l10n.dart';
import '../../settings/presentation/settings_screen.dart';
import 'examples.dart';
import 'file_example.dart';

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key, required this.files});
  final FileSelection files;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return BlocProvider(
      create: (_) => SelectionCubit(widget.files),
      child: AppScaffold(
        title: strings.showcase,
        actions: [
          AppIconButton(
            Icons.tune_rounded,
            tooltip: strings.settings,
            onPressed: () => AppBottomSheet.show<void>(
              context,
              (_) => const PreferencesPanel(),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
        ],
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: AppSpacing.gutter,
          child: Column(
            spacing: AppSpacing.lg,
            children: [
              AppSearchField(controller: _query, label: strings.search),
              ValueListenableBuilder(
                valueListenable: _query,
                builder: (context, value, _) => _Sections(
                  query: value.text.trim().toLowerCase(),
                  clear: _query.clear,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sections extends StatelessWidget {
  const _Sections({required this.query, required this.clear});
  final String query;
  final VoidCallback clear;
  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final sections = <String, Widget>{
      strings.colors: const ColorExample(),
      strings.actions: const ActionExample(),
      strings.inputs: const FormExample(),
      strings.states: const StateExample(),
      strings.files: const FileExample(),
      strings.processing: const ProgressExample(),
      strings.comparison: const ComparisonExample(),
    };
    final matches = [
      for (final entry in sections.entries)
        if (entry.key.toLowerCase().contains(query))
          AppCard(
            key: ValueKey(entry.value.runtimeType),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.lg,
              children: [
                AppText(entry.key, role: TextRole.title),
                entry.value,
              ],
            ),
          ),
    ];
    if (matches.isEmpty) {
      return AppEmptyView(
        message: strings.noMatches,
        icon: Icons.search_off_rounded,
        action: AppTextButton(strings.clear, onPressed: clear),
      );
    }
    return Column(spacing: AppSpacing.lg, children: matches);
  }
}
