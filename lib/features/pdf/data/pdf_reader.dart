import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'pdf_security.dart';

/// What makes a PDF impossible to copy pages from.
enum PdfStructureError implements Exception {
  /// Encrypted, with or without a password to open it. Encrypted strings
  /// and streams are keyed to their object numbers, so they cannot move.
  encrypted,

  /// Not a PDF, or too damaged to find its pages.
  damaged,

  /// The page tree has no pages.
  empty,
}

/// A PDF value. Numbers, names and strings keep their original bytes so
/// copies are written exactly as they were read.
sealed class PdfValue {
  const PdfValue();
}

final class PdfNumber extends PdfValue {
  const PdfNumber(this.text);
  PdfNumber.integer(int value) : text = '$value';
  final String text;

  /// The value when it is a whole number.
  int? get integer =>
      int.tryParse(text.startsWith('+') ? text.substring(1) : text);
}

final class PdfName extends PdfValue {
  const PdfName(this.value);

  /// Decoded, without the slash.
  final String value;
}

final class PdfString extends PdfValue {
  const PdfString(this.raw);

  /// The token with its delimiters, as written in the file.
  final Uint8List raw;
}

/// `true`, `false` or `null`.
final class PdfKeyword extends PdfValue {
  const PdfKeyword(this.word);
  final String word;
  static const nullValue = PdfKeyword('null');
}

final class PdfArray extends PdfValue {
  const PdfArray(this.items);
  final List<PdfValue> items;
}

final class PdfDict extends PdfValue {
  const PdfDict(this.entries);
  final Map<String, PdfValue> entries;
  PdfValue? operator [](String key) => entries[key];

  String? name(String key) => switch (entries[key]) {
    PdfName(:final value) => value,
    _ => null,
  };
}

final class PdfRef extends PdfValue {
  const PdfRef(this.number, [this.generation = 0]);
  final int number;
  final int generation;
}

/// A stream with its still-encoded bytes.
final class PdfStream extends PdfValue {
  const PdfStream(this.dict, this.data);
  final PdfDict dict;
  final Uint8List data;
}

const _maxDepth = 200;

bool _isSpace(int c) =>
    c == 0 || c == 9 || c == 10 || c == 12 || c == 13 || c == 32;

bool _isDelimiter(int c) =>
    c == 0x28 ||
    c == 0x29 ||
    c == 0x3c ||
    c == 0x3e ||
    c == 0x5b ||
    c == 0x5d ||
    c == 0x7b ||
    c == 0x7d ||
    c == 0x2f ||
    c == 0x25;

bool _isDigit(int c) => c >= 0x30 && c <= 0x39;

/// Reads PDF syntax from [bytes], starting at [position].
final class PdfParser {
  PdfParser(this.bytes, [this.position = 0]);
  final Uint8List bytes;
  int position;

  bool get atEnd => position >= bytes.length;

  void skipSpace() {
    while (position < bytes.length) {
      final c = bytes[position];
      if (_isSpace(c)) {
        position++;
      } else if (c == 0x25) {
        while (position < bytes.length &&
            bytes[position] != 10 &&
            bytes[position] != 13) {
          position++;
        }
      } else {
        return;
      }
    }
  }

  /// Whether the next token is [word], which is then consumed.
  bool keyword(String word) {
    skipSpace();
    final end = position + word.length;
    if (end > bytes.length) return false;
    for (var i = 0; i < word.length; i++) {
      if (bytes[position + i] != word.codeUnitAt(i)) return false;
    }
    if (end < bytes.length &&
        !_isSpace(bytes[end]) &&
        !_isDelimiter(bytes[end])) {
      return false;
    }
    position = end;
    return true;
  }

  /// A non-negative integer token, or null without moving.
  int? integer() {
    skipSpace();
    final start = position;
    var value = 0;
    while (position < bytes.length && _isDigit(bytes[position])) {
      value = value * 10 + bytes[position] - 0x30;
      if (value > 0xffffffffff) throw const FormatException('Number');
      position++;
    }
    if (position == start ||
        (position < bytes.length &&
            !_isSpace(bytes[position]) &&
            !_isDelimiter(bytes[position]))) {
      position = start;
      return null;
    }
    return value;
  }

