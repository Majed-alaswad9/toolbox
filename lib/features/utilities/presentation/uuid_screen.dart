import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../domain/uuid.dart';
import 'utility_views.dart';
import 'uuid_cubit.dart';

class UuidScreen extends StatelessWidget {
  const UuidScreen({super.key});

  @override
  Widget build(BuildContext context) => UtilityPage(
    title: context.l10n.uuidTool,
    notes: [context.l10n.uuidLocal],
    children: const [_Options(), _Ids()],
  );
}

class _Options extends StatelessWidget {
  const _Options();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<UuidCubit>();
    return AppCard(
      child: BlocBuilder<UuidCubit, UuidState>(
        buildWhen: (a, b) =>
            a.version != b.version || a.count != b.count || a.upper != b.upper,
        builder: (context, state) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final version in UuidVersion.values)
                  ChoiceChip(
                    label: Text(switch (version) {
                      UuidVersion.v4 => s.uuidV4,
                      UuidVersion.v7 => s.uuidV7,
                    }),
                    selected: state.version == version,
                    onSelected: (_) => cubit.setVersion(version),
                  ),
              ],
            ),
            AppText(switch (state.version) {
              UuidVersion.v4 => s.uuidV4Hint,
              UuidVersion.v7 => s.uuidV7Hint,
            }, role: TextRole.hint),
            AppText(s.uuidCount, role: TextRole.label),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final count in uuidCounts)
                  ChoiceChip(
                    label: Text('$count'),
                    selected: state.count == count,
                    onSelected: (_) => cubit.setCount(count),
                  ),
              ],
            ),
            AppSwitch(
              label: s.uuidUpper,
              value: state.upper,
              onChanged: cubit.setUpper,
            ),
            AppButton(
              s.uuidNew,
              icon: Icons.refresh_rounded,
              onPressed: cubit.renew,
            ),
          ],
        ),
      ),
    );
  }
}

class _Ids extends StatelessWidget {
  const _Ids();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return AppCard(
      child: BlocBuilder<UuidCubit, UuidState>(
        buildWhen: (a, b) => a.created != b.created || a.upper != b.upper,
        builder: (context, state) {
          final ids = state.ids;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, id) in ids.indexed)
                CodeRow(id, name: ids.length == 1 ? 'UUID' : 'UUID ${i + 1}'),
              if (ids.length > 1)
                AppTextButton(
                  s.uuidCopyAll,
                  onPressed: () => copyText(
                    context,
                    ids.join('\n'),
                    s.uuidCopied(ids.length),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
