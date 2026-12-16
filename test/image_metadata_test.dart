import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:toolix/features/images/data/metadata.dart';
import 'package:toolix/features/images/domain/metadata.dart';
import 'package:toolix/features/images/domain/photo.dart';

/// A 16 × 8 gradient, so any change to decoded pixels is visible.
img.Image _picture({bool alpha = false}) {
  final image = img.Image(width: 16, height: 8, numChannels: alpha ? 4 : 3);
  for (final pixel in image) {
    pixel
      ..r = pixel.x * 16
      ..g = pixel.y * 32
      ..b = 128;
    if (alpha) pixel.a = pixel.x.isEven ? 255 : 90;
  }
  return image;
}

/// EXIF with a location, a device, a date, an author and software.
img.ExifData _privateExif({int? orientation}) {
  final exif = img.ExifData();
  exif.imageIfd
    ..make = 'PhoneMaker'
    ..model = 'Phone 9'
    ..software = 'Editor 2'
    ..['DateTime'] = '2024:05:01 10:00:00'
    ..['Artist'] = 'Jane Doe';
  if (orientation != null) exif.imageIfd.orientation = orientation;
  exif.gpsIfd.setGpsLocation(latitude: 21.42, longitude: 39.82);
  return exif;
}

/// The TIFF structure of [exif], as stored after "Exif\0\0".
Uint8List _tiffBytes(img.ExifData exif) {
  final jpeg = img.encodeJpg(img.Image(width: 1, height: 1)..exif = exif);
  for (var i = 2; i < jpeg.length;) {
    final length = jpeg[i + 2] << 8 | jpeg[i + 3];
    if (jpeg[i + 1] == 0xe1) return jpeg.sublist(i + 10, i + 2 + length);
    i += 2 + length;
  }
  throw StateError('no EXIF');
}

List<int> _u16(int value) => [value >> 8 & 0xff, value & 0xff];
List<int> _u32(int value) => [
  value >> 24 & 0xff,
  value >> 16 & 0xff,
  value >> 8 & 0xff,
  value & 0xff,
];
List<int> _le32(int value) => _u32(value).reversed.toList();

List<int> _jpegSegment(int marker, List<int> data) => [
  0xff,
  marker,
  ..._u16(data.length + 2),
  ...data,
];

int _crc(List<int> bytes) {
  var crc = 0xffffffff;
  for (final byte in bytes) {
    crc ^= byte;
    for (var k = 0; k < 8; k++) {
      crc = crc & 1 != 0 ? 0xedb88320 ^ (crc >>> 1) : crc >>> 1;
    }
  }
  return crc ^ 0xffffffff;
}

List<int> _pngChunk(String type, List<int> data) => [
  ..._u32(data.length),
  ...type.codeUnits,
  ...data,
  ..._u32(_crc([...type.codeUnits, ...data])),
];

const _xmpPacket =
    '<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF><rdf:Description '
    'xmp:CreatorTool="Editor" photoshop:City="Mecca" dc:creator="Jane"/>'
    '</rdf:RDF></x:xmpmeta>';

/// A lossless 1 × 1 WebP bitstream.
final _vp8l = base64Decode('UklGRhoAAABXRUJQVlA4TA0AAAAvAAAAEAcQERGIiP4HAA==')
    .sublist(12);

void _samePixels(img.Image? before, img.Image? after) {
  expect(before, isNotNull);
  expect(after, isNotNull);
  expect((after!.width, after.height), (before!.width, before.height));
  for (final pixel in before) {
    expect(after.getPixel(pixel.x, pixel.y), pixel);
  }
}

