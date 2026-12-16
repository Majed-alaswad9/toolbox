import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../domain/metadata.dart';
import '../domain/photo.dart';

/// Lists what [stripMetadata] would remove from the file at [path].
///
/// Both walk the same structure, so a scan never promises more or less than
/// the removal does. Synchronous: run it in an isolate.
Set<MetadataKind> scanMetadata(String path, PhotoFormat format) =>
    _walk(path, null, format);

/// Writes [target] without the metadata of [path]. Compressed picture data
/// is copied byte for byte, so nothing is decoded or re-encoded. Only an
/// orientation survives, where it decides how the picture is displayed.
/// Returns what was removed. Synchronous: run it in an isolate.
Set<MetadataKind> stripMetadata(
  String path,
  String target,
  PhotoFormat format,
) {
  if (File(target).existsSync()) throw PhotoFailure.process;
  return _walk(path, target, format);
}

/// Inline SVG is read whole. Larger drawings are rejected.
const svgByteLimit = 64 * 1024 * 1024;

Set<MetadataKind> _walk(String path, String? target, PhotoFormat format) {
  final input = File(path).openSync();
  RandomAccessFile? output;
  try {
    final source = _Source(input);
    if (target != null) {
      output = File(target).openSync(mode: FileMode.writeOnly);
    }
    final sink = _Sink(output);
    final found = <MetadataKind>{};
    switch (format) {
      case PhotoFormat.jpeg:
        _jpeg(source, sink, found);
      case PhotoFormat.png:
        _png(source, sink, found);
      case PhotoFormat.webp:
        _webp(source, sink, found);
      case PhotoFormat.gif:
        _gif(source, sink, found);
      case PhotoFormat.bmp:
        _bmp(source, sink, found);
      case PhotoFormat.tiff:
        _tiff(source, sink, found);
      case PhotoFormat.heif || PhotoFormat.avif:
        _isobmff(source, sink, found);
      case PhotoFormat.svg:
        _svg(source, sink, found);
    }
    sink.finish();
    return found;
  } on PhotoFailure {
    rethrow;
  } on FileSystemException {
    rethrow;
  } on Object {
    // Malformed structures surface as range or format errors.
    throw PhotoFailure.unsupported;
  } finally {
    input.closeSync();
    output?.closeSync();
  }
}

// ---------------------------------------------------------------- JPEG

const _jfif = [0x4a, 0x46, 0x49, 0x46, 0]; // JFIF\0
const _exifId = [0x45, 0x78, 0x69, 0x66, 0, 0]; // Exif\0\0
const _icc = 'ICC_PROFILE\x00';
const _adobe = 'Adobe';
const _xmpId = 'http://ns.adobe.com/xap/1.0/\x00';
const _xmpExtension = 'http://ns.adobe.com/xmp/extension/\x00';
const _photoshopId = 'Photoshop 3.0\x00';

typedef _Segment = ({int marker, int start, int end});

void _jpeg(_Source s, _Sink out, Set<MetadataKind> found) {
  if (s.u16(0) != 0xffd8) throw PhotoFailure.unsupported;
  // Read every segment before the first scan, because the orientation decides
  // what is written right after the start marker.
  final header = <_Segment>[];
  var pos = 2;
  late int scan;
  while (true) {
    final (marker, at) = _marker(s, pos);
    if (marker == 0xda || marker == 0xd9) {
      scan = at;
      break;
    }
    final end = _standalone(marker) ? at + 2 : at + 2 + _length(s, at);
    header.add((marker: marker, start: at, end: end));
    pos = end;
  }
  var orientation = 1;
  final kept = <_Segment>[];
  for (final segment in header) {
    if (_keepJpegSegment(s, segment)) {
      kept.add(segment);
      continue;
    }
    final exif = _jpegSegmentKinds(s, segment, found);
    if (exif != null && orientation == 1) orientation = exif;
  }
  out.add(const [0xff, 0xd8]);
  var index = 0;
  if (kept.isNotEmpty && _startsWith(s, kept.first, _jfif)) {
    out.copy(s, kept.first.start, kept.first.end - kept.first.start);
    index = 1;
  }
  if (orientation != 1) {
    final tiff = _orientationTiff(orientation);
    out
      ..add([0xff, 0xe1])
      ..u16(2 + _exifId.length + tiff.length)
      ..add(_exifId)
      ..add(tiff);
  }
  for (final segment in kept.skip(index)) {
    out.copy(s, segment.start, segment.end - segment.start);
  }

  // Scans, tables between progressive scans and the end marker.
  pos = scan;
  while (true) {
    if (pos >= s.length) {
      // A truncated file still gets a valid end marker.
      out.add(const [0xff, 0xd9]);
      return;
    }
    final (marker, at) = _marker(s, pos);
    if (marker == 0xd9) {
      out.add(const [0xff, 0xd9]);
      // Phones append depth maps and other pictures with their own EXIF.
      if (at + 2 < s.length) found.add(MetadataKind.other);
      return;
    }
    if (_standalone(marker)) {
      out.copy(s, at, 2);
      pos = at + 2;
      continue;
    }
    final end = at + 2 + _length(s, at);
    final segment = (marker: marker, start: at, end: end);
    if (marker == 0xda) {
      out.copy(s, at, end - at);
      final data = _entropyEnd(s, end);
      out.copy(s, end, data - end);
      pos = data;
      continue;
    }
    // Metadata after the first scan is rare but possible.
    if ((marker >= 0xe0 && marker <= 0xef) || marker == 0xfe) {
      _jpegSegmentKinds(s, segment, found);
    } else {
      out.copy(s, at, end - at);
    }
    pos = end;
  }
}

bool _standalone(int marker) =>
    marker == 0x01 || (marker >= 0xd0 && marker <= 0xd7);

int _length(_Source s, int at) {
  final length = s.u16(at + 2);
  if (length < 2) throw PhotoFailure.unsupported;
  return length;
}

