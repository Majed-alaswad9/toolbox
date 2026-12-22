import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum CodeMode {
  encode,
  decode;

  CodeMode get other => this == encode ? decode : encode;
}

final class CodeState<F extends Exception> extends Equatable {
  const CodeState({
    this.mode = CodeMode.encode,
    this.options = const {},
    this.input = '',
    this.output = '',
    this.failure,
  });
  final CodeMode mode;

  /// The modes whose one option is on.
  final Set<CodeMode> options;
  final String input;

  /// Empty when there is nothing to read or [failure] is set.
  final String output;
  final F? failure;

  bool get option => options.contains(mode);

  @override
  List<Object?> get props => [mode, options, input, output, failure];
}

/// Encodes and decodes while typing. A tool gives only [convert].
abstract class CodeCubit<F extends Exception> extends Cubit<CodeState<F>> {
  CodeCubit() : super(CodeState<F>());

  /// Throws an [F].
  String convert(CodeMode mode, String input, {required bool option});

  void edit(String input) => _show(state.mode, state.options, input);
  void setMode(CodeMode mode) => _show(mode, state.options, state.input);
  void setOption(bool on) => _show(
    state.mode,
    on
        ? {...state.options, state.mode}
        : state.options.difference({state.mode}),
    state.input,
  );

  /// Goes the other way with the result.
  void swap() {
    if (state.output.isEmpty) return;
    _show(state.mode.other, state.options, state.output);
  }

  void _show(CodeMode mode, Set<CodeMode> options, String input) {
    var output = '';
    F? failure;
    try {
      output = convert(mode, input, option: options.contains(mode));
    } on F catch (error) {
      failure = error;
    }
    emit(
      CodeState(
        mode: mode,
        options: options,
        input: input,
        output: output,
        failure: failure,
      ),
    );
  }
}