void main() {
  late Directory folder;
  var count = 0;
  setUp(() async => folder = await Directory.systemTemp.createTemp('meta-'));
  tearDown(() => folder.delete(recursive: true));

  File file(List<int> bytes) =>
      File(p.join(folder.path, 'in-${count++}'))..writeAsBytesSync(bytes);

  /// Strips [bytes] and checks that the copy has nothing left to remove.
  (Set<MetadataKind>, Uint8List) strip(List<int> bytes, PhotoFormat format) {
    final source = file(bytes);
    final target = p.join(folder.path, 'out-${count++}');
    final scanned = scanMetadata(source.path, format);
    final removed = stripMetadata(source.path, target, format);
    expect(removed, scanned, reason: 'the scan predicts the removal');
    expect(scanMetadata(target, format), isEmpty);
    expect(source.readAsBytesSync(), bytes, reason: 'the original is intact');
    return (removed, File(target).readAsBytesSync());
  }

  test('JPEG keeps its compressed data and only the orientation', () {
    final plain = img.encodeJpg(
      _picture()..exif = _privateExif(orientation: 6),
    );
    final bytes = [
      ...plain.sublist(0, 2),
      ..._jpegSegment(0xe1, [
        ...'http://ns.adobe.com/xap/1.0/\x00'.codeUnits,
        ...utf8.encode(_xmpPacket),
      ]),
      ..._jpegSegment(0xfe, 'shot by Jane'.codeUnits),
      ..._jpegSegment(0xe2, 'MPF\x00 secondary'.codeUnits),
      ...plain.sublist(2),
      ...'trailing picture'.codeUnits,
    ];
    final (removed, output) = strip(bytes, PhotoFormat.jpeg);
    expect(removed, MetadataKind.values.toSet());
    final copy = img.decodeJpg(output)!;
    // The decoder applies the orientation, so the copy is turned too.
    expect((copy.width, copy.height), (8, 16));
    final exif = output.sublist(20, 20 + 36);
    expect(exif.sublist(0, 2), [0xff, 0xe1]);
    expect(exif[4 + 6 + 19], 6);
    _samePixels(img.decodeJpg(plain), copy);
    for (final secret in ['Jane', 'PhoneMaker', 'MPF', 'trailing', 'Mecca']) {
      expect(latin1.decode(output).contains(secret), isFalse, reason: secret);
    }
    // Everything from the quantization tables onward is unchanged.
    final tables = plain.indexOf(0xdb) - 1;
    expect(
      output.sublist(output.length - (plain.length - tables)),
      plain.sublist(tables),
    );
  });

  test('a JPEG without metadata has nothing to remove', () {
    final plain = img.encodeJpg(_picture());
    final (removed, output) = strip(plain, PhotoFormat.jpeg);
    expect(removed, isEmpty);
    expect(output, plain);
  });

  test('PNG keeps transparency and image data and drops text', () {
    final plain = img.encodePng(_picture(alpha: true));
    final bytes = [
      ...plain.sublist(0, 33),
      ..._pngChunk('eXIf', _tiffBytes(_privateExif(orientation: 3))),
      ..._pngChunk('tEXt', 'Author\x00Jane'.codeUnits),
      ..._pngChunk('tIME', [7, 232, 5, 1, 10, 0, 0]),
      ..._pngChunk('iTXt', [
        ...'XML:com.adobe.xmp'.codeUnits, 0, 0, 0, 0, 0, //
        ...utf8.encode(_xmpPacket),
      ]),
      ...plain.sublist(33),
    ];
    final (removed, output) = strip(bytes, PhotoFormat.png);
    expect(
      removed,
      MetadataKind.values.toSet().difference({MetadataKind.other}),
    );
    _samePixels(img.decodePng(plain), img.decodePng(output));
    expect(latin1.decode(output).contains('Jane'), isFalse);
    // Only the orientation remains, right after the header.
    final exif = output.sublist(33, 33 + 12 + 26);
    expect(latin1.decode(exif.sublist(4, 8)), 'eXIf');
    expect(exif[8 + 19], 3);
    expect(_u32(_crc(exif.sublist(4, 34))), exif.sublist(34));
  });

  test('WebP drops EXIF and XMP chunks and their flags', () {
    List<int> chunk(String type, List<int> data) => [
      ...type.codeUnits,
      ..._le32(data.length),
      ...data,
      if (data.length.isOdd) 0,
    ];
    final body = [
      ...'WEBP'.codeUnits,
      ...chunk('VP8X', [0x08 | 0x04, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
      ..._vp8l,
      ...chunk('EXIF', _tiffBytes(_privateExif())),
      ...chunk('XMP ', utf8.encode(_xmpPacket)),
    ];
    final bytes = [...'RIFF'.codeUnits, ..._le32(body.length), ...body];
    final (removed, output) = strip(bytes, PhotoFormat.webp);
    expect(removed, containsAll([MetadataKind.location, MetadataKind.device]));
    expect(output[20] & 0x0c, 0);
    expect(
      ByteData.sublistView(output).getUint32(4, Endian.little),
      output.length - 8,
    );
    _samePixels(
      img.decodeWebP(Uint8List.fromList(bytes)),
      img.decodeWebP(output),
    );
  });

  test('GIF keeps frames and looping and drops comments and XMP', () {
    final animation = _picture()..frameDuration = 100;
    animation.addFrame(_picture()..frameDuration = 100);
    final plain = img.encodeGif(animation);
    final trailer = plain.lastIndexOf(0x3b);
    final bytes = [
      ...plain.sublist(0, trailer),
      0x21, 0xfe, 4, ...'Jane'.codeUnits, 0, //
      0x21, 0xff, 11, ...'XMP DataXMP'.codeUnits, //
      ...utf8.encode(_xmpPacket), //
      // The magic trailer lets readers skip XMP as sub-blocks.
      1, for (var i = 255; i >= 0; i--) i, 0,
      0x3b,
    ];
    final (removed, output) = strip(bytes, PhotoFormat.gif);
    expect(removed, containsAll([MetadataKind.other, MetadataKind.location]));
    expect(output, plain);
  });

  test('BMP loses only data after its declared size', () {
    final plain = img.encodeBmp(_picture());
    final (removed, output) = strip([
      ...plain,
      ...'secret'.codeUnits,
    ], PhotoFormat.bmp);
    expect(removed, {MetadataKind.other});
    expect(output, plain);
    expect(strip(plain, PhotoFormat.bmp).$1, isEmpty);
  });

  test('TIFF keeps picture tags and rewrites strip offsets', () {
    final picture = _picture()..exif = _privateExif(orientation: 1);
    final plain = img.encodeTiff(picture);
    final (removed, output) = strip(plain, PhotoFormat.tiff);
    expect(removed, containsAll([MetadataKind.device, MetadataKind.software]));
    final copy = img.decodeTiff(output);
    _samePixels(img.decodeTiff(plain), copy);
    expect(latin1.decode(output).contains('PhoneMaker'), isFalse);
  });

  test('HEIC and AVIF items are overwritten in place', () {
    final exif = [
      0,
      0,
      0,
      6,
      ...'Exif\x00\x00'.codeUnits,
      ..._tiffBytes(_privateExif()),
    ];
    final xmp = utf8.encode(_xmpPacket);
    List<int> box(String type, List<int> body) => [
      ..._u32(body.length + 8),
      ...type.codeUnits,
      ...body,
    ];
    List<int> infe(int id, String type, [String content = '']) => box('infe', [
      2,
      0,
      0,
      0,
      ..._u16(id),
      0,
      0,
      ...type.codeUnits,
      0,
      if (content.isNotEmpty) ...[...content.codeUnits, 0],
    ]);
    List<int> meta(int mdat) => box('meta', [
      0,
      0,
      0,
      0,
      ...box('iinf', [
        0, 0, 0, 0, 0, 3, //
        ...infe(1, 'hvc1'),
        ...infe(2, 'Exif'),
        ...infe(3, 'mime', 'application/rdf+xml'),
      ]),
      ...box('iloc', [
        1, 0, 0, 0, 0x44, 0, 0, 2, //
        0, 2, 0, 0, 0, 0, 0, 1, ..._u32(mdat + 8 + 6), ..._u32(exif.length),
        0, 3, 0, 1, 0, 0, 0, 1, ..._u32(0), ..._u32(xmp.length),
      ]),
      ...box('idat', xmp),
    ]);
    final ftyp = box('ftyp', [
      ...'heic'.codeUnits,
      0,
      0,
      0,
      0,
      ...'mif1'.codeUnits,
    ]);
    final mdat = ftyp.length + meta(0).length;
    final bytes = [
      ...ftyp,
      ...meta(mdat),
      ...box('mdat', [...'pixels'.codeUnits, ...exif]),
    ];
    for (final format in [PhotoFormat.heif, PhotoFormat.avif]) {
      final (removed, output) = strip(bytes, format);
      expect(
        removed,
        containsAll([
          MetadataKind.location,
          MetadataKind.device,
          MetadataKind.author,
          MetadataKind.software,
        ]),
      );
      expect(output.length, bytes.length);
      final text = latin1.decode(output);
      expect(text.contains('PhoneMaker'), isFalse);
      expect(text.contains('Mecca'), isFalse);
      expect(text.contains('<x:xmpmeta xmlns:x="adobe:ns:meta/"/>'), isTrue);
      expect(text.contains('pixels'), isTrue);
    }
  });

  test('SVG drops metadata, comments and editor state only', () {
    const drawing = '''<?xml version="1.0"?>
<!-- Drawn by Jane at /Users/jane/secret.svg -->
<svg xmlns="http://www.w3.org/2000/svg" width="20" height="10"
  sodipodi:docname="secret.svg" inkscape:export-filename="/Users/jane/a.png">
  <title>Logo</title>
  <metadata><rdf:RDF><cc:Work><dc:creator>Jane</dc:creator></cc:Work></rdf:RDF></metadata>
  <sodipodi:namedview id="view" inkscape:zoom="2"><inkscape:grid/></sodipodi:namedview>
  <style><![CDATA[ rect { fill: red } /* a < b */ ]]></style>
  <rect width="20" height="10" data-x='1'/>
</svg>''';
    final (removed, output) = strip(utf8.encode(drawing), PhotoFormat.svg);
    expect(removed, {
      MetadataKind.author,
      MetadataKind.software,
      MetadataKind.other,
    });
    final text = utf8.decode(output);
    for (final gone in ['Jane', 'secret', 'namedview', 'inkscape:', '<!--']) {
      expect(text.contains(gone), isFalse, reason: gone);
    }
    for (final kept in ['<title>Logo</title>', 'CDATA[ rect', "data-x='1'"]) {
      expect(text.contains(kept), isTrue, reason: kept);
    }
  });

  test('damaged files are unsupported and existing copies are kept', () {
    final source = file([0xff, 0xd8, 0xff]);
    expect(
      () => scanMetadata(source.path, PhotoFormat.jpeg),
      throwsA(PhotoFailure.unsupported),
    );
    final existing = file([1]);
    expect(
      () => stripMetadata(source.path, existing.path, PhotoFormat.jpeg),
      throwsA(PhotoFailure.process),
    );
    expect(existing.readAsBytesSync(), [1]);
  });
}