/// Returns the marker and the offset of the 0xFF that introduces it.
(int, int) _marker(_Source s, int pos) {
  if (s.byte(pos) != 0xff) throw PhotoFailure.unsupported;
  var at = pos;
  // Fill bytes may precede a marker.
  while (s.byte(at + 1) == 0xff) {
    at++;
  }
  return (s.byte(at + 1), at);
}

/// The offset of the marker that ends entropy-coded data, or the file length.
int _entropyEnd(_Source s, int from) {
  for (var i = from; i + 1 < s.length; i++) {
    if (s.byte(i) != 0xff) continue;
    final next = s.byte(i + 1);
    if (next == 0 || (next >= 0xd0 && next <= 0xd7) || next == 0xff) continue;
    return i;
  }
  return s.length;
}

bool _startsWith(_Source s, _Segment segment, List<int> prefix) {
  final start = segment.start + 4;
  if (segment.end - start < prefix.length) return false;
  for (var i = 0; i < prefix.length; i++) {
    if (s.byte(start + i) != prefix[i]) return false;
  }
  return true;
}

bool _keepJpegSegment(_Source s, _Segment segment) => switch (segment.marker) {
  0xe0 => _startsWith(s, segment, _jfif),
  0xe2 => _startsWith(s, segment, _icc.codeUnits),
  0xee => _startsWith(s, segment, _adobe.codeUnits),
  >= 0xe1 && <= 0xef || 0xfe => false,
  _ => true,
};

/// Adds what a removed segment holds. Returns its EXIF orientation, if any.
int? _jpegSegmentKinds(_Source s, _Segment segment, Set<MetadataKind> found) {
  final data = s.bytes(segment.start + 4, segment.end - segment.start - 4);
  bool starts(List<int> prefix) =>
      data.length >= prefix.length &&
      Iterable.generate(prefix.length).every((i) => data[i] == prefix[i]);
  if (segment.marker == 0xe1 && starts(_exifId)) {
    final exif = _exif(_Memory(data), _exifId.length);
    found.addAll(exif.kinds);
    return exif.orientation;
  }
  if (segment.marker == 0xe1 &&
      (starts(_xmpId.codeUnits) || starts(_xmpExtension.codeUnits))) {
    found.addAll(_xmp(latin1.decode(data)));
    return null;
  }
  if (segment.marker == 0xed && starts(_photoshopId.codeUnits)) {
    found.addAll(_photoshop(data, _photoshopId.length));
    return null;
  }
  found.add(MetadataKind.other);
  return null;
}

/// A big-endian TIFF structure whose only entry is [orientation].
Uint8List _orientationTiff(int orientation) => Uint8List.fromList([
  0x4d, 0x4d, 0, 42, 0, 0, 0, 8, // header
  0, 1, // one entry
  0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0, // orientation, SHORT
  0, 0, 0, 0, // no further directory
]);

// ----------------------------------------------------------------- PNG

const _pngSignature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];

/// Chunks that affect how pixels look or animate. Unknown critical chunks
/// are kept too, because decoders need them.
const _pngKeep = {
  'IHDR', 'PLTE', 'IDAT', 'IEND', 'tRNS', 'cHRM', 'gAMA', 'iCCP', 'sBIT', //
  'sRGB', 'cICP', 'mDCV', 'cLLI', 'mDCv', 'cLLi', 'bKGD', 'hIST', 'pHYs',
  'sPLT', 'acTL', 'fcTL', 'fdAT',
};

void _png(_Source s, _Sink out, Set<MetadataKind> found) {
  for (var i = 0; i < _pngSignature.length; i++) {
    if (s.byte(i) != _pngSignature[i]) throw PhotoFailure.unsupported;
  }
  final chunks = <({String type, int start, int end})>[];
  var pos = 8;
  while (true) {
    final length = s.u32(pos);
    final type = latin1.decode(s.bytes(pos + 4, 4));
    final end = pos + 12 + length;
    if (end > s.length) throw PhotoFailure.unsupported;
    chunks.add((type: type, start: pos, end: end));
    pos = end;
    if (type == 'IEND') break;
  }
  if (pos < s.length) found.add(MetadataKind.other);
  var orientation = 1;
  final kept = [
    for (final chunk in chunks)
      if (_pngKeep.contains(chunk.type) || _critical(chunk.type)) chunk,
  ];
  for (final chunk in chunks) {
    if (kept.contains(chunk)) continue;
    final data = s.bytes(chunk.start + 8, chunk.end - chunk.start - 12);
    switch (chunk.type) {
      case 'eXIf':
        final exif = _exif(_Memory(data), 0);
        found.addAll(exif.kinds);
        if (orientation == 1) orientation = exif.orientation;
      case 'tIME':
        found.add(MetadataKind.date);
      case 'tEXt' || 'zTXt' || 'iTXt':
        found.addAll(_pngText(chunk.type, data));
      default:
        found.add(MetadataKind.other);
    }
  }
  if (kept.first.type != 'IHDR') throw PhotoFailure.unsupported;
  out.add(_pngSignature);
  for (final chunk in kept) {
    out.copy(s, chunk.start, chunk.end - chunk.start);
    if (chunk.type == 'IHDR' && orientation != 1) {
      // eXIf must precede the image data.
      final type = 'eXIf'.codeUnits;
      final tiff = _orientationTiff(orientation);
      out
        ..u32(tiff.length)
        ..add(type)
        ..add(tiff)
        ..u32(_crc32([...type, ...tiff]));
    }
  }
}

bool _critical(String type) {
  final first = type.codeUnitAt(0);
  return first >= 0x41 && first <= 0x5a;
}

