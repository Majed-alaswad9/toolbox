import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'pdf_reader.dart';

/// A file to merge and the title of its bookmark.
typedef PdfMergeSource = ({String path, String title});

/// The file at [index] could not be read.
final class PdfMergeSourceError implements Exception {
  const PdfMergeSourceError(this.index, this.reason);
  final int index;
  final PdfStructureError reason;
}

const _catalog = 1, _tree = 2, _outlines = 3;

/// Default page size when a page and its ancestors give none: US Letter.
const _letter = PdfArray([
  PdfNumber('0'),
  PdfNumber('0'),
  PdfNumber('612'),
  PdfNumber('792'),
]);

/// Writes the pages of [sources], in order, into a new PDF at [output] and
/// returns the page count. Every object a page uses is copied unchanged,
/// streams still encoded, under new numbers. Each file gets a bookmark at
/// its first page. Runs synchronously, one source in memory at a time, so
/// call it from another isolate. [done] is called after each file.
int mergePdfs(
  List<PdfMergeSource> sources,
  String output,
  void Function(int done) done,
) {
  if (sources.isEmpty) throw ArgumentError('Nothing to merge');
  final writer = _ObjectWriter(File(output));
  try {
    var next = _outlines + 1 + sources.length;
    final kids = <int>[];
    final firstPages = <int>[];
    for (final (index, source) in sources.indexed) {
      final PdfDocument document;
      final List<PdfPageNode> pages;
      final nodes = <int>{};
      try {
        document = PdfDocument.open(source.path);
        pages = document.pages(nodes: nodes);
      } on PdfStructureError catch (error) {
        throw PdfMergeSourceError(index, error);
      } on FormatException {
        throw PdfMergeSourceError(index, PdfStructureError.damaged);
      }
      if (pages.isEmpty) {
        throw PdfMergeSourceError(index, PdfStructureError.empty);
      }
      final numbers = <int, int>{};
      final pending = <int>[];
      final pageNumbers = [for (final _ in pages) next++];
      for (final (i, page) in pages.indexed) {
        if (page.number case final number?) numbers[number] = pageNumbers[i];
      }

      PdfValue reference(int number) {
        // Links to the old page tree point at the new one.
        if (nodes.contains(number)) return const PdfRef(_tree);
        if (number == document.catalog) return PdfKeyword.nullValue;
        if (numbers[number] case final copied?) return PdfRef(copied);
        if (document.object(number) == null) return PdfKeyword.nullValue;
        pending.add(number);
        return PdfRef(numbers[number] = next++);
      }

      PdfValue copy(PdfValue value) => switch (value) {
        PdfRef(:final number) => reference(number),
        PdfArray(:final items) => PdfArray([
          for (final item in items) copy(item),
        ]),
        PdfDict(:final entries) => PdfDict({
          for (final MapEntry(:key, :value) in entries.entries)
            key: copy(value),
        }),
        _ => value,
      };

      for (final (i, page) in pages.indexed) {
        writer.object(
          pageNumbers[i],
          PdfDict({
            'Type': const PdfName('Page'),
            'Parent': const PdfRef(_tree),
            for (final MapEntry(:key, :value) in page.dict.entries.entries)
              if (key != 'Type' && key != 'Parent') key: copy(value),
            if (page.dict['MediaBox'] == null) 'MediaBox': _letter,
          }),
        );
      }
      while (pending.isNotEmpty) {
        final number = pending.removeLast();
        final value = document.object(number)!;
        writer.object(numbers[number]!, switch (value) {
          PdfStream(:final dict, :final data) => PdfStream(
            PdfDict({
              for (final MapEntry(:key, :value) in dict.entries.entries)
                if (key != 'Length') key: copy(value),
              'Length': PdfNumber.integer(data.length),
            }),
            data,
          ),
          _ => copy(value),
        });
      }
      kids.addAll(pageNumbers);
      firstPages.add(pageNumbers.first);
      done(index + 1);
    }

    writer.object(
      _tree,
      PdfDict({
        'Type': const PdfName('Pages'),
        'Kids': PdfArray([for (final kid in kids) PdfRef(kid)]),
        'Count': PdfNumber.integer(kids.length),
      }),
    );
    const first = _outlines + 1;
    final last = _outlines + sources.length;
    for (final (index, source) in sources.indexed) {
      final number = first + index;
      writer.object(
        number,
        PdfDict({
          'Title': textString(source.title),
          'Parent': const PdfRef(_outlines),
          if (number > first) 'Prev': PdfRef(number - 1),
          if (number < last) 'Next': PdfRef(number + 1),
          'Dest': PdfArray([PdfRef(firstPages[index]), const PdfName('Fit')]),
        }),
      );
    }
    writer.object(
      _outlines,
      PdfDict({
        'Type': const PdfName('Outlines'),
        'First': const PdfRef(first),
        'Last': PdfRef(last),
        'Count': PdfNumber.integer(sources.length),
      }),
    );
    writer.object(
      _catalog,
      const PdfDict({
        'Type': PdfName('Catalog'),
        'Pages': PdfRef(_tree),
        'Outlines': PdfRef(_outlines),
        'PageMode': PdfName('UseOutlines'),
      }),
    );
    writer.finish(next);
    return kids.length;
  } finally {
    writer.close();
  }
}

