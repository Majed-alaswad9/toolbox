import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../domain/date_input.dart';
import 'dates_cubit.dart';
import 'utility_views.dart';

class DatesScreen extends StatelessWidget {
  const DatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<DatesCubit>();
    return UtilityPage(
      title: s.dateTool,
      notes: [s.dateHijriNote],
      children: [
        BlocSelector<DatesCubit, DatesState, DateInput>(
          selector: (state) => state.first,
          builder: (_, date) => DateEntry(
            title: s.dateFrom,
            value: date,
            onChanged: cubit.setFirst,
            onToday: () => cubit.setFirst(cubit.today(date)),
          ),
        ),
        BlocSelector<DatesCubit, DatesState, DateInput>(
          selector: (state) => state.second,
          builder: (_, date) => DateEntry(
            title: s.dateTo,
            value: date,
            onChanged: cubit.setSecond,
            onToday: () => cubit.setSecond(cubit.today(date)),
          ),
        ),
        const _Difference(),
      ],
    );
  }
}

class _Difference extends StatelessWidget {
  const _Difference();

  @override
  Widget build(BuildContext context) => AppCard(
    child: BlocBuilder<DatesCubit, DatesState>(
      builder: (context, state) {
        final s = context.l10n;
        final difference = state.difference;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            AppText(s.dateDifference, role: TextRole.title),
            if (difference == null)
              AppText(s.dateEmpty, role: TextRole.hint)
            else ...[
              Semantics(
                liveRegion: true,
                child: AppText(
                  s.dateDays(difference.days),
                  role: TextRole.headline,
                ),
              ),
              if (difference.days >= 7)
                FactRow(s.dateInWeeks, [s.weeksText(difference.days)]),
              for (final MapEntry(:key, :value) in difference.spans.entries)
                FactRow(s.calendarName(key), [s.spanText(value)]),
              if (difference.swapped)
                AppText(s.dateSwapped, role: TextRole.hint),
            ],
            AppSwitch(
              label: s.dateInclude,
              value: state.includeLast,
              onChanged: context.read<DatesCubit>().setIncludeLast,
            ),
          ],
        );
      },
    ),
  );
}
