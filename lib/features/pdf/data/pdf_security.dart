import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/api.dart';
import 'package:pointycastle/block/aes.dart';
import 'package:pointycastle/digests/md5.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/digests/sha384.dart';
import 'package:pointycastle/digests/sha512.dart';
import 'package:pointycastle/stream/rc4_engine.dart';

import 'pdf_reader.dart';

/// The longest password the standard security handler reads, in UTF-8
/// bytes. Readers ignore the rest.
const pdfPasswordBytesLimit = 127;

/// The bytes a password stands for. Like pdf.js and qpdf, the text is
/// encoded as typed, without SASLprep, and cut at 127 bytes.
Uint8List pdfPasswordBytes(String password) {
  final bytes = utf8.encode(password);
  return bytes.length > pdfPasswordBytesLimit
      ? Uint8List.sublistView(bytes, 0, pdfPasswordBytesLimit)
      : bytes;
}

/// Every permission, with the reserved bits set (ISO 32000-2, table 22).
const _allPermissions = -4;
final _zeroIv = Uint8List(16);

/// The standard security handler at revision 6: AES-256 for strings and
/// streams (ISO 32000-2, 7.6.4.3.3 and 7.6.4.4). One password opens the
/// file with every permission. It is also the owner password, so readers
/// that can remove protection accept it.
final class PdfEncryption {
  PdfEncryption._(this.key, this.dictionary, this._random);

  factory PdfEncryption.aes256(String password, {Random? random}) {
    final generator = random ?? Random.secure();
    Uint8List bytes(int count) => Uint8List.fromList([
      for (var i = 0; i < count; i++) generator.nextInt(256),
    ]);
    final secret = pdfPasswordBytes(password);
    final key = bytes(32);
    final userSalts = bytes(16);
    final user = Uint8List.fromList([
      ..._hash(secret, userSalts.sublist(0, 8), const []),
      ...userSalts,
    ]);
    final userKey = _cbc(
      true,
      _hash(secret, userSalts.sublist(8), const []),
      _zeroIv,
      key,
    );
    final ownerSalts = bytes(16);
    final owner = Uint8List.fromList([
      ..._hash(secret, ownerSalts.sublist(0, 8), user),
      ...ownerSalts,
    ]);
    final ownerKey = _cbc(
      true,
      _hash(secret, ownerSalts.sublist(8), user),
      _zeroIv,
      key,
    );
    final permissions = ByteData(16)
      ..setInt32(0, _allPermissions, Endian.little)
      ..setInt32(4, -1, Endian.little)
      ..setUint8(8, 0x54) // T: metadata is encrypted too.
      ..setUint8(9, 0x61)
      ..setUint8(10, 0x64)
      ..setUint8(11, 0x62);
    final filler = bytes(4);
    for (var i = 0; i < 4; i++) {
      permissions.setUint8(12 + i, filler[i]);
    }
    final perms = _block(true, key, permissions.buffer.asUint8List());
    return PdfEncryption._(
      key,
      PdfDict({
        'Filter': const PdfName('Standard'),
        'V': PdfNumber.integer(5),
        'R': PdfNumber.integer(6),
        'Length': PdfNumber.integer(256),
        'CF': PdfDict({
          'StdCF': PdfDict({
            'AuthEvent': const PdfName('DocOpen'),
            'CFM': const PdfName('AESV3'),
            'Length': PdfNumber.integer(32),
          }),
        }),
        'StmF': const PdfName('StdCF'),
        'StrF': const PdfName('StdCF'),
        'O': pdfHexString(owner),
        'U': pdfHexString(user),
        'OE': pdfHexString(ownerKey),
        'UE': pdfHexString(userKey),
        'P': PdfNumber.integer(_allPermissions),
        'Perms': pdfHexString(perms),
        'EncryptMetadata': const PdfKeyword('true'),
      }),
      generator,
    );
  }

  /// The file encryption key.
  final Uint8List key;

  /// The Encrypt dictionary. Write it directly in the trailer, never
  /// encrypted.
  final PdfDict dictionary;
  final Random _random;

  /// [data] as a string or stream holds it: a random 16-byte IV, then the
  /// data in AES-256-CBC with PKCS #7 padding.
  Uint8List encrypt(Uint8List data) {
    final iv = Uint8List.fromList([
      for (var i = 0; i < 16; i++) _random.nextInt(256),
    ]);
    final pad = 16 - data.length % 16;
    final padded = Uint8List(data.length + pad)
      ..setAll(0, data)
      ..fillRange(data.length, data.length + pad, pad);
    return Uint8List.fromList([...iv, ..._cbc(true, key, iv, padded)]);
  }

