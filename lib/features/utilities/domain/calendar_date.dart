import 'package:equatable/equatable.dart';

enum CalendarKind {
  gregorian(1, 9999),

  /// Umm al-Qura, the civil calendar of Saudi Arabia. A local sighting of the
  /// moon can start a month a day earlier or later.
  hijri(1300, 1600);

  const CalendarKind(this.firstYear, this.lastYear);
  final int firstYear;
  final int lastYear;

  int monthLength(int year, int month) => switch (this) {
    CalendarKind.gregorian => DateTime.utc(year, month + 1, 0).day,
    CalendarKind.hijri => _UmmAlQura.monthLength(year, month),
  };
}

/// A day in one calendar, without a time or time zone.
final class CalendarDate extends Equatable {
  const CalendarDate(this.kind, this.year, this.month, this.day);

  factory CalendarDate.gregorian(int year, int month, int day) =>
      CalendarDate(CalendarKind.gregorian, year, month, day);

  /// The date [day] days after 1970-01-01. Null outside the calendar.
  static CalendarDate? fromDay(CalendarKind kind, int day) {
    switch (kind) {
      case CalendarKind.gregorian:
        final date = DateTime.fromMillisecondsSinceEpoch(
          day * Duration.millisecondsPerDay,
          isUtc: true,
        );
        if (date.year < kind.firstYear || date.year > kind.lastYear) {
          return null;
        }
        return CalendarDate(kind, date.year, date.month, date.day);
      case CalendarKind.hijri:
        return _UmmAlQura.fromDay(day);
    }
  }

  final CalendarKind kind;
  final int year;
  final int month;
  final int day;

  /// Days since 1970-01-01. Equal for the same day in either calendar.
  int get dayNumber => switch (kind) {
    CalendarKind.gregorian =>
      DateTime.utc(year, month, day).millisecondsSinceEpoch ~/
          Duration.millisecondsPerDay,
    CalendarKind.hijri => _UmmAlQura.dayNumber(this),
  };

  /// 1 for Monday to 7 for Sunday, as in [DateTime.weekday].
  int get weekday => (dayNumber + 3) % 7 + 1;

  /// The same day in [kind]. Null outside that calendar.
  CalendarDate? to(CalendarKind kind) =>
      kind == this.kind ? this : fromDay(kind, dayNumber);

  /// The anniversary of this date in [year].
  CalendarDate anniversary(int year) => _rolled(kind, year, month, day);

  /// A day the month doesn't have, such as 29 February, becomes the first of
  /// the next month.
  static CalendarDate _rolled(CalendarKind kind, int year, int month, int day) {
    if (day <= kind.monthLength(year, month)) {
      return CalendarDate(kind, year, month, day);
    }
    return month == 12
        ? CalendarDate(kind, year + 1, 1, 1)
        : CalendarDate(kind, year, month + 1, 1);
  }

  @override
  List<Object?> get props => [kind, year, month, day];
}

/// Full years and months, then the days left over.
typedef DateSpan = ({int years, int months, int days});

/// Counts from [from] up to [to], which must not be earlier and must use the
/// same calendar. A year is full on [CalendarDate.anniversary], and months
/// follow the same rule.
DateSpan spanBetween(CalendarDate from, CalendarDate to) {
  assert(from.kind == to.kind && from.dayNumber <= to.dayNumber);
  var months = (to.year - from.year) * 12 + to.month - from.month;
  if (to.day < from.day) months--;
  final index = from.year * 12 + from.month - 1 + months;
  final reached = CalendarDate._rolled(
    from.kind,
    index ~/ 12,
    index % 12 + 1,
    from.day,
  );
  return (
    years: months ~/ 12,
    months: months % 12,
    days: to.dayNumber - reached.dayNumber,
  );
}

/// Month lengths from the published tables, as in ICU and Java. Both give the
/// same values for all 3,612 months.
abstract final class _UmmAlQura {
  static const _first = 1300;

  /// 1 Muharram 1300, which is 12 November 1882.
  static const _start = -31826;

  /// Three hex digits per year: one bit per month from Muharram on, set for
  /// 30 days and clear for 29.
  static const _months =
      'aaad54ec96d46ea36caad5556a9792ba95d4ada55cd2d69574ab54b6a5ad'
      '4aea4f51768b6a5ad52d695b49da4dd26d955ac9b62baa5b52ba956caae9'
      '2f49762b6956acaba4bd25d92dc96d54daa5b52ba55b49b655729754b6a3'
      '752b6556aaab52bc95d4ada55caad69574ab94baa5b52b6a5752768b745b'
      '5555a95b49da4dd26e936aaad54db25d52da95b4aba55b49b64b715b4ab5'
      'a55d25e92ec96d4ae996b4aba93d49da4db2ab94baa5b52ba95b2ab5555c'
      '4bd23d91da95b4ab5a56d2b693b49b6556a9754b6a56caad555b29b92ba9'
      '5d4ada55aaab595749764baa5b52b6a56e4db25b52b6a5ad2ae92f49764b'
      '6a56acad655d49da4dd16d955aa5b52da95b4ad5956ca6e4aea4f52b6956'
      'aaab54bd25d92ea96d4ada95b4aba55b29b54d6a97547693749b5556aa6b'
      '52ba8bd46da35caad64db26b94baa5b52b695751768b725b52b5655b49da'
      '4ed16d8b6aa6d52da95d4ada95b4ab653729762ba95b2ab5555b25d92ec9'
      '6d2ae956b4aba55d29d54daa9b54baa3b49ba4daaaad52da95d45ea2ec9a'
      'd556b26b94baa5d52da95b52ba8bb45b92da95ab4ada4ed16e8b6a56d535'
      '695d4ada8dd46da55b29d62bb15b4ab955aaaae92ec8f5276956aaad655d'
      '29d';

  static int _bits(int year) {
    final at = (year - _first) * 3;
    return int.parse(_months.substring(at, at + 3), radix: 16);
  }

  /// The first day of each year, and of the year after the last.
  static final List<int> _years = () {
    final starts = [_start];
    for (var at = 0; at < _months.length ~/ 3; at++) {
      var length = 0;
      for (var month = 1; month <= 12; month++) {
        length += monthLength(_first + at, month);
      }
      starts.add(starts.last + length);
    }
    return starts;
  }();

  static int monthLength(int year, int month) =>
      29 + (_bits(year) >> 12 - month & 1);

  static int dayNumber(CalendarDate date) {
    var day = _years[date.year - _first] + date.day - 1;
    for (var month = 1; month < date.month; month++) {
      day += monthLength(date.year, month);
    }
    return day;
  }

  static CalendarDate? fromDay(int day) {
    if (day < _years.first || day >= _years.last) return null;
    // Years are at least 354 days long, so this starts at or after the year.
    var at = (day - _start) ~/ 354;
    if (at > _years.length - 2) at = _years.length - 2;
    while (_years[at] > day) {
      at--;
    }
    var left = day - _years[at], month = 1;
    while (left >= monthLength(_first + at, month)) {
      left -= monthLength(_first + at, month);
      month++;
    }
    return CalendarDate(CalendarKind.hijri, _first + at, month, left + 1);
  }
}
