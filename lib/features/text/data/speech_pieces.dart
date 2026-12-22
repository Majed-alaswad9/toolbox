/// Long enough to keep the melody of a sentence, short enough to cancel
/// quickly and to stay far below the limit of any speech engine.
const speechPieceLength = 500;

final _paragraph = RegExp(r'\s*\n\s*\n\s*');
final _line = RegExp(r'\n');
// A dot inside a number or an address has no space after it.
final _sentence = RegExp(r'[.!?؟…۔]["”»)\]]*\s');
final _pause = RegExp(r'[,،;؛:]\s');
final _space = RegExp(r'\s');

/// Letters and digits, the characters every voice should make sound for.
int spokenCharacters(String text) => _spoken.allMatches(text).length;
final _spoken = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Splits [text] at paragraphs, then where the voice would pause anyway.
/// Nothing but white space is lost.
List<String> speechPieces(String text, {int length = speechPieceLength}) {
  final pieces = <String>[];
  for (final paragraph in text.trim().split(_paragraph)) {
    var rest = paragraph.trim();
    while (rest.length > length) {
      final cut = _cut(rest, length);
      pieces.add(rest.substring(0, cut).trimRight());
      rest = rest.substring(cut).trimLeft();
    }
    if (rest.isNotEmpty) pieces.add(rest);
  }
  return pieces;
}

int _cut(String text, int length) {
  final head = text.substring(0, length);
  for (final mark in [_line, _sentence, _pause, _space]) {
    var end = 0;
    for (final match in mark.allMatches(head)) {
      end = match.end;
    }
    // A very early mark would leave a lone word behind.
    if (end > (mark == _space ? 0 : length ~/ 4)) return end;
  }
  // Never between the halves of one character.
  final unit = head.codeUnitAt(length - 1);
  return unit >= 0xd800 && unit <= 0xdbff ? length - 1 : length;
}
