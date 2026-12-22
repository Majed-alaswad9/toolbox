import 'dart:io';
import 'dart:math' show min;
import 'dart:typed_data';

import '../../../core/services/errors.dart';

/// Sound stored as independent frames one after another, with no container.
enum FrameKind { mp3, adts }

typedef FrameCount = ({int frames, Duration duration});

const _mpeg1Rates = [
  32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, //
];
const _mpeg2Rates = [
  8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, //
];
const _adtsRates = [
  96000, 88200, 64000, 48000, 44100, 32000, 24000, 22050, 16000, 12000, //
  11025, 8000, 7350,
];

/// How far to look for the first frame after any ID3 tag.
const _searchBytes = 1 << 16;

final class _Frame {
  const _Frame(
    this.kind,
    this.length,
    this.samples,
    this.sampleRate, {
    required this.stream,
    this.bitrate = 0,
    this.side = 0,
    this.mpeg1 = false,
    this.crc = false,
  });
  final FrameKind kind;
  final int length;
  final int samples;
  final int sampleRate;

  /// The header bits that stay the same in every frame of one file.
  final int stream;
  final int bitrate;

  /// Bytes of MP3 side information after the header.
  final int side;
  final bool mpeg1;
  final bool crc;

  bool follows(_Frame? other) =>
      other == null || (kind == other.kind && stream == other.stream);

  static _Frame? parse(Uint8List b, int o) {
    if (o + 7 > b.length || b[o] != 0xFF || b[o + 1] & 0xE0 != 0xE0) {
      return null;
    }
    final layer = b[o + 1] >> 1 & 3;
    if (b[o + 1] & 0xF0 == 0xF0 && layer == 0) return _adts(b, o);
    final version = b[o + 1] >> 3 & 3;
    final rateIndex = b[o + 2] >> 2 & 3;
    final bits = b[o + 2] >> 4;
    // Layer III only. Free-format frames have no stated length.
    if (layer != 1 || version == 1 || rateIndex == 3 || bits == 0) return null;
    if (bits == 15) return null;
    final mpeg1 = version == 3;
    final rate =
        const [44100, 48000, 32000][rateIndex] ~/
        (mpeg1 ? 1 : (version == 2 ? 2 : 4));
    final bitrate = (mpeg1 ? _mpeg1Rates : _mpeg2Rates)[bits - 1] * 1000;
    final mono = b[o + 3] >> 6 == 3;
    return _Frame(
      FrameKind.mp3,
      (mpeg1 ? 144 : 72) * bitrate ~/ rate + (b[o + 2] >> 1 & 1),
      mpeg1 ? 1152 : 576,
      rate,
      stream: (b[o + 1] & 0xFE) << 8 | rateIndex,
      bitrate: bitrate,
      side: mpeg1 ? (mono ? 17 : 32) : (mono ? 9 : 17),
      mpeg1: mpeg1,
      crc: b[o + 1] & 1 == 0,
    );
  }

  static _Frame? _adts(Uint8List b, int o) {
    final rate = b[o + 2] >> 2 & 15;
    final length = (b[o + 3] & 3) << 11 | b[o + 4] << 3 | b[o + 5] >> 5;
    if (rate >= _adtsRates.length || length <= 7) return null;
    return _Frame(
      FrameKind.adts,
      length,
      1024 * ((b[o + 6] & 3) + 1),
      _adtsRates[rate],
      stream: (b[o + 1] & 0xFE) << 8 | b[o + 2] & 0xFC,
    );
  }
}

/// A window over a file, so frames are read without loading all of it.
final class _Window {
  _Window(this._file, this.length);
  final RandomAccessFile _file;
  final int length;
  Uint8List bytes = Uint8List(0);
  int _start = 0;

  bool holds(int at, int count) =>
      at >= _start && min(at + count, length) <= _start + bytes.length;

  Future<void> load(int at) async {
    await _file.setPosition(at);
    bytes = await _file.read(1 << 18);
    _start = at;
  }

  /// Where [at] is inside [bytes].
  int index(int at) => at - _start;
}