  PdfValue value([int depth = 0]) {
    if (depth > _maxDepth) throw const FormatException('Nesting');
    skipSpace();
    if (atEnd) throw const FormatException('End of data');
    final c = bytes[position];
    switch (c) {
      case 0x2f:
        return _name();
      case 0x28:
        return _literal();
      case 0x3c:
        if (position + 1 < bytes.length && bytes[position + 1] == 0x3c) {
          return _dict(depth);
        }
        return _hex();
      case 0x5b:
        position++;
        final items = <PdfValue>[];
        while (true) {
          skipSpace();
          if (atEnd) throw const FormatException('Array');
          if (bytes[position] == 0x5d) {
            position++;
            return PdfArray(items);
          }
          items.add(value(depth + 1));
        }
    }
    if (_isDigit(c) || c == 0x2b || c == 0x2d || c == 0x2e) return _number();
    final start = position;
    while (position < bytes.length &&
        !_isSpace(bytes[position]) &&
        !_isDelimiter(bytes[position])) {
      position++;
    }
    final word = latin1.decode(bytes.sublist(start, position));
    if (word == 'true' || word == 'false' || word == 'null') {
      return PdfKeyword(word);
    }
    throw FormatException('Token "$word"');
  }

  PdfValue _number() {
    final start = position;
    position++;
    while (position < bytes.length &&
        (_isDigit(bytes[position]) || bytes[position] == 0x2e)) {
      position++;
    }
    final text = latin1.decode(bytes.sublist(start, position));
    final whole = !text.contains('.') && _isDigit(text.codeUnitAt(0));
    if (whole) {
      // "12 0 R" is a reference.
      final after = position;
      final generation = integer();
      if (generation != null && keyword('R')) {
        return PdfRef(int.parse(text), generation);
      }
      position = after;
    }
    if (text == '+' || text == '-' || text == '.') {
      throw const FormatException('Number');
    }
    return PdfNumber(text);
  }

  PdfName _name() {
    position++;
    final start = position;
    while (position < bytes.length &&
        !_isSpace(bytes[position]) &&
        !_isDelimiter(bytes[position])) {
      position++;
    }
    final raw = bytes.sublist(start, position);
    final decoded = <int>[];
    for (var i = 0; i < raw.length; i++) {
      if (raw[i] == 0x23 && i + 2 < raw.length) {
        final hex = int.tryParse(
          latin1.decode(raw.sublist(i + 1, i + 3)),
          radix: 16,
        );
        if (hex != null) {
          decoded.add(hex);
          i += 2;
          continue;
        }
      }
      decoded.add(raw[i]);
    }
    return PdfName(latin1.decode(decoded));
  }

  PdfString _literal() {
    final start = position;
    var depth = 0;
    while (position < bytes.length) {
      final c = bytes[position];
      if (c == 0x5c) {
        position += 2;
        continue;
      }
      if (c == 0x28) depth++;
      if (c == 0x29) depth--;
      position++;
      if (depth == 0) {
        return PdfString(Uint8List.fromList(bytes.sublist(start, position)));
      }
    }
    throw const FormatException('String');
  }

  PdfString _hex() {
    final start = position;
    while (position < bytes.length && bytes[position] != 0x3e) {
      position++;
    }
    if (atEnd) throw const FormatException('Hex string');
    position++;
    return PdfString(Uint8List.fromList(bytes.sublist(start, position)));
  }

  PdfDict _dict(int depth) {
    position += 2;
    final entries = <String, PdfValue>{};
    while (true) {
      skipSpace();
      if (position + 1 >= bytes.length) throw const FormatException('Dict');
      if (bytes[position] == 0x3e && bytes[position + 1] == 0x3e) {
        position += 2;
        return PdfDict(entries);
      }
      final key = value(depth + 1);
      if (key is! PdfName) throw const FormatException('Dict key');
      final item = value(depth + 1);
      // A null value is the same as a missing key.
      if (item is PdfKeyword && item.word == 'null') continue;
      entries[key.value] = item;
    }
  }
}

