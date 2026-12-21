import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'pdf_merger.dart' show writePdfValue;
import 'pdf_reader.dart';
import 'pdf_security.dart';

/// Shared by the tools that write a whole PDF again: Compress PDF, Reorder
/// PDF, Extract pages and Protect PDF.

const _objectsPerStream = 200;
final _deflate = ZLibEncoder(level: 9);

/// Writes a new PDF to [file] whose object `i + 1` is `objects[i]`. Streams
/// are written with their data unchanged and a fresh Length. Every other
/// object is packed into compressed object streams, with a cross-reference
/// stream at the end. With [encryption], every string and stream is
/// encrypted, object streams as a whole, and the cross-reference stream
/// carries the Encrypt dictionary. [progress] follows the stream data
/// written. Never overwrites.
void writePackedPdf(
  File file, {
  required String version,
  required List<PdfValue> objects,
  required int root,
  int? info,
  PdfArray? id,
  PdfEncryption? encryption,
  void Function(double fraction)? progress,
}) {
  final writer = _Writer(file, version, encryption);
  try {
    var next = objects.length + 1;
    final packed = <(int, PdfValue)>[];
    var total = 0, written = 0;
    for (final value in objects) {
      if (value is PdfStream) total += value.data.length;
    }
    var reported = 0.0;
    for (final (index, value) in objects.indexed) {
      if (value case PdfStream(:final dict, :final data)) {
        writer.stream(index + 1, withoutLength(dict), data);
        written += data.length;
        if (progress != null && total > 0) {
          final fraction = written / total;
          if (fraction - reported >= .01) {
            reported = fraction;
            progress(fraction);
          }
        }
      } else {
        packed.add((index + 1, value));
      }
    }
    final compressed = <int, (int, int)>{};
    for (var start = 0; start < packed.length; start += _objectsPerStream) {
      final chunk = packed.sublist(
        start,
        min(start + _objectsPerStream, packed.length),
      );
      final container = next++;
      final header = StringBuffer();
      final body = BytesBuilder(copy: false);
      for (final (index, (id, value)) in chunk.indexed) {
        compressed[id] = (container, index);
        header.write('$id ${body.length} ');
        writePdfValue(value, body.add);
        body.addByte(10);
      }
      final head = latin1.encode('$header\n');
      writer.stream(
        container,
        PdfDict({
          'Type': const PdfName('ObjStm'),
          'N': PdfNumber.integer(chunk.length),
          'First': PdfNumber.integer(head.length),
          'Filter': const PdfName('FlateDecode'),
        }),
        Uint8List.fromList(_deflate.convert([...head, ...body.takeBytes()])),
      );
    }
    // Like most writers, keep the Encrypt dictionary in an object of its
    // own, outside object streams and never encrypted.
    int? encrypt;
    if (encryption != null) {
      writer.plain(encrypt = next++, encryption.dictionary);
    }
    // The cross-reference stream takes the last number.
    writer.finish(
      next + 1,
      compressed,
      root: root,
      info: info,
      id: id,
      encrypt: encrypt,
    );
    progress?.call(1);
  } finally {
    writer.close();
  }
}

/// Copies everything the catalog [catalog] and the document information
/// reach, numbered from 1 in the order they are reached, with stream data
/// unchanged. [overrides] replace objects, a null dropping the object and
/// turning references to it into null. [alias] sends references to another
/// object. [progress] follows the objects copied.
({List<PdfValue> objects, int root, int? info}) copyPdfObjects(
  PdfDocument document,
  int catalog, {
  Map<int, PdfValue?> overrides = const {},
  Map<int, int> alias = const {},
  required void Function(double fraction) progress,
}) {
  final numbers = <int, int>{};
  final order = <int>[];
  PdfValue? lookup(int number) => overrides.containsKey(number)
      ? overrides[number]
      : number > 0
      ? document.object(number)
      : null;
  PdfValue reference(int number) {
    final target = alias[number] ?? number;
    if (numbers[target] case final id?) return PdfRef(id);
    if (lookup(target) == null) return PdfKeyword.nullValue;
    order.add(target);
    return PdfRef(numbers[target] = order.length);
  }

  PdfValue copy(PdfValue value) => switch (value) {
    PdfRef(:final number) => reference(number),
    PdfArray(:final items) => PdfArray([for (final item in items) copy(item)]),
    final PdfDict dict => PdfDict({
      for (final MapEntry(:key, :value) in dict.entries.entries)
        if (copy(value) case final copied
            when copied is! PdfKeyword || copied.word != 'null')
          key: copied,
    }),
    _ => value,
  };

  final root = reference(catalog) as PdfRef;
  final info = switch (document.trailer['Info']) {
    final PdfRef info => switch (reference(info.number)) {
      final PdfRef copied => copied.number,
      _ => null,
    },
    _ => null,
  };
  final objects = <PdfValue>[];
  final estimate = document.objectNumbers.length + 1;
  var reported = 0.0;
  for (var index = 0; index < order.length; index++) {
    final value = lookup(order[index])!;
    objects.add(switch (value) {
      PdfStream(:final dict, :final data) => PdfStream(
        copy(withoutLength(dict)) as PdfDict,
        data,
      ),
      _ => copy(value),
    });
    final fraction =
        (index + 1) / (order.length > estimate ? order.length : estimate);
    if (fraction - reported >= .01) {
      reported = fraction;
      progress(fraction);
    }
  }

  // Dropped objects were part of the estimate.
  if (reported < 1) progress(1);
  return (objects: objects, root: root.number, info: info);
}

