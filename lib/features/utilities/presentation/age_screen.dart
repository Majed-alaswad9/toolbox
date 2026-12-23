import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../domain/calendar_date.dart';
import 'age_cubit.dart';
import 'utility_views.dart';

class AgeScreen extends StatefulWidget {
  const AgeScreen({super.key});

  @override
  State<AgeScreen> createState() => _AgeScreenState();
}

/// Owns only the listener that notices a new day.
class _AgeScreenState extends State<AgeScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: context.read<AgeCubit>().refresh,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return UtilityPage(
      title: s.ageTool,
      notes: [s.dateHijriNote, s.ageLocal],
      children: [
        BlocBuilder<AgeCubit, AgeState>(
          builder: (context, state) => DateEntry(
            title: s.ageBirth,
            value: state.birth,
            error: state.future ? s.ageFuture : null,
            onChanged: context.read<AgeCubit>().setBirth,
          ),
        ),
        const _Age(),
      ],
    );
  }
}

class _Age extends StatelessWidget {
  const _Age();

  @override
  Widget build(BuildContext context) => BlocBuilder<AgeCubit, AgeState>(
    builder: (context, state) {
      final s = context.l10n;
      final days = state.days;
      if (days == null) {
        return AppEmptyView(message: s.ageEmpty, icon: Icons.cake_outlined);
      }
      final gregorian = state.inCalendar(CalendarKind.gregorian);
      final hijri = state.inCalendar(CalendarKind.hijri);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.lg,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                AppText(s.ageNow, role: TextRole.title),
                if (gregorian != null)
                  FactRow(s.ageGregorian, [s.spanText(gregorian.age)]),
                if (hijri != null) FactRow(s.ageHijri, [s.spanText(hijri.age)]),
                FactRow(s.ageTotal, [
                  s.dateDays(days),
                  if (days >= 7) s.weeksText(days),
                ]),
              ],
            ),
          ),
          AppCard(
            child: Row(
              spacing: AppSpacing.md,
              children: [
                const AppGlyph(Icons.child_friendly_outlined),
                Expanded(
                  child: MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppText(
                          s.ageBorn(s.weekdayName(state.birth.date!.weekday)),
                          role: TextRole.title,
                          heading: false,
                        ),
                        for (final age in [?gregorian, ?hijri])
                          AppText(s.dateText(age.birth), role: TextRole.hint),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                AppText(s.ageNext, role: TextRole.title),
                if (gregorian != null)
                  _Next(label: s.ageNextGregorian, age: gregorian),
                if (hijri != null) _Next(label: s.ageNextHijri, age: hijri),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _Next extends StatelessWidget {
  const _Next({required this.label, required this.age});
  final String label;
  final CalendarAge age;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final next = age.next;
    return FactRow(label, [
      age.untilNext == 0 ? s.ageToday : s.ageIn(age.untilNext),
      '${s.weekdayName(next.weekday)} · ${s.dateText(next)}',
    ]);
  }
}