  /// [value] with every string encrypted, for objects outside object
  /// streams.
  PdfValue encryptStrings(PdfValue value) => switch (value) {
    final PdfString string => pdfHexString(encrypt(pdfStringBytes(string))),
    PdfArray(:final items) => PdfArray([
      for (final item in items) encryptStrings(item),
    ]),
    PdfDict(:final entries) => PdfDict({
      for (final MapEntry(:key, :value) in entries.entries)
        key: encryptStrings(value),
    }),
    _ => value,
  };
}

/// The file key when [password] opens an AES-256 document as its user or
/// owner. Null for a wrong password or another kind of encryption.
Uint8List? unlockPdf(PdfDict encrypt, String password) =>
    switch (PdfSecurity.open(encrypt, null, password)) {
      final security? when security.cipher == PdfCipher.aes256 => security.key,
      _ => null,
    };

/// How strings and streams are encrypted.
enum PdfCipher { none, rc4, aes128, aes256 }

/// The standard security handler for reading: RC4 from 40 to 128 bits
/// (revisions 2 and 3), RC4 or AES-128 crypt filters (revision 4) and
/// AES-256 (revisions 5 and 6), as in ISO 32000-2, 7.6.
final class PdfSecurity {
  PdfSecurity._(
    this.key,
    this.cipher,
    this._strings,
    this._filters,
    this.bits, {
    required this.plainMetadata,
  });

  /// The file key.
  final Uint8List key;

  /// How streams are encrypted, which also describes the document.
  final PdfCipher cipher;
  final PdfCipher _strings;
  final Map<String, PdfCipher> _filters;

  /// The key length in bits.
  final int bits;

  /// Metadata streams are left unencrypted.
  final bool plainMetadata;

  /// How documents with this Encrypt dictionary are encrypted, or null when
  /// they can't be opened: another handler, or an unknown cipher.
  static ({PdfCipher cipher, int bits})? kind(
    PdfDict encrypt,
  ) => switch (_describe(encrypt)) {
    null => null,
    (:final streams, :final strings, :final bytes, revision: _, filters: _) => (
      cipher: streams == PdfCipher.none ? strings : streams,
      bits: bytes * 8,
    ),
  };

  /// The handler when [password] opens the document as its user or owner,
  /// or null. [firstId] is the first part of the trailer's ID, which the
  /// older revisions mix into the key. An empty password opens documents
  /// that only restrict permissions.
  static PdfSecurity? open(
    PdfDict encrypt,
    Uint8List? firstId,
    String password,
  ) {
    final described = _describe(encrypt);
    if (described == null) return null;
    final (:revision, :streams, :strings, :filters, :bytes) = described;
    final plainMetadata = switch (encrypt['EncryptMetadata']) {
      PdfKeyword(word: 'false') => true,
      _ => false,
    };
    final key = revision >= 5
        ? _openAes256(encrypt, password, revision)
        : _openLegacy(
            encrypt,
            firstId ?? Uint8List(0),
            password,
            revision,
            bytes,
            plainMetadata,
          );
    if (key == null) return null;
    return PdfSecurity._(
      key,
      streams,
      strings,
      filters,
      bytes * 8,
      plainMetadata: plainMetadata,
    );
  }

  /// The cipher of the crypt filter [name], for streams that name one.
  PdfCipher? filter(String name) =>
      name == 'Identity' ? PdfCipher.none : _filters[name];

  /// Decrypts a string's or stream's [data] from object [number] and
  /// [generation]. Throws [FormatException] when it does not decrypt.
  Uint8List decrypt(
    Uint8List data,
    int number,
    int generation, {
    required bool stream,
    PdfCipher? cipher,
  }) {
    switch (cipher ?? (stream ? this.cipher : _strings)) {
      case PdfCipher.none:
        return data;
      case PdfCipher.aes256:
        return decryptPdfData(key, data);
      case PdfCipher.rc4:
        return _rc4(_objectKey(number, generation, aes: false), data);
      case PdfCipher.aes128:
        return decryptPdfData(_objectKey(number, generation, aes: true), data);
    }
  }

  /// Algorithm 1: the key for one object in revisions 2 to 4.
  Uint8List _objectKey(int number, int generation, {required bool aes}) {
    final hash = _md5([
      ...key,
      number & 0xff,
      number >> 8 & 0xff,
      number >> 16 & 0xff,
      generation & 0xff,
      generation >> 8 & 0xff,
      if (aes) ...const [0x73, 0x41, 0x6c, 0x54],
    ]);
    return Uint8List.sublistView(hash, 0, min(key.length + 5, 16));
  }
}

