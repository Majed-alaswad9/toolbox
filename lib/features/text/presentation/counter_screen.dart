import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../utilities/presentation/utility_views.dart'
    show PasteField, UtilityPage;
import '../domain/text_counts.dart';
import 'counter_cubit.dart';

class CounterScreen extends StatelessWidget {
  const CounterScreen({super.key});

  @override
  Widget build(BuildContext context) => UtilityPage(
    title: context.l10n.wordCounter,
    notes: [context.l10n.countRules, context.l10n.countLocal],
    // Above the field, where the keyboard can't cover them.
    children: const [_Counts(), _Input()],
  );
}

class _Counts extends StatelessWidget {
  const _Counts();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    // Side by side, large text would break the numbers.
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return AppCard(
      child: BlocSelector<CounterCubit, CounterState, TextCounts>(
        selector: (state) => state.counts,
        builder: (context, counts) {
          final figures = [
            _Figure(s.countWords, counts.words),
            _Figure(
              s.countCharacters,
              counts.characters,
              detail: counts.visible == counts.characters
                  ? null
                  : s.countVisible(counts.visible),
            ),
            _Figure(
              s.countLines,
              counts.lines,
              detail: counts.filled == counts.lines
                  ? null
                  : s.countFilled(counts.filled),
            ),
          ];
          return stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.md,
                  children: figures,
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.sm,
                  children: [
                    for (final figure in figures) Expanded(child: figure),
                  ],
                );
        },
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, {this.detail});
  final String label;
  final int value;
  final String? detail;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(label, role: TextRole.label),
        // A long number shrinks instead of breaking.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: AppText(
            NumberFormat.decimalPattern(context.l10n.localeName).format(value),
            role: TextRole.headline,
          ),
        ),
        // Keeps its place while empty, so the field does not jump.
        AppText(detail ?? '', role: TextRole.hint),
      ],
    ),
  );
}

class _Input extends StatefulWidget {
  const _Input();

  @override
  State<_Input> createState() => _InputState();
}

/// Owns only the field's controller.
class _InputState extends State<_Input> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rightToLeft = context.select((CounterCubit c) => c.state.rightToLeft);
    return PasteField(
      label: context.l10n.countText,
      controller: _text,
      onChanged: context.read<CounterCubit>().edit,
      textDirection: switch (rightToLeft) {
        true => TextDirection.rtl,
        false => TextDirection.ltr,
        null => null,
      },
      minLines: 8,
      maxLines: 14,
    );
  }
}
