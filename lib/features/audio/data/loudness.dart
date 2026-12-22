import 'dart:math';

import 'resampler.dart';

/// Loudness as people hear it, in LUFS after ITU-R BS.1770-4, and the
/// highest sample as a share of full scale.
typedef SoundLevel = ({double loudness, double peak});

/// The loudness that levelled files aim for. It suits speech and music.
const targetLoudness = -16.0;

/// How much to multiply a sound by to bring it near [targetLoudness]. Its
/// peaks stay 1 dB below full scale, so a sound with sharp peaks can stay
/// quieter than the target but never distorts.
double levellingGain(SoundReader sound, void Function(double) progress) {
  final (:loudness, :peak) = measureLevel(sound, progress);
  if (loudness == double.negativeInfinity || peak == 0) return 1;
  final wanted = targetLoudness - loudness;
  final room = -1 - 20 * log(peak) / ln10;
  // Near silence is mostly noise, so it is not raised without limit.
  return pow(10, min(min(wanted, room), 20) / 20).toDouble();
}

SoundLevel measureLevel(SoundReader sound, void Function(double) progress) {
  final rate = sound.info.sampleRate, channels = sound.channels;
  final filters = [for (var c = 0; c < channels; c++) _Weighting(rate)];
  // Energy of every tenth of a second. Four of them make one block.
  final tenth = rate ~/ 10;
  final energies = <double>[];
  var peak = 0.0;
  for (var at = 0; at < sound.frames;) {
    final samples = sound.read(at, min(tenth * 20, sound.frames - at));
    final count = samples.length ~/ channels;
    for (var from = 0; from < count; from += tenth) {
      final to = min(count, from + tenth);
      var sum = 0.0;
      for (var i = from; i < to; i++) {
        for (var c = 0; c < channels; c++) {
          final sample = samples[i * channels + c] / 32768;
          peak = max(peak, sample.abs());
          final heard = filters[c].next(sample);
          sum += heard * heard;
        }
      }
      // Mono sound plays from both speakers.
      energies.add(sum / tenth * (channels == 1 ? 2 : 1));
    }
    at += count;
    progress(at / sound.frames);
  }
  final span = min(4, energies.length);
  final blocks = [
    for (var i = 0; i + span <= energies.length; i++)
      energies.skip(i).take(span).fold(0.0, (a, b) => a + b) / span,
  ];
  double loudness(double energy) => -.691 + 10 * log(energy) / ln10;
  double mean(Iterable<double> values) =>
      values.isEmpty ? 0 : values.reduce((a, b) => a + b) / values.length;
  // Pauses do not count: first those near silence, then the quiet rest.
  final audible = blocks.where((e) => e > 0 && loudness(e) > -70).toList();
  if (audible.isEmpty) {
    return (loudness: double.negativeInfinity, peak: peak);
  }
  final gate = loudness(mean(audible)) - 10;
  return (
    loudness: loudness(mean(audible.where((e) => loudness(e) > gate))),
    peak: peak,
  );
}

/// The two filters of BS.1770 for one channel: a boost above 1.7 kHz and a
/// cut below 40 Hz.
final class _Weighting {
  factory _Weighting(int rate) {
    var k = tan(pi * 1681.974450955533 / rate);
    var q = .7071752369554196;
    final high = pow(10, 3.999843853973347 / 20).toDouble();
    final middle = pow(high, .4996667741545416).toDouble();
    var a0 = 1 + k / q + k * k;
    final shelf = _Biquad(
      (high + middle * k / q + k * k) / a0,
      2 * (k * k - high) / a0,
      (high - middle * k / q + k * k) / a0,
      2 * (k * k - 1) / a0,
      (1 - k / q + k * k) / a0,
    );
    k = tan(pi * 38.13547087602444 / rate);
    q = .5003270373238773;
    a0 = 1 + k / q + k * k;
    return _Weighting._(
      shelf,
      _Biquad(1, -2, 1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0),
    );
  }
  _Weighting._(this._shelf, this._pass);
  final _Biquad _shelf;
  final _Biquad _pass;

  double next(double x) => _pass.next(_shelf.next(x));
}

final class _Biquad {
  _Biquad(this._b0, this._b1, this._b2, this._a1, this._a2);
  final double _b0, _b1, _b2, _a1, _a2;
  double _z1 = 0, _z2 = 0;

  double next(double x) {
    final y = _b0 * x + _z1;
    _z1 = _b1 * x - _a1 * y + _z2;
    _z2 = _b2 * x - _a2 * y;
    return y;
  }
}
