import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../domain/calendar_date.dart';
import '../domain/date_input.dart';

/// The page of a utility tool: spaced cards, then a note.
class UtilityPage extends StatelessWidget {
  const UtilityPage({
    super.key,
    required this.title,
    required this.children,
    required this.notes,
  });
  final String title;
  final List<Widget> children;
  final List<String> notes;

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: title,
    body: ListView(
      padding: AppSpacing.gutter,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.lg,
          children: [
            ...children,
            for (final note in notes) AppText(note, role: TextRole.hint),
          ],
        ),
      ],
    ),
  );
}

/// A code that reads left to right in any language, with a copy button.
class CodeRow extends StatelessWidget {
  const CodeRow(this.code, {super.key, required this.name, this.label});
  final String code;

  /// Names the code for the copy button and its message.
  final String name;

  /// Shown above the code.
  final String? label;

  @override
  Widget build(BuildContext context) => Row(
    spacing: AppSpacing.sm,
    children: [
      Expanded(
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (label case final label?) AppText(label, role: TextRole.hint),
              Directionality(
                textDirection: TextDirection.ltr,
                child: AppText(code, role: TextRole.code),
              ),
            ],
          ),
        ),
      ),
      IconButton(
        tooltip: context.l10n.netCopy(name),
        icon: const Icon(Icons.copy_rounded, size: AppSpacing.iconSmall),
        onPressed: () => copyText(context, code, context.l10n.netCopied(name)),
      ),
    ],
  );
}

Future<void> copyText(BuildContext context, String text, String message) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) AppSnackbar.show(context, message);
}

/// A field for a longer text. Paste gives way to Clear once there is text.
class PasteField extends StatelessWidget {
  const PasteField({
    super.key,
    required this.label,
    required this.controller,
    required this.onChanged,
    this.focusNode,
    this.textDirection,
    this.error,
    this.autocorrect = true,
    this.minLines = 5,
    this.maxLines = 10,
  });
  final String label;

  /// Owned by the caller.
  final TextEditingController controller;

  final FocusNode? focusNode;

  /// Called for typing, pasting and clearing.
  final ValueChanged<String> onChanged;
  final TextDirection? textDirection;
  final String? error;
  final bool autocorrect;
  final int minLines;
  final int maxLines;

  void _set(String text) {
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    onChanged(text);
  }

  /// Reads the clipboard only on a tap.
  Future<void> _paste(BuildContext context) async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (!context.mounted) return;
    if (text == null || text.isEmpty) {
      AppSnackbar.show(context, context.l10n.dlPasteEmpty);
    } else {
      _set(text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xs,
      children: [
        AppTextField(
          label: label,
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          error: error,
          keyboardType: TextInputType.multiline,
          autocorrect: autocorrect,
          textDirection: textDirection,
          minLines: minLines,
          maxLines: maxLines,
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, value, _) => value.text.isEmpty
                ? AppTextButton(s.dlPaste, onPressed: () => _paste(context))
                : AppTextButton(s.clear, onPressed: () => _set('')),
          ),
        ),
      ],
    );
  }
}

/// A label with its value below, read together.
class FactRow extends StatelessWidget {
  const FactRow(this.label, this.values, {super.key});
  final String label;
  final List<String> values;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(label, role: TextRole.hint),
        for (final value in values) AppText(value, role: TextRole.label),
      ],
    ),
  );
}

extension DateText on AppLocalizations {
  String calendarName(CalendarKind kind) => switch (kind) {
    CalendarKind.gregorian => dateGregorian,
    CalendarKind.hijri => dateHijri,
  };

  String monthName(CalendarKind kind, int month) => switch (kind) {
    CalendarKind.gregorian => DateFormat.LLLL(
      localeName,
    ).format(DateTime(2000, month)),
    CalendarKind.hijri => [
      hijriMonth1,
      hijriMonth2,
      hijriMonth3,
      hijriMonth4,
      hijriMonth5,
      hijriMonth6,
      hijriMonth7,
      hijriMonth8,
      hijriMonth9,
      hijriMonth10,
      hijriMonth11,
      hijriMonth12,
    ][month - 1],
  };