sealed class _Entry {
  const _Entry();
}

final class _AtOffset extends _Entry {
  const _AtOffset(this.offset);
  final int offset;
}

final class _InStream extends _Entry {
  const _InStream(this.stream, this.index);
  final int stream;
  final int index;
}

final class _Free extends _Entry {
  const _Free();
}

/// A leaf of the page tree with the attributes it inherits.
typedef PdfPageNode = ({int? number, PdfDict dict});

/// An open PDF held in memory, read through its cross-reference data. When
/// that data is broken, the objects are found by scanning the file.
final class PdfDocument {
  PdfDocument._(this.bytes);

  /// Reads [bytes]. With [strict], a broken cross-reference is an error
  /// instead of being rebuilt, which is how written files are checked. An
  /// encrypted file is read only with its [password], which is empty for
  /// files that only restrict permissions; otherwise it throws
  /// [PdfStructureError.encrypted]. With [allowLocked] it returns the
  /// document instead, [locked], so [encryption] can be inspected.
  factory PdfDocument.read(
    Uint8List bytes, {
    bool strict = false,
    String? password,
    bool allowLocked = false,
  }) {
    final document = PdfDocument._(bytes).._strict = strict;
    final header = _indexOf(
      bytes,
      '%PDF-',
      0,
      bytes.length < 1024 ? bytes.length : 1024,
    );
    if (header < 0) throw PdfStructureError.damaged;
    document._header = header;
    try {
      document._readCrossReference();
      // Encrypted object streams need the key before the catalog.
      document._unlock(password, allowLocked: allowLocked);
      if (!document.locked && document.resolve(document._root) is! PdfDict) {
        throw const FormatException('Root');
      }
    } on PdfStructureError {
      rethrow;
    } catch (_) {
      if (strict) throw PdfStructureError.damaged;
      document._rebuilt = true;
      document._rebuild();
    }
    document._unlock(password, allowLocked: allowLocked);
    return document;
  }

  /// Takes the key from [password] when the file is encrypted. Throws
  /// [PdfStructureError.encrypted] when it can't, unless [allowLocked].
  void _unlock(String? password, {bool allowLocked = false}) {
    if (_security != null || !encrypted) return;
    final encrypt = trailer['Encrypt'];
    final dict = encryption;
    final id = switch (resolve(trailer['ID'])) {
      PdfArray(:final items) when items.isNotEmpty => switch (resolve(
        items.first,
      )) {
        final PdfString first => pdfStringBytes(first),
        _ => null,
      },
      _ => null,
    };
    final security = password == null || dict == null
        ? null
        : PdfSecurity.open(dict, id, password);
    if (security == null) {
      if (allowLocked) {
        locked = true;
        return;
      }
      throw PdfStructureError.encrypted;
    }
    this
      .._security = security
      .._encryptNumber = encrypt is PdfRef ? encrypt.number : null
      ..locked = false
      // Objects read before the key were not decrypted.
      .._cache.clear()
      .._objectStreams.clear();
  }

  /// Whether the file is encrypted, opened or not.
  bool get encrypted => trailer['Encrypt'] != null;

  /// Encrypted and not opened, only with `allowLocked`. Its objects can't
  /// be read.
  bool locked = false;

  /// The Encrypt dictionary of an encrypted file.
  PdfDict? get encryption => switch (resolve(trailer['Encrypt'])) {
    final PdfDict dict => dict,
    _ => null,
  };

  /// How the opened file was encrypted, or null.
  PdfSecurity? get security => _security;

  /// Reads the file at [path] in full.
  factory PdfDocument.open(
    String path, {
    bool strict = false,
    String? password,
    bool allowLocked = false,
  }) => PdfDocument.read(
    File(path).readAsBytesSync(),
    strict: strict,
    password: password,
    allowLocked: allowLocked,
  );