typedef _Described = ({
  int revision,
  PdfCipher streams,
  PdfCipher strings,
  Map<String, PdfCipher> filters,
  int bytes,
});

_Described? _describe(PdfDict encrypt) {
  if (encrypt.name('Filter') != 'Standard') return null;
  final version = _integer(encrypt['V']) ?? 0;
  final revision = _integer(encrypt['R']) ?? 0;
  switch ((version, revision)) {
    case (1, 2) || (1, 3):
      return (
        revision: revision,
        streams: PdfCipher.rc4,
        strings: PdfCipher.rc4,
        filters: const {},
        bytes: 5,
      );
    case (2, 2) || (2, 3):
      final bits = _integer(encrypt['Length']) ?? 40;
      if (bits < 40 || bits > 128 || bits % 8 != 0) return null;
      return (
        revision: revision,
        streams: PdfCipher.rc4,
        strings: PdfCipher.rc4,
        filters: const {},
        bytes: bits ~/ 8,
      );
    case (4, 4) || (5, 5) || (5, 6):
      final filters = <String, PdfCipher>{};
      if (encrypt['CF'] case final PdfDict all) {
        for (final MapEntry(:key, :value) in all.entries.entries) {
          if (value is! PdfDict) continue;
          final cipher = switch (value.name('CFM')) {
            'None' || null => PdfCipher.none,
            'V2' when version == 4 => PdfCipher.rc4,
            'AESV2' when version == 4 => PdfCipher.aes128,
            'AESV3' when version == 5 => PdfCipher.aes256,
            _ => null,
          };
          if (cipher == null) return null;
          filters[key] = cipher;
        }
      }
      PdfCipher? named(String key) => switch (encrypt.name(key)) {
        'Identity' || null => PdfCipher.none,
        final name => filters[name],
      };
      final streams = named('StmF'), strings = named('StrF');
      if (streams == null || strings == null) return null;
      return (
        revision: revision,
        streams: streams,
        strings: strings,
        filters: filters,
        bytes: version == 5 ? 32 : 16,
      );
  }
  return null;
}

Uint8List? _field(PdfDict encrypt, String name, int length) =>
    switch (encrypt[name]) {
      final PdfString string => switch (pdfStringBytes(string)) {
        final bytes when bytes.length >= length => Uint8List.sublistView(
          bytes,
          0,
          length,
        ),
        _ => null,
      },
      _ => null,
    };

/// Revisions 5 and 6: algorithms 2.A, 11 and 12.
Uint8List? _openAes256(PdfDict encrypt, String password, int revision) {
  final user = _field(encrypt, 'U', 48), owner = _field(encrypt, 'O', 48);
  final userKey = _field(encrypt, 'UE', 32);
  final ownerKey = _field(encrypt, 'OE', 32);
  if (user == null || owner == null || userKey == null || ownerKey == null) {
    return null;
  }
  final secret = pdfPasswordBytes(password);
  Uint8List hash(List<int> salt, List<int> extra) => revision == 6
      ? _hash(secret, salt, extra)
      : SHA256Digest().process(
          Uint8List.fromList([...secret, ...salt, ...extra]),
        );
  Uint8List? key;
  if (_same(hash(user.sublist(32, 40), const []), user, 32)) {
    key = _cbc(false, hash(user.sublist(40, 48), const []), _zeroIv, userKey);
  } else if (_same(hash(owner.sublist(32, 40), user), owner, 32)) {
    key = _cbc(false, hash(owner.sublist(40, 48), user), _zeroIv, ownerKey);
  }
  if (key == null || revision == 5) return key;
  final perms = _field(encrypt, 'Perms', 16);
  if (perms == null) return null;
  final checked = _block(false, key, perms);
  // "adb" proves the key; the permissions must match P.
  if (checked[9] != 0x61 || checked[10] != 0x64 || checked[11] != 0x62) {
    return null;
  }
  final permissions = ByteData.sublistView(checked).getInt32(0, Endian.little);
  if (permissions != _integer(encrypt['P'])) return null;
  return key;
}

/// The padding that fills short passwords in revisions 2 to 4.
const _padding = [
  0x28, 0xbf, 0x4e, 0x5e, 0x4e, 0x75, 0x8a, 0x41, //
  0x64, 0x00, 0x4e, 0x56, 0xff, 0xfa, 0x01, 0x08,
  0x2e, 0x2e, 0x00, 0xb6, 0xd0, 0x68, 0x3e, 0x80,
  0x2f, 0x0c, 0xa9, 0xfe, 0x64, 0x53, 0x69, 0x7a,
];