Set<MetadataKind> _pngText(String type, Uint8List data) {
  final separator = data.indexOf(0);
  if (separator < 0) return {MetadataKind.other};
  final keyword = latin1.decode(data.sublist(0, separator));
  if (keyword == 'XML:com.adobe.xmp' && type == 'iTXt') {
    try {
      // Flag, method, language and translated keyword precede the text.
      final compressed = data[separator + 1] == 1;
      var at = separator + 3;
      at = data.indexOf(0, at) + 1;
      at = data.indexOf(0, at) + 1;
      final text = data.sublist(at);
      final xml = compressed ? zlib.decode(text) : text;
      return _xmp(utf8.decode(xml, allowMalformed: true));
    } on Object {
      return {MetadataKind.other};
    }
  }
  return {
    switch (keyword) {
      'Author' ||
      'Copyright' ||
      'Description' ||
      'Title' ||
      'Disclaimer' => MetadataKind.author,
      'Creation Time' => MetadataKind.date,
      'Software' => MetadataKind.software,
      'Source' => MetadataKind.device,
      _ => MetadataKind.other,
    },
  };
}

final _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = c & 1 != 0 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var crc = 0xffffffff;
  for (final byte in bytes) {
    crc = _crcTable[(crc ^ byte) & 0xff] ^ (crc >>> 8);
  }
  return crc ^ 0xffffffff;
}

// ---------------------------------------------------------------- WebP

const _webpKeep = {'VP8X', 'VP8 ', 'VP8L', 'ALPH', 'ANIM', 'ANMF', 'ICCP'};

void _webp(_Source s, _Sink out, Set<MetadataKind> found) {
  if (latin1.decode(s.bytes(0, 4)) != 'RIFF' ||
      latin1.decode(s.bytes(8, 4)) != 'WEBP') {
    throw PhotoFailure.unsupported;
  }
  final end = 8 + s.u32(4, little: true);
  if (end > s.length) throw PhotoFailure.unsupported;
  if (end < s.length) found.add(MetadataKind.other);
  final kept = <({String type, int start, int end})>[];
  var orientation = 1;
  var pos = 12;
  while (pos + 8 <= end) {
    final type = latin1.decode(s.bytes(pos, 4));
    final size = s.u32(pos + 4, little: true);
    final next = pos + 8 + size + (size & 1);
    if (pos + 8 + size > end) throw PhotoFailure.unsupported;
    if (_webpKeep.contains(type)) {
      kept.add((type: type, start: pos, end: min(next, end)));
    } else if (type == 'EXIF') {
      final data = s.bytes(pos + 8, size);
      // Some writers keep the JPEG prefix.
      final prefixed =
          data.length > 6 &&
          Iterable.generate(6).every((i) => data[i] == _exifId[i]);
      final exif = _exif(_Memory(data), prefixed ? 6 : 0);
      found.addAll(exif.kinds);
      if (orientation == 1) orientation = exif.orientation;
    } else if (type == 'XMP ') {
      found.addAll(_xmp(latin1.decode(s.bytes(pos + 8, size))));
    } else {
      found.add(MetadataKind.other);
    }
    pos = next;
  }
  if (kept.isEmpty) throw PhotoFailure.unsupported;
  final extended = kept.first.type == 'VP8X';
  // Only the extended format can carry EXIF.
  final tiff = extended && orientation != 1
      ? _orientationTiff(orientation)
      : null;
  out
    ..add('RIFF'.codeUnits)
    ..u32(0, little: true)
    ..add('WEBP'.codeUnits);
  for (final chunk in kept) {
    if (chunk.type == 'VP8X') {
      final header = s.bytes(chunk.start, chunk.end - chunk.start);
      // Clear the EXIF and XMP flags unless an orientation is kept.
      header[8] &= ~(0x04 | (tiff == null ? 0x08 : 0));
      out.add(header);
    } else {
      out.copy(s, chunk.start, chunk.end - chunk.start);
    }
  }
  if (tiff != null) {
    out
      ..add('EXIF'.codeUnits)
      ..u32(tiff.length, little: true)
      ..add(tiff);
  }
  out.patchU32(4, out.position - 8, little: true);
}

// ----------------------------------------------------------------- GIF

const _gifKeep = {'NETSCAPE2.0', 'ANIMEXTS1.0', 'ICCRGBG1012'};

void _gif(_Source s, _Sink out, Set<MetadataKind> found) {
  final signature = latin1.decode(s.bytes(0, 6));
  if (signature != 'GIF87a' && signature != 'GIF89a') {
    throw PhotoFailure.unsupported;
  }
  final flags = s.byte(10);
  final palette = flags & 0x80 != 0 ? 3 << ((flags & 7) + 1) : 0;
  var pos = 13 + palette;
  out.copy(s, 0, pos);
  while (true) {
    if (pos >= s.length) {
      out.add(const [0x3b]);
      return;
    }
    switch (s.byte(pos)) {
      case 0x2c:
        final local = s.byte(pos + 9);
        final table = local & 0x80 != 0 ? 3 << ((local & 7) + 1) : 0;
        // Descriptor, table and the LZW code size precede the data.
        final end = _subBlocks(s, pos + 10 + table + 1);
        out.copy(s, pos, end - pos);
        pos = end;
      case 0x21:
        final label = s.byte(pos + 1);
        final end = _subBlocks(s, pos + 2);
        if (label == 0xf9 || label == 0x01) {
          out.copy(s, pos, end - pos);
        } else if (label == 0xff && s.byte(pos + 2) == 11) {
          final id = latin1.decode(s.bytes(pos + 3, 11));
          if (_gifKeep.contains(id)) {
            out.copy(s, pos, end - pos);
          } else if (id == 'XMP DataXMP') {
            found.addAll(
              _xmp(latin1.decode(s.bytes(pos + 14, end - pos - 14))),
            );
          } else {
            found.add(MetadataKind.other);
          }
        } else {
          // Comments and unknown extensions.
          found.add(MetadataKind.other);
        }
        pos = end;
      case 0x3b:
        out.add(const [0x3b]);
        if (pos + 1 < s.length) found.add(MetadataKind.other);
        return;
      default:
        throw PhotoFailure.unsupported;
    }
  }
}

/// The offset after the terminator of the sub-blocks starting at [pos].
int _subBlocks(_Source s, int pos) {
  while (true) {
    final size = s.byte(pos);
    pos += 1 + size;
    if (size == 0) return pos;
  }
}

// ----------------------------------------------------------------- BMP