/// Frames in order. Damaged bytes between them are skipped.
Stream<(int offset, _Frame frame, _Window window)> _frames(
  _Window window,
) async* {
  Future<_Frame?> at(int offset) async {
    if (!window.holds(offset, 7)) await window.load(offset);
    return _Frame.parse(window.bytes, window.index(offset));
  }

  /// A frame counts only when the next ones line up, or the file ends there.
  Future<_Frame?> confirmed(int offset, _Frame? like) async {
    final first = await at(offset);
    if (first == null || !first.follows(like)) return null;
    var next = offset + first.length;
    for (var i = 0; i < 2 && next < window.length; i++) {
      final frame = await at(next);
      if (frame == null || !frame.follows(first)) return null;
      next += frame.length;
    }
    return next <= window.length ? first : null;
  }

  var offset = 0;
  while (true) {
    if (!window.holds(offset, 10)) await window.load(offset);
    final i = window.index(offset), b = window.bytes;
    if (i + 10 > b.length || b[i] != 0x49 || b[i + 1] != 0x44) break;
    if (b[i + 2] != 0x33) break;
    final size = b[i + 6] << 21 | b[i + 7] << 14 | b[i + 8] << 7 | b[i + 9];
    offset += 10 + size + (b[i + 5] & 0x10 != 0 ? 10 : 0);
  }
  final limit = offset + _searchBytes;
  _Frame? first;
  var lost = true;
  while (offset + 7 <= window.length) {
    if (first == null && offset > limit) return;
    final frame = lost ? await confirmed(offset, first) : await at(offset);
    if (frame == null || !frame.follows(first)) {
      // Step byte by byte until frames line up again.
      if (lost) offset++;
      lost = true;
      continue;
    }
    if (offset + frame.length > window.length) return;
    if (!window.holds(offset, frame.length)) await window.load(offset);
    first ??= frame;
    lost = false;
    yield (offset, frame, window);
    offset += frame.length;
  }
}

/// An encoder's first MP3 frame may hold only the file's length.
bool _describes(_Frame frame, Uint8List b, int o) {
  if (frame.kind != FrameKind.mp3) return false;
  bool tag(int at, String text) =>
      at + 4 <= frame.length &&
      String.fromCharCodes(b, o + at, o + at + 4) == text;
  return tag(4 + frame.side, 'Xing') ||
      tag(4 + frame.side, 'Info') ||
      tag(36, 'VBRI');
}

Future<T> _open<T>(File file, Future<T> Function(_Window window) read) async {
  final input = await file.open();
  try {
    return await read(_Window(input, await input.length()));
  } finally {
    await input.close();
  }
}

/// Null when [file] is not plain MP3 or ADTS frames. Names are not trusted.
Future<FrameKind?> frameKind(File file) => _open(file, (window) async {
  await window.load(0);
  final head = String.fromCharCodes(window.bytes.take(12));
  // Containers can hold bytes that look like a frame.
  if (head.startsWith('RIFF') ||
      head.startsWith('OggS') ||
      head.startsWith('fLaC') ||
      head.startsWith('FORM') ||
      head.startsWith('caff') ||
      head.startsWith('ftyp', min(4, head.length))) {
    return null;
  }
  await for (final (_, frame, _) in _frames(window)) {
    return frame.kind;
  }
  return null;
});

/// Counts the frames that hold sound.
Future<FrameCount> countFrames(File file) => _open(file, (window) async {
  var frames = 0;
  var time = Duration.zero;
  await for (final (offset, frame, _) in _frames(window)) {
    if (frames == 0 && _describes(frame, window.bytes, window.index(offset))) {
      continue;
    }
    frames++;
    time = _time(frames, frame);
  }
  return (frames: frames, duration: time);
});

Duration _time(int frames, _Frame frame) => Duration(
  microseconds:
      frames *
      frame.samples *
      Duration.microsecondsPerSecond ~/
      frame.sampleRate,
);

