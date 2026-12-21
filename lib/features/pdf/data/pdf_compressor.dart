import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../domain/pdf_compress.dart';
import 'pdf_merger.dart' show writePdfValue;
import 'pdf_reader.dart';
import 'pdf_rewriter.dart';

/// A picture is reduced only when it is this much sharper than the level.
const _resampleMargin = 1.25;

/// A new picture replaces the old one only when it saves a tenth or more,
/// so a JPEG is not encoded again for a few bytes.
const _imageGain = 0.9;

/// Larger pictures stay as they are, which bounds memory.
const _imagePixelLimit = 36 * 1000 * 1000;

/// Smaller lossless pictures are not worth turning into JPEG.
const _flateImageMinimum = 16 * 1024;

const _formDepth = 12;

/// Content operators read before the rest of the file's pictures are left
/// at their size. Bounds the time spent on files with huge drawings.
const _scanBudget = 5 * 1000 * 1000;

final _deflate = ZLibEncoder(level: 9);

/// Measures what the PDF at [path] is made of. Runs synchronously, so call
/// it from another isolate. Throws [PdfStructureError].
PdfContent analyzePdf(String path) {
  final bytes = File(path).readAsBytesSync();
  final document = PdfDocument.read(bytes);
  final pages = document.pages();
  if (pages.isEmpty) throw PdfStructureError.empty;
  final graph = _Graph.walk(document);
  final known = (_Scan(document, graph)..pages(pages)).known;
  int size(int number) => switch (document.object(number)) {
    PdfStream(:final data) => data.length,
    _ => 0,
  };
  final drawn = graph.images.difference(graph.masks);
  final sharp = PdfCompressLevel.balanced.dpi! * _resampleMargin;
  return PdfContent(
    pages: pages.length,
    bytes: bytes.length,
    imageBytes: graph.images.fold(0, (sum, number) => sum + size(number)),
    fontBytes: graph.fontFiles.fold(0, (sum, number) => sum + size(number)),
    images: drawn.length,
    sharpImages: drawn.where((number) => (known[number] ?? 0) > sharp).length,
    signed: isSignedPdf(document),
  );
}

/// Writes a copy of the PDF at [source] to [output] and returns its page
/// count. Only objects the document still uses are kept, packed into
/// compressed object streams. Streams are deflated again when that is
/// smaller, identical streams are stored once, and page thumbnails and
/// private editor data are dropped. A lossy [level] also saves pictures as
/// JPEG, reduced to the level's DPI where they are drawn. The copy is read
/// back and its pages compared before returning. Runs synchronously, so call
/// it from another isolate. [progress] gets the share of streams handled.
int compressPdf(
  String source,
  String output,
  PdfCompressLevel level,
  void Function(double fraction) progress,
) {
  final bytes = File(source).readAsBytesSync();
  final document = PdfDocument.read(bytes);
  final pages = document.pages();
  if (pages.isEmpty) throw PdfStructureError.empty;
  final graph = _Graph.walk(document);
  final known = level.lossy
      ? (_Scan(document, graph)..pages(pages)).known
      : const <int, double>{};

  final streams = <int, PdfStream>{};
  var total = 1;
  for (final number in graph.order) {
    if (document.object(number) case PdfStream(:final data)) {
      total += data.length;
    }
  }
  var done = 0;
  var reported = 0.0;
  for (final number in graph.order) {
    final value = document.object(number);
    if (value is! PdfStream) continue;
    streams[number] = _compressStream(
      document,
      graph,
      number,
      value,
      level,
      known[number],
    );
    done += value.data.length;
    if (done / total - reported >= .01) {
      reported = done / total;
      progress(reported);
    }
  }

  final alias = _duplicates(streams);
  final numbers = <int, int>{};
  var next = 1;
  for (final number in graph.order) {
    if (!alias.containsKey(number)) numbers[number] = next++;
  }
  PdfValue copy(PdfValue value) => switch (value) {
    PdfRef(:final number) => switch (numbers[alias[number] ?? number]) {
      final mapped? => PdfRef(mapped),
      null => PdfKeyword.nullValue,
    },
    PdfArray(:final items) => PdfArray([for (final item in items) copy(item)]),
    final PdfDict dict => PdfDict({
      for (final MapEntry(:key, :value) in dict.entries.entries)
        if (_kept(dict, key))
          if (copy(value) case final copied
              when copied is! PdfKeyword || copied.word != 'null')
            key: copied,
    }),
    _ => value,
  };

  writePackedPdf(
    File(output),
    version: pdfVersion(bytes),
    objects: [
      for (final number in graph.order)
        if (numbers.containsKey(number))
          switch (streams[number]) {
            final stream? => PdfStream(
              copy(withoutLength(stream.dict)) as PdfDict,
              stream.data,
            ),
            null => copy(document.object(number)!),
          },
    ],
    root: numbers[document.catalog]!,
    info: switch (document.trailer['Info']) {
      final PdfRef info => numbers[info.number],
      _ => null,
    },
    id: pdfId(document),
  );
  _check(output, document, pages);
  return pages.length;
}