/// A UTF-16 text string, which every reader shows in any script.
PdfString textString(String text) {
  final hex = StringBuffer('<FEFF');
  for (final unit in text.codeUnits) {
    hex.write(unit.toRadixString(16).padLeft(4, '0').toUpperCase());
  }
  hex.write('>');
  return PdfString(Uint8List.fromList(latin1.encode(hex.toString())));
}

/// Writes [value] in PDF syntax to [out]. Streams are written by their
/// owners, because only an indirect object can be a stream.
void writePdfValue(PdfValue value, void Function(List<int> bytes) out) {
  void text(String text) => out(latin1.encode(text));
  switch (value) {
    case PdfNumber(:final text):
      out(latin1.encode(text));
    case PdfName(:final value):
      text(_name(value));
    case PdfString(:final raw):
      out(raw);
    case PdfKeyword(:final word):
      text(word);
    case PdfRef(:final number):
      text('$number 0 R');
    case PdfArray(:final items):
      text('[');
      for (final (index, item) in items.indexed) {
        if (index > 0) text(' ');
        writePdfValue(item, out);
      }
      text(']');
    case PdfDict(:final entries):
      text('<<');
      for (final MapEntry(:key, :value) in entries.entries) {
        text(' ${_name(key)} ');
        writePdfValue(value, out);
      }
      text(' >>');
    case PdfStream():
      throw StateError('A stream inside an object');
  }
}

String _name(String name) {
  final out = StringBuffer('/');
  for (final unit in latin1.encode(name)) {
    final plain =
        unit > 0x20 && unit < 0x7f && !'()<>[]{}/%#'.codeUnits.contains(unit);
    out.write(
      plain
          ? String.fromCharCode(unit)
          : '#${unit.toRadixString(16).padLeft(2, '0').toUpperCase()}',
    );
  }
  return out.toString();
}

final class _ObjectWriter {
  _ObjectWriter(File file) {
    // Like the codecs, never overwrite.
    if (file.existsSync()) throw const FileSystemException('Target exists');
    _file = file.openSync(mode: FileMode.writeOnly);
    _bytes(latin1.encode('%PDF-1.7\n%'));
    _bytes(const [0xe2, 0xe3, 0xcf, 0xd3, 0x0a]);
  }

  late final RandomAccessFile _file;
  final _buffer = BytesBuilder(copy: false);
  final _offsets = <int, int>{};
  int _position = 0;

  void _bytes(List<int> bytes) {
    _buffer.add(bytes);
    _position += bytes.length;
    if (_buffer.length >= 1 << 20) _flush();
  }

  void _text(String text) => _bytes(latin1.encode(text));

  void _flush() {
    if (_buffer.isEmpty) return;
    _file.writeFromSync(_buffer.takeBytes());
  }

  void object(int number, PdfValue value) {
    if (_offsets.containsKey(number)) throw StateError('Object $number twice');
    _offsets[number] = _position;
    _text('$number 0 obj\n');
    if (value is PdfStream) {
      _value(value.dict);
      _text('\nstream\n');
      _bytes(value.data);
      _text('\nendstream');
    } else {
      _value(value);
    }
    _text('\nendobj\n');
  }

