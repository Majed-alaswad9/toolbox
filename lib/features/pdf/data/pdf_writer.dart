import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../domain/pdf.dart';

typedef JpegInfo = ({int width, int height, int components});

/// Reads a JPEG's frame header without loading its pixels. Only baseline and
/// progressive 8-bit files are accepted, which every PDF reader can show.
Future<JpegInfo> readJpegInfo(File file) async {
  final input = await file.open();
  try {
    Future<Uint8List> read(int count) async {
      final bytes = await input.read(count);
      if (bytes.length != count) throw const FormatException('Truncated');
      return bytes;
    }

    final start = await read(2);
    if (start[0] != 0xff || start[1] != 0xd8) {
      throw const FormatException('Not a JPEG');
    }
    while (true) {
      if ((await read(1))[0] != 0xff) throw const FormatException('Marker');
      var marker = 0xff;
      while (marker == 0xff) {
        marker = (await read(1))[0];
      }
      // Markers without a length.
      if (marker == 0x01 || (marker >= 0xd0 && marker <= 0xd8)) continue;
      if (marker == 0xd9 || marker == 0xda) {
        throw const FormatException('No frame header');
      }
      final size = await read(2);
      final length = size[0] << 8 | size[1];
      if (length < 2) throw const FormatException('Segment');
      if (marker >= 0xc0 && marker <= 0xcf) {
        // C4, C8 and CC are tables, not frames. Other frames use lossless or
        // arithmetic coding, which PDF readers do not reliably support.
        if (marker == 0xc4 || marker == 0xc8 || marker == 0xcc) {
          await input.setPosition(await input.position() + length - 2);
          continue;
        }
        if (marker > 0xc2 || length < 8) {
          throw const FormatException('Unsupported coding');
        }
        final frame = await read(6);
        if (frame[0] != 8) throw const FormatException('Precision');
        final info = (
          height: frame[1] << 8 | frame[2],
          width: frame[3] << 8 | frame[4],
          components: frame[5],
        );
        if (info.width == 0 || info.height == 0) {
          throw const FormatException('Size');
        }
        return info;
      }
      await input.setPosition(await input.position() + length - 2);
    }
  } finally {
    await input.close();
  }
}

/// Writes a PDF one page at a time, so only one photo is ever held in memory.
/// Each page shows one JPEG, embedded as it is.
class PdfWriter {
  PdfWriter._(this._file);
  final RandomAccessFile _file;
  final _offsets = <int, int>{};
  final _pages = <int>[];
  var _position = 0;
  var _next = 3;

  static const _catalog = 1, _tree = 2;

  static Future<PdfWriter> create(File target) async {
    final writer = PdfWriter._(await target.open(mode: FileMode.writeOnly));
    try {
      // Bytes above 127 on the second line mark the file as binary.
      await writer._bytes([
        ...ascii.encode('%PDF-1.4\n%'),
        0xe2,
        0xe3,
        0xcf,
        0xd3,
        0x0a,
      ]);
    } catch (_) {
      await writer.close();
      rethrow;
    }
    return writer;
  }

  int get pages => _pages.length;

  Future<void> addJpegPage(
    File jpeg,
    JpegInfo info,
    PdfPlacement placement,
  ) async {
    final space = switch (info.components) {
      1 => '/DeviceGray',
      3 => '/DeviceRGB',
      _ => throw const FormatException('Color space'),
    };
    final length = await jpeg.length();
    final image = _next++, content = _next++, page = _next++;
    await _begin(image);
    await _text(
      '<< /Type /XObject /Subtype /Image /Width ${info.width} '
      '/Height ${info.height} /ColorSpace $space /BitsPerComponent 8 '
      '/Filter /DCTDecode /Length $length >>\nstream\n',
    );
    var copied = 0;
    await for (final chunk in jpeg.openRead()) {
      await _bytes(chunk);
      copied += chunk.length;
    }
    if (copied != length) throw const FormatException('Image changed');
    await _text('\nendstream\nendobj\n');

    final PdfPlacement(page: size, :x, :y, :width, :height) = placement;
    final drawing =
        'q\n${_number(width)} 0 0 ${_number(height)} '
        '${_number(x)} ${_number(y)} cm\n/Im0 Do\nQ\n';
    await _begin(content);
    await _text(
      '<< /Length ${drawing.length} >>\nstream\n${drawing}endstream\nendobj\n',
    );
    await _begin(page);
    await _text(
      '<< /Type /Page /Parent $_tree 0 R '
      '/MediaBox [0 0 ${_number(size.width)} ${_number(size.height)}] '
      '/Resources << /XObject << /Im0 $image 0 R >> >> '
      '/Contents $content 0 R >>\nendobj\n',
    );
    _pages.add(page);
  }

