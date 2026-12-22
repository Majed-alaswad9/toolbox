import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import '../../../core/services/errors.dart';
import '../../videos/data/wav_reader.dart';
import '../domain/audio_trim.dart';
import 'loudness.dart';
import 'resampler.dart';

/// A 16-bit WAV file that grows one sound at a time.
final class SoundJoiner {
  SoundJoiner(this.file, {required this.sampleRate, required this.channels});
  final File file;
  final int sampleRate;
  final int channels;
  int _frames = 0;

  static const _header = 44;

  Duration get duration => Duration(
    microseconds: _frames * Duration.microsecondsPerSecond ~/ sampleRate,
  );

  /// Adds [gap] of silence and then the sound of the 16-bit WAV file [wav],
  /// at this file's rate and channels. [level] also evens out its loudness.
  /// Works in another isolate, which cancelling kills.
  Future<void> add(
    File wav, {
    Duration gap = Duration.zero,
    bool level = false,
    required bool Function() cancelled,
    required void Function(double fraction) progress,
  }) async {
    final info = await wavInfo(wav);
    if (info == null || info.channels > 2) throw AudioFailure.merge;
    if (_frames == 0) await file.writeAsBytes(Uint8List(_header));
    final silence =
        gap.inMicroseconds * sampleRate ~/ Duration.microsecondsPerSecond;
    _frames +=
        silence +
        await _run(
          (
            input: wav.path,
            info: info,
            output: file.path,
            sampleRate: sampleRate,
            channels: channels,
            silence: silence,
            level: level,
          ),
          cancelled: cancelled,
          progress: progress,
        );
  }

  /// Adds silence until the file is at least [length] long.
  Future<void> pad(Duration length) async {
    final missing =
        length.inMicroseconds * sampleRate ~/ Duration.microsecondsPerSecond -
        _frames;
    if (_frames == 0 || missing <= 0) return;
    await file.writeAsBytes(
      Uint8List(missing * channels * 2),
      mode: FileMode.append,
    );
    _frames += missing;
  }

  /// Writes the header, whose sizes are only known now.
  Future<void> finish() async {
    final size = _frames * channels * 2;
    final header = ByteData(_header)
      ..setUint32(0, 0x52494646) // RIFF
      ..setUint32(4, 36 + size, Endian.little)
      ..setUint32(8, 0x57415645) // WAVE
      ..setUint32(12, 0x666D7420) // fmt
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little)
      ..setUint16(22, channels, Endian.little)
      ..setUint32(24, sampleRate, Endian.little)
      ..setUint32(28, sampleRate * channels * 2, Endian.little)
      ..setUint16(32, channels * 2, Endian.little)
      ..setUint16(34, 16, Endian.little)
      ..setUint32(36, 0x64617461) // data
      ..setUint32(40, size, Endian.little);
    final sink = await file.open(mode: FileMode.append);
    try {
      await sink.setPosition(0);
      await sink.writeFrom(header.buffer.asUint8List());
      await sink.flush();
    } finally {
      await sink.close();
    }
  }
}

typedef _Job = ({
  String input,
  WavInfo info,
  String output,
  int sampleRate,
  int channels,
  int silence,
  bool level,
});

/// Completes only after the isolate has exited, so its files can be removed.
Future<int> _run(
  _Job job, {
  required bool Function() cancelled,
  required void Function(double fraction) progress,
}) async {
  final port = ReceivePort();
  final Isolate isolate;
  try {
    isolate = await Isolate.spawn(
      _append,
      (port.sendPort, job),
      onExit: port.sendPort,
      onError: port.sendPort,
    );
  } catch (_) {
    port.close();
    rethrow;
  }
  var killed = false;
  int? frames;
  Exception? failure;
  await for (final message in port) {
    switch (message) {
      case final double done:
        if (!killed && cancelled()) {
          killed = true;
          isolate.kill(priority: Isolate.immediate);
        } else if (!killed) {
          progress(done);
        }
      case final int written:
        frames = written;
      case final Exception error:
        failure = error;
      case null:
        port.close();
      default:
        // Uncaught errors arrive as two strings.
        failure ??= AudioFailure.merge;
    }
  }
  if (killed || cancelled()) throw AppFailure.cancelled;
  if (failure != null) throw failure;
  return frames ?? (throw AudioFailure.merge);
}

void _append((SendPort, _Job) message) {
  final (port, job) = message;
  try {
    port.send(_write(job, port.send));
  } catch (error) {
    port.send(
      AppFailure.from(error) == AppFailure.storageFull
          ? AppFailure.storageFull
          : AudioFailure.merge,
    );
  }
}

/// Returns how many frames of sound were written after the silence.
int _write(_Job job, void Function(double fraction) progress) {
  final (:input, :info, :output, :sampleRate, :channels, :silence, :level) =
      job;
  final sound = SoundReader(File(input), info, channels);
  final sink = File(output).openSync(mode: FileMode.append);
  try {
    final size = channels * 2;
    for (var left = silence * size; left > 0;) {
      final piece = Uint8List(min(left, 1 << 20));
      sink.writeFromSync(piece);
      left -= piece.length;
    }
    final measured = level ? .3 : 0.0;
    final gain = level
        ? levellingGain(sound, (done) => progress(measured * done))
        : 1.0;
    // Two seconds at a time.
    final step = sampleRate * 2;
    final resampler = sampleRate == info.sampleRate
        ? null
        : Resampler(sound, sampleRate);
    final total = resampler?.frames ?? sound.frames;
    for (var at = 0; at < total;) {
      final count = min(step, total - at);
      final samples = resampler?.read(at, count) ?? sound.read(at, count);
      final pcm = Int16List(samples.length);
      for (var i = 0; i < pcm.length; i++) {
        pcm[i] = (samples[i] * gain).round().clamp(-32768, 32767);
      }
      sink.writeFromSync(pcm.buffer.asUint8List());
      at += count;
      progress(measured + (1 - measured) * at / total);
    }
    sink.flushSync();
    return total;
  } finally {
    sink.closeSync();
    sound.close();
  }
}
