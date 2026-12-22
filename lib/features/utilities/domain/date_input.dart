import 'package:equatable/equatable.dart';

import 'calendar_date.dart';

/// A date while it is being entered. The year is the typed text, so an
/// unfinished one is never taken for a date.
final class DateInput extends Equatable {
  const DateInput({
    this.kind = CalendarKind.gregorian,
    this.month = 1,
    this._day = 1,
    this.year = '',
  });

  factory DateInput.of(CalendarDate date) => DateInput(
    kind: date.kind,
    month: date.month,
    day: date.day,
    year: '${date.year}',
  );

  final CalendarKind kind;
  final int month;
  final int _day;
  final String year;

  int? get _year => switch (int.tryParse(year)) {
    final year? when year >= kind.firstYear && year <= kind.lastYear => year,
    _ => null,
  };

  /// A typed year the calendar doesn't have.
  bool get outOfRange => year.isNotEmpty && _year == null;

  /// Days in the month. The longest it can be while the year is unknown.
  int get days => switch ((_year, kind)) {
    (final year?, _) => kind.monthLength(year, month),
    // A leap year.
    (null, CalendarKind.gregorian) => kind.monthLength(2000, month),
    (null, CalendarKind.hijri) => 30,
  };

  /// The chosen day, or the month's last one when the month is shorter.
  int get day => _day > days ? days : _day;

  CalendarDate? get date => switch (_year) {
    final year? => CalendarDate(kind, year, month, day),
    null => null,
  };

  /// The same day in [next], or an empty year when it has no such day.
  DateInput to(CalendarKind next) {
    if (next == kind) return this;
    if (date?.to(next) case final date?) return DateInput.of(date);
    return DateInput(kind: next, month: month, day: day);
  }

  DateInput copyWith({int? month, int? day, String? year}) => DateInput(
    kind: kind,
    month: month ?? this.month,
    day: day ?? _day,
    year: year ?? this.year,
  );

  @override
  List<Object?> get props => [kind, month, _day, year];
}