/// BMP has no metadata blocks. Data after the declared size is removed.
void _bmp(_Source s, _Sink out, Set<MetadataKind> found) {
  if (s.byte(0) != 0x42 || s.byte(1) != 0x4d) throw PhotoFailure.unsupported;
  final declared = s.u32(2, little: true);
  final pixels = s.u32(10, little: true);
  final end = declared > pixels && declared <= s.length ? declared : s.length;
  if (end < s.length) found.add(MetadataKind.other);
  out.copy(s, 0, end);
}

// ---------------------------------------------------------------- TIFF

/// Tags that describe the picture rather than its origin.
const _tiffKeep = {
  254, 255, 256, 257, 258, 259, 262, 263, 266, 273, 274, 277, 278, 279, //
  280, 281, 282, 283, 284, 286, 287, 290, 291, 292, 293, 296, 297, 301,
  317, 318, 319, 320, 321, 322, 323, 324, 325, 332, 334, 338, 339, 340,
  341, 347, 529, 530, 531, 532, 34675,
};

const _typeSizes = [0, 1, 1, 2, 4, 8, 1, 1, 2, 4, 8, 4, 8, 4];

typedef _Entry = ({int tag, int type, int count, int at});

void _tiff(_Source s, _Sink out, Set<MetadataKind> found) {
  final tiff = _Tiff(s, 0);
  final little = tiff.little;
  final directories = <int>[];
  for (
    var ifd = tiff.u32(4);
    ifd != 0 && !directories.contains(ifd);
    ifd = tiff.u32(ifd + 2 + 12 * tiff.u16(ifd))
  ) {
    if (directories.length == 4096) throw PhotoFailure.unsupported;
    directories.add(ifd);
  }
  if (directories.isEmpty) throw PhotoFailure.unsupported;
  out
    ..add(s.bytes(0, 4))
    ..u32(0, little: little);
  var link = 4;
  for (final ifd in directories) {
    final entries = [
      for (var i = 0; i < tiff.u16(ifd); i++)
        (
          tag: tiff.u16(ifd + 2 + 12 * i),
          type: tiff.u16(ifd + 4 + 12 * i),
          count: tiff.u32(ifd + 6 + 12 * i),
          at: ifd + 10 + 12 * i,
        ),
    ];
    final kept = <_Entry>[];
    for (final entry in entries) {
      if (_tiffKeep.contains(entry.tag)) {
        if (entry.type == 0 || entry.type >= _typeSizes.length) {
          throw PhotoFailure.unsupported;
        }
        kept.add(entry);
      } else {
        found.addAll(tiff.removed(entry, exif: false));
      }
    }
    int? value(int tag) {
      for (final entry in kept) {
        if (entry.tag == tag) return tiff.values(entry).first;
      }
      return null;
    }

    // Old-style JPEG keeps its tables in tags this format does not copy.
    if (value(259) == 6) throw PhotoFailure.unsupported;
    final tiled = kept.any((entry) => entry.tag == 324);
    final (offsetTag, countTag) = tiled ? (324, 325) : (273, 279);
    final offsets = kept.where((entry) => entry.tag == offsetTag).firstOrNull;
    final counts = kept.where((entry) => entry.tag == countTag).firstOrNull;
    if (offsets == null || counts == null) throw PhotoFailure.unsupported;
    final from = tiff.values(offsets);
    final lengths = tiff.values(counts);
    if (from.length != lengths.length) throw PhotoFailure.unsupported;

    // Picture data first, then values that do not fit in an entry.
    final moved = <int>[];
    for (var i = 0; i < from.length; i++) {
      if (from[i] + lengths[i] > s.length) throw PhotoFailure.unsupported;
      out.align();
      moved.add(out.position);
      out.copy(s, from[i], lengths[i]);
    }
    final inline = <int, List<int>>{};
    for (final entry in kept) {
      final List<int> raw;
      if (entry.tag == offsetTag) {
        final bytes = ByteData(moved.length * 4);
        for (var i = 0; i < moved.length; i++) {
          bytes.setUint32(i * 4, moved[i], little ? Endian.little : Endian.big);
        }
        raw = bytes.buffer.asUint8List();
      } else {
        final size = _typeSizes[entry.type] * entry.count;
        raw = size <= 4
            ? s.bytes(entry.at, 4)
            : s.bytes(tiff.u32(entry.at), size);
      }
      if (raw.length <= 4) {
        inline[entry.tag] = [...raw, ...List.filled(4 - raw.length, 0)];
      } else {
        out.align();
        final at = out.position;
        out.add(raw);
        final pointer = ByteData(4)
          ..setUint32(0, at, little ? Endian.little : Endian.big);
        inline[entry.tag] = pointer.buffer.asUint8List();
      }
    }
    out.align();
    final position = out.position;
    out.patchU32(link, position, little: little);
    out.u16(kept.length, little: little);
    for (final entry in kept) {
      out
        ..u16(entry.tag, little: little)
        ..u16(entry.tag == offsetTag ? 4 : entry.type, little: little)
        ..u32(entry.count, little: little)
        ..add(inline[entry.tag]!);
    }
    link = out.position;
    out.u32(0, little: little);
  }
}

// ------------------------------------------------------- HEIC and AVIF

const _emptyXmp = '<x:xmpmeta xmlns:x="adobe:ns:meta/"/>';

