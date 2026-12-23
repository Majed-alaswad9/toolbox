import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../utilities/presentation/code_page.dart' show CodeResult;
import '../../utilities/presentation/utility_views.dart' show UtilityPage;
import '../domain/image_text.dart' show readsRightToLeft;
import '../domain/sorted_lines.dart';
import 'sort_cubit.dart';
import 'text_views.dart' show LinesField;

class SortScreen extends StatelessWidget {
  const SortScreen({super.key});

  @override
  Widget build(BuildContext context) => UtilityPage(
    title: context.l10n.sortTool,
    notes: [context.l10n.sortRules, context.l10n.sortLocal],
    children: [
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            BlocSelector<SortCubit, SortState, bool?>(
              selector: (state) => readsRightToLeft(state.input),
              builder: (context, rightToLeft) => LinesField(
                rightToLeft: rightToLeft,
                onChanged: context.read<SortCubit>().edit,
              ),
            ),
            const _Order(),
          ],
        ),
      ),
      const _Output(),
    ],
  );
}

class _Order extends StatelessWidget {
  const _Order();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<SortCubit>();
    return BlocBuilder<SortCubit, SortState>(
      buildWhen: (a, b) => a.order != b.order || a.reverse != b.reverse,
      builder: (context, state) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final order in LineOrder.values)
                ChoiceChip(
                  label: Text(switch (order) {
                    LineOrder.letters => s.sortLetters,
                    LineOrder.numbers => s.sortNumbers,
                    LineOrder.length => s.sortLength,
                  }),
                  selected: order == state.order,
                  onSelected: (_) => cubit.setOrder(order),
                ),
            ],
          ),
          AppSwitch(
            label: switch (state.order) {
              LineOrder.letters => s.sortLettersReverse,
              LineOrder.numbers => s.sortNumbersReverse,
              LineOrder.length => s.sortLengthReverse,
            },
            value: state.reverse,
            onChanged: cubit.setReverse,
          ),
        ],
      ),
    );
  }
}

class _Output extends StatelessWidget {
  const _Output();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return BlocSelector<SortCubit, SortState, SortedLines>(
      selector: (state) => state.result,
      builder: (context, result) => CodeResult(
        title: s.sortResult,
        detail: [
          s.sortCount(result.lines),
          if (result.blank > 0) s.linesBlankRemoved(result.blank),
        ].join(' · '),
        text: result.text,
        code: false,
      ),
    );
  }
}
