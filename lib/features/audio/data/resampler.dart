import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../../videos/data/wav_reader.dart';

/// Reads any part of a 16-bit WAV file as interleaved samples for [channels]
/// speakers. Everything outside the file is silence. Stereo is mixed down
/// only when a file decodes to more channels than its header states.
final class SoundReader {
  SoundReader(File file, this.info, this.channels) : _file = file.openSync();
  final WavInfo info;
  final int channels;
  final RandomAccessFile _file;

  int get frames => info.bytes ~/ (2 * info.channels);

  Float64List read(int from, int count) {
    final out = Float64List(count * channels);
    final first = max(0, from), last = min(frames, from + count);
    if (first >= last) return out;
    final size = info.channels * 2;
    _file.setPositionSync(info.start + first * size);
    final bytes = _file.readSync((last - first) * size);
    if (bytes.length != (last - first) * size) {
      throw const FileSystemException('The sound ended early');
    }
    final pcm = Int16List.sublistView(bytes);
    var to = (first - from) * channels;
    if (info.channels == channels) {
      for (final sample in pcm) {
        out[to++] = sample.toDouble();
      }
    } else if (channels == 2) {
      for (final sample in pcm) {
        out[to++] = sample.toDouble();
        out[to++] = sample.toDouble();
      }
    } else {
      for (var i = 0; i < pcm.length; i += 2) {
        out[to++] = (pcm[i] + pcm[i + 1]) / 2;
      }
    }
    return out;
  }

  void close() => _file.closeSync();
}

/// Changes the sample rate with a windowed sinc filter. Tones that the new
/// rate cannot hold are removed, not folded back as noise.
final class Resampler {
  Resampler(this._sound, this.sampleRate)
    : _half = (_reach / min(1, sampleRate / _sound.info.sampleRate)).ceil() {
    final scale = _cutoff * min(1, sampleRate / _sound.info.sampleRate);
    _weights = Float64List((_phases + 1) * _half * 2);
    for (var phase = 0; phase <= _phases; phase++) {
      final row = Float64List.sublistView(
        _weights,
        phase * _half * 2,
        (phase + 1) * _half * 2,
      );
      var sum = 0.0;
      for (var i = 0; i < row.length; i++) {
        final x = i - _half + 1 - phase / _phases;
        final edge = x / _half;
        if (edge.abs() >= 1) continue;
        final angle = pi * scale * x;
        row[i] =
            (x == 0 ? 1 : sin(angle) / angle) *
            _bessel(_beta * sqrt(1 - edge * edge));
        sum += row[i];
      }
      for (var i = 0; i < row.length; i++) {
        row[i] /= sum;
      }
    }
  }

  /// Zero crossings on each side, the share of the band that is kept, and how
  /// strongly the window suppresses the rest.
  static const _reach = 32, _cutoff = .93, _beta = 8.0;

  /// Filters between two samples. The ones in between are interpolated.
  static const _phases = 512;

  final SoundReader _sound;
  final int sampleRate;
  final int _half;
  late final Float64List _weights;

  int get frames =>
      (_sound.frames * sampleRate + _sound.info.sampleRate - 1) ~/
      _sound.info.sampleRate;

  Float64List read(int from, int count) {
    final channels = _sound.channels, rate = _sound.info.sampleRate;
    final base = from * rate ~/ sampleRate - _half + 1;
    final end = (from + count - 1) * rate ~/ sampleRate + _half + 1;
    final input = _sound.read(base, end - base);
    final out = Float64List(count * channels);
    final taps = _half * 2;
    for (var n = 0; n < count; n++) {
      final place = (from + n) * rate;
      final whole = place ~/ sampleRate;
      final phase = (place - whole * sampleRate) * _phases / sampleRate;
      final row = phase.floor(), part = phase - row;
      final start = (whole - _half + 1 - base) * channels;
      for (var c = 0; c < channels; c++) {
        var sum = 0.0;
        var at = row * taps, sample = start + c;
        for (var i = 0; i < taps; i++, at++, sample += channels) {
          final weight = _weights[at];
          sum +=
              input[sample] * (weight + part * (_weights[at + taps] - weight));
        }
        out[n * channels + c] = sum;
      }
    }
    return out;
  }

  static double _bessel(double x) {
    var sum = 1.0, term = 1.0;
    for (var k = 1; term > sum * 1e-12; k++) {
      term *= (x / (2 * k)) * (x / (2 * k));
      sum += term;
    }
    return sum;
  }
}
