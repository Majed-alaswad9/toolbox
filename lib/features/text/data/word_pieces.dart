import 'dart:convert';
import 'dart:typed_data';

/// The spellings of a model's word pieces, in Moonshine's tokenizer.bin
/// format: an optional header, then a length and the bytes of each piece.
final class WordPieces {
  WordPieces._(this._pieces);

  factory WordPieces.parse(Uint8List data) {
    var at = 0;
    int? count;
    if (data.length >= 16 && _matches(data, _magic)) {
      if (data[6] != 1) throw const FormatException('Unknown version');
      count = ByteData.sublistView(data).getUint32(8, Endian.little);
      at = 16;
    }
    final pieces = <Uint8List>[];
    while (at < data.length && (count == null || pieces.length < count)) {
      var length = data[at++];
      if (length >= 128) {
        if (at >= data.length) throw const FormatException('Cut short');
        length = data[at++] * 128 + length - 128;
      }
      if (at + length > data.length) throw const FormatException('Cut short');
      pieces.add(_plain(Uint8List.sublistView(data, at, at + length)));
      at += length;
    }
    if (pieces.isEmpty || count != null && pieces.length != count) {
      throw const FormatException('Cut short');
    }
    return WordPieces._(pieces);
  }

  static const _magic = [0xff, 0xff, 0x42, 0x54, 0x4f, 0x4b];
  final List<Uint8List> _pieces;
  int get length => _pieces.length;

  /// Some models write the byte of a rare letter as `<0xD9>`.
  static Uint8List _plain(Uint8List piece) {
    if (piece.length != 6 || !_matches(piece, const [0x3c, 0x30, 0x78])) {
      return piece;
    }
    final byte = int.tryParse(String.fromCharCodes(piece, 3, 5), radix: 16);
    return byte == null || piece[5] != 0x3e
        ? piece
        : Uint8List.fromList([byte]);
  }

  static bool _matches(Uint8List data, List<int> start) {
    for (var i = 0; i < start.length; i++) {
      if (data[i] != start[i]) return false;
    }
    return true;
  }

  /// One letter can be spread over several pieces, so their bytes are joined
  /// before they are read. Marks such as `<unk>` are left out.
  String spell(List<int> words) {
    final bytes = BytesBuilder(copy: false);
    for (final word in words) {
      final piece = _pieces[word];
      if (piece.length > 2 && piece.first == 0x3c && piece.last == 0x3e) {
        continue;
      }
      bytes.add(piece);
    }
    return utf8
        .decode(bytes.takeBytes(), allowMalformed: true)
        .replaceAll('\u2581', ' ')
        .replaceAll('\ufffd', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

/// The most often a phrase can come back in a row. A lost model repeats it
/// until it is stopped.
const _echoes = 3;

/// Cuts endless repetitions of up to eight words down to one.
String withoutEchoes(String text) {
  final words = text.split(' ');
  for (var size = 1; size <= 8; size++) {
    for (var at = 0; at + size * (_echoes + 1) <= words.length; at++) {
      var times = 1;
      while (_same(words, at, at + times * size, size)) {
        times++;
      }
      if (times > _echoes) words.removeRange(at + size, at + times * size);
    }
  }
  return words.join(' ');
}

bool _same(List<String> words, int a, int b, int size) {
  if (b + size > words.length) return false;
  for (var i = 0; i < size; i++) {
    if (words[a + i] != words[b + i]) return false;
  }
  return true;
}