  final Uint8List bytes;
  bool _strict = false;

  /// The handler of an encrypted document opened with its password.
  PdfSecurity? _security;
  int? _encryptNumber;
  bool _rebuilt = false;
  int _header = 0;
  final _entries = <int, _Entry>{};
  final _cache = <int, PdfValue?>{};
  final _objectStreams =
      <int, ({Uint8List data, List<int> offsets, int first})>{};
  PdfDict trailer = const PdfDict({});

  PdfRef? get _root => switch (trailer['Root']) {
    final PdfRef root => root,
    _ => null,
  };

  /// The object [number], or null when it is free or missing.
  PdfValue? object(int number) {
    if (_cache.containsKey(number)) return _cache[number];
    // Guards against an object whose Length points back at itself.
    _cache[number] = null;
    PdfValue? value;
    try {
      value = switch (_entries[number]) {
        _AtOffset(:final offset) => _indirect(offset, number),
        _InStream(:final stream, :final index) => _compressed(stream, index),
        _ => null,
      };
    } on FormatException {
      value = null;
    } on RangeError {
      value = null;
    }
    _cache[number] = value;
    final entry = _entries[number];
    if (value == null &&
        entry != null &&
        entry is! _Free &&
        !_strict &&
        !_rebuilt) {
      // One bad offset usually means others are wrong too.
      _rebuilt = true;
      _rebuild();
      return object(number);
    }
    return value;
  }

  PdfValue? resolve(PdfValue? value) =>
      value is PdfRef ? object(value.number) : value;

  int? integer(PdfValue? value) => switch (resolve(value)) {
    final PdfNumber number => number.integer,
    _ => null,
  };

  /// Every leaf of the page tree in order, with Resources, MediaBox, CropBox
  /// and Rotate copied down from its ancestors where the page lacks them.
  /// [nodes] collects the object numbers of the tree's inner nodes.
  List<PdfPageNode> pages({Set<int>? nodes}) {
    final catalog = resolve(_root);
    if (catalog is! PdfDict) throw PdfStructureError.damaged;
    final result = <PdfPageNode>[];
    final seen = <int>{};
    void walk(PdfValue? reference, Map<String, PdfValue> inherited, int depth) {
      if (depth > _maxDepth) throw PdfStructureError.damaged;
      if (reference is PdfRef && !seen.add(reference.number)) return;
      final node = resolve(reference);
      if (node is! PdfDict) return;
      final kids = resolve(node['Kids']);
      if (node.name('Type') == 'Pages' && kids is! PdfArray) return;
      if (node.name('Type') != 'Page' && kids is PdfArray) {
        if (reference is PdfRef) nodes?.add(reference.number);
        final passed = {
          ...inherited,
          for (final key in const [
            'Resources',
            'MediaBox',
            'CropBox',
            'Rotate',
          ])
            key: ?node[key],
        };
        for (final kid in kids.items) {
          walk(kid, passed, depth + 1);
        }
        return;
      }
      result.add((
        number: reference is PdfRef ? reference.number : null,
        dict: PdfDict({
          for (final MapEntry(:key, :value) in inherited.entries)
            if (node[key] == null) key: value,
          ...node.entries,
        }),
      ));
    }

    walk(catalog['Pages'], const {}, 0);
    return result;
  }

  /// The catalog's object number.
  int? get catalog => _root?.number;

  /// The objects the cross-reference data lists as in use.
  List<int> get objectNumbers => [
    for (final MapEntry(:key, :value) in _entries.entries)
      if (value is! _Free && key > 0) key,
  ];

  PdfValue _indirect(int offset, int number) {
    for (final start in {offset, offset + _header}) {
      if (start >= bytes.length) continue;
      final parser = PdfParser(bytes, start);
      if (parser.integer() != number) continue;
      final generation = parser.integer();
      if (generation == null || !parser.keyword('obj')) continue;
      return _decrypted(_afterObj(parser), number, generation);
    }
    throw const FormatException('Object offset');
  }