/// Everything the catalog and document information reach, in the order
/// found, with what each object is for.
final class _Graph {
  _Graph._();
  final order = <int>[];
  final images = <int>{};

  /// Pictures that shape other pictures. They stay lossless.
  final masks = <int>{};
  final fontFiles = <int>{};

  /// The XObject resource dictionaries that name each object.
  final holders = <int, List<PdfDict>>{};

  factory _Graph.walk(PdfDocument document) {
    final graph = _Graph._();
    final seen = <int>{};
    void reach(PdfValue? value) {
      if (value is PdfRef &&
          !seen.contains(value.number) &&
          document.object(value.number) != null) {
        seen.add(value.number);
        graph.order.add(value.number);
      }
    }

    void visit(PdfValue value) {
      switch (value) {
        case PdfRef():
          reach(value);
        case PdfArray(:final items):
          items.forEach(visit);
        case final PdfDict dict:
          for (final MapEntry(:key, :value) in dict.entries.entries) {
            if (!_kept(dict, key)) continue;
            if (key.startsWith('FontFile') && value is PdfRef) {
              graph.fontFiles.add(value.number);
            }
            if (key == 'XObject') {
              if (document.resolve(value) case final PdfDict resources) {
                for (final named in resources.entries.values) {
                  if (named is PdfRef) {
                    graph.holders
                        .putIfAbsent(named.number, () => [])
                        .add(resources);
                  }
                }
              }
            }
            visit(value);
          }
        case PdfStream(:final dict):
          visit(withoutLength(dict));
        default:
      }
    }

    reach(document.trailer['Root']);
    reach(document.trailer['Info']);
    for (var i = 0; i < graph.order.length; i++) {
      final number = graph.order[i];
      final value = document.object(number)!;
      if (value is PdfStream && value.dict.name('Subtype') == 'Image') {
        graph.images.add(number);
        for (final key in const ['SMask', 'Mask']) {
          if (value.dict[key] case final PdfRef mask) {
            graph.masks.add(mask.number);
          }
        }
      }
      visit(value);
    }
    return graph;
  }
}

/// Page thumbnails and private editor data are left out of the copy.
bool _kept(PdfDict dict, String key) =>
    key != 'PieceInfo' && (key != 'Thumb' || dict.name('Type') != 'Page');

typedef _Matrix = (double, double, double, double, double, double);
const _Matrix _identity = (1, 0, 0, 1, 0, 0);