  /// Writes the page tree and cross-reference table. Returns the file length.
  Future<int> finish() async {
    if (_pages.isEmpty) throw StateError('A PDF needs at least one page');
    await _begin(_tree);
    await _text(
      '<< /Type /Pages /Kids [${_pages.map((page) => '$page 0 R').join(' ')}] '
      '/Count ${_pages.length} >>\nendobj\n',
    );
    await _begin(_catalog);
    await _text('<< /Type /Catalog /Pages $_tree 0 R >>\nendobj\n');
    final xref = _position;
    final table = StringBuffer('xref\n0 $_next\n0000000000 65535 f \n');
    for (var object = 1; object < _next; object++) {
      table.write(
        '${_offsets[object]!.toString().padLeft(10, '0')} 00000 n \n',
      );
    }
    table.write(
      'trailer\n<< /Size $_next /Root $_catalog 0 R >>\n'
      'startxref\n$xref\n%%EOF\n',
    );
    await _text(table.toString());
    return _position;
  }

  Future<void> close() => _file.close();

  Future<void> _begin(int object) async {
    _offsets[object] = _position;
    await _text('$object 0 obj\n');
  }

  Future<void> _text(String text) => _bytes(ascii.encode(text));

  Future<void> _bytes(List<int> bytes) async {
    await _file.writeFrom(bytes);
    _position += bytes.length;
  }

  /// Two decimals at most, without an exponent.
  static String _number(double value) {
    var text = value.toStringAsFixed(2);
    if (text.contains('.')) {
      text = text.replaceFirst(RegExp(r'\.?0+$'), '');
    }
    return text == '-0' ? '0' : text;
  }
}

/// Follows the cross-reference table of a PDF from [PdfWriter] and returns
/// its page count. Throws [FormatException] when any object is out of place.
Future<int> checkPdf(File file) async {
  final input = await file.open();
  try {
    final length = await input.length();
    Future<String> readAt(int offset, int count) async {
      await input.setPosition(offset);
      return latin1.decode(await input.read(count));
    }

    if (!(await readAt(0, 8)).startsWith('%PDF-1.')) {
      throw const FormatException('Header');
    }
    final tail = await readAt(length < 64 ? 0 : length - 64, 64);
    final end = RegExp(r'startxref\n(\d+)\n%%EOF\n$').firstMatch(tail);
    if (end == null) throw const FormatException('Trailer');
    final xref = int.parse(end[1]!);
    if (xref >= length) throw const FormatException('Cross-reference');
    final head = RegExp(r'^xref\n0 (\d+)\n').firstMatch(await readAt(xref, 32));
    if (head == null) throw const FormatException('Cross-reference');
    final count = int.parse(head[1]!);
    final entries = await readAt(xref + head[0]!.length, count * 20);
    if (entries.length != count * 20) throw const FormatException('Entries');

    Future<String> object(int number) async {
      final entry = entries.substring(number * 20, number * 20 + 20);
      if (!entry.endsWith(' 00000 n \n')) throw const FormatException('Entry');
      final offset = int.parse(entry.substring(0, 10));
      if (offset >= xref) throw const FormatException('Offset');
      final text = await readAt(offset, 32);
      if (!text.startsWith('$number 0 obj\n')) {
        throw const FormatException('Object');
      }
      return text;
    }

    for (var number = 1; number < count; number++) {
      await object(number);
    }
    final trailer = await readAt(
      xref + head[0]!.length + count * 20,
      length - xref,
    );
    final root = RegExp(r'/Root (\d+) 0 R').firstMatch(trailer);
    if (root == null) throw const FormatException('Root');
    final catalog = await _whole(readAt, entries, int.parse(root[1]!));
    final pages = RegExp(r'/Pages (\d+) 0 R').firstMatch(catalog);
    if (pages == null) throw const FormatException('Catalog');
    final tree = await _whole(readAt, entries, int.parse(pages[1]!));
    final kids = RegExp(r'/Kids \[([\d R]*)\]').firstMatch(tree);
    final total = RegExp(r'/Count (\d+)').firstMatch(tree);
    if (kids == null || total == null) throw const FormatException('Pages');
    final references = RegExp(r'(\d+) 0 R').allMatches(kids[1]!).toList();
    final pageCount = int.parse(total[1]!);
    if (references.length != pageCount || pageCount == 0) {
      throw const FormatException('Count');
    }
    for (final reference in references) {
      final page = await _whole(readAt, entries, int.parse(reference[1]!));
      if (!page.contains('/Type /Page ')) throw const FormatException('Page');
    }
    return pageCount;
  } finally {
    await input.close();
  }
}

/// A dictionary object, which this writer keeps short.
Future<String> _whole(
  Future<String> Function(int offset, int count) readAt,
  String entries,
  int number,
) async {
  if ((number + 1) * 20 > entries.length) throw const FormatException('Ref');
  final offset = int.parse(entries.substring(number * 20, number * 20 + 10));
  final text = await readAt(offset, 4096);
  final end = text.indexOf('endobj');
  if (!text.startsWith('$number 0 obj\n') || end < 0) {
    throw const FormatException('Dictionary');
  }
  return text.substring(0, end);
}