  /// [value] with its strings and stream data decrypted. Objects inside
  /// object streams are decrypted with their container.
  PdfValue _decrypted(PdfValue value, int number, int generation) {
    final security = _security;
    if (security == null || number == _encryptNumber) return value;
    PdfValue strings(PdfValue value) => switch (value) {
      final PdfString string => pdfHexString(
        security.decrypt(
          pdfStringBytes(string),
          number,
          generation,
          stream: false,
        ),
      ),
      PdfArray(:final items) => PdfArray([
        for (final item in items) strings(item),
      ]),
      PdfDict(:final entries) => PdfDict({
        for (final MapEntry(:key, :value) in entries.entries)
          // A signature's contents are never encrypted.
          key: key == 'Contents' && _isSignature(value, entries)
              ? value
              : strings(value),
      }),
      _ => value,
    };
    switch (value) {
      case PdfStream(:final dict) when dict.name('Type') == 'XRef':
        return value;
      case PdfStream(:final dict)
          when security.plainMetadata && dict.name('Type') == 'Metadata':
        return value;
      case PdfStream(:final dict, :final data):
        final (cleaned, cipher) = _cryptFilter(dict, security);
        return PdfStream(
          strings(cleaned) as PdfDict,
          security.decrypt(
            data,
            number,
            generation,
            stream: true,
            cipher: cipher,
          ),
        );
      default:
        return strings(value);
    }
  }

  static bool _isSignature(PdfValue value, Map<String, PdfValue> entries) =>
      value is PdfString &&
      (entries['ByteRange'] != null ||
          switch (entries['Type']) {
            PdfName(value: 'Sig' || 'DocTimeStamp') => true,
            _ => false,
          });

  /// A stream that names its own crypt filter first: the filter's cipher,
  /// and the dictionary without it.
  (PdfDict, PdfCipher?) _cryptFilter(PdfDict dict, PdfSecurity security) {
    final filters = resolve(dict['Filter']);
    final first = switch (filters) {
      PdfName(:final value) => value,
      PdfArray(:final items) when items.isNotEmpty => switch (resolve(
        items.first,
      )) {
        PdfName(:final value) => value,
        _ => null,
      },
      _ => null,
    };
    if (first != 'Crypt') return (dict, null);
    final parameters = switch (resolve(dict['DecodeParms'])) {
      PdfArray(:final items) when items.isNotEmpty => resolve(items.first),
      final other => other,
    };
    final name = parameters is PdfDict
        ? parameters.name('Name') ?? 'Identity'
        : 'Identity';
    final cipher = security.filter(name);
    if (cipher == null) throw const FormatException('Crypt filter');
    PdfValue? rest(PdfValue? value) => switch (resolve(value)) {
      PdfArray(:final items) when items.length > 1 => PdfArray(
        items.sublist(1),
      ),
      _ => null,
    };
    return (
      PdfDict({
        for (final MapEntry(:key, :value) in dict.entries.entries)
          if (key != 'Filter' && key != 'DecodeParms') key: value,
        'Filter': ?rest(dict['Filter']),
        'DecodeParms': ?rest(dict['DecodeParms']),
      }),
      cipher,
    );
  }

  PdfValue _afterObj(PdfParser parser) {
    final value = parser.value();
    if (value is! PdfDict || !parser.keyword('stream')) return value;
    var start = parser.position;
    if (start < bytes.length && bytes[start] == 13) start++;
    if (start < bytes.length && bytes[start] == 10) start++;
    final length = integer(value['Length']);
    if (length != null && length >= 0 && start + length <= bytes.length) {
      final check = PdfParser(bytes, start + length);
      if (check.keyword('endstream')) {
        return PdfStream(
          value,
          Uint8List.sublistView(bytes, start, start + length),
        );
      }
    }
    // A wrong Length is common. The data ends before "endstream".
    final end = _indexOf(bytes, 'endstream', start, bytes.length);
    if (end < 0) throw const FormatException('Stream end');
    var last = end;
    if (last > start && bytes[last - 1] == 10) last--;
    if (last > start && bytes[last - 1] == 13) last--;
    return PdfStream(value, Uint8List.sublistView(bytes, start, last));
  }