List<int> _padded(List<int> password) => [
  ...password.take(32),
  ..._padding.take(32 - min(32, password.length)),
];

/// Revisions 2 to 4: algorithms 2, 6 and 7. Passwords were meant to be
/// PDFDocEncoding, so Latin-1 bytes are tried before UTF-8.
Uint8List? _openLegacy(
  PdfDict encrypt,
  Uint8List firstId,
  String password,
  int revision,
  int length,
  bool plainMetadata,
) {
  final owner = _field(encrypt, 'O', 32), user = _field(encrypt, 'U', 32);
  final permissions = _integer(encrypt['P']);
  if (owner == null || user == null || permissions == null) return null;
  Uint8List fileKey(List<int> password) {
    var hash = _md5([
      ..._padded(password),
      ...owner,
      for (var shift = 0; shift < 32; shift += 8) permissions >> shift & 0xff,
      ...firstId,
      if (revision >= 4 && plainMetadata) ...const [0xff, 0xff, 0xff, 0xff],
    ]);
    if (revision >= 3) {
      for (var i = 0; i < 50; i++) {
        hash = _md5(Uint8List.sublistView(hash, 0, length));
      }
    }
    return Uint8List.sublistView(hash, 0, length);
  }

  bool opens(Uint8List key) {
    if (revision == 2) return _same(_rc4(key, _padding), user, 32);
    var check = _rc4(key, _md5([..._padding, ...firstId]));
    for (var i = 1; i <= 19; i++) {
      check = _rc4([for (final byte in key) byte ^ i], check);
    }
    return _same(check, user, 16);
  }

  final candidates = <List<int>>[
    if (password.codeUnits.every((code) => code < 256)) password.codeUnits,
    utf8.encode(password),
  ];
  for (final candidate in candidates) {
    final asUser = fileKey(candidate);
    if (opens(asUser)) return asUser;
    // As the owner: the owner password's key reveals the user password.
    var hash = _md5(_padded(candidate));
    if (revision >= 3) {
      for (var i = 0; i < 50; i++) {
        hash = _md5(hash);
      }
    }
    final ownerKey = Uint8List.sublistView(hash, 0, length);
    var revealed = Uint8List.fromList(owner);
    if (revision == 2) {
      revealed = _rc4(ownerKey, revealed);
    } else {
      for (var i = 19; i >= 0; i--) {
        revealed = _rc4([for (final byte in ownerKey) byte ^ i], revealed);
      }
    }
    final asOwner = fileKey(revealed);
    if (opens(asOwner)) return asOwner;
  }
  return null;
}

Uint8List _md5(List<int> data) =>
    MD5Digest().process(data is Uint8List ? data : Uint8List.fromList(data));

Uint8List _rc4(List<int> key, List<int> data) =>
    (RC4Engine()..init(true, KeyParameter(Uint8List.fromList(key)))).process(
      data is Uint8List ? data : Uint8List.fromList(data),
    );

/// Decrypts AES data, its IV first, with [key] of 16 or 32 bytes. Throws
/// [FormatException] when it was not encrypted with that key.
Uint8List decryptPdfData(Uint8List key, Uint8List data) {
  // Some writers store an empty string as its IV alone.
  if (data.length == 16) return Uint8List(0);
  if (data.length < 32 || data.length % 16 != 0) {
    throw const FormatException('Encrypted length');
  }
  final plain = _cbc(
    false,
    key,
    Uint8List.sublistView(data, 0, 16),
    Uint8List.sublistView(data, 16),
  );
  final pad = plain.last;
  if (pad < 1 || pad > 16) throw const FormatException('Padding');
  for (var i = plain.length - pad; i < plain.length; i++) {
    if (plain[i] != pad) throw const FormatException('Padding');
  }
  return Uint8List.sublistView(plain, 0, plain.length - pad);
}

/// A string token holding [bytes] in hexadecimal.
PdfString pdfHexString(List<int> bytes) {
  const digits = '0123456789ABCDEF';
  final text = StringBuffer('<');
  for (final byte in bytes) {
    text
      ..write(digits[byte >> 4])
      ..write(digits[byte & 15]);
  }
  text.write('>');
  return PdfString(latin1.encode(text.toString()));
}