/// [m] applied before [n], as `cm` concatenates a matrix.
_Matrix _times(_Matrix m, _Matrix n) => (
  m.$1 * n.$1 + m.$2 * n.$3,
  m.$1 * n.$2 + m.$2 * n.$4,
  m.$3 * n.$1 + m.$4 * n.$3,
  m.$3 * n.$2 + m.$4 * n.$4,
  m.$5 * n.$1 + m.$6 * n.$3 + n.$5,
  m.$5 * n.$2 + m.$6 * n.$4 + n.$6,
);

/// Finds the size each picture is drawn at by following the pages' content
/// and the forms they draw.
final class _Scan {
  _Scan(this.document, this.graph);
  final PdfDocument document;
  final _Graph graph;

  /// The lowest DPI each picture is drawn at.
  final _dpi = <int, double>{};
  final _scanned = Set<PdfDict>.identity();
  final _failed = Set<PdfDict>.identity();
  var _budget = _scanBudget;

  /// The DPI of pictures whose every use was read. A picture that is also
  /// named somewhere this scan does not follow, such as a pattern, an
  /// annotation or a page that could not be read, is left out.
  Map<int, double> get known => {
    for (final MapEntry(:key, :value) in _dpi.entries)
      if ((graph.holders[key] ?? const []).every(
        (holder) => _scanned.contains(holder) && !_failed.contains(holder),
      ))
        key: value,
  };

  void pages(List<PdfPageNode> pages) {
    for (final page in pages) {
      final resources = _dict(page.dict['Resources']);
      final unit = _number(document.resolve(page.dict['UserUnit'])) ?? 1;
      final Uint8List data;
      try {
        data = _contents(page.dict['Contents']);
      } on FormatException {
        _fail(resources);
        continue;
      }
      _run(data, resources, (unit, 0, 0, unit, 0, 0), 0, <int>{});
    }
  }

  Uint8List _contents(PdfValue? contents) {
    final parts = switch (document.resolve(contents)) {
      final PdfStream stream => [stream],
      PdfArray(:final items) => [
        for (final item in items)
          if (document.resolve(item) case final PdfStream stream) stream,
      ],
      _ => const <PdfStream>[],
    };
    final out = BytesBuilder(copy: false);
    for (final part in parts) {
      out
        ..add(decodeStream(part, document))
        ..addByte(10);
    }
    return out.takeBytes();
  }

  PdfDict? _dict(PdfValue? value) => switch (document.resolve(value)) {
    final PdfDict dict => dict,
    _ => null,
  };

  void _fail(PdfDict? resources) {
    if (_dict(resources?['XObject']) case final xobjects?) {
      _failed.add(xobjects);
    }
  }

  void _run(
    Uint8List data,
    PdfDict? resources,
    _Matrix start,
    int depth,
    Set<int> forms,
  ) {
    final xobjects = _dict(resources?['XObject']);
    try {
      final parser = PdfParser(data);
      var ctm = start;
      final saved = <_Matrix>[];
      final operands = <PdfValue>[];
      while (true) {
        parser.skipSpace();
        if (parser.atEnd) break;
        if (--_budget < 0) throw const FormatException('Too long');
        if (_operandStart(data[parser.position])) {
          operands.add(parser.value());
          continue;
        }
        final word = _word(parser);
        switch (word) {
          case 'true' || 'false' || 'null':
            operands.add(PdfKeyword(word));
            continue;
          case 'q':
            saved.add(ctm);
          case 'Q':
            if (saved.isNotEmpty) ctm = saved.removeLast();
          case 'cm':
            if (_matrix(operands) case final matrix?) {
              ctm = _times(matrix, ctm);
            }
          case 'Do':
            if (operands.lastOrNull case final PdfName name) {
              _draw(xobjects?[name.value], ctm, resources, depth, forms);
            }
          case 'BI':
            _skipInlineImage(parser);
        }
        operands.clear();
      }
      if (xobjects != null) _scanned.add(xobjects);
    } on FormatException {
      if (xobjects != null) _failed.add(xobjects);
    } on RangeError {
      if (xobjects != null) _failed.add(xobjects);
    }
  }