  PdfValue _compressed(int stream, int index) {
    final container = _objectStreams[stream] ??= () {
      final value = object(stream);
      if (value is! PdfStream || value.dict.name('Type') != 'ObjStm') {
        throw const FormatException('Object stream');
      }
      final data = decodeStream(value, this);
      final count = integer(value.dict['N']) ?? 0;
      final first = integer(value.dict['First']) ?? 0;
      final header = PdfParser(data);
      final offsets = <int>[];
      for (var i = 0; i < count; i++) {
        header.integer();
        final offset = header.integer();
        if (offset == null) throw const FormatException('Object stream header');
        offsets.add(offset);
      }
      return (data: data, offsets: offsets, first: first);
    }();
    final parser = PdfParser(
      container.data,
      container.first + container.offsets[index],
    );
    return parser.value();
  }

  void _readCrossReference() {
    final tailStart = bytes.length > 2048 ? bytes.length - 2048 : 0;
    final marker = _lastIndexOf(bytes, 'startxref', tailStart);
    if (marker < 0) throw const FormatException('startxref');
    final offset = PdfParser(bytes, marker + 9).integer();
    if (offset == null) throw const FormatException('startxref');
    final visited = <int>{};
    int? next = offset;
    var first = true;
    while (next != null) {
      if (!visited.add(next) || visited.length > 1000) break;
      final dict = _section(next);
      if (first) {
        trailer = dict;
        first = false;
      } else if (trailer['Root'] == null && dict['Root'] != null) {
        trailer = PdfDict({...dict.entries, ...trailer.entries});
      }
      next = integer(dict['Prev']);
    }
  }

  /// Reads one table or stream section into the entries, newest first.
  PdfDict _section(int offset) {
    for (final start in {offset, offset + _header}) {
      if (start >= bytes.length) continue;
      final parser = PdfParser(bytes, start);
      if (parser.keyword('xref')) {
        while (!parser.keyword('trailer')) {
          final first = parser.integer();
          final count = parser.integer();
          if (first == null || count == null) {
            throw const FormatException('Table');
          }
          for (var i = 0; i < count; i++) {
            final position = parser.integer();
            final generation = parser.integer();
            final used = parser.keyword('n');
            if (position == null ||
                generation == null ||
                (!used && !parser.keyword('f'))) {
              throw const FormatException('Entry');
            }
            _entries.putIfAbsent(
              first + i,
              () => used && position > 0 ? _AtOffset(position) : const _Free(),
            );
          }
        }
        final dict = parser.value();
        if (dict is! PdfDict) throw const FormatException('Trailer');
        // Hybrid files list compressed objects in a stream as well.
        if (integer(dict['XRefStm']) case final stream?) _section(stream);
        return dict;
      }
      final number = PdfParser(bytes, start).integer();
      if (number == null) continue;
      final value = _indirect(start, number);
      if (value is PdfStream && value.dict.name('Type') == 'XRef') {
        _streamSection(value);
        return value.dict;
      }
    }
    throw const FormatException('Cross-reference section');
  }