/// The bytes a literal or hexadecimal string token stands for.
Uint8List pdfStringBytes(PdfString string) {
  final raw = string.raw;
  if (raw.isEmpty) return Uint8List(0);
  final out = BytesBuilder(copy: false);
  if (raw.first == 0x3c) {
    int? high;
    for (var i = 1; i < raw.length && raw[i] != 0x3e; i++) {
      final digit = _hexDigit(raw[i]);
      if (digit == null) continue;
      if (high == null) {
        high = digit;
      } else {
        out.addByte(high << 4 | digit);
        high = null;
      }
    }
    if (high != null) out.addByte(high << 4);
    return out.takeBytes();
  }
  // A literal: drop the outer parentheses and resolve escapes.
  final end = raw.length - 1;
  for (var i = 1; i < end; i++) {
    final c = raw[i];
    if (c == 0x0d) {
      // An end of line inside a literal is a line feed.
      out.addByte(0x0a);
      if (i + 1 < end && raw[i + 1] == 0x0a) i++;
      continue;
    }
    if (c != 0x5c || i + 1 >= end) {
      out.addByte(c);
      continue;
    }
    final next = raw[++i];
    switch (next) {
      case 0x6e:
        out.addByte(0x0a);
      case 0x72:
        out.addByte(0x0d);
      case 0x74:
        out.addByte(0x09);
      case 0x62:
        out.addByte(0x08);
      case 0x66:
        out.addByte(0x0c);
      case 0x0d:
        // A backslash at the end of a line continues it.
        if (i + 1 < end && raw[i + 1] == 0x0a) i++;
      case 0x0a:
        break;
      case >= 0x30 && <= 0x37:
        var value = next - 0x30;
        for (var digits = 1; digits < 3; digits++) {
          if (i + 1 >= end || raw[i + 1] < 0x30 || raw[i + 1] > 0x37) break;
          value = value * 8 + raw[++i] - 0x30;
        }
        out.addByte(value & 0xff);
      default:
        out.addByte(next);
    }
  }
  return out.takeBytes();
}

int? _hexDigit(int c) => switch (c) {
  >= 0x30 && <= 0x39 => c - 0x30,
  >= 0x41 && <= 0x46 => c - 0x37,
  >= 0x61 && <= 0x66 => c - 0x57,
  _ => null,
};

int? _integer(PdfValue? value) => value is PdfNumber ? value.integer : null;

bool _same(Uint8List a, Uint8List b, int length) {
  var difference = 0;
  for (var i = 0; i < length; i++) {
    difference |= a[i] ^ b[i];
  }
  return difference == 0;
}

/// Algorithm 2.B of ISO 32000-2: the hash for revision 6.
Uint8List _hash(List<int> password, List<int> salt, List<int> user) {
  var hash = SHA256Digest().process(
    Uint8List.fromList([...password, ...salt, ...user]),
  );
  var round = 0;
  Uint8List? last;
  while (round < 64 || last!.last > round - 32) {
    final block = [...password, ...hash, ...user];
    final repeated = Uint8List(block.length * 64);
    for (var i = 0; i < 64; i++) {
      repeated.setAll(i * block.length, block);
    }
    final encrypted = _cbc(
      true,
      Uint8List.sublistView(hash, 0, 16),
      Uint8List.sublistView(hash, 16, 32),
      repeated,
    );
    var sum = 0;
    for (var i = 0; i < 16; i++) {
      sum += encrypted[i];
    }
    hash = switch (sum % 3) {
      0 => SHA256Digest(),
      1 => SHA384Digest(),
      _ => SHA512Digest(),
    }.process(encrypted);
    last = encrypted;
    round++;
  }
  return Uint8List.sublistView(hash, 0, 32);
}

/// AES in CBC mode over whole blocks, without padding.
Uint8List _cbc(bool encrypt, Uint8List key, Uint8List iv, Uint8List data) {
  final engine = AESEngine()..init(encrypt, KeyParameter(key));
  final out = Uint8List(data.length);
  final chain = Uint8List.fromList(iv);
  final block = Uint8List(16);
  for (var offset = 0; offset < data.length; offset += 16) {
    if (encrypt) {
      for (var i = 0; i < 16; i++) {
        block[i] = data[offset + i] ^ chain[i];
      }
      engine.processBlock(block, 0, out, offset);
      chain.setRange(0, 16, out, offset);
    } else {
      engine.processBlock(data, offset, out, offset);
      for (var i = 0; i < 16; i++) {
        out[offset + i] ^= chain[i];
      }
      chain.setRange(0, 16, data, offset);
    }
  }
  return out;
}

/// One AES block without chaining, as /Perms uses.
Uint8List _block(bool encrypt, Uint8List key, Uint8List data) {
  final out = Uint8List(16);
  (AESEngine()..init(encrypt, KeyParameter(key))).processBlock(data, 0, out, 0);
  return out;
}