/// Overwrites EXIF and XMP items in place with empty equivalents of the
/// same length. Item locations stay valid and picture data is untouched.
/// Orientation lives in separate properties in this format.
void _isobmff(_Source s, _Sink out, Set<MetadataKind> found) {
  ({int start, int end})? meta;
  for (final box in _boxes(s, 0, s.length)) {
    if (box.type == 'meta') meta = (start: box.body + 4, end: box.end);
    // Image sequences keep further metadata in their tracks.
    if (box.type == 'moov') throw PhotoFailure.unsupported;
  }
  if (meta != null) {
    final items = <int, bool>{}; // Item ID to whether it is EXIF.
    final locations = <int, List<({int start, int length})>>{};
    var idat = -1;
    final children = _boxes(s, meta.start, meta.end);
    for (final box in children) {
      if (box.type == 'idat') idat = box.body;
    }
    for (final box in children) {
      if (box.type == 'iinf') _itemInfo(s, box, items);
    }
    for (final box in children) {
      if (box.type == 'iloc') _itemLocations(s, box, items, idat, locations);
    }
    for (final MapEntry(key: id, value: exif) in items.entries) {
      final extents = locations[id];
      if (extents == null) continue;
      final payload = BytesBuilder(copy: false);
      for (final extent in extents) {
        payload.add(s.bytes(extent.start, extent.length));
      }
      final data = payload.takeBytes();
      final replacement = Uint8List(data.length);
      if (exif) {
        if (data.length >= 8) {
          final offset = ByteData.sublistView(data).getUint32(0);
          found.addAll(_exif(_Memory(data), 4 + offset).kinds);
        }
        final empty = [0, 0, 0, 0, ..._orientationTiff(1).sublist(0, 8), 0, 0];
        if (replacement.length >= empty.length + 4) {
          replacement.setAll(0, empty);
        }
      } else {
        found.addAll(_xmp(utf8.decode(data, allowMalformed: true)));
        replacement.fillRange(0, replacement.length, 0x20);
        if (replacement.length >= _emptyXmp.length) {
          replacement.setAll(0, _emptyXmp.codeUnits);
        }
      }
      var at = 0;
      for (final extent in extents) {
        out.later(extent.start, replacement.sublist(at, at + extent.length));
        at += extent.length;
      }
    }
  }
  out.copy(s, 0, s.length);
}

typedef _Box = ({String type, int body, int end});

List<_Box> _boxes(_Source s, int start, int end) {
  final boxes = <_Box>[];
  var pos = start;
  while (pos + 8 <= end) {
    var size = s.u32(pos);
    final type = latin1.decode(s.bytes(pos + 4, 4));
    var header = 8;
    if (size == 1) {
      size = s.u32(pos + 8) * 0x100000000 + s.u32(pos + 12);
      header = 16;
    } else if (size == 0) {
      size = end - pos;
    }
    if (size < header || pos + size > end) throw PhotoFailure.unsupported;
    boxes.add((type: type, body: pos + header, end: pos + size));
    pos += size;
  }
  return boxes;
}

/// Collects EXIF items and XMP documents.
void _itemInfo(_Source s, _Box box, Map<int, bool> items) {
  final version = s.byte(box.body);
  var pos = box.body + 4 + (version == 0 ? 2 : 4);
  for (final entry in _boxes(s, pos, box.end)) {
    if (entry.type != 'infe') continue;
    final entryVersion = s.byte(entry.body);
    pos = entry.body + 4;
    if (entryVersion < 2) continue; // Legacy entries describe file items.
    final id = entryVersion == 2 ? s.u16(pos) : s.u32(pos);
    pos += (entryVersion == 2 ? 2 : 4) + 2;
    final type = latin1.decode(s.bytes(pos, 4));
    pos += 4;
    if (type == 'Exif') {
      items[id] = true;
    } else if (type == 'mime') {
      pos = _string(s, pos, entry.end).$2; // name
      final contentType = _string(s, pos, entry.end).$1;
      if (contentType.contains('xmp') || contentType.contains('rdf+xml')) {
        items[id] = false;
      }
    }
  }
}

(String, int) _string(_Source s, int pos, int end) {
  final start = pos;
  while (pos < end && s.byte(pos) != 0) {
    pos++;
  }
  return (
    utf8.decode(s.bytes(start, pos - start), allowMalformed: true),
    pos + 1,
  );
}

void _itemLocations(
  _Source s,
  _Box box,
  Map<int, bool> wanted,
  int idat,
  Map<int, List<({int start, int length})>> locations,
) {
  final version = s.byte(box.body);
  if (version > 2) throw PhotoFailure.unsupported;
  var pos = box.body + 4;
  final sizes = s.byte(pos), more = s.byte(pos + 1);
  final offsetSize = sizes >> 4, lengthSize = sizes & 15;
  final baseSize = more >> 4, indexSize = version > 0 ? more & 15 : 0;
  pos += 2;
  int read(int size) {
    final value = switch (size) {
      0 => 0,
      4 => s.u32(pos),
      8 => s.u32(pos) * 0x100000000 + s.u32(pos + 4),
      2 => s.u16(pos),
      _ => throw PhotoFailure.unsupported,
    };
    pos += size;
    return value;
  }

  final count = read(version < 2 ? 2 : 4);
  for (var i = 0; i < count; i++) {
    final id = read(version < 2 ? 2 : 4);
    final method = version > 0 ? read(2) & 15 : 0;
    final reference = read(2);
    final base = read(baseSize);
    final extents = <({int start, int length})>[];
    final extentCount = read(2);
    for (var e = 0; e < extentCount; e++) {
      read(indexSize);
      final offset = read(offsetSize);
      final length = read(lengthSize);
      extents.add((start: base + offset, length: length));
    }
    if (!wanted.containsKey(id)) continue;
    if (reference != 0 || method > 1 || (method == 1 && idat < 0)) {
      throw PhotoFailure.unsupported;
    }
    final origin = method == 1 ? idat : 0;
    final placed = [
      for (final extent in extents)
        (start: origin + extent.start, length: extent.length),
    ];
    if (placed.any(
      (extent) => extent.length == 0 || extent.start + extent.length > s.length,
    )) {
      throw PhotoFailure.unsupported;
    }
    locations[id] = placed;
  }
}

// ----------------------------------------------------------------- SVG

/// Elements that hold metadata or editor state, never drawing.
bool _metadataElement(String name) =>
    name == 'metadata' ||
    name.endsWith(':metadata') ||
    name == 'x:xmpmeta' ||
    name == 'sodipodi:namedview' ||
    name == 'i:pgf';

/// Editor attributes can hold file paths and layer names.
bool _editorAttribute(String name) =>
    name.startsWith('inkscape:') || name.startsWith('sodipodi:');