  void _streamSection(PdfStream stream) {
    final data = decodeStream(stream, this);
    final widths = switch (resolve(stream.dict['W'])) {
      PdfArray(:final items) when items.length == 3 => [
        for (final item in items) integer(item) ?? 0,
      ],
      _ => throw const FormatException('W'),
    };
    final size = integer(stream.dict['Size']) ?? 0;
    final index = switch (resolve(stream.dict['Index'])) {
      PdfArray(:final items) => [for (final item in items) integer(item) ?? 0],
      _ => [0, size],
    };
    final row = widths[0] + widths[1] + widths[2];
    var at = 0;
    int field(int width, int fallback) {
      if (width == 0) return fallback;
      var value = 0;
      for (var i = 0; i < width; i++) {
        value = (value << 8) | data[at++];
      }
      return value;
    }

    for (var pair = 0; pair + 1 < index.length; pair += 2) {
      for (var i = 0; i < index[pair + 1]; i++) {
        if (at + row > data.length) throw const FormatException('XRef data');
        final type = field(widths[0], 1);
        final second = field(widths[1], 0);
        final third = field(widths[2], 0);
        _entries.putIfAbsent(
          index[pair] + i,
          () => switch (type) {
            1 => _AtOffset(second),
            2 => _InStream(second, third),
            _ => const _Free(),
          },
        );
      }
    }
  }

  /// Finds every "n g obj" in the file, keeping the last of each number.
  void _rebuild() {
    _entries.clear();
    _cache.clear();
    _objectStreams.clear();
    final found = <int, int>{};
    var at = 0;
    while ((at = _indexOf(bytes, 'obj', at, bytes.length)) >= 0) {
      final end = at + 3;
      final before = at;
      at = end;
      if (end < bytes.length &&
          !_isSpace(bytes[end]) &&
          !_isDelimiter(bytes[end])) {
        continue;
      }
      var i = before - 1;
      if (i < 0 || !_isSpace(bytes[i])) continue;
      while (i >= 0 && _isSpace(bytes[i])) {
        i--;
      }
      final generationEnd = i + 1;
      while (i >= 0 && _isDigit(bytes[i])) {
        i--;
      }
      if (i + 1 == generationEnd || i < 0 || !_isSpace(bytes[i])) continue;
      while (i >= 0 && _isSpace(bytes[i])) {
        i--;
      }
      final numberEnd = i + 1;
      while (i >= 0 && _isDigit(bytes[i])) {
        i--;
      }
      if (i + 1 == numberEnd) continue;
      if (i >= 0 && !_isSpace(bytes[i]) && !_isDelimiter(bytes[i])) continue;
      final number = int.tryParse(
        latin1.decode(bytes.sublist(i + 1, numberEnd)),
      );
      if (number != null) found[number] = i + 1;
    }
    if (found.isEmpty) throw PdfStructureError.damaged;
    _header = 0;
    for (final MapEntry(:key, :value) in found.entries) {
      _entries[key] = _AtOffset(value);
    }
    // Objects packed in object streams.
    PdfDict? catalogTrailer;
    for (final number in found.keys.toList()) {
      final value = object(number);
      if (value is PdfStream && value.dict.name('Type') == 'ObjStm') {
        final count = integer(value.dict['N']) ?? 0;
        try {
          final header = PdfParser(decodeStream(value, this));
          for (var i = 0; i < count; i++) {
            final inner = header.integer();
            header.integer();
            if (inner == null) break;
            _entries.putIfAbsent(inner, () => _InStream(number, i));
          }
        } on FormatException {
          continue;
        }
      } else if (value is PdfStream &&
          value.dict.name('Type') == 'XRef' &&
          value.dict['Root'] != null) {
        catalogTrailer ??= value.dict;
      }
    }
    final marker = _lastIndexOf(bytes, 'trailer', 0);
    if (marker >= 0) {
      try {
        final dict = PdfParser(bytes, marker + 7).value();
        if (dict is PdfDict && dict['Root'] != null) catalogTrailer = dict;
      } on FormatException {
        // Look for the catalog itself below.
      }
    }
    if (catalogTrailer != null && resolve(catalogTrailer['Root']) is PdfDict) {
      trailer = catalogTrailer;
      return;
    }
    for (final number in _entries.keys) {
      final value = object(number);
      if (value is PdfDict && value.name('Type') == 'Catalog') {
        trailer = PdfDict({
          'Root': PdfRef(number),
          'Encrypt': ?catalogTrailer?['Encrypt'],
        });
        return;
      }
    }
    throw PdfStructureError.damaged;
  }
}

