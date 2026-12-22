import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../domain/image_text.dart' show readsRightToLeft;
import '../domain/text_counts.dart';

final class CounterState extends Equatable {
  const CounterState({this.counts = const TextCounts(), this.rightToLeft});
  final TextCounts counts;

  /// Null without letters.
  final bool? rightToLeft;

  @override
  List<Object?> get props => [counts, rightToLeft];
}

/// Counts what the field shows. The field owns the text.
@injectable
class CounterCubit extends Cubit<CounterState> {
  CounterCubit() : super(const CounterState());

  /// Longer texts are counted once typing rests, so it stays smooth.
  static const instant = 20000;
  static const rest = Duration(milliseconds: 300);
  Timer? _waiting;

  void edit(String text) {
    _waiting?.cancel();
    if (text.length <= instant) {
      _count(text);
    } else {
      _waiting = Timer(rest, () => _count(text));
    }
  }

  void _count(String text) => emit(
    CounterState(
      counts: TextCounts.of(text),
      rightToLeft: readsRightToLeft(text),
    ),
  );

  @override
  Future<void> close() {
    _waiting?.cancel();
    return super.close();
  }
}
