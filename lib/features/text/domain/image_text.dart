import '../../images/domain/photo.dart';

/// Groups this tool's saved files in history.
const imageTextOperation = 'text.image';

typedef SavedText = ({String name, String path, int bytes});

/// Reads and keeps the text of photos. Failures are [PhotoFailure]s.
abstract interface class ImageTextRepository {
  /// The text of [photo] in reading order, one line per row. Throws
  /// [PhotoFailure.noText] when nothing readable was found.
  Future<String> read(
    Photo photo, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
  });

  Future<SavedText> save(String text);
  Future<List<SavedText>> recent();
  Future<void> share(SavedText file, ShareOrigin origin);
  Future<void> shareText(String text, ShareOrigin origin);
}

bool isArabicLetter(int rune) =>
    rune >= 0x620 && rune <= 0x64a ||
    rune >= 0x66e && rune <= 0x6d3 ||
    rune >= 0x6fa && rune <= 0x6ff ||
    rune >= 0x750 && rune <= 0x77f ||
    rune >= 0xfb50 && rune <= 0xfdff ||
    rune >= 0xfe70 && rune <= 0xfefc;

bool isLatinLetter(int rune) =>
    rune >= 0x41 && rune <= 0x5a ||
    rune >= 0x61 && rune <= 0x7a ||
    rune >= 0xc0 && rune <= 0x24f && rune != 0xd7 && rune != 0xf7;

/// Whether [text] should be laid out from the right. Null without letters.
bool? readsRightToLeft(String text) {
  var arabic = 0, latin = 0;
  for (final rune in text.runes) {
    if (isArabicLetter(rune)) arabic++;
    if (isLatinLetter(rune)) latin++;
  }
  return arabic + latin == 0 ? null : arabic >= latin;
}