  void _draw(
    PdfValue? reference,
    _Matrix ctm,
    PdfDict? resources,
    int depth,
    Set<int> forms,
  ) {
    if (reference is! PdfRef) return;
    final target = document.resolve(reference);
    if (target is! PdfStream) return;
    switch (target.dict.name('Subtype')) {
      case 'Image':
        final width = document.integer(target.dict['Width']);
        final height = document.integer(target.dict['Height']);
        final across = sqrt(ctm.$1 * ctm.$1 + ctm.$2 * ctm.$2);
        final down = sqrt(ctm.$3 * ctm.$3 + ctm.$4 * ctm.$4);
        if (width == null || height == null || across < .01 || down < .01) {
          return;
        }
        final dpi = min(width * 72 / across, height * 72 / down);
        _dpi.update(
          reference.number,
          (lowest) => min(lowest, dpi),
          ifAbsent: () => dpi,
        );
      case 'Form':
        if (depth >= _formDepth || !forms.add(reference.number)) return;
        final own = _dict(target.dict['Resources']);
        try {
          final Uint8List data;
          try {
            data = decodeStream(target, document);
          } on FormatException {
            _fail(own);
            return;
          }
          final matrix = switch (document.resolve(target.dict['Matrix'])) {
            PdfArray(:final items) => _matrix([
              for (final item in items) document.resolve(item) ?? item,
            ]),
            _ => null,
          };
          // A form without resources uses its page's.
          _run(
            data,
            own ?? resources,
            _times(matrix ?? _identity, ctm),
            depth + 1,
            forms,
          );
        } finally {
          forms.remove(reference.number);
        }
    }
  }

  /// Skips `BI … ID <data> EI`, whose data is binary.
  static void _skipInlineImage(PdfParser parser) {
    while (true) {
      parser.skipSpace();
      if (parser.atEnd) throw const FormatException('Inline image');
      if (_operandStart(parser.bytes[parser.position])) {
        parser.value();
      } else if (_word(parser) == 'ID') {
        break;
      }
    }
    final bytes = parser.bytes;
    for (var i = parser.position + 1; i + 2 <= bytes.length; i++) {
      if (bytes[i] == 0x45 &&
          bytes[i + 1] == 0x49 &&
          _isSpace(bytes[i - 1]) &&
          (i + 2 == bytes.length || _isSpace(bytes[i + 2]))) {
        parser.position = i + 2;
        return;
      }
    }
    throw const FormatException('Inline image end');
  }
}

_Matrix? _matrix(List<PdfValue> operands) {
  if (operands.length < 6) return null;
  final values = [
    for (final value in operands.sublist(operands.length - 6)) _number(value),
  ];
  if (values.any((value) => value == null || !value.isFinite)) return null;
  return (
    values[0]!,
    values[1]!,
    values[2]!,
    values[3]!,
    values[4]!,
    values[5]!,
  );
}

double? _number(PdfValue? value) =>
    value is PdfNumber ? double.tryParse(value.text) : null;

bool _isSpace(int c) =>
    c == 0 || c == 9 || c == 10 || c == 12 || c == 13 || c == 32;

bool _isDelimiter(int c) => '()<>[]{}/%'.codeUnits.contains(c);

bool _operandStart(int c) =>
    c == 0x2f ||
    c == 0x28 ||
    c == 0x3c ||
    c == 0x5b ||
    c == 0x2b ||
    c == 0x2d ||
    c == 0x2e ||
    (c >= 0x30 && c <= 0x39);

/// An operator, such as `cm` or `'`.
String _word(PdfParser parser) {
  final bytes = parser.bytes;
  final start = parser.position;
  while (parser.position < bytes.length &&
      !_isSpace(bytes[parser.position]) &&
      !_isDelimiter(bytes[parser.position])) {
    parser.position++;
  }
  if (parser.position == start) throw const FormatException('Operator');
  return latin1.decode(Uint8List.sublistView(bytes, start, parser.position));
}

