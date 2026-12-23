import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../domain/unique_lines.dart';

final class LinesState extends Equatable {
  const LinesState({
    this.rules = const LineRules(),
    this.input = '',
    this.result = const UniqueLines(),
  });
  final LineRules rules;
  final String input;
  final UniqueLines result;

  @override
  List<Object?> get props => [rules, input, result];
}

/// Removes repeated lines while typing.
@injectable
class LinesCubit extends Cubit<LinesState> {
  LinesCubit() : super(const LinesState());

  void edit(String input) => _show(state.rules, input);
  void setRules(LineRules rules) => _show(rules, state.input);

  void _show(LineRules rules, String input) => emit(
    LinesState(
      rules: rules,
      input: input,
      result: UniqueLines.of(input, rules),
    ),
  );
}
