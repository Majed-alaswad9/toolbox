import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../data/device_values.dart';
import '../domain/calendar_date.dart';
import '../domain/date_input.dart';

/// The time between two days. [spans] leaves out a calendar that doesn't
/// reach both of them.
typedef DateDifference = ({
  int days,
  Map<CalendarKind, DateSpan> spans,
  bool swapped,
});

final class DatesState extends Equatable {
  const DatesState({
    required this.first,
    required this.second,
    this.includeLast = false,
  });
  final DateInput first;
  final DateInput second;
  final bool includeLast;

  /// Null until both dates are complete.
  DateDifference? get difference {
    final a = first.date?.dayNumber, b = second.date?.dayNumber;
    if (a == null || b == null) return null;
    final swapped = a > b;
    final start = swapped ? b : a;
    final end = (swapped ? a : b) + (includeLast ? 1 : 0);
    return (
      days: end - start,
      swapped: swapped,
      spans: {
        for (final kind in CalendarKind.values)
          if ((
                CalendarDate.fromDay(kind, start),
                CalendarDate.fromDay(kind, end),
              )
              case (final from?, final to?))
            kind: spanBetween(from, to),
      },
    );
  }

  DatesState copyWith({
    DateInput? first,
    DateInput? second,
    bool? includeLast,
  }) => DatesState(
    first: first ?? this.first,
    second: second ?? this.second,
    includeLast: includeLast ?? this.includeLast,
  );

  @override
  List<Object?> get props => [first, second, includeLast];
}

@injectable
class DatesCubit extends Cubit<DatesState> {
  DatesCubit(this._device) : super(_start(_device));

  final DeviceValues _device;

  static DatesState _start(DeviceValues device) {
    final today = DateInput.of(device.today());
    return DatesState(first: today, second: today);
  }

  void setFirst(DateInput date) => emit(state.copyWith(first: date));
  void setSecond(DateInput date) => emit(state.copyWith(second: date));
  void setIncludeLast(bool include) =>
      emit(state.copyWith(includeLast: include));

  /// Today in the calendar of [input].
  DateInput today(DateInput input) =>
      DateInput.of(_device.today()).to(input.kind);
}
