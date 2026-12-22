import 'dart:io';
import 'dart:typed_data';

typedef WavInfo = ({
  int sampleRate,
  int channels,
  Duration duration,

  /// Where the samples start, and how many bytes of them there are.
  int start,
  int bytes,
});

/// Reads the format of a 16-bit PCM WAV file by walking its chunk headers.
/// Returns null for anything else, including a data chunk that the file does
/// not hold in full.
Future<WavInfo?> wavInfo(File file) async {
  final stream = await file.open();
  try {
    final length = await stream.length();
    Future<ByteData?> read(int count) async {
      final bytes = await stream.read(count);
      return bytes.length == count ? ByteData.sublistView(bytes) : null;
    }

    String tag(ByteData data, int offset) => String.fromCharCodes(
      data.buffer.asUint8List(data.offsetInBytes + offset, 4),
    );
    final riff = await read(12);
    if (riff == null || tag(riff, 0) != 'RIFF' || tag(riff, 8) != 'WAVE') {
      return null;
    }
    ({int rate, int channels})? format;
    while (await stream.position() + 8 <= length) {
      final chunk = await read(8);
      if (chunk == null) return null;
      final size = chunk.getUint32(4, Endian.little);
      final start = await stream.position();
      switch (tag(chunk, 0)) {
        case 'fmt ':
          final fmt = await read(16);
          if (fmt == null || size < 16) return null;
          final kind = fmt.getUint16(0, Endian.little);
          final channels = fmt.getUint16(2, Endian.little);
          final rate = fmt.getUint32(4, Endian.little);
          final bits = fmt.getUint16(14, Endian.little);
          // 1 is PCM. 0xFFFE is the extensible header used for many channels.
          if ((kind != 1 && kind != 0xFFFE) ||
              bits != 16 ||
              channels < 1 ||
              rate < 1) {
            return null;
          }
          format = (rate: rate, channels: channels);
        case 'data':
          if (format == null || size == 0 || start + size > length) {
            return null;
          }
          final frames = size ~/ (2 * format.channels);
          return (
            sampleRate: format.rate,
            channels: format.channels,
            duration: Duration(
              microseconds:
                  frames * Duration.microsecondsPerSecond ~/ format.rate,
            ),
            start: start,
            bytes: frames * 2 * format.channels,
          );
      }
      // Chunks are padded to an even size.
      await stream.setPosition(start + size + size % 2);
    }
    return null;
  } finally {
    await stream.close();
  }
}
