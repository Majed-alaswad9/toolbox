import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../domain/sorted_lines.dart';

final class SortState extends Equatable {
  const SortState({
    this.order = LineOrder.letters,
    this.reverse = false,
    this.input = '',
    this.result = const SortedLines(),
  });
  final LineOrder order;
  final bool reverse;
  final String input;

  /// Follows [input] once typing rests, if the text is long.
  final SortedLines result;

  @override
  List<Object?> get props => [order, reverse, input, result];
}

/// Sorts lines while typing.
@injectable
class SortCubit extends Cubit<SortState> {
  SortCubit() : super(const SortState());

  /// Longer texts are sorted once typing rests, so it stays smooth.
  static const instant = 20000;
  static const rest = Duration(milliseconds: 300);
  Timer? _waiting;

  void edit(String input) {
    if (input.length <= instant) return _show(input: input);
    _waiting?.cancel();
    emit(
      SortState(
        order: state.order,
        reverse: state.reverse,
        input: input,
        result: state.result,
      ),
    );
    _waiting = Timer(rest, _show);
  }

  void setOrder(LineOrder order) => _show(order: order);
  void setReverse(bool reverse) => _show(reverse: reverse);

  void _show({String? input, LineOrder? order, bool? reverse}) {
    _waiting?.cancel();
    input ??= state.input;
    order ??= state.order;
    reverse ??= state.reverse;
    emit(
      SortState(
        order: order,
        reverse: reverse,
        input: input,
        result: SortedLines.of(input, order: order, reverse: reverse),
      ),
    );
  }

  @override
  Future<void> close() {
    _waiting?.cancel();
    return super.close();
  }
}