PdfStream _compressStream(
  PdfDocument document,
  _Graph graph,
  int number,
  PdfStream stream,
  PdfCompressLevel level,
  double? dpi,
) {
  // Metadata stays readable by tools that do not understand PDF.
  if (stream.dict.name('Type') == 'Metadata') return stream;
  if (level.lossy &&
      graph.images.contains(number) &&
      !graph.masks.contains(number)) {
    try {
      if (_reduceImage(document, stream, level, dpi) case final reduced?) {
        return reduced;
      }
    } catch (error) {
      // A picture the codecs cannot read is kept as it is.
      if (error is OutOfMemoryError) rethrow;
    }
  }
  return _packed(document, stream);
}

List<String>? _filters(PdfDocument document, PdfValue? value) =>
    switch (document.resolve(value)) {
      null => const [],
      PdfName(:final value) => [value],
      PdfArray(:final items) => [
        for (final item in items)
          if (document.resolve(item) case PdfName(:final value)) value else '?',
      ],
      _ => null,
    };

bool _isFlate(List<String>? filters) =>
    filters != null &&
    filters.length == 1 &&
    (filters.single == 'FlateDecode' || filters.single == 'Fl');

/// Deflates a stream at the highest level when that is smaller.
PdfStream _packed(PdfDocument document, PdfStream stream) {
  final filters = _filters(document, stream.dict['Filter']);
  final Uint8List plain;
  if (filters != null && filters.isEmpty) {
    plain = stream.data;
  } else if (_isFlate(filters) && stream.dict['DecodeParms'] == null) {
    try {
      plain = decodeStream(stream, document);
    } on FormatException {
      return stream;
    }
  } else {
    return stream;
  }
  final packed = _deflate.convert(plain);
  if (packed.length >= stream.data.length) return stream;
  return PdfStream(
    PdfDict({
      for (final MapEntry(:key, :value) in stream.dict.entries.entries)
        if (key != 'Filter' && key != 'DecodeParms' && key != 'Length')
          key: value,
      'Filter': const PdfName('FlateDecode'),
    }),
    Uint8List.fromList(packed),
  );
}

