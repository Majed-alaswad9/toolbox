import 'dart:math';
import 'dart:typed_data';

/// The two versions of RFC 9562 worth choosing between for new IDs.
enum UuidVersion {
  /// Random apart from the version and variant bits.
  v4,

  /// Starts with the time, so IDs sort by when they were made.
  v7,
}

/// Creates [count] IDs. Version 7 IDs also sort in the order of the list.
List<String> createUuids(
  UuidVersion version,
  int count, {
  required Random random,
  required DateTime now,
}) {
  final time = now.millisecondsSinceEpoch;
  // RFC 9562 method 1: a counter with a random start and room to grow.
  final counter = random.nextInt(0x800);
  return [
    for (var i = 0; i < count; i++)
      _format(switch (version) {
        UuidVersion.v4 => _bytes(random),
        UuidVersion.v7 => _timed(_bytes(random), time, counter + i),
      }, version),
  ];
}

Uint8List _bytes(Random random) =>
    Uint8List.fromList([for (var i = 0; i < 16; i++) random.nextInt(256)]);

Uint8List _timed(Uint8List bytes, int time, int counter) {
  assert(counter < 0x1000);
  // Division, not shifts, because the time needs 48 bits.
  var rest = time;
  for (var i = 5; i >= 0; i--) {
    bytes[i] = rest % 256;
    rest ~/= 256;
  }
  bytes[6] = counter >> 8;
  bytes[7] = counter & 0xff;
  return bytes;
}

String _format(Uint8List bytes, UuidVersion version) {
  final number = switch (version) {
    UuidVersion.v4 => 0x40,
    UuidVersion.v7 => 0x70,
  };
  bytes[6] = bytes[6] & 0x0f | number;
  bytes[8] = bytes[8] & 0x3f | 0x80;
  final hex = [for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0')]
      .join();
  return [
    hex.substring(0, 8),
    hex.substring(8, 12),
    hex.substring(12, 16),
    hex.substring(16, 20),
    hex.substring(20),
  ].join('-');
}
