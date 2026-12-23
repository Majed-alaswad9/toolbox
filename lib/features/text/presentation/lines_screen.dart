import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../utilities/presentation/code_page.dart' show CodeResult;
import '../../utilities/presentation/utility_views.dart' show UtilityPage;
import '../domain/image_text.dart' show readsRightToLeft;
import '../domain/unique_lines.dart';
import 'lines_cubit.dart';
import 'text_views.dart' show LinesField;

class LinesScreen extends StatelessWidget {
  const LinesScreen({super.key});

  @override
  Widget build(BuildContext context) => UtilityPage(
    title: context.l10n.linesTool,
    notes: [context.l10n.linesRules, context.l10n.linesLocal],
    children: const [
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [_Input(), _Rules()],
        ),
      ),
      _Output(),
    ],
  );
}

class _Input extends StatelessWidget {
  const _Input();

  @override
  Widget build(BuildContext context) =>
      BlocSelector<LinesCubit, LinesState, bool?>(
        selector: (state) => readsRightToLeft(state.input),
        builder: (context, rightToLeft) => LinesField(
          rightToLeft: rightToLeft,
          onChanged: context.read<LinesCubit>().edit,
        ),
      );
}

class _Rules extends StatelessWidget {
  const _Rules();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final set = context.read<LinesCubit>().setRules;
    return BlocSelector<LinesCubit, LinesState, LineRules>(
      selector: (state) => state.rules,
      builder: (context, rules) => Column(
        children: [
          AppSwitch(
            label: s.linesCase,
            value: rules.ignoreCase,
            onChanged: (on) => set(rules.copyWith(ignoreCase: on)),
          ),
          AppSwitch(
            label: s.linesEdges,
            value: rules.ignoreEdges,
            onChanged: (on) => set(rules.copyWith(ignoreEdges: on)),
          ),
          AppSwitch(
            label: s.linesBlank,
            value: rules.dropBlank,
            onChanged: (on) => set(rules.copyWith(dropBlank: on)),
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
    return BlocSelector<LinesCubit, LinesState, UniqueLines>(
      selector: (state) => state.result,
      builder: (context, result) => CodeResult(
        title: result.repeated == 0 ? s.linesNone : s.linesResult,
        detail: [
          if (result.repeated > 0) s.linesRepeated(result.repeated),
          if (result.blank > 0) s.linesBlankRemoved(result.blank),
          s.linesKept(result.kept),
        ].join(' · '),
        text: result.text,
        code: false,
      ),
    );
  }
}