/// A JPEG of the picture at the level's quality, reduced to the level's DPI
/// when [dpi] is known, or null when it cannot be read or saves too little.
PdfStream? _reduceImage(
  PdfDocument document,
  PdfStream stream,
  PdfCompressLevel level,
  double? dpi,
) {
  final dict = stream.dict;
  int? integer(String key) => document.integer(dict[key]);
  if (document.resolve(dict['ImageMask']) case PdfKeyword(word: 'true')) {
    return null;
  }
  // Decode arrays and color-key masks refer to exact sample values.
  if (integer('BitsPerComponent') != 8 ||
      dict['Decode'] != null ||
      document.resolve(dict['Mask']) is PdfArray) {
    return null;
  }
  final width = integer('Width'), height = integer('Height');
  if (width == null ||
      height == null ||
      width < 1 ||
      height < 1 ||
      width * height > _imagePixelLimit) {
    return null;
  }
  final components = _components(document, dict['ColorSpace']);
  if (components == null) return null;
  final filters = _filters(document, dict['Filter']);
  img.Image picture;
  if (filters != null &&
      filters.length == 1 &&
      (filters.single == 'DCTDecode' || filters.single == 'DCT')) {
    if (dict['DecodeParms'] != null) return null;
    final jpeg = plainJpeg(stream.data, components);
    if (jpeg == null) return null;
    final decoded = img.decodeJpg(jpeg);
    if (decoded == null || decoded.width != width || decoded.height != height) {
      return null;
    }
    picture = decoded;
  } else if (_isFlate(filters)) {
    if (stream.data.length < _flateImageMinimum) return null;
    final raw = decodeStream(stream, document);
    final pixels = width * height;
    if (raw.length < pixels * components) return null;
    // Drawings, charts and screenshots stay lossless.
    if (!_photographic(raw, pixels, components)) return null;
    final rgb = components == 3
        ? Uint8List.sublistView(raw, 0, pixels * 3)
        : Uint8List(pixels * 3);
    if (components == 1) {
      for (var i = 0; i < pixels; i++) {
        rgb[i * 3] = rgb[i * 3 + 1] = rgb[i * 3 + 2] = raw[i];
      }
    }
    picture = img.Image.fromBytes(
      width: width,
      height: height,
      bytes: rgb.buffer,
      bytesOffset: rgb.offsetInBytes,
      numChannels: 3,
    );
  } else {
    return null;
  }
  // A mask with a matte color must keep the picture's dimensions.
  final matte = switch (document.resolve(dict['SMask'])) {
    PdfStream(:final dict) => dict['Matte'] != null,
    _ => false,
  };
  var (newWidth, newHeight) = (width, height);
  final target = level.dpi!;
  if (dpi != null && !matte && dpi > target * _resampleMargin) {
    final factor = target / dpi;
    newWidth = max(1, (width * factor).round());
    newHeight = max(1, (height * factor).round());
    picture = img.copyResize(
      picture,
      width: newWidth,
      height: newHeight,
      interpolation: img.Interpolation.average,
    );
  }
  // PDF readers ignore both, and the encoder would copy them.
  picture
    ..exif = img.ExifData()
    ..iccProfile = null;
  final encoded = img.encodeJpg(
    picture,
    quality: level.jpeg!,
    chroma: img.JpegChroma.yuv420,
  );
  if (encoded.length > stream.data.length * _imageGain) return null;
  const replaced = {
    'Filter',
    'DecodeParms',
    'Length',
    'Width',
    'Height',
    'BitsPerComponent',
    'DL',
  };
  return PdfStream(
    PdfDict({
      for (final MapEntry(:key, :value) in dict.entries.entries)
        if (!replaced.contains(key) && (components == 3 || key != 'ColorSpace'))
          key: value,
      'Width': PdfNumber.integer(newWidth),
      'Height': PdfNumber.integer(newHeight),
      'BitsPerComponent': PdfNumber.integer(8),
      // The encoder always writes color. Gray stays gray.
      if (components == 1) 'ColorSpace': const PdfName('DeviceRGB'),
      'Filter': const PdfName('DCTDecode'),
    }),
    encoded,
  );
}

/// Components of a gray or RGB color space, or null for any other.
int? _components(PdfDocument document, PdfValue? value) =>
    switch (document.resolve(value)) {
      PdfName(value: 'DeviceRGB' || 'RGB') => 3,
      PdfName(value: 'DeviceGray' || 'G') => 1,
      PdfArray(:final items) when items.isNotEmpty => switch (document.resolve(
        items.first,
      )) {
        PdfName(value: 'CalRGB') => 3,
        PdfName(value: 'CalGray') => 1,
        PdfName(value: 'ICCBased') when items.length > 1 => switch (document
            .resolve(items[1])) {
          PdfStream(:final dict) => switch (document.integer(dict['N'])) {
            1 => 1,
            3 => 3,
            _ => null,
          },
          _ => null,
        },
        _ => null,
      },
      _ => null,
    };

