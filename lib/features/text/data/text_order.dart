import '../domain/image_text.dart';

/// One recognized line. [x] and [y] are its center on the straightened page.
typedef PlacedText = ({
  String text,
  double x,
  double y,
  double width,
  double height,
});

final _space = RegExp(r'\s+');

/// The Arabic model spells a line as it looks, from left to right. This puts
/// Arabic back in reading order and leaves Latin words and numbers alone.
String logicalOrder(String visual) {
  final words = [
    for (final word in visual.trim().split(_space))
      if (word.isNotEmpty) word,
  ];
  if (!words.any(_hasArabic)) return words.join(' ');
  // One foreign word more or less must not turn the whole line around.
  final arabic = words.where(_hasArabic).length;
  final latin = words.where((w) => !_hasArabic(w) && _hasLatin(w)).length;
  final rightToLeft = arabic >= latin;

  // Neighbours that keep their order: a Latin phrase inside Arabic, or an
  // Arabic phrase inside Latin.
  final groups = <List<String>>[];
  for (final word in words) {
    final joins =
        groups.isNotEmpty &&
        (rightToLeft
            ? _hasLatin(groups.last.first) &&
                  !_hasArabic(groups.last.first) &&
                  !_hasArabic(word) &&
                  _hasLetterOrDigit(word)
            : _hasArabic(groups.last.last) && _hasArabic(word));
    joins ? groups.last.add(word) : groups.add([word]);
  }
  final ordered = rightToLeft ? groups.reversed : groups;
  final text = [
    for (final group in ordered)
      if (rightToLeft)
        ...group.map(_word)
      else
        ...(_hasArabic(group.first) ? group.reversed : group).map(_word),
  ].join(' ');
  return text.replaceAllMapped(_spacedMark, (match) => match[1]!);
}

/// Arabic marks belong to the word before them.
final _spacedMark = RegExp(r' +([؟،؛])');

/// Reverses a word with Arabic in it, except for its Latin and number runs.
String _word(String word) {
  if (!_hasArabic(word)) return _mirrored[word] ?? word;
  final parts = <String>[];
  final run = StringBuffer();
  final runes = word.runes.toList();
  void flush() {
    if (run.isEmpty) return;
    parts.add(run.toString());
    run.clear();
  }

  for (final (i, rune) in runes.indexed) {
    // A separator belongs to a number only between two digits, as in 3.5.
    final inside =
        _separators.contains(rune) &&
        i > 0 &&
        i + 1 < runes.length &&
        _keepsOrder(runes[i - 1]) &&
        _keepsOrder(runes[i + 1]);
    if (_keepsOrder(rune) || inside) {
      run.writeCharCode(rune);
    } else {
      flush();
      final sign = String.fromCharCode(rune);
      parts.add(_mirrored[sign] ?? sign);
    }
  }
  flush();
  return parts.reversed.join();
}

/// Brackets are drawn facing the other way in right-to-left text.
const _mirrored = {
  '(': ')',
  ')': '(',
  '[': ']',
  ']': '[',
  '{': '}',
  '}': '{',
  '<': '>',
  '>': '<',
  '«': '»',
  '»': '«',
};

final _separators = '.,:/-_@٫٬'.runes.toSet();

bool _isDigit(int rune) =>
    rune >= 0x30 && rune <= 0x39 ||
    rune >= 0x660 && rune <= 0x669 ||
    rune >= 0x6f0 && rune <= 0x6f9;
bool _keepsOrder(int rune) => _isDigit(rune) || isLatinLetter(rune);
bool _hasArabic(String word) => word.runes.any(isArabicLetter);
bool _hasLatin(String word) => word.runes.any(isLatinLetter);
bool _hasLetterOrDigit(String word) => word.runes.any(_keepsOrder);

/// Joins pieces on the same row, then rows from top to bottom. Rows of an
/// Arabic page start at the right.
String layOut(List<PlacedText> pieces) {
  if (pieces.isEmpty) return '';
  final page = readsRightToLeft(pieces.map((p) => p.text).join(' ')) ?? false;
  final rows = <List<PlacedText>>[];
  for (final piece in [...pieces]..sort((a, b) => a.y.compareTo(b.y))) {
    final row = rows.reversed
        .take(3)
        .where((row) => row.every((other) => _sameRow(piece, other)))
        .firstOrNull;
    row == null ? rows.add([piece]) : row.add(piece);
  }
  return rows
      .map((row) {
        final text = row.map((p) => p.text).join(' ');
        // Rows of numbers follow the page. A Latin row reads from the left.
        final rightToLeft = text.runes.any(isArabicLetter)
            ? page || readsRightToLeft(text)!
            : page && !text.runes.any(isLatinLetter);
        row.sort(
          (a, b) => rightToLeft ? b.x.compareTo(a.x) : a.x.compareTo(b.x),
        );
        return row.map((p) => p.text).join(' ');
      })
      .join('\n');
}

/// Level with each other and side by side.
bool _sameRow(PlacedText a, PlacedText b) {
  final smaller = a.height < b.height ? a.height : b.height;
  final gap = (a.x - b.x).abs() - (a.width + b.width) / 2;
  return (a.y - b.y).abs() < smaller / 2 && gap > -smaller;
}