  void _value(PdfValue value) => writePdfValue(value, _bytes);

  /// Writes the cross-reference table for objects 1 to [size] - 1, which
  /// must all have been written.
  void finish(int size) {
    final xref = _position;
    final table = StringBuffer('xref\n0 $size\n0000000000 65535 f \n');
    for (var number = 1; number < size; number++) {
      final offset = _offsets[number];
      if (offset == null) throw StateError('Object $number missing');
      table.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
    }
    _text(table.toString());
    _text(
      'trailer\n<< /Size $size /Root $_catalog 0 R >>\n'
      'startxref\n$xref\n%%EOF\n',
    );
    _flush();
    _file.flushSync();
  }

  void close() {
    try {
      _flush();
    } finally {
      _file.closeSync();
    }
  }
}

/// Checks a file written by [mergePdfs] without loading it: every object
/// is where the table says, the catalog and page tree are intact and each
/// page is a page. Returns the page count.
int checkMergedPdf(String path) {
  final file = File(path).openSync();
  try {
    final length = file.lengthSync();
    Uint8List readAt(int offset, int count) {
      file.setPositionSync(offset);
      return file.readSync(count);
    }

    if (!latin1.decode(readAt(0, 9)).startsWith('%PDF-1.7\n')) {
      throw const FormatException('Header');
    }
    final tail = latin1.decode(readAt(length < 64 ? 0 : length - 64, 64));
    final end = RegExp(r'startxref\n(\d+)\n%%EOF\n$').firstMatch(tail);
    if (end == null) throw const FormatException('Trailer');
    final xref = int.parse(end[1]!);
    final head = RegExp(r'^xref\n0 (\d+)\n')
        .firstMatch(latin1.decode(readAt(xref, 32)));
    if (head == null) throw const FormatException('Cross-reference');
    final size = int.parse(head[1]!);
    final entries = latin1.decode(readAt(xref + head[0]!.length, size * 20));
    if (entries.length != size * 20) throw const FormatException('Entries');
    int offset(int number) {
      final entry = entries.substring(number * 20, number * 20 + 20);
      if (!entry.endsWith(' 00000 n \n')) throw const FormatException('Entry');
      final value = int.parse(entry.substring(0, 10));
      if (value >= xref) throw const FormatException('Offset');
      return value;
    }

    for (var number = 1; number < size; number++) {
      final start = latin1.decode(readAt(offset(number), 24));
      if (!start.startsWith('$number 0 obj\n')) {
        throw const FormatException('Object');
      }
    }
    final trailer = latin1.decode(
      readAt(xref + head[0]!.length + size * 20, length),
    );
    if (!trailer.contains('/Root $_catalog 0 R')) {
      throw const FormatException('Root');
    }
    final catalog = latin1.decode(readAt(offset(_catalog), 128));
    if (!catalog.contains('/Pages $_tree 0 R')) {
      throw const FormatException('Catalog');
    }
    // The page tree runs up to the next object.
    final treeStart = offset(_tree);
    var treeEnd = xref;
    for (var number = 1; number < size; number++) {
      final other = offset(number);
      if (other > treeStart && other < treeEnd) treeEnd = other;
    }
    final parser = PdfParser(readAt(treeStart, treeEnd - treeStart));
    parser
      ..integer()
      ..integer()
      ..keyword('obj');
    final tree = parser.value();
    if (tree is! PdfDict) throw const FormatException('Pages');
    final kids = tree['Kids'];
    final count = (tree['Count'] as PdfNumber?)?.integer;
    if (kids is! PdfArray || count != kids.items.length || count == 0) {
      throw const FormatException('Count');
    }
    for (final kid in kids.items) {
      if (kid is! PdfRef || kid.number >= size) {
        throw const FormatException('Kid');
      }
      final start = latin1.decode(readAt(offset(kid.number), 64));
      if (!start.startsWith(
        '${kid.number} 0 obj\n<< /Type /Page /Parent $_tree 0 R',
      )) {
        throw const FormatException('Page');
      }
    }
    return count!;
  } finally {
    file.closeSync();
  }
}
