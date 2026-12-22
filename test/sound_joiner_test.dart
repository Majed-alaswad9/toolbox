import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/features/audio/data/loudness.dart';
import 'package:toolix/features/audio/data/resampler.dart';
import 'package:toolix/features/audio/data/sound_joiner.dart';
import 'package:toolix/features/audio/domain/audio_trim.dart';
import 'package:toolix/features/videos/data/wav_reader.dart';

import 'sound_fixtures.dart';

void main() {
  late Directory root;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('toolix-join-test-');
  });
  tearDown(() => root.delete(recursive: true));

  var count = 0;
  Future<File> write(Uint8List bytes) =>
      File('${root.path}/${count++}.wav').writeAsBytes(bytes);

  /// A 16-bit WAV file whose samples are [sample], from -1 to 1.
  Future<File> sound(
    double Function(int frame, int channel) sample, {
    required int frames,
    int rate = 48000,
    int channels = 1,
  }) {
    final bytes = Uint8List(44 + frames * channels * 2)
      ..setAll(0, toneWav([0], rate: rate, channels: channels).take(44));
    final data = ByteData.sublistView(bytes)
      ..setUint32(4, bytes.length - 8, Endian.little)
      ..setUint32(40, bytes.length - 44, Endian.little);
    for (var i = 0; i < frames; i++) {
      for (var c = 0; c < channels; c++) {
        data.setInt16(
          44 + (i * channels + c) * 2,
          (sample(i, c) * 32767).round(),
          Endian.little,
        );
      }
    }
    return write(bytes);
  }

  Future<SoundReader> reader(File file, {int? channels}) async {
    final info = (await wavInfo(file))!;
    final sound = SoundReader(file, info, channels ?? info.channels);
    addTearDown(sound.close);
    return sound;
  }

  Future<Int16List> samples(File file) async {
    final info = (await wavInfo(file))!;
    final bytes = await file.readAsBytes();
    return Int16List.fromList(
      Int16List.sublistView(
        Uint8List.fromList(bytes.sublist(info.start, info.start + info.bytes)),
      ),
    );
  }

  Future<File> join(
    List<File> inputs, {
    int rate = 44100,
    int channels = 2,
    Duration gap = Duration.zero,
    bool level = false,
  }) async {
    final joiner = SoundJoiner(
      File('${root.path}/${count++}.wav'),
      sampleRate: rate,
      channels: channels,
    );
    for (final (index, input) in inputs.indexed) {
      await joiner.add(
        input,
        gap: index == 0 ? Duration.zero : gap,
        level: level,
        cancelled: () => false,
        progress: (value) => expect(value, inInclusiveRange(0, 1)),
      );
    }
    await joiner.finish();
    expect((await wavInfo(joiner.file))!.duration, joiner.duration);
    return joiner.file;
  }

  group('joining', () {
    test('equal files follow each other sample by sample', () async {
      final a = await write(toneWav([440])), b = await write(toneWav([660]));
      final joined = await samples(await join([a, b, a]));
      expect(joined, [
        ...await samples(a),
        ...await samples(b),
        ...await samples(a),
      ]);
    });

    test('silence goes only between files', () async {
      final a = await write(toneWav([440])), b = await write(toneWav([660]));
      final joined = await samples(
        await join([a, b], gap: const Duration(milliseconds: 500)),
      );
      expect(joined.length, 2 * (2 * 44100 + 22050));
      expect(joined.sublist(0, 88200), await samples(a));
      expect(joined.sublist(88200, 88200 + 44100), everyElement(0));
      expect(joined.sublist(88200 + 44100), await samples(b));
    });

    test('mono plays from both speakers and rates are matched', () async {
      final mono = await write(toneWav([440, 440], rate: 16000, channels: 1));
      final stereo = await write(toneWav([660]));
      final joined = await samples(await join([mono, stereo]));
      expect(joined.length, 2 * 3 * 44100);
      for (var i = 0; i < 2 * 44100; i += 97) {
        expect(joined[i * 2], joined[i * 2 + 1]);
      }
    });

    test('stereo is mixed down for a mono file', () async {
      final file = await sound(
        (_, channel) => channel == 0 ? .5 : .1,
        frames: 100,
        channels: 2,
      );
      final mixed = await samples(await join([file], rate: 48000, channels: 1));
      expect(mixed, everyElement(closeTo(.3 * 32767, 1)));
    });

    test('cancelling stops and a broken file fails', () async {
      final long = await write(toneWav(List.filled(20, 440)));
      final joiner = SoundJoiner(
        File('${root.path}/out.wav'),
        sampleRate: 48000,
        channels: 2,
      );
      var stop = false;
      await expectLater(
        joiner.add(long, cancelled: () => stop, progress: (_) => stop = true),
        throwsA(AppFailure.cancelled),
      );
      await expectLater(
        joiner.add(
          await write(Uint8List(50)),
          cancelled: () => false,
          progress: (_) {},
        ),
        throwsA(AudioFailure.merge),
      );
    });
  });

  group('resampling', () {
    /// How far a tone at the new rate is from the ideal one, in dB.
    Future<double> error(int from, int to, double hertz) async {
      final file = await sound(
        (i, _) => .5 * sin(2 * pi * hertz * i / from),
        frames: from,
        rate: from,
      );
      final resampler = Resampler(await reader(file), to);
      expect(resampler.frames, to);
      final out = resampler.read(0, to);
      var noise = 0.0, signal = 0.0;
      // The filter needs a moment at either end.
      for (var i = to ~/ 10; i < to * 9 ~/ 10; i++) {
        final ideal = .5 * 32767 * sin(2 * pi * hertz * i / to);
        noise += pow(out[i] - ideal, 2);
        signal += ideal * ideal;
      }
      return 10 * log(noise / signal) / ln10;
    }

    test('tones keep their pitch, level and timing', () async {
      for (final (from, to) in [
        (44100, 48000),
        (22050, 44100),
        (8000, 48000),
        (96000, 48000),
        (48000, 44100),
      ]) {
        for (final share in [.02, .2, .38]) {
          final hertz = min(from, to) * share;
          expect(
            await error(from, to, hertz),
            lessThan(-70),
            reason: '$from $to',
          );
        }
      }
    });

    test('tones above the new range disappear', () async {
      final file = await sound(
        (i, _) => .5 * sin(2 * pi * 30000 * i / 96000),
        frames: 96000,
        rate: 96000,
      );
      final out = Resampler(await reader(file), 48000).read(5000, 30000);
      expect(out.reduce((a, b) => max(a.abs(), b.abs())), lessThan(8));
    });

    test('pieces join without a seam', () async {
      final file = await sound(
        (i, c) => .5 * sin(i * (c + 1) / 9),
        frames: 5000,
        rate: 44100,
        channels: 2,
      );
      final resampler = Resampler(await reader(file), 48000);
      final whole = resampler.read(0, resampler.frames);
      final pieces = [
        for (var at = 0; at < resampler.frames; at += 777)
          ...resampler.read(at, min(777, resampler.frames - at)),
      ];
      expect(pieces, whole);
    });
  });

  group('loudness', () {
    Future<SoundLevel> measure(
      double Function(double seconds, int channel) amplitude, {
      int seconds = 10,
      int rate = 48000,
      int channels = 2,
    }) async => measureLevel(
      await reader(
        await sound(
          (i, c) => amplitude(i / rate, c) * sin(2 * pi * 997 * i / rate),
          frames: seconds * rate,
          rate: rate,
          channels: channels,
        ),
      ),
      (_) {},
    );
    double amplitude(double decibels) => pow(10, decibels / 20).toDouble();

    test('matches the values in BS.1770 and EBU Tech 3341', () async {
      for (final rate in [8000, 16000, 44100, 48000]) {
        final both = await measure((_, _) => amplitude(-23), rate: rate);
        expect(both.loudness, closeTo(-23, .1), reason: '$rate');
        expect(20 * log(both.peak) / ln10, closeTo(-23, .1));
      }
      // A full-scale tone in one channel of two.
      final one = await measure((_, channel) => channel == 0 ? 1 : 0);
      expect(one.loudness, closeTo(-3.01, .1));
      // Quiet parts do not count.
      final gated = await measure(
        (time, _) => amplitude(time < 10 || time >= 40 ? -36 : -23),
        seconds: 50,
      );
      expect(gated.loudness, closeTo(-23, .1));
      // Mono sound plays from both speakers.
      final mono = await measure((_, _) => amplitude(-23), channels: 1);
      expect(mono.loudness, closeTo(-23, .1));
    });

    test('files end up equally loud without distortion', () async {
      Future<File> tone(double decibels) => sound(
        (i, _) => amplitude(decibels) * sin(2 * pi * 997 * i / 48000),
        frames: 96000,
        channels: 2,
      );
      for (final (decibels, expected) in [
        (-30.0, -16.0),
        (-3.0, -16.0),
        (-16.0, -16.0),
        // Raised by the most that is allowed.
        (-50.0, -30.0),
      ]) {
        final file = await join(
          [await tone(decibels)],
          rate: 48000,
          level: true,
        );
        final (:loudness, peak: _) = measureLevel(await reader(file), (_) {});
        expect(loudness, closeTo(expected, .1));
      }
      // A quiet tone with one loud click has no room to grow.
      final click = await sound(
        (i, _) =>
            i == 40000 ? .8 : amplitude(-40) * sin(2 * pi * 997 * i / 48000),
        frames: 96000,
        channels: 2,
      );
      final level = measureLevel(
        await reader(await join([click], rate: 48000, level: true)),
        (_) {},
      );
      expect(20 * log(level.peak) / ln10, closeTo(-1, .05));
    });

    test('silence and very short sound are left alone', () async {
      final silent = await sound((_, _) => 0, frames: 48000);
      expect(levellingGain(await reader(silent), (_) {}), 1);
      final short = await sound((i, _) => .1 * sin(i / 8), frames: 100);
      expect(levellingGain(await reader(short), (_) {}), greaterThan(0));
    });
  });
}