void _svg(_Source s, _Sink out, Set<MetadataKind> found) {
  if (s.length > svgByteLimit) throw PhotoFailure.tooLarge;
  final text = utf8.decode(s.bytes(0, s.length));
  final result = StringBuffer();
  var i = 0, skipped = 0, skipStart = 0;
  String? skippedName;
  int close(String token, int from) {
    final end = text.indexOf(token, from);
    if (end < 0) throw PhotoFailure.unsupported;
    return end + token.length;
  }

  while (i < text.length) {
    final lt = text.indexOf('<', i);
    if (lt < 0) {
      if (skipped > 0) throw PhotoFailure.unsupported;
      result.write(text.substring(i));
      break;
    }
    if (skipped == 0) result.write(text.substring(i, lt));
    if (text.startsWith('<!--', lt)) {
      i = close('-->', lt + 4);
      if (skipped == 0) found.add(MetadataKind.other);
      continue;
    }
    if (text.startsWith('<![CDATA[', lt) || text.startsWith('<?', lt)) {
      i = close(text[lt + 1] == '?' ? '?>' : ']]>', lt + 2);
      if (skipped == 0) result.write(text.substring(lt, i));
      continue;
    }
    if (text.startsWith('<!', lt)) {
      i = _declarationEnd(text, lt);
      if (skipped == 0) result.write(text.substring(lt, i));
      continue;
    }
    if (text.startsWith('</', lt)) {
      i = close('>', lt);
      if (skipped == 0) {
        result.write(text.substring(lt, i));
      } else if (--skipped == 0) {
        final content = text.substring(skipStart, lt);
        found.addAll(
          skippedName!.contains('namedview') || skippedName == 'i:pgf'
              ? {MetadataKind.software}
              : _xmp(content),
        );
      }
      continue;
    }
    final tag = _startTag(text, lt);
    i = tag.end;
    if (skipped > 0) {
      if (!tag.closed) skipped++;
      continue;
    }
    if (_metadataElement(tag.name)) {
      if (tag.closed) {
        if (tag.name.contains('namedview')) found.add(MetadataKind.software);
      } else {
        skipped = 1;
        skipStart = i;
        skippedName = tag.name;
      }
      continue;
    }
    final attributes = tag.attributes.where(
      (attribute) => !_editorAttribute(attribute.name),
    );
    if (attributes.length == tag.attributes.length) {
      result.write(text.substring(lt, i));
    } else {
      found.add(MetadataKind.software);
      result
        ..write('<${tag.name}')
        ..writeAll(attributes.map((attribute) => ' ${attribute.raw}'))
        ..write(tag.closed ? '/>' : '>');
    }
  }
  if (skipped > 0) throw PhotoFailure.unsupported;
  out.add(utf8.encode(result.toString()));
}

/// Skips a declaration, including a document type's internal subset.
int _declarationEnd(String text, int start) {
  var depth = 0;
  String? quote;
  for (var i = start + 2; i < text.length; i++) {
    final char = text[i];
    if (quote != null) {
      if (char == quote) quote = null;
    } else if (char == '"' || char == "'") {
      quote = char;
    } else if (char == '[') {
      depth++;
    } else if (char == ']') {
      depth--;
    } else if (char == '>' && depth <= 0) {
      return i + 1;
    }
  }
  throw PhotoFailure.unsupported;
}

typedef _Attribute = ({String name, String raw});

({String name, List<_Attribute> attributes, bool closed, int end}) _startTag(
  String text,
  int start,
) {
  bool space(int i) => ' \t\r\n'.contains(text[i]);
  var i = start + 1;
  while (i < text.length && !space(i) && text[i] != '>' && text[i] != '/') {
    i++;
  }
  final name = text.substring(start + 1, i);
  if (name.isEmpty) throw PhotoFailure.unsupported;
  final attributes = <_Attribute>[];
  while (true) {
    while (i < text.length && space(i)) {
      i++;
    }
    if (i >= text.length) throw PhotoFailure.unsupported;
    if (text[i] == '>') {
      return (name: name, attributes: attributes, closed: false, end: i + 1);
    }
    if (text.startsWith('/>', i)) {
      return (name: name, attributes: attributes, closed: true, end: i + 2);
    }
    final from = i;
    while (i < text.length && !space(i) && !'=/>'.contains(text[i])) {
      i++;
    }
    final attribute = text.substring(from, i);
    while (i < text.length && space(i)) {
      i++;
    }
    if (i >= text.length || text[i] != '=') throw PhotoFailure.unsupported;
    i++;
    while (i < text.length && space(i)) {
      i++;
    }
    final quote = text[i];
    if (quote != '"' && quote != "'") throw PhotoFailure.unsupported;
    final end = text.indexOf(quote, i + 1);
    if (end < 0) throw PhotoFailure.unsupported;
    i = end + 1;
    attributes.add((name: attribute, raw: text.substring(from, i)));
  }
}

// ------------------------------------------------- Shared metadata readers

/// Classifies one EXIF or TIFF structure starting at [base] in [data].
({Set<MetadataKind> kinds, int orientation}) _exif(_Bytes data, int base) {
  try {
    final tiff = _Tiff(data, base);
    final kinds = <MetadataKind>{};
    var orientation = 1;
    final first = tiff.u32(4);
    final count = tiff.u16(first);
    for (var i = 0; i < count; i++) {
      final at = first + 2 + 12 * i;
      final entry = (
        tag: tiff.u16(at),
        type: tiff.u16(at + 2),
        count: tiff.u32(at + 4),
        at: base + at + 8,
      );
      if (entry.tag == 274) {
        final value = tiff.u16(at + 8);
        if (value >= 1 && value <= 8) orientation = value;
      } else if (!_structural.contains(entry.tag)) {
        kinds.addAll(tiff.removed(entry, exif: false));
      }
    }
    // A second directory holds a thumbnail of the original picture.
    final next = tiff.u32(first + 2 + 12 * count);
    if (next != 0 && tiff.u16(next) > 0) kinds.add(MetadataKind.other);
    return (kinds: kinds, orientation: orientation);
  } on Object {
    // Damaged EXIF is still removed.
    return (kinds: {MetadataKind.other}, orientation: 1);
  }
}