  /// [weekday] runs from 1 for Monday, and 1 January 2024 was one.
  String weekdayName(int weekday) =>
      DateFormat.EEEE(localeName).format(DateTime(2024, 1, weekday));

  String dateText(CalendarDate date) {
    final text = '${date.day} ${monthName(date.kind, date.month)} ${date.year}';
    return date.kind == CalendarKind.hijri ? dateAh(text) : text;
  }

  /// Leaves out zeros, as in "3 years, 2 days".
  String spanText(DateSpan span) => _join([
    if (span.years > 0) dateYears(span.years),
    if (span.months > 0) dateMonths(span.months),
    if (span.days > 0) dateDays(span.days),
  ]);

  String weeksText(int days) => _join([
    if (days >= 7) dateWeeks(days ~/ 7),
    if (days % 7 > 0) dateDays(days % 7),
  ]);

  String _join(List<String> parts) =>
      parts.isEmpty ? dateDays(0) : parts.reduce(dateJoin);
}

/// Enters a date in either calendar. The choice of calendar keeps the day.
class DateEntry extends StatefulWidget {
  const DateEntry({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.onToday,
    this.error,
  });
  final String title;
  final DateInput value;
  final ValueChanged<DateInput> onChanged;
  final VoidCallback? onToday;
  final String? error;

  @override
  State<DateEntry> createState() => _DateEntryState();
}

/// Owns only the year's controller. The value belongs to the caller.
class _DateEntryState extends State<DateEntry> {
  late final _year = TextEditingController(text: widget.value.year);

  @override
  void didUpdateWidget(DateEntry old) {
    super.didUpdateWidget(old);
    // Another calendar or Today changed the year, not the keyboard.
    if (widget.value.year != _year.text) _year.text = widget.value.year;
  }

  @override
  void dispose() {
    _year.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final value = widget.value, kind = value.kind;
    final date = value.date;
    final day = AppDropdown<int>(
      key: ValueKey(('day', kind, value.days)),
      label: s.dateDay,
      options: {for (var day = 1; day <= value.days; day++) day: '$day'},
      value: value.day,
      onChanged: (day) => widget.onChanged(value.copyWith(day: day)),
    );
    final month = AppDropdown<int>(
      key: ValueKey(('month', kind)),
      label: s.dateMonth,
      options: {
        for (var month = 1; month <= 12; month++)
          month: s.monthName(kind, month),
      },
      value: value.month,
      onChanged: (month) => widget.onChanged(value.copyWith(month: month)),
    );
    // Side by side, large text would cut the month's name.
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppText(widget.title, role: TextRole.title),
              if (widget.onToday case final onToday?)
                AppTextButton(s.dateToday, onPressed: onToday),
            ],
          ),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final other in CalendarKind.values)
                ChoiceChip(
                  label: Text(s.calendarName(other)),
                  selected: other == kind,
                  onSelected: (_) => widget.onChanged(value.to(other)),
                ),
            ],
          ),
          if (stacked) ...[
            day,
            month,
          ] else
            Row(
              spacing: AppSpacing.sm,
              children: [
                Expanded(flex: 2, child: day),
                Expanded(flex: 3, child: month),
              ],
            ),
          AppNumberField(
            label: s.dateYear,
            controller: _year,
            maxDigits: 4,
            error: value.outOfRange
                ? s.dateYearRange(kind.firstYear, kind.lastYear)
                : widget.error,
            onChanged: (year) => widget.onChanged(value.copyWith(year: year)),
          ),
          if (date != null)
            AppText(
              [
                s.weekdayName(date.weekday),
                for (final other in CalendarKind.values)
                  if (other != kind)
                    if (date.to(other) case final same?) s.dateText(same),
              ].join(' · '),
              role: TextRole.hint,
            ),
        ],
      ),
    );
  }
}
