import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../data/device_values.dart';
import '../domain/calendar_date.dart';
import '../domain/date_input.dart';

/// A person's age in one calendar.
typedef CalendarAge = ({
  CalendarDate birth,
  DateSpan age,

  /// Today when [untilNext] is zero.
  CalendarDate next,
  int untilNext,
});

final class AgeState extends Equatable {
  const AgeState({required this.today, this.birth = const DateInput()});

  /// In the Gregorian calendar.
  final CalendarDate today;
  final DateInput birth;

  /// Null until the date is complete and not in the future.
  int? get days {
    final born = birth.date?.dayNumber;
    if (born == null || born > today.dayNumber) return null;
    return today.dayNumber - born;
  }

  bool get future {
    final born = birth.date?.dayNumber;
    return born != null && born > today.dayNumber;
  }

  /// The age in [kind]. Null without an age, or when the calendar doesn't
  /// reach the birth or today.
  CalendarAge? inCalendar(CalendarKind kind) {
    if (days == null) return null;
    final born = birth.date!.to(kind), now = today.to(kind);
    if (born == null || now == null) return null;
    var next = born.anniversary(now.year);
    if (next.dayNumber < now.dayNumber || born == now) {
      if (now.year == kind.lastYear) return null;
      next = born.anniversary(now.year + 1);
    }
    return (
      birth: born,
      age: spanBetween(born, now),
      next: next,
      untilNext: next.dayNumber - now.dayNumber,
    );
  }

  @override
  List<Object?> get props => [today, birth];
}

/// Keeps the date of birth in memory only.
@injectable
class AgeCubit extends Cubit<AgeState> {
  AgeCubit(this._device) : super(AgeState(today: _device.today()));

  final DeviceValues _device;

  void setBirth(DateInput birth) =>
      emit(AgeState(today: state.today, birth: birth));

  /// Follows the date when the app comes back on another day.
  void refresh() => emit(AgeState(today: _device.today(), birth: state.birth));
}
