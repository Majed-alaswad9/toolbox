import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../domain/json_text.dart';

enum JsonStyle {
  two('  '),
  four('    '),
  minified(null);

  const JsonStyle(this.indent);
  final String? indent;
}

final class JsonState extends Equatable {
  const JsonState({
    this.style = JsonStyle.two,
    this.input = '',
    this.output = '',
    this.problem,
    this.place = (line: 1, column: 1),
    this.before = 0,
    this.after = 0,
  });
  final JsonStyle style;
  final String input;

  /// Empty when there is nothing to read or [problem] is set.
  final String output;
  final JsonProblem? problem;
  final ({int line, int column}) place;

  /// Sizes in bytes, as files in UTF-8.
  final int before;
  final int after;

  @override
  List<Object?> get props => [
    style,
    input,
    output,
    problem,
    place,
    before,
    after,
  ];
}

@injectable
class JsonCubit extends Cubit<JsonState> {
  JsonCubit() : super(const JsonState());

  void edit(String input) => _show(state.style, input);
  void setStyle(JsonStyle style) => _show(style, state.input);

  void _show(JsonStyle style, String input) {
    try {
      final output = formatJson(input, indent: style.indent);
      emit(
        JsonState(
          style: style,
          input: input,
          output: output,
          before: utf8.encode(input).length,
          after: utf8.encode(output).length,
        ),
      );
    } on JsonProblem catch (problem) {
      emit(
        JsonState(
          style: style,
          input: input,
          problem: problem,
          place: problem.place(input),
        ),
      );
    }
  }
}
