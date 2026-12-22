import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../domain/catalog.dart';
import 'tool_views.dart';

/// Every category and its tools.
class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.navTools,
    body: ListView(
      padding: AppSpacing.gutter,
      children: [
        for (final category in ToolCategory.values) ...[
          AppText(context.l10n.categoryName(category), role: TextRole.title),
          const SizedBox(height: AppSpacing.md),
          ToolGrid(category),
          const SizedBox(height: AppSpacing.xl),
        ],
      ],
    ),
  );
}

class CategoryScreen extends StatelessWidget {
  const CategoryScreen(this.category, {super.key});
  final ToolCategory category;

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.categoryName(category),
    body: ListView(padding: AppSpacing.gutter, children: [ToolGrid(category)]),
  );
}