/// Describe the stored picture rather than its origin.
const _structural = {
  254, 255, 256, 257, 258, 259, 262, 273, 274, 277, 278, 279, 282, 283, //
  284, 296, 513, 514, 529, 530, 531, 532, 36864, 40960, 37121, 40961,
  40962, 40963, 40965,
};

const _dateTags = {306, 36867, 36868, 36880, 36881, 36882, 37520, 37521, 37522};
const _authorTags = {
  269, 270, 285, 315, 33432, 37510, 40091, 40092, 40093, 40094, 40095, //
  42016, 42032,
};
const _softwareTags = {11, 305, 316};
const _locationTags = {33550, 33922, 34264, 34735, 34736, 34737};

/// Reads a TIFF structure that starts at [base], in either byte order.
final class _Tiff {
  _Tiff(this.data, this.base)
    : little = switch (data.u16(base)) {
        0x4949 => true,
        0x4d4d => false,
        _ => throw PhotoFailure.unsupported,
      } {
    if (u16(2) != 42) throw PhotoFailure.unsupported;
  }
  final _Bytes data;
  final int base;
  final bool little;

  int u16(int offset) => data.u16(base + offset, little: little);
  int u32(int offset) => data.u32(base + offset, little: little);

  /// Numeric values of an entry whose value starts at absolute [entry.at].
  List<int> values(_Entry entry) {
    final size = _typeSizes[entry.type];
    if (size != 2 && size != 4) throw PhotoFailure.unsupported;
    final at = size * entry.count <= 4
        ? entry.at
        : base + data.u32(entry.at, little: little);
    return [
      for (var i = 0; i < entry.count; i++)
        size == 2
            ? data.u16(at + i * 2, little: little)
            : data.u32(at + i * 4, little: little),
    ];
  }

  /// What a removed entry reveals. [exif] entries describe capture.
  Set<MetadataKind> removed(_Entry entry, {required bool exif}) {
    final tag = entry.tag;
    if (tag == 34853) return {MetadataKind.location};
    if (tag == 34665) return _directory(data.u32(entry.at, little: little));
    if (tag == 700) {
      final at = entry.count <= 4
          ? entry.at
          : base + data.u32(entry.at, little: little);
      return _xmp(latin1.decode(data.bytes(at, entry.count)));
    }
    if (_dateTags.contains(tag)) return {MetadataKind.date};
    if (_authorTags.contains(tag)) return {MetadataKind.author};
    if (_softwareTags.contains(tag)) return {MetadataKind.software};
    if (_locationTags.contains(tag)) return {MetadataKind.location};
    if (tag == 271 || tag == 272) return {MetadataKind.device};
    if (exif && !_structural.contains(tag)) return {MetadataKind.device};
    return _structural.contains(tag) ? {} : {MetadataKind.other};
  }

  /// The EXIF directory, relative to [base].
  Set<MetadataKind> _directory(int offset) {
    final kinds = <MetadataKind>{};
    try {
      for (var i = 0; i < u16(offset); i++) {
        final at = offset + 2 + 12 * i;
        final entry = (
          tag: u16(at),
          type: u16(at + 2),
          count: u32(at + 4),
          at: base + at + 8,
        );
        if (entry.tag == 34665) continue; // Never loop back.
        kinds.addAll(removed(entry, exif: true));
      }
    } on Object {
      kinds.add(MetadataKind.other);
    }
    return kinds;
  }
}

Set<MetadataKind> _xmp(String text) {
  final content = text
      .replaceAll(RegExp(r'<\?xpacket[^>]*\?>'), '')
      .replaceAll(_emptyXmp, '');
  if (content.trim().isEmpty) return {};
  bool has(List<String> keys) => keys.any(text.contains);
  return {
    if (has(const [
      'GPSLatitude', 'GPSLongitude', 'GPSAltitude', 'LocationShown', //
      'LocationCreated', 'photoshop:City', 'photoshop:Country',
      'photoshop:State', 'Iptc4xmpCore:Location', 'Iptc4xmpCore:CountryCode',
    ]))
      MetadataKind.location,
    if (has(const [
      'tiff:Make', 'tiff:Model', 'exifEX:BodySerialNumber', 'exifEX:Lens', //
      'aux:SerialNumber', 'aux:Lens', 'exif:FNumber', 'exif:ExposureTime',
    ]))
      MetadataKind.device,
    if (has(const [
      'CreateDate', 'DateCreated', 'DateTimeOriginal', 'ModifyDate', //
      'MetadataDate', 'DateTimeDigitized',
    ]))
      MetadataKind.date,
    if (has(const [
      'dc:creator', 'dc:rights', 'dc:description', 'dc:title', //
      'dc:subject', 'photoshop:Credit', 'photoshop:AuthorsPosition',
      'CreatorContactInfo', 'xmpRights:', 'cc:license', 'cc:Agent',
    ]))
      MetadataKind.author,
    if (has(const [
      'CreatorTool', 'softwareAgent', 'xmpMM:History', 'photoshop:History', //
    ]))
      MetadataKind.software,
  }.ifEmpty(MetadataKind.other);
}

/// Photoshop resource blocks, which carry IPTC records.
Set<MetadataKind> _photoshop(Uint8List data, int start) {
  final kinds = <MetadataKind>{};
  final bytes = _Memory(data);
  var pos = start;
  try {
    while (pos + 12 <= data.length &&
        latin1.decode(data.sublist(pos, pos + 4)) == '8BIM') {
      final id = bytes.u16(pos + 4);
      final name = data[pos + 6];
      final header = pos + 6 + ((name + 2) & ~1);
      final size = bytes.u32(header);
      final body = header + 4;
      if (body + size > data.length) break;
      if (id == 0x0404) kinds.addAll(_iptc(data, body, body + size));
      if (id == 0x0424) {
        kinds.addAll(_xmp(latin1.decode(data.sublist(body, body + size))));
      }
      pos = body + size + (size & 1);
    }
  } on Object {
    kinds.add(MetadataKind.other);
  }
  return kinds.ifEmpty(MetadataKind.other);
}

