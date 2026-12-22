import 'dart:convert';

enum UrlFailure implements Exception {
  /// A % without two hexadecimal digits after it.
  percent,

  /// Escaped bytes that are no text in UTF-8.
  notText,
}

final _escapes = RegExp('(?:%[0-9A-Fa-f]{2})+');

/// Escapes [text] for a link (RFC 3986). Without [link] it becomes one value,
/// so signs such as & and / are escaped as well. A whole [link] keeps the
/// signs that build it, and what is escaped already.
String encodeUrl(String text, {bool link = false}) {
  if (!link) return Uri.encodeComponent(text);
  return text.splitMapJoin(
    _escapes,
    onMatch: (match) => match[0]!,
    onNonMatch: Uri.encodeFull,
  );
}

/// The text in [code]. Letters that are not escaped stay, as in links copied
/// from a browser. [plus] reads + as a space, as forms write it. Throws a
/// [UrlFailure].
String decodeUrl(String code, {bool plus = false}) {
  final text = plus ? code.replaceAll('+', ' ') : code;
  return text.splitMapJoin(
    _escapes,
    onMatch: (match) {
      final escapes = match[0]!;
      try {
        return utf8.decode([
          for (var i = 1; i < escapes.length; i += 3)
            int.parse(escapes.substring(i, i + 2), radix: 16),
        ]);
      } on FormatException {
        throw UrlFailure.notText;
      }
    },
    onNonMatch: (rest) => rest.contains('%') ? throw UrlFailure.percent : rest,
  );
}
