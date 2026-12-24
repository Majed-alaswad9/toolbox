import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../core/services/local_files.dart';
import '../data/json_files.dart';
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
    this.fileName,
    this.fileFailure,
    this.picking = false,
    this.outputTooLarge = false,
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
  final String? fileName;
  final JsonFileFailure? fileFailure;
  final bool picking;
  final bool outputTooLarge;

  @override
  List<Object?> get props => [
    style,
    input,
    output,
    problem,
    place,
    before,
    after,
    fileName,
    fileFailure,
    picking,
    outputTooLarge,
  ];
}

@injectable
class JsonCubit extends Cubit<JsonState> {
  JsonCubit(LocalFiles files) : _files = files, super(const JsonState());
  JsonCubit.withoutPicker() : _files = null, super(const JsonState());
  final LocalFiles? _files;

  int _request = 0;

  void edit(String input) {
    ++_request;
    _show(state.style, input);
  }

  void setStyle(JsonStyle style) {
    ++_request;
    if (state.fileFailure case final failure?) {
      emit(
        JsonState(style: style, fileName: state.fileName, fileFailure: failure),
      );
    } else {
      _show(style, state.input, fileName: state.fileName);
    }
  }

  Future<void> pick([Future<SharedJson?> Function()? select]) async {
    if (state.picking) return;
    final request = ++_request;
    final old = state;
    emit(
      JsonState(
        style: old.style,
        input: old.input,
        output: old.output,
        problem: old.problem,
        place: old.place,
        before: old.before,
        after: old.after,
        fileName: old.fileName,
        outputTooLarge: old.outputTooLarge,
        picking: true,
      ),
    );
    SharedJson? file;
    try {
      if (select != null) {
        file = await select();
      } else if (_files case final files?) {
        file = await pickJsonFile(files);
      } else {
        file = const SharedJson(failure: JsonFileFailure.unreadable);
      }
    } on Exception {
      file = const SharedJson(failure: JsonFileFailure.unreadable);
    }
    if (isClosed || request != _request) return;
    if (file == null) {
      emit(old);
    } else {
      openShared(file);
    }
  }

  void openShared(SharedJson file) {
    ++_request;
    try {
      if (file.failure case final failure?) throw JsonFileException(failure);
      final bytes = file.bytes;
      if (bytes == null) {
        throw const JsonFileException(JsonFileFailure.unreadable);
      }
      _show(state.style, readJsonBytes(bytes), fileName: file.name);
    } on JsonFileException catch (error) {
      emit(
        JsonState(
          style: state.style,
          fileName: file.name,
          fileFailure: error.failure,
        ),
      );
    }
  }

  void _show(JsonStyle style, String input, {String? fileName}) {
    try {
      final output = formatJson(
        input,
        indent: style.indent,
        maxOutput: 2 * 1024 * 1024,
      );
      emit(
        JsonState(
          style: style,
          input: input,
          output: output,
          before: utf8.encode(input).length,
          after: utf8.encode(output).length,
          fileName: fileName,
        ),
      );
    } on JsonOutputLimit {
      emit(
        JsonState(
          style: style,
          input: input,
          fileName: fileName,
          outputTooLarge: true,
        ),
      );
    } on JsonProblem catch (problem) {
      emit(
        JsonState(
          style: style,
          input: input,
          problem: problem,
          place: problem.place(input),
          fileName: fileName,
        ),
      );
    }
  }
}
