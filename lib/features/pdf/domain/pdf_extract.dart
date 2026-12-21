import 'pdf_reorder.dart';

/// Groups this tool's PDFs in history.
const pdfExtractOperation = 'pdf.extract';

/// Opens, draws and saves PDFs as Reorder PDF does, with the same limits,
/// and keeps the copies in this tool's own history.
abstract interface class PdfExtractRepository implements PdfReorderRepository {}

/// Why typed page ranges can't be used.
enum PageRangeError {
  /// Not page numbers and ranges.
  invalid,

  /// Names a page the PDF does not have.
  outOfRange,
}

/// Separators between parts: commas (Latin and Arabic), semicolons and
/// spaces.
final _separators = RegExp(r'[,،;\s]+');

/// Hyphens and dashes people type between two pages.
final _dashes = RegExp(r'\s*[-‐‑‒–—−]\s*');
final _part = RegExp(r'^(\d*)-(\d*)$');

/// A page number longer than this is out of range in any PDF.
const _maxDigits = 6;

/// The pages, counted from zero, that [text] names in a PDF of [count]
/// pages. Accepts single pages and ranges such as `1-3, 7, 10-`, typed with
/// Latin, Arabic or Persian digits. A range may run backwards or leave out
/// either end, which then means the first or last page. Empty text names no
/// pages. Throws [PageRangeError].
Set<int> parsePageRanges(String text, int count) {
  final parts = _latin(text).replaceAll(_dashes, '-').split(_separators)
    ..removeWhere((part) => part.isEmpty);
  final pages = <int>{};
  for (final part in parts) {
    final int first, last;
    if (_part.firstMatch(part) case final range?) {
      final (start, end) = (range[1]!, range[2]!);
      if (start.isEmpty && end.isEmpty) throw PageRangeError.invalid;
      first = start.isEmpty ? 1 : _number(start);
      last = end.isEmpty ? count : _number(end);
    } else if (RegExp(r'^\d+$').hasMatch(part)) {
      first = last = _number(part);
    } else {
      throw PageRangeError.invalid;
    }
    final (low, high) = first <= last ? (first, last) : (last, first);
    if (low < 1 || high > count) throw PageRangeError.outOfRange;
    for (var page = low; page <= high; page++) {
      pages.add(page - 1);
    }
  }
  return pages;
}

/// [pages], counted from zero, as the shortest text [parsePageRanges] reads
/// back, such as `1-3, 7`.
String formatPageRanges(Iterable<int> pages) {
  final sorted = pages.toSet().toList()..sort();
  final parts = <String>[];
  for (var index = 0; index < sorted.length;) {
    var end = index;
    while (end + 1 < sorted.length && sorted[end + 1] == sorted[end] + 1) {
      end++;
    }
    final (first, last) = (sorted[index] + 1, sorted[end] + 1);
    parts.add(first == last ? '$first' : '$first-$last');
    index = end + 1;
  }
  return parts.join(', ');
}

int _number(String digits) {
  final trimmed = digits.replaceFirst(RegExp('^0+'), '');
  if (trimmed.length > _maxDigits) throw PageRangeError.outOfRange;
  return trimmed.isEmpty ? 0 : int.parse(trimmed);
}

/// [text] with Arabic and Persian digits written as Latin digits.
String _latin(String text) => String.fromCharCodes([
  for (final code in text.runes)
    if (code >= 0x660 && code <= 0x669)
      code - 0x660 + 0x30
    else if (code >= 0x6f0 && code <= 0x6f9)
      code - 0x6f0 + 0x30
    else
      code,
]);