/// [jpeg] without EXIF segments, whose orientation PDF readers ignore but
/// decoders apply. Null unless it is an 8-bit Huffman-coded JPEG with
/// [components] components.
Uint8List? plainJpeg(Uint8List jpeg, int components) {
  if (jpeg.length < 4 || jpeg[0] != 0xff || jpeg[1] != 0xd8) return null;
  final out = BytesBuilder(copy: false)..add(const [0xff, 0xd8]);
  var at = 2;
  var frame = false;
  while (at + 4 <= jpeg.length) {
    if (jpeg[at] != 0xff) return null;
    final marker = jpeg[at + 1];
    if (marker == 0xff) {
      at++;
      continue;
    }
    if (marker == 0x01 || (marker >= 0xd0 && marker <= 0xd7)) {
      out.add(Uint8List.sublistView(jpeg, at, at + 2));
      at += 2;
      continue;
    }
    final length = (jpeg[at + 2] << 8) | jpeg[at + 3];
    final end = at + 2 + length;
    if (length < 2 || end > jpeg.length) return null;
    if (marker >= 0xc0 &&
        marker <= 0xcf &&
        marker != 0xc4 &&
        marker != 0xc8 &&
        marker != 0xcc) {
      // Baseline, extended or progressive Huffman only.
      if (marker > 0xc2 || length < 8) return null;
      if (jpeg[at + 4] != 8 || jpeg[at + 9] != components) return null;
      frame = true;
    }
    if (marker == 0xda) {
      if (!frame) return null;
      out.add(Uint8List.sublistView(jpeg, at));
      return out.takeBytes();
    }
    if (marker != 0xe1) out.add(Uint8List.sublistView(jpeg, at, end));
    at = end;
  }
  return null;
}

/// Whether the samples look like a photo rather than flat drawing, judged
/// by how many different colors a spread of pixels has.
bool _photographic(Uint8List raw, int pixels, int components) {
  final samples = min(4096, pixels);
  final step = pixels / samples;
  final colors = <int>{};
  for (var i = 0; i < samples; i++) {
    final at = (i * step).floor() * components;
    colors.add(
      components == 3
          ? raw[at] << 16 | raw[at + 1] << 8 | raw[at + 2]
          : raw[at],
    );
  }
  return colors.length > (components == 3 ? 1024 : 64);
}

/// Maps each stream that repeats an earlier one to that one. Dictionaries
/// are compared after earlier repeats are mapped, so a picture whose color
/// space repeats another's can match too.
Map<int, int> _duplicates(Map<int, PdfStream> streams) {
  final alias = <int, int>{};
  PdfValue mapped(PdfValue value) => switch (value) {
    PdfRef(:final number) => PdfRef(alias[number] ?? number),
    PdfArray(:final items) => PdfArray([
      for (final item in items) mapped(item),
    ]),
    PdfDict(:final entries) => PdfDict({
      for (final MapEntry(:key, :value) in entries.entries) key: mapped(value),
    }),
    _ => value,
  };
  for (var pass = 0; pass < 2; pass++) {
    final groups = <String, List<int>>{};
    for (final MapEntry(key: number, value: stream) in streams.entries) {
      if (alias.containsKey(number)) continue;
      final key = BytesBuilder(copy: false);
      writePdfValue(mapped(withoutLength(stream.dict)), key.add);
      final group = groups.putIfAbsent(
        '${stream.data.length} ${latin1.decode(key.takeBytes())}',
        () => [],
      );
      final match = group.where(
        (other) => _same(streams[other]!.data, stream.data),
      );
      if (match.isEmpty) {
        group.add(number);
      } else {
        alias[number] = match.first;
      }
    }
  }
  return alias;
}

bool _same(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Reads the copy back strictly: every object must resolve and every page
/// keep its size, crop and rotation.
void _check(String path, PdfDocument original, List<PdfPageNode> pages) {
  final written = readWrittenPdf(path);
  final copied = written.pages();
  if (copied.length != pages.length) throw const FormatException('Pages');
  for (final (index, page) in pages.indexed) {
    for (final key in const ['MediaBox', 'CropBox', 'Rotate']) {
      final before = pdfNumbers(original, page.dict[key]);
      final after = pdfNumbers(written, copied[index].dict[key]);
      if (before.length != after.length) throw const FormatException('Page');
      for (var i = 0; i < before.length; i++) {
        if (before[i] != after[i]) throw const FormatException('Page');
      }
    }
  }
}
