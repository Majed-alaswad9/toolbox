import 'package:characters/characters.dart';
import 'package:equatable/equatable.dart';

/// Every kind of line break.
final lineBreak = RegExp('\r\n|[\n\r\u000b\u000c\u0085\u2028\u2029]');

/// Direction marks and other signs without a width, common in copied text.
final hiddenSigns = RegExp(
  '[\u061c\u200b\u200e\u200f\u202a-\u202e\u2060-\u2064\u2066-\u2069\ufeff]',
);

/// What a text holds.
final class TextCounts extends Equatable {
  const TextCounts({
    this.words = 0,
    this.characters = 0,
    this.visible = 0,
    this.lines = 0,
    this.filled = 0,
  });

  /// Runs with a letter or digit between spaces or long dashes. Chinese and
  /// Japanese have no spaces, so each of their signs counts, as in Word.
  final int words;

  /// What a reader sees as one: a letter with its vowel marks, or an emoji.
  /// Line breaks don't count.
  final int characters;

  /// [characters] without spaces.
  final int visible;

  /// As an editor numbers them, so an empty last line counts.
  final int lines;

  /// [lines] that are not blank.
  final int filled;

  static const _signs = r'\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}';
  static final _word = RegExp(
    '[$_signs]|'
    r'[\p{L}\p{N}]'
    '[^\\s\\u200b\\u2014$_signs]*',
    unicode: true,
  );

  static TextCounts of(String text) {
    if (text.isEmpty) return const TextCounts();
    var characters = 0, visible = 0, filled = 0;
    final lines = text.split(lineBreak);
    for (final line in lines) {
      var shown = 0;
      for (final character in line.replaceAll(hiddenSigns, '').characters) {
        characters++;
        if (character.trim().isNotEmpty) shown++;
      }
      visible += shown;
      if (shown > 0) filled++;
    }
    return TextCounts(
      words: _word.allMatches(text).length,
      characters: characters,
      visible: visible,
      lines: lines.length,
      filled: filled,
    );
  }

  @override
  List<Object?> get props => [words, characters, visible, lines, filled];
}
