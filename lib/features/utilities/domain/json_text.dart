import 'package:characters/characters.dart';
import 'package:equatable/equatable.dart';

enum JsonFault {
  /// The text ends before the value does.
  early,

  /// A comma before a closing bracket.
  trailingComma,
  missingComma,
  missingColon,

  /// A name or text without double quotes around it.
  quotes,

  /// A text that isn't closed, or holds a raw line break or tab.
  text,

  /// A backslash before a sign that needs none.
  escape,
  number,
  comment,

  /// A closing bracket that doesn't match the open one.
  bracket,

  /// More after the value.
  extra,

  /// Nested further than [jsonDepth].
  deep,
  sign,
}

/// Where and why a text is no JSON.
final class JsonProblem extends Equatable implements Exception {
  const JsonProblem(this.fault, this.offset);
  final JsonFault fault;
  final int offset;

  /// Counted from 1, as in editors.
  ({int line, int column}) place(String source) {
    final before = source.substring(0, offset);
    final start = before.lastIndexOf('\n') + 1;
    return (
      line: '\n'.allMatches(before).length + 1,
      column: before.substring(start).characters.length + 1,
    );
  }

  @override
  List<Object?> get props => [fault, offset];
}

/// Deeper texts would mostly be indentation.
const jsonDepth = 200;

/// Bounds output expansion for files, whose formatting can add many spaces.
final class JsonOutputLimit implements Exception {
  const JsonOutputLimit();
}

/// Checks [source] against RFC 8259 and writes it again with [indent] for
/// each level, or in one line without it. Names, their order, numbers and
/// texts stay as they were written. Throws a [JsonProblem]. Blank text gives
/// an empty result. An optional [maxOutput] bounds the result in code units.
String formatJson(String source, {String? indent, int? maxOutput}) =>
    _Writer(source, indent, maxOutput).run();

enum _Next { value, valueOrEnd, name, nameOrEnd, colon, commaOrEnd }

class _Writer {
  _Writer(this.source, this.indent, this.maxOutput);
  final String source;
  final String? indent;
  final int? maxOutput;
  final _out = StringBuffer();

  /// The open brackets.
  final _open = <String>[];
  var _at = 0;
  var _comma = 0;

  static final _number = RegExp(
    r'-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?',
  );
  static final _word = RegExp(r'[\p{L}\p{N}_$.+-]+', unicode: true);
  static final _text = RegExp('[^"\\\\\u0000-\u001f]*');
  static final _escape = RegExp(r'\\(?:["\\/bfnrt]|u[0-9A-Fa-f]{4})');
  static final _letter = RegExp(r'[\p{L}_$]', unicode: true);

  Never _fail(JsonFault fault, [int? at]) =>
      throw JsonProblem(fault, at ?? _at);

  void _line() {
    if (indent case final indent?) {
      _out.write('\n');
      for (var i = 0; i < _open.length; i++) {
        _out.write(indent);
      }
    }
  }

  String run() {
    // Files often start with this mark.
    if (source.startsWith('\ufeff')) _at = 1;
    var next = _Next.value;
    while (true) {
      if (maxOutput case final limit? when _out.length > limit) {
        throw const JsonOutputLimit();
      }
      while (_at < source.length && ' \t\r\n'.contains(source[_at])) {
        _at++;
      }
      final done = next == _Next.commaOrEnd && _open.isEmpty;
      if (_at == source.length) {
        if (done || _out.isEmpty) return _out.toString();
        _fail(JsonFault.early);
      }
      final sign = source[_at];
      if (sign == '/') _fail(JsonFault.comment);
      if (done) _fail(JsonFault.extra);
      next = switch (next) {
        _Next.value || _Next.valueOrEnd => _value(sign, next),
        _Next.name || _Next.nameOrEnd => _name(sign, next),
        _Next.colon => _colon(sign),
        _Next.commaOrEnd => _end(sign),
      };
    }
  }

  _Next _value(String sign, _Next next) {
    final first = next == _Next.valueOrEnd;
    if (sign == ']' && _open.isNotEmpty && _open.last == '[') {
      if (!first) _fail(JsonFault.trailingComma, _comma);
      return _close(empty: true);
    }
    // Members of a list start their own lines. Values follow their names.
    if (_open.isNotEmpty && _open.last == '[') _line();
    switch (sign) {
      case '{' || '[':
        if (_open.length == jsonDepth) _fail(JsonFault.deep);
        _open.add(sign);
        _out.write(sign);
        _at++;
        return sign == '{' ? _Next.nameOrEnd : _Next.valueOrEnd;
      case '"':
        _string();
      case '}' || ']':
        // The right bracket, but where a value belongs.
        final fits = _open.isEmpty || (sign == '}') == (_open.last == '{');
        _fail(fits ? JsonFault.sign : JsonFault.bracket);
      case ',' || ':':
        _fail(JsonFault.sign);
      default:
        _bare();
    }
    return _Next.commaOrEnd;
  }

  _Next _name(String sign, _Next next) {
    if (sign == '}') {
      if (next == _Next.name) _fail(JsonFault.trailingComma, _comma);
      return _close(empty: true);
    }
    if (sign == ']') _fail(JsonFault.bracket);
    if (sign != '"') {
      _fail(
        _quote(sign) || _word.matchAsPrefix(source, _at) != null
            ? JsonFault.quotes
            : JsonFault.sign,
      );
    }
    _line();
    _string();
    return _Next.colon;
  }

  _Next _colon(String sign) {
    if (sign != ':') _fail(JsonFault.missingColon);
    _out.write(indent == null ? ':' : ': ');
    _at++;
    return _Next.value;
  }

  _Next _end(String sign) {
    switch (sign) {
      case ',':
        _comma = _at++;
        _out.write(',');
        return _open.last == '{' ? _Next.name : _Next.value;
      case '}' || ']':
        if ((sign == '}') != (_open.last == '{')) _fail(JsonFault.bracket);
        return _close(empty: false);
      default:
        _fail(JsonFault.missingComma);
    }
  }

  _Next _close({required bool empty}) {
    _open.removeLast();
    if (!empty) _line();
    _out.write(source[_at++]);
    return _Next.commaOrEnd;
  }

  /// Copies a text with its quotes and escapes.
  void _string() {
    final start = _at++;
    while (true) {
      _at = _text.matchAsPrefix(source, _at)!.end;
      if (_at == source.length) _fail(JsonFault.text, start);
      if (source[_at] == '"') break;
      if (source[_at] != r'\') _fail(JsonFault.text);
      final escape = _escape.matchAsPrefix(source, _at);
      if (escape == null) _fail(JsonFault.escape);
      _at = escape.end;
    }
    _out.write(source.substring(start, ++_at));
  }

  /// A number, true, false or null.
  void _bare() {
    final sign = source[_at];
    final word = _word.matchAsPrefix(source, _at)?[0];
    if (word == null) _fail(_quote(sign) ? JsonFault.quotes : JsonFault.sign);
    if (word != 'true' && word != 'false' && word != 'null') {
      if (_letter.hasMatch(word[0])) _fail(JsonFault.quotes);
      if (_number.matchAsPrefix(word)?.end != word.length) {
        _fail(JsonFault.number);
      }
    }
    _out.write(word);
    _at += word.length;
  }

  /// Quotes that JSON doesn't take, which keyboards and documents write.
  static bool _quote(String sign) => "'`´‘’‚“”„«»".contains(sign);
}
