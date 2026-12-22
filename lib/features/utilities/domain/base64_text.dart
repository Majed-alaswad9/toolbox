import 'dart:convert';
import 'dart:typed_data';

enum Base64Failure implements Exception {
  /// A sign that Base64 does not use.
  character,

  /// Cut off or changed, so the last bytes can't be read.
  damaged,

  /// Real bytes, but of a file and not of a text.
  notText,
}

/// The Base64 of [text] in UTF-8 (RFC 4648). [url] gives the alphabet for
/// links and file names, without the padding that links would escape.
String encodeBase64(String text, {bool url = false}) {
  final bytes = utf8.encode(text);
  return url
      ? base64Url.encode(bytes).replaceAll('=', '')
      : base64.encode(bytes);
}

/// The part before the content of a data link.
final _dataLink = RegExp(r'^data:[^,]*;base64,', caseSensitive: false);

/// Line breaks from mail and marks without a width from copied text.
final _ignored = RegExp(
  '[\\s\u061c\u200b\u200e\u200f\u202a-\u202e\u2060\u2066-\u2069\ufeff]',
);
final _foreign = RegExp('[^A-Za-z0-9+/=]');
final _padded = RegExp(r'^[^=]*={0,2}$');

/// The text in [code]. Takes both alphabets, line breaks, missing padding and
/// data links. Throws a [Base64Failure].
String decodeBase64(String code) {
  final signs = code
      .replaceAll(_ignored, '')
      .replaceFirst(_dataLink, '')
      .replaceAll('-', '+')
      .replaceAll('_', '/');
  if (_foreign.hasMatch(signs)) throw Base64Failure.character;
  if (!_padded.hasMatch(signs)) throw Base64Failure.damaged;
  final body = signs.replaceAll('=', '');
  final Uint8List bytes;
  try {
    bytes = base64.decode(body.padRight((body.length + 3) ~/ 4 * 4, '='));
  } on FormatException {
    throw Base64Failure.damaged;
  }
  final String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    throw Base64Failure.notText;
  }
  // Files can pass as UTF-8, but texts hold no zero bytes.
  if (bytes.contains(0)) throw Base64Failure.notText;
  return text;
}
