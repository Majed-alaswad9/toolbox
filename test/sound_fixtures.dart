import 'dart:math' show pi, sin;
import 'dart:typed_data';

/// A constant 128 kbit/s, 44.1 kHz stereo MP3 frame is 417 bytes long and
/// holds 1152 samples. [level] 9 is 128 kbit/s and 11 is 192 kbit/s. The sound
/// is not real, but every byte says which frame it is from. [back] is how far
/// the frame reaches into the ones before it.
Uint8List mp3Frame(int index, {int level = 9, int back = 0}) {
  final length = const {9: 417, 11: 626}[level]!;
  return Uint8List(length)
    ..fillRange(4, length, index % 251 + 1)
    ..setAll(0, [0xFF, 0xFB, level << 4, 0])
    ..[4] = back >> 1
    ..[5] = (back & 1) << 7 | 0x11;
}

/// A mono frame of digital silence that any decoder accepts.
Uint8List silentMp3Frame() =>
    Uint8List(417)..setAll(0, [0xFF, 0xFB, 0x90, 0xC0]);

/// A raw AAC frame at 44.1 kHz. The sound is not real.
Uint8List adtsFrame(int index, {int payload = 200}) {
  final length = payload + 7;
  return Uint8List(length)
    ..fillRange(7, length, index % 251)
    ..setAll(0, [
      0xFF, 0xF1, 0x50, 0x80 | length >> 11, length >> 3 & 0xFF, //
      (length & 7) << 5 | 0x1F, 0xFC,
    ]);
}

Uint8List join(Iterable<List<int>> parts) {
  final bytes = BytesBuilder();
  parts.forEach(bytes.add);
  return bytes.takeBytes();
}

/// An ID3 tag that also holds bytes that look like a frame.
Uint8List id3Tag() {
  final body = join([
    'Secret title'.codeUnits,
    mp3Frame(200).take(40).toList(),
    Uint8List(100),
  ]);
  return join([
    'ID3'.codeUnits,
    [4, 0, 0, 0, 0, body.length >> 7, body.length & 0x7F],
    body,
  ]);
}

/// 16-bit WAV with one tone per second, so any part can be told apart.
Uint8List toneWav(List<int> tones, {int rate = 44100, int channels = 2}) {
  final frames = tones.length * rate;
  final size = frames * channels * 2;
  final data = ByteData(44 + size);
  void text(int at, String value) =>
      data.buffer.asUint8List().setAll(at, value.codeUnits);
  text(0, 'RIFF');
  data.setUint32(4, 36 + size, Endian.little);
  text(8, 'WAVEfmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, channels, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * channels * 2, Endian.little)
    ..setUint16(32, channels * 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, size, Endian.little);
  for (var i = 0; i < frames; i++) {
    final value = (12000 * sin(2 * pi * tones[i ~/ rate] * i / rate)).round();
    for (var c = 0; c < channels; c++) {
      data.setInt16(44 + (i * channels + c) * 2, value, Endian.little);
    }
  }
  return data.buffer.asUint8List();
}
