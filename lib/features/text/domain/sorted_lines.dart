import 'package:characters/characters.dart';
import 'package:equatable/equatable.dart';

import 'sort_key.dart';
import 'text_counts.dart' show hiddenSigns, lineBreak;

enum LineOrder {
  letters,

  /// By the first number in a line.
  numbers,

  /// By what a reader sees as characters.
  length,
}

/// The lines of a text in order.
final class SortedLines extends Equatable {
  const SortedLines({this.text = '', this.lines = 0, this.blank = 0});
  final String text;
  final int lines;

  /// Blank lines left out, because they have no place in an order.
  final int blank;

  /// Lines stay as written. Spaces at their ends and signs that can't be seen
  /// don't affect the order. Lines that rank the same keep their order, also
  /// with [reverse], and those without a number come last either way.
  static SortedLines of(
    String text, {
    LineOrder order = LineOrder.letters,
    bool reverse = false,
  }) {
    final lines = <String>[], bare = <String>[];
    var blank = 0;
    for (final line in text.split(lineBreak)) {
      final shown = line.replaceAll(hiddenSigns, '').trim();
      if (shown.isEmpty) {
        blank++;
      } else {
        lines.add(line);
        bare.add(shown);
      }
    }
    if (lines.isEmpty) return const SortedLines();
    final compare = switch (order) {
      LineOrder.letters => _byLetters(bare, reverse),
      LineOrder.numbers => _byNumbers(bare, reverse),
      LineOrder.length => _byLength(bare, reverse),
    };
    final places = [for (var i = 0; i < lines.length; i++) i]
      ..sort((a, b) {
        final difference = compare(a, b);
        // Sorting a list in Dart may swap equal items.
        return difference == 0 ? a - b : difference;
      });
    return SortedLines(
      text: places.map((place) => lines[place]).join('\n'),
      lines: lines.length,
      blank: blank,
    );
  }

  @override
  List<Object?> get props => [text, lines, blank];
}

typedef _Compare = int Function(int a, int b);

_Compare _byLetters(List<String> lines, bool reverse) {
  final keys = [for (final line in lines) sortKey(line)];
  final sign = reverse ? -1 : 1;
  return (a, b) {
    var difference = keys[a].compareTo(keys[b]);
    if (difference == 0 && lines[a] != lines[b]) {
      // The same letters: plain before accented, then lower case first.
      difference = lines[a].toLowerCase().compareTo(lines[b].toLowerCase());
      if (difference == 0) difference = lines[b].compareTo(lines[a]);
    }
    return sign * difference;
  };
}

_Compare _byLength(List<String> lines, bool reverse) {
  final lengths = [for (final line in lines) line.characters.length];
  final sign = reverse ? -1 : 1;
  return (a, b) => sign * (lengths[a] - lengths[b]);
}

_Compare _byNumbers(List<String> lines, bool reverse) {
  final numbers = [for (final line in lines) LineNumber.find(line)];
  final sign = reverse ? -1 : 1;
  return (a, b) => switch ((numbers[a], numbers[b])) {
    (final a?, final b?) => sign * a.compareTo(b),
    (null, null) => 0,
    (null, _) => 1,
    (_, null) => -1,
  };
}

/// A number as digits, so its size and its places have no limit.
final class LineNumber implements Comparable<LineNumber> {
  const LineNumber._(this.negative, this.whole, this.part);
  final bool negative;

  /// Without zeros at the start.
  final String whole;

  /// The digits after the point, without zeros at the end.
  final String part;

  static const _digit = '[0-9\u0660-\u0669\u06f0-\u06f9]';

  /// A minus counts only where no word or number ends, unlike in 10-5.
  static final _pattern = RegExp(
    r'((?<![\p{L}\p{N}])[-\u2212])?'
    '(?:($_digit{1,3}(?:[,\u066c]$_digit{3})+(?!$_digit)|$_digit+)'
    '(?:[.,\u066b]($_digit+))?'
    // As in .5, but not in No.5.
    r'|(?<![\p{L}\p{N}.])[.\u066b]'
    '($_digit+))',
    unicode: true,
  );

  /// The first number in [line]. A comma before three digits groups
  /// thousands. Otherwise a comma or a point starts the decimal places.
  static LineNumber? find(String line) {
    final match = _pattern.firstMatch(line);
    if (match == null) return null;
    final whole = _digits(match[2] ?? '').replaceFirst(RegExp('^0+'), '');
    final part = _digits(match[3] ?? match[4] ?? '')
        .replaceFirst(RegExp(r'0+$'), '');
    final zero = whole.isEmpty && part.isEmpty;
    return LineNumber._(match[1] != null && !zero, whole, part);
  }

  static String _digits(String text) =>
      [for (final rune in text.runes) ?digitValue(rune)].join();

  @override
  int compareTo(LineNumber other) {
    if (negative != other.negative) return negative ? -1 : 1;
    var difference = whole.length - other.whole.length;
    if (difference == 0) difference = whole.compareTo(other.whole);
    if (difference == 0) difference = part.compareTo(other.part);
    return negative ? -difference : difference;
  }
}