/// The file's PDF version, at least 1.5 for object streams.
String pdfVersion(Uint8List bytes) {
  final head = latin1.decode(
    Uint8List.sublistView(bytes, 0, min(1024, bytes.length)),
  );
  final match = RegExp(r'%PDF-([12])\.(\d)').firstMatch(head);
  if (match == null) return '1.5';
  final major = int.parse(match[1]!), minor = int.parse(match[2]!);
  return major > 1 || minor >= 5 ? '$major.$minor' : '1.5';
}

/// Whether the document carries a digital signature, which any rewrite
/// breaks.
bool isSignedPdf(PdfDocument document) {
  final catalog = document.resolve(document.trailer['Root']);
  if (catalog is! PdfDict) return false;
  if (catalog['Perms'] != null) return true;
  final form = document.resolve(catalog['AcroForm']);
  return form is PdfDict &&
      ((document.integer(form['SigFlags']) ?? 0) & 1) != 0;
}

/// The document ID, kept so viewers still recognize the file.
PdfArray? pdfId(PdfDocument document) =>
    switch (document.resolve(document.trailer['ID'])) {
      final PdfArray id
          when id.items.length == 2 && id.items.every((i) => i is PdfString) =>
        id,
      _ => null,
    };

PdfDict withoutLength(PdfDict dict) => PdfDict({
  for (final MapEntry(:key, :value) in dict.entries.entries)
    if (key != 'Length') key: value,
});

double? pdfNumber(PdfValue? value) =>
    value is PdfNumber ? double.tryParse(value.text) : null;

/// A box or number from a page, resolved, for comparing pages.
List<double?> pdfNumbers(PdfDocument document, PdfValue? value) =>
    switch (document.resolve(value)) {
      PdfArray(:final items) => [
        for (final item in items) pdfNumber(document.resolve(item)),
      ],
      final other => [pdfNumber(other)],
    };

/// Reads [path] back strictly, with its [password] if it has one, and fails
/// unless every listed object resolves. Returns the document for further
/// checks.
PdfDocument readWrittenPdf(String path, {String? password}) {
  final written = PdfDocument.open(path, strict: true, password: password);
  for (final number in written.objectNumbers) {
    if (written.object(number) == null) throw const FormatException('Object');
  }
  return written;
}

final class _Writer {
  _Writer(File file, String version, this._encryption) {
    // Like the codecs, never overwrite.
    if (file.existsSync()) throw const FileSystemException('Target exists');
    _file = file.openSync(mode: FileMode.writeOnly);
    _text('%PDF-$version\n%');
    _bytes(const [0xe2, 0xe3, 0xcf, 0xd3, 0x0a]);
  }

  late final RandomAccessFile _file;
  final PdfEncryption? _encryption;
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

  /// Writes a stream object, encrypted unless [plain].
  void stream(int number, PdfDict dict, Uint8List data, {bool plain = false}) {
    if (_offsets.containsKey(number)) throw StateError('Object $number twice');
    if (_encryption case final encryption? when !plain) {
      dict = encryption.encryptStrings(dict) as PdfDict;
      data = encryption.encrypt(data);
    }
    _offsets[number] = _position;
    _text('$number 0 obj\n');
    writePdfValue(
      PdfDict({...dict.entries, 'Length': PdfNumber.integer(data.length)}),
      _bytes,
    );
    _text('\nstream\n');
    _bytes(data);
    _text('\nendstream\nendobj\n');
  }

  /// Writes [value] as an object that is never encrypted.
  void plain(int number, PdfValue value) {
    if (_offsets.containsKey(number)) throw StateError('Object $number twice');
    _offsets[number] = _position;
    _text('$number 0 obj\n');
    writePdfValue(value, _bytes);
    _text('\nendobj\n');
  }

  /// Writes the cross-reference stream as object [size] - 1. Every other
  /// object below [size] must have been written or [compressed].
  void finish(
    int size,
    Map<int, (int, int)> compressed, {
    required int root,
    int? info,
    PdfArray? id,
    int? encrypt,
  }) {
    final self = size - 1;
    final start = _position;
    final rows = ByteData(size * 7);
    for (var number = 0; number < size; number++) {
      final row = number * 7;
      if (number == 0) {
        rows.setUint16(row + 5, 0xffff);
        continue;
      }
      final offset = number == self ? start : _offsets[number];
      if (offset != null) {
        rows
          ..setUint8(row, 1)
          ..setUint32(row + 1, offset);
      } else if (compressed[number] case (final container, final index)) {
        rows
          ..setUint8(row, 2)
          ..setUint32(row + 1, container)
          ..setUint16(row + 5, index);
      } else {
        throw StateError('Object $number missing');
      }
    }
    stream(
      self,
      PdfDict({
        'Type': const PdfName('XRef'),
        'Size': PdfNumber.integer(size),
        'W': PdfArray([
          PdfNumber.integer(1),
          PdfNumber.integer(4),
          PdfNumber.integer(2),
        ]),
        'Root': PdfRef(root),
        'Info': ?(info == null ? null : PdfRef(info)),
        'ID': ?id,
        'Encrypt': ?(encrypt == null ? null : PdfRef(encrypt)),
        'Filter': const PdfName('FlateDecode'),
      }),
      Uint8List.fromList(_deflate.convert(rows.buffer.asUint8List())),
      // Cross-reference streams are never encrypted.
      plain: true,
    );
    _text('startxref\n$start\n%%EOF\n');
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