Set<MetadataKind> _iptc(Uint8List data, int start, int end) {
  final kinds = <MetadataKind>{};
  final bytes = _Memory(data);
  var pos = start;
  while (pos + 5 <= end && data[pos] == 0x1c) {
    final record = data[pos + 1], dataset = data[pos + 2];
    var length = bytes.u16(pos + 3);
    var header = 5;
    if (length & 0x8000 != 0) {
      final size = length & 0x7fff;
      length = 0;
      for (var i = 0; i < size; i++) {
        length = length * 256 + data[pos + 5 + i];
      }
      header += size;
    }
    if (record == 2 && dataset != 0) {
      kinds.add(switch (dataset) {
        26 || 27 || 90 || 92 || 95 || 100 || 101 => MetadataKind.location,
        30 || 35 || 55 || 60 || 62 || 63 => MetadataKind.date,
        65 || 70 => MetadataKind.software,
        5 ||
        25 ||
        40 ||
        80 ||
        85 ||
        105 ||
        110 ||
        115 ||
        116 ||
        118 ||
        120 ||
        122 => MetadataKind.author,
        _ => MetadataKind.other,
      });
    } else if (record != 2) {
      kinds.add(MetadataKind.other);
    }
    pos += header + length;
  }
  return kinds;
}

extension on Set<MetadataKind> {
  Set<MetadataKind> ifEmpty(MetadataKind fallback) =>
      isEmpty ? {fallback} : this;
}

// ---------------------------------------------------------------- Bytes

abstract interface class _Bytes {
  int get length;
  int byte(int offset);
  Uint8List bytes(int offset, int count);
}

extension on _Bytes {
  int u16(int offset, {bool little = false}) => little
      ? byte(offset) | byte(offset + 1) << 8
      : byte(offset) << 8 | byte(offset + 1);

  int u32(int offset, {bool little = false}) => little
      ? u16(offset, little: true) | u16(offset + 2, little: true) << 16
      : u16(offset) << 16 | u16(offset + 2);
}

final class _Memory implements _Bytes {
  _Memory(this._data);
  final Uint8List _data;
  @override
  int get length => _data.length;
  @override
  int byte(int offset) => _data[offset];
  @override
  Uint8List bytes(int offset, int count) {
    if (offset < 0 || count < 0 || offset + count > length) {
      throw PhotoFailure.unsupported;
    }
    return Uint8List.sublistView(_data, offset, offset + count);
  }
}

/// Reads a file through a window, so large files are never loaded whole.
final class _Source implements _Bytes {
  _Source(this._file) : length = _file.lengthSync();
  final RandomAccessFile _file;
  @override
  final int length;
  Uint8List _window = Uint8List(0);
  int _start = 0;
  static const _windowSize = 1 << 16;

  @override
  int byte(int offset) {
    if (offset < _start || offset >= _start + _window.length) {
      if (offset < 0 || offset >= length) throw PhotoFailure.unsupported;
      _file.setPositionSync(offset);
      _window = _file.readSync(min(_windowSize, length - offset));
      _start = offset;
    }
    return _window[offset - _start];
  }

  @override
  Uint8List bytes(int offset, int count) {
    if (offset < 0 || count < 0 || offset + count > length) {
      throw PhotoFailure.unsupported;
    }
    _file.setPositionSync(offset);
    final bytes = _file.readSync(count);
    if (bytes.length != count) throw PhotoFailure.unsupported;
    return bytes;
  }
}

/// Buffers writes. Without a file it only counts bytes, for scanning.
final class _Sink {
  _Sink(this._file);
  final RandomAccessFile? _file;
  final _buffer = BytesBuilder(copy: false);
  final _patches = <(int, List<int>)>[];
  int _flushed = 0;
  static const _chunk = 1 << 20;

  int get position => _flushed + _buffer.length;

  void add(List<int> bytes) {
    if (_file == null) {
      _flushed += bytes.length;
      return;
    }
    _buffer.add(bytes);
    if (_buffer.length >= _chunk) flush();
  }

  void u16(int value, {bool little = false}) => add(
    little
        ? [value & 0xff, value >> 8 & 0xff]
        : [value >> 8 & 0xff, value & 0xff],
  );

  void u32(int value, {bool little = false}) {
    final bytes = ByteData(4)
      ..setUint32(0, value, little ? Endian.little : Endian.big);
    add(bytes.buffer.asUint8List());
  }

  /// Word alignment for TIFF values and data.
  void align() {
    if (position.isOdd) add(const [0]);
  }

  void copy(_Source source, int offset, int count) {
    if (_file == null) {
      if (offset + count > source.length) throw PhotoFailure.unsupported;
      _flushed += count;
      return;
    }
    for (var done = 0; done < count; done += _chunk) {
      add(source.bytes(offset + done, min(_chunk, count - done)));
    }
  }

  void patchU32(int at, int value, {bool little = false}) {
    final bytes = ByteData(4)
      ..setUint32(0, value, little ? Endian.little : Endian.big);
    later(at, bytes.buffer.asUint8List());
  }

  /// Overwrites bytes at [at] once everything has been written.
  void later(int at, List<int> bytes) => _patches.add((at, bytes));

  void flush() {
    if (_file == null || _buffer.isEmpty) return;
    final bytes = _buffer.takeBytes();
    _file.writeFromSync(bytes);
    _flushed += bytes.length;
  }

  /// Writes what is buffered, then the patches.
  void finish() {
    flush();
    final file = _file;
    if (file == null) return;
    for (final (at, bytes) in _patches) {
      if (at + bytes.length > _flushed) throw PhotoFailure.process;
      file
        ..setPositionSync(at)
        ..writeFromSync(bytes);
    }
    _patches.clear();
  }
}
