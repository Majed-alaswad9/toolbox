import 'package:equatable/equatable.dart';

import 'text_counts.dart' show hiddenSigns, lineBreak;

/// What makes two lines the same, and what happens to blank ones.
final class LineRules extends Equatable {
  const LineRules({
    this.ignoreCase = false,
    this.ignoreEdges = true,
    this.dropBlank = false,
  });
  final bool ignoreCase;

  /// Whether spaces at the start and end of a line don't matter.
  final bool ignoreEdges;
  final bool dropBlank;

  LineRules copyWith({bool? ignoreCase, bool? ignoreEdges, bool? dropBlank}) =>
      LineRules(
        ignoreCase: ignoreCase ?? this.ignoreCase,
        ignoreEdges: ignoreEdges ?? this.ignoreEdges,
        dropBlank: dropBlank ?? this.dropBlank,
      );

  @override
  List<Object?> get props => [ignoreCase, ignoreEdges, dropBlank];
}

/// A text without its repeated lines.
final class UniqueLines extends Equatable {
  const UniqueLines({
    this.text = '',
    this.kept = 0,
    this.repeated = 0,
    this.blank = 0,
  });

  /// Empty if no line holds anything.
  final String text;

  /// Lines in [text], as an editor numbers them.
  final int kept;

  /// Lines removed because an earlier one is the same.
  final int repeated;

  /// Blank lines removed.
  final int blank;

  /// Keeps the first of the same lines, as written and in its place. Blank
  /// lines separate paragraphs, so they never count as repeated. Signs that
  /// can't be seen never make a difference.
  static UniqueLines of(String text, [LineRules rules = const LineRules()]) {
    final seen = <String>{}, kept = <String>[];
    var repeated = 0, blank = 0;
    for (final line in text.split(lineBreak)) {
      var key = line.replaceAll(hiddenSigns, '');
      final bare = key.trim();
      if (bare.isEmpty) {
        rules.dropBlank ? blank++ : kept.add(line);
        continue;
      }
      if (rules.ignoreEdges) key = bare;
      if (rules.ignoreCase) key = key.toLowerCase();
      seen.add(key) ? kept.add(line) : repeated++;
    }
    if (seen.isEmpty) return const UniqueLines();
    return UniqueLines(
      text: kept.join('\n'),
      kept: kept.length,
      repeated: repeated,
      blank: blank,
    );
  }

  @override
  List<Object?> get props => [text, kept, repeated, blank];
}