/// Decodes [stream] for reading. Only Flate, with or without PNG predictors,
/// is supported, which is what cross-reference and object streams use.
Uint8List decodeStream(PdfStream stream, PdfDocument document) {
  final filter = document.resolve(stream.dict['Filter']);
  final filters = switch (filter) {
    null => const <String>[],
    PdfName(:final value) => [value],
    PdfArray(:final items) => [
      for (final item in items)
        if (document.resolve(item) case PdfName(:final value)) value,
    ],
    _ => throw const FormatException('Filter'),
  };
  if (filters.isEmpty) return stream.data;
  if (filters.length != 1 ||
      (filters.single != 'FlateDecode' && filters.single != 'Fl')) {
    throw const FormatException('Unsupported filter');
  }
  Uint8List data;
  try {
    data = Uint8List.fromList(zlib.decode(stream.data));
  } on FormatException {
    // Some writers end the stream without the checksum.
    if (stream.data.length < 3) rethrow;
    data = Uint8List.fromList(
      ZLibDecoder(raw: true).convert(stream.data.sublist(2)),
    );
  }
  final parameters = switch (document.resolve(stream.dict['DecodeParms'])) {
    final PdfDict dict => dict,
    PdfArray(:final items) when items.isNotEmpty => switch (document.resolve(
      items.first,
    )) {
      final PdfDict dict => dict,
      _ => null,
    },
    _ => null,
  };
  final predictor = document.integer(parameters?['Predictor']) ?? 1;
  if (predictor == 1) return data;
  if (predictor < 10) throw const FormatException('Predictor');
  final colors = document.integer(parameters?['Colors']) ?? 1;
  final bits = document.integer(parameters?['BitsPerComponent']) ?? 8;
  final columns = document.integer(parameters?['Columns']) ?? 1;
  final pixel = (colors * bits + 7) ~/ 8;
  final rowBytes = (colors * bits * columns + 7) ~/ 8;
  if (rowBytes <= 0) throw const FormatException('Predictor');
  final rows = data.length ~/ (rowBytes + 1);
  final out = Uint8List(rows * rowBytes);
  for (var row = 0; row < rows; row++) {
    final type = data[row * (rowBytes + 1)];
    final source = row * (rowBytes + 1) + 1;
    final target = row * rowBytes;
    for (var i = 0; i < rowBytes; i++) {
      final raw = data[source + i];
      final left = i >= pixel ? out[target + i - pixel] : 0;
      final up = row > 0 ? out[target - rowBytes + i] : 0;
      final upLeft = row > 0 && i >= pixel
          ? out[target - rowBytes + i - pixel]
          : 0;
      out[target + i] =
          switch (type) {
            0 => raw,
            1 => raw + left,
            2 => raw + up,
            3 => raw + ((left + up) >> 1),
            4 => raw + _paeth(left, up, upLeft),
            _ => throw const FormatException('PNG filter'),
          } &
          0xff;
    }
  }
  return out;
}

int _paeth(int a, int b, int c) {
  final p = a + b - c;
  final pa = (p - a).abs(), pb = (p - b).abs(), pc = (p - c).abs();
  if (pa <= pb && pa <= pc) return a;
  return pb <= pc ? b : c;
}

int _indexOf(Uint8List bytes, String text, int start, int end) {
  final first = text.codeUnitAt(0);
  final last = end - text.length;
  outer:
  for (var i = start; i <= last; i++) {
    if (bytes[i] != first) continue;
    for (var j = 1; j < text.length; j++) {
      if (bytes[i + j] != text.codeUnitAt(j)) continue outer;
    }
    return i;
  }
  return -1;
}

int _lastIndexOf(Uint8List bytes, String text, int start) {
  outer:
  for (var i = bytes.length - text.length; i >= start; i--) {
    for (var j = 0; j < text.length; j++) {
      if (bytes[i + j] != text.codeUnitAt(j)) continue outer;
    }
    return i;
  }
  return -1;
}