/// Copies the frames that cover [start] to [end] into a new file without
/// decoding them. MP3 copies get a header with their length, because players
/// would otherwise guess it from the first frame. Tags are left out.
Future<FrameCount> cutFrames(
  File input,
  File output, {
  required Duration start,
  required Duration end,
  required bool Function() cancelled,
  required void Function(double fraction) progress,
}) => _open(input, (window) async {
  final sink = await output.open(mode: FileMode.writeOnly);
  try {
    final pending = BytesBuilder(copy: false);
    final offsets = <int>[];
    _Frame? first;
    var header = Uint8List(0);
    var steady = true;
    var index = -1;
    var written = 0;
    // The latest frames before the part, which its first one may reach into.
    final earlier = <Uint8List>[];
    Future<void> flush() async {
      if (cancelled()) throw AppFailure.cancelled;
      await sink.writeFrom(pending.takeBytes());
    }

    await for (final (offset, frame, _) in _frames(window)) {
      final at = window.index(offset);
      if (index < 0 && _describes(frame, window.bytes, at)) continue;
      index++;
      if (index % 512 == 0) {
        if (cancelled()) throw AppFailure.cancelled;
        progress(offset / window.length);
      }
      if (_time(index, frame) >= end) break;
      final bytes = Uint8List.fromList(
        Uint8List.sublistView(window.bytes, at, at + frame.length),
      );
      if (_time(index + 1, frame) <= start) {
        if (frame.kind == FrameKind.mp3) earlier.add(bytes);
        if (earlier.length > _reachFrames) earlier.removeAt(0);
        continue;
      }
      void add(Uint8List bytes) {
        offsets.add(written);
        pending.add(bytes);
        written += bytes.length;
      }

      if (first == null) {
        first = frame;
        if (frame.kind == FrameKind.mp3) {
          header = _lengthFrame(bytes, frame);
          pending.add(header);
          written = header.length;
          _lead(bytes, frame, earlier).forEach(add);
        }
      }
      steady = steady && frame.bitrate == first.bitrate;
      add(bytes);
      if (pending.length >= 1 << 18) await flush();
    }
    if (first == null) throw AppFailure.unsupported;
    await flush();
    if (header.isNotEmpty) {
      _describe(header, first, offsets, written, steady: steady);
      await sink.setPosition(0);
      await sink.writeFrom(header);
    }
    await sink.flush();
    return (frames: offsets.length, duration: _time(offsets.length, first));
  } finally {
    await sink.close();
  }
});

/// Enough frames for the 511 bytes that one can reach back, at any bitrate.
const _reachFrames = 32;

/// An MP3 frame can keep part of its sound in the frames before it. Returns
/// those that [frame] needs, silenced so that only their bytes are used. The
/// copy then starts with a moment of silence instead of losing sound.
List<Uint8List> _lead(Uint8List frame, _Frame header, List<Uint8List> before) {
  final side = 4 + (header.crc ? 2 : 0);
  var needed = header.mpeg1
      ? frame[side] << 1 | frame[side + 1] >> 7
      : frame[side];
  final lead = <Uint8List>[];
  for (final bytes in before.reversed) {
    if (needed <= 0) break;
    final info = _Frame.parse(bytes, 0)!;
    final start = 4 + (info.crc ? 2 : 0) + info.side;
    needed -= bytes.length - start;
    bytes.fillRange(4, start, 0);
    if (info.crc) {
      // Kept, because dropping it would move the bytes others count back to.
      final crc = _crc(bytes, start);
      bytes
        ..[4] = crc >> 8
        ..[5] = crc & 0xFF;
    }
    lead.insert(0, bytes);
  }
  return lead;
}

/// An MP3 frame's checksum, over half its header and its side information.
int _crc(Uint8List bytes, int end) {
  var crc = 0xFFFF;
  for (var i = 2; i < end; i++) {
    if (i == 4 || i == 5) continue;
    crc ^= bytes[i] << 8;
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc << 1 ^ (crc & 0x8000 != 0 ? 0x8005 : 0)) & 0xFFFF;
    }
  }
  return crc;
}

/// An empty frame like [first], large enough for the length header.
Uint8List _lengthFrame(Uint8List first, _Frame frame) {
  final header = Uint8List.fromList(first.sublist(0, 4));
  header[1] |= 1;
  for (var bits = 1; bits < 15; bits++) {
    header[2] = bits << 4 | header[2] & 0x0C;
    final parsed = _Frame.parse(Uint8List(7)..setRange(0, 4, header), 0)!;
    if (parsed.length >= 4 + frame.side + 116) {
      return Uint8List(parsed.length)..setRange(0, 4, header);
    }
  }
  throw AppFailure.unsupported;
}

/// Writes the frame count, file size and a table of a hundred seek points.
void _describe(
  Uint8List header,
  _Frame frame,
  List<int> offsets,
  int size, {
  required bool steady,
}) {
  final at = 4 + frame.side;
  header.setAll(at, (steady ? 'Info' : 'Xing').codeUnits);
  ByteData.sublistView(header)
    ..setUint32(at + 4, 7)
    ..setUint32(at + 8, offsets.length)
    ..setUint32(at + 12, size);
  for (var i = 0; i < 100; i++) {
    header[at + 16 + i] = offsets[offsets.length * i ~/ 100] * 256 ~/ size;
  }
}
