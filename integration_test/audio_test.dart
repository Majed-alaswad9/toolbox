import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/features/audio/data/local_audio_convert.dart';
import 'package:toolix/features/audio/data/local_audio_merge.dart';
import 'package:toolix/features/audio/data/sound_files.dart';
import 'package:toolix/features/audio/domain/audio_convert.dart';
import 'package:toolix/features/audio/domain/audio_merge.dart';
import 'package:toolix/features/audio/domain/audio_trim.dart';

import '../test/sound_fixtures.dart';

const _ms = Duration(milliseconds: 1);

/// The pitch between two times of a 16-bit WAV file, from how often its first
/// channel rises through zero.
double _pitch(Uint8List wav, Duration from, Duration to) {
  final data = ByteData.sublistView(wav);
  final channels = data.getUint16(22, Endian.little);
  final rate = data.getUint32(24, Endian.little);
  final start = latin1.decode(wav).indexOf('data') + 8;
  int sample(int frame) =>
      data.getInt16(start + frame * channels * 2, Endian.little);
  int frame(Duration time) => time.inMilliseconds * rate ~/ 1000;
  var rises = 0;
  for (var i = frame(from) + 1; i < frame(to); i++) {
    if (sample(i - 1) < 0 && sample(i) >= 0) rises++;
  }
  return rises / ((to - from).inMilliseconds / 1000);
}

/// Takes the AAC frames out of an M4A and gives each its own ADTS header.
Uint8List _raw(Uint8List m4a) {
  final data = ByteData.sublistView(m4a);
  final text = latin1.decode(m4a);
  final sizes = text.indexOf('stsz') + 4;
  // iOS writes 32-bit offsets and Android 64-bit ones. The only track's
  // frames follow each other from the first offset.
  final wide = text.indexOf('co64');
  var at = wide < 0
      ? data.getUint32(text.indexOf('stco') + 12)
      : data.getUint64(wide + 12);
  return join([
    for (var i = 0; i < data.getUint32(sizes + 8); i++)
      () {
        final size = data.getUint32(sizes + 12 + i * 4);
        final frame = adtsFrame(0, payload: size)
          ..setAll(7, Uint8List.sublistView(m4a, at, at + size));
        at += size;
        return frame;
      }(),
  ]);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final services = configureDependencies();
  final audio = services<AudioRepository>();
  final converter = services<AudioConverter>() as LocalAudioConvert;
  final merger = services<AudioMerger>() as LocalAudioMerge;
  tearDownAll(services.reset);
  late Directory folder;
  setUp(() async => folder = await Directory.systemTemp.createTemp());
  tearDown(() => folder.delete(recursive: true));

  Future<AudioSource> open(String path) async => audio.open(
    (name: 'sound', path: path, bytes: await File(path).length()),
    cancelled: () => false,
    progress: (_) {},
  );
  Future<AudioSource> write(String name, Uint8List bytes) async =>
      open((await File('${folder.path}/$name').writeAsBytes(bytes)).path);
  Future<AudioFile> save(AudioSource source, int start, int end, ClipFormat f) {
    final trim = AudioTrim.whole(source)
        .endingAt(_ms * end)
        .startingAt(_ms * start)
        .choose(f);
    return audio.trim(
      trim,
      cancelled: () => false,
      progress: (_) {},
      committing: () {},
    );
  }

  /// Seconds two and three of the tones, however they were saved.
  Future<void> expectTones(AudioFile copy) async {
    final source = await open(copy.path);
    debugPrint('${copy.name} ${copy.bytes} bytes ${source.duration}');
    expect(source.duration.inMilliseconds, closeTo(2000, 120));
    final wav = await File(
      copy.name.endsWith('.wav')
          ? copy.path
          : (await save(source, 0, 1900, ClipFormat.wav)).path,
    ).readAsBytes();
    expect(_pitch(wav, _ms * 200, _ms * 800), closeTo(660, 12));
    expect(_pitch(wav, _ms * 1200, _ms * 1800), closeTo(880, 12));
  }

  testWidgets('trim WAV, M4A, copied AAC and raw AAC', (tester) async {
    final tones = toneWav([440, 660, 880, 1100]);
    final source = await write('in.wav', tones);
    expect(source.duration.inMilliseconds, closeTo(4000, 1));
    expect(source.container, SoundContainer.wav);
    expect(source.waveform.peaks, hasLength(80));
    // 12000 of 32768, on a scale of 255.
    expect(source.waveform.peaks, everyElement(closeTo(93, 1)));

    await expectTones(await save(source, 1000, 3000, ClipFormat.wav));
    final encoded = await save(source, 1000, 3000, ClipFormat.m4a);
    await expectTones(encoded);

    // The whole file as AAC, then the same part copied without encoding.
    final aac = await open((await save(source, 0, 3900, ClipFormat.m4a)).path);
    expect(aac.track.aac, isTrue);
    await expectTones(await save(aac, 1000, 3000, ClipFormat.m4a));

    final raw = await write(
      'in.aac',
      _raw(await File(aac.file.path).readAsBytes()),
    );
    expect(raw.container, SoundContainer.adts);
    expect(raw.duration.inMilliseconds, closeTo(3900, 120));
    await expectTones(await save(raw, 1000, 3000, ClipFormat.m4a));
    await expectTones(await save(raw, 1000, 3000, ClipFormat.wav));

    expect(await File(source.file.path).readAsBytes(), tones);
    expect(await audio.recent(), hasLength(5));
  });

  testWidgets('an MP3 copy opens with its new length', (tester) async {
    final source = await write(
      'in.mp3',
      join([id3Tag(), for (var i = 0; i < 200; i++) silentMp3Frame()]),
    );
    expect(source.container, SoundContainer.mp3);
    expect(source.duration.inMilliseconds, closeTo(5224, 60));
    for (final format in ClipFormat.values) {
      final copy = await open((await save(source, 1000, 3000, format)).path);
      debugPrint('${format.label} ${copy.duration}');
      expect(copy.duration.inMilliseconds, closeTo(2000, 120));
      expect(copy.waveform.peaks, everyElement(0));
    }
  });

  testWidgets('listening plays only the chosen part', (tester) async {
    final source = await write('in.wav', toneWav([440, 660, 880, 1100]));
    final part = AudioTrim.whole(source)
        .endingAt(_ms * 2000)
        .startingAt(_ms * 1000);
    await audio.play(part);
    final times = <Duration>[];
    final watch = Stopwatch()..start();
    while (watch.elapsed < const Duration(seconds: 6)) {
      final time = await audio.position();
      if (time == null) break;
      times.add(time);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    debugPrint('played $times in ${watch.elapsed}');
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    expect(times.first, greaterThanOrEqualTo(_ms * 990));
    expect(times.last, greaterThan(_ms * 1700));
    expect(times.last, lessThan(_ms * 2100));

    await audio.play(part);
    expect(await audio.position(), isNotNull);
    await audio.stop();
    expect(await audio.position(), isNull);
  });

  testWidgets('files without readable sound are refused', (tester) async {
    await expectLater(
      write('in.mp3', Uint8List.fromList(List.filled(5000, 7))),
      throwsA(anyOf(AppFailure.unsupported, AudioFailure.noSound)),
    );
  });

  /// Converts and checks the length, the container and each second's pitch.
  Future<({AudioFile copy, double kbps})> convert(
    String path,
    AudioConversion conversion,
    List<int> tones,
  ) async {
    converter.choose = () async => [(name: 'sound', path: path)];
    final picked = await converter.pick(limit: 20);
    expect(picked.failure, isNull);
    final source = picked.sources.single;
    final copy = await converter.convert(
      source,
      conversion,
      cancelled: () => false,
      progress: (_) {},
    );
    final opened = await open(copy.path);
    final kbps = copy.bytes * 8 / opened.duration.inMilliseconds;
    debugPrint(
      '${source.track} ${source.container.name} to '
      '${conversion.format.label} ${conversion.kbps(source)} kbps: '
      '${copy.bytes} bytes, ${opened.duration}, ${kbps.round()} kbps',
    );
    expect(opened.duration.inMilliseconds, closeTo(tones.length * 1000, 120));
    expect(opened.track.channels, source.track.channels);
    expect(await soundContainer(File(copy.path)), switch (conversion.format) {
      ClipFormat.mp3 => SoundContainer.mp3,
      ClipFormat.m4a => SoundContainer.m4a,
      ClipFormat.wav => SoundContainer.wav,
    });
    final wav = await File(
      conversion.format == ClipFormat.wav
          ? copy.path
          : (await save(
              opened,
              0,
              opened.duration.inMilliseconds - 100,
              ClipFormat.wav,
            )).path,
    ).readAsBytes();
    for (final (second, tone) in tones.indexed) {
      expect(
        _pitch(wav, _ms * (second * 1000 + 200), _ms * (second * 1000 + 800)),
        closeTo(tone, 12),
      );
    }
    return (copy: copy, kbps: kbps);
  }

  testWidgets('convert between WAV, MP3 and M4A at each quality', (
    tester,
  ) async {
    const tones = [440, 660, 880];
    final input = File('${folder.path}/in.wav');
    final bytes = toneWav(tones);
    await input.writeAsBytes(bytes);
    final sizes = <ClipFormat, List<int>>{};
    for (final format in [ClipFormat.mp3, ClipFormat.m4a]) {
      for (final quality in AudioQuality.values) {
        final (:copy, :kbps) = await convert(
          input.path,
          AudioConversion(format: format, quality: quality),
          tones,
        );
        if (format == ClipFormat.mp3) {
          expect(kbps, closeTo(quality.mp3, quality.mp3 * .1));
        }
        (sizes[format] ??= []).add(copy.bytes);
        if (quality != AudioQuality.balanced) continue;
        // Back to WAV, and across to the other compressed format.
        await convert(
          copy.path,
          const AudioConversion(format: ClipFormat.wav),
          tones,
        );
        await convert(
          copy.path,
          AudioConversion(
            format: format == ClipFormat.mp3 ? ClipFormat.m4a : ClipFormat.mp3,
          ),
          tones,
        );
      }
    }
    for (final [small, balanced, high] in sizes.values) {
      expect(small, lessThan(balanced));
      expect(balanced, lessThan(high));
    }
    expect(await input.readAsBytes(), bytes);
  });

  testWidgets('convert unusual sample rates and mono', (tester) async {
    for (final (rate, channels) in [
      (8000, 1),
      (16000, 1),
      (22050, 2),
      (48000, 2),
      (96000, 2),
    ]) {
      final input = File('${folder.path}/$rate.wav');
      await input.writeAsBytes(
        toneWav([440, 660], rate: rate, channels: channels),
      );
      for (final format in [ClipFormat.mp3, ClipFormat.m4a]) {
        for (final quality in AudioQuality.values) {
          await convert(
            input.path,
            AudioConversion(format: format, quality: quality),
            [440, 660],
          );
        }
      }
    }
  });

  testWidgets('cancelling a conversion leaves nothing behind', (tester) async {
    final input = File('${folder.path}/in.wav');
    await input.writeAsBytes(toneWav([for (var i = 0; i < 60; i++) 440]));
    for (final format in [ClipFormat.mp3, ClipFormat.m4a]) {
      final before = await converter.recent();
      converter.choose = () async => [(name: 'sound', path: input.path)];
      final source = (await converter.pick(limit: 1)).sources.single;
      var stop = false;
      final run = converter.convert(
        source,
        AudioConversion(format: format),
        cancelled: () => stop,
        progress: (_) => stop = true,
      );
      await expectLater(run, throwsA(AppFailure.cancelled));
      expect(await converter.recent(), before);
    }
  });

  /// Picks [paths] in order.
  Future<List<ConvertSource>> choose(List<String> paths) async {
    merger.choose = () async => [
      for (final path in paths) (name: path.split('/').last, path: path),
    ];
    final picked = await merger.pick(limit: audioMergeLimit);
    expect(picked.failure, isNull);
    return picked.sources;
  }

  testWidgets('decoding adds no silence', (tester) async {
    // Half a second of silence, one second of sound, half a second of silence.
    for (final rate in [44100, 48000, 22050]) {
      final bytes = toneWav([440, 440], rate: rate);
      final samples = Int16List.sublistView(bytes, 44);
      samples.fillRange(0, rate, 0);
      samples.fillRange(rate * 3, samples.length, 0);
      final file = File('${folder.path}/$rate.wav');
      await file.writeAsBytes(bytes);
      for (final format in [ClipFormat.mp3, ClipFormat.m4a]) {
        converter.choose = () async => [(name: 'sound', path: file.path)];
        Future<AudioFile> run(ClipFormat format) async => converter.convert(
          (await converter.pick(limit: 1)).sources.single,
          AudioConversion(format: format),
          cancelled: () => false,
          progress: (_) {},
        );
        final coded = await run(format);
        converter.choose = () async => [(name: 'sound', path: coded.path)];
        final decoded = await File((await run(ClipFormat.wav)).path)
            .readAsBytes();
        final sound = Int16List.sublistView(
          decoded,
          latin1.decode(decoded).indexOf('data') + 8,
        );
        double time(int sample) => sample / 2 / rate * 1000;
        final from = time(sound.indexWhere((s) => s.abs() > 3000));
        final to = time(sound.lastIndexWhere((s) => s.abs() > 3000));
        debugPrint(
          '$rate ${format.label} sound $from to $to of ${time(sound.length)}',
        );
        // Android's AAC encoder states a delay of 1600 frames where 2048 are
        // there, so its M4A files keep 448 frames of silence at the start.
        final late = Platform.isAndroid && format == ClipFormat.m4a
            ? 448 / rate * 1000
            : 0;
        expect(from, closeTo(500 + late, 3));
        expect(to, closeTo(1500 + late, 3));
        // They don't state how much of the last block is silence either.
        expect(time(sound.length), closeTo(2000, late + 1024 / rate * 1000));
      }
    }
  });

  testWidgets('merge every format into every format', (tester) async {
    Future<String> tone(String name, int hertz, int rate, int channels) async {
      final file = File('${folder.path}/$name.wav');
      await file.writeAsBytes(
        toneWav([hertz, hertz], rate: rate, channels: channels),
      );
      return file.path;
    }

    Future<String> encoded(String path, ClipFormat format) async =>
        (await convert(path, AudioConversion(format: format), [
          for (final name in [path.split('/').last.split('.').first]) ...[
            int.parse(name),
            int.parse(name),
          ],
        ])).copy.path;

    final wav = await tone('440', 440, 44100, 2);
    final mp3 = await encoded(await tone('660', 660, 22050, 1), ClipFormat.mp3);
    final m4a = await encoded(await tone('880', 880, 48000, 2), ClipFormat.m4a);
    final original = await File(wav).readAsBytes();
    final sources = await choose([mp3, wav, m4a]);
    expect(sources, hasLength(3));
    for (final format in ClipFormat.values) {
      for (final level in [false, true]) {
        final job = AudioMerge(
          sources: sources,
          format: format,
          gap: const Duration(seconds: 1),
          level: level,
        );
        expect((job.sampleRate, job.channels), (48000, 2));
        final watch = Stopwatch()..start();
        final copy = await merger.merge(
          job,
          cancelled: () => false,
          progress: (_) {},
          committing: () {},
        );
        final opened = await open(copy.path);
        debugPrint(
          '${format.label} level $level: ${copy.bytes} bytes, about '
          '${job.bytes}, ${opened.duration} in ${watch.elapsed}',
        );
        expect(opened.duration.inMilliseconds, closeTo(8000, 60));
        expect(opened.track.sampleRate, 48000);
        expect(opened.track.channels, 2);
        final sound = await File(
          format == ClipFormat.wav
              ? copy.path
              : (await save(opened, 0, 7700, ClipFormat.wav)).path,
        ).readAsBytes();
        for (final (start, hertz) in [(0, 660), (3000, 440), (6000, 880)]) {
          expect(
            _pitch(sound, _ms * (start + 300), _ms * (start + 1600)),
            closeTo(hertz, 12),
          );
        }
        // The slots in the middle of each silence.
        final peaks = opened.waveform.peaks;
        expect(peaks.sublist(46, 57), everyElement(lessThan(3)));
        expect(peaks.sublist(108, 116), everyElement(lessThan(3)));
      }
    }
    expect(await File(wav).readAsBytes(), original);
  });

  testWidgets('merge without a gap stays continuous', (tester) async {
    final file = File('${folder.path}/440.wav');
    await file.writeAsBytes(toneWav([440, 440]));
    final m4a = await convert(
      file.path,
      const AudioConversion(format: ClipFormat.m4a),
      [440, 440],
    );
    final mp3 = await convert(file.path, const AudioConversion(), [440, 440]);
    for (final path in [m4a.copy.path, mp3.copy.path]) {
      final twin = '${folder.path}/twin.${path.split('.').last}';
      await File(path).copy(twin);
      final sources = await choose([path, twin]);
      final copy = await merger.merge(
        AudioMerge(sources: sources, format: ClipFormat.wav),
        cancelled: () => false,
        progress: (_) {},
        committing: () {},
      );
      final opened = await open(copy.path);
      final around = opened.waveform.peaks.sublist(34, 48);
      debugPrint('${path.split('.').last} ${opened.duration} peaks $around');
      expect(opened.duration.inMilliseconds, closeTo(4000, 60));
      expect(around, everyElement(greaterThan(60)));
    }
  });

  testWidgets('an MP3 always decodes to the same length', (tester) async {
    final file = File('${folder.path}/in.wav');
    await file.writeAsBytes(toneWav([440, 440]));
    final mp3 = await convert(file.path, const AudioConversion(), [440, 440]);
    final source = (await choose([mp3.copy.path])).single;
    final sizes = <int>[];
    for (var i = 0; i < 20; i++) {
      final copy = await converter.convert(
        source,
        const AudioConversion(format: ClipFormat.wav),
        cancelled: () => false,
        progress: (_) {},
      );
      sizes.add(copy.bytes);
    }
    debugPrint('decoded sizes ${sizes.toSet()}');
    expect(sizes.toSet(), hasLength(1));
  });

  testWidgets('merge twenty files and time the slowest settings', (
    tester,
  ) async {
    final paths = <String>[];
    for (var i = 0; i < 20; i++) {
      final file = File('${folder.path}/$i.wav');
      await file.writeAsBytes(
        toneWav(List.filled(15, 300 + i * 20), rate: i.isEven ? 44100 : 48000),
      );
      paths.add(file.path);
    }
    final job = AudioMerge(sources: await choose(paths), level: true);
    final watch = Stopwatch()..start();
    var stop = false;
    Future<AudioFile> run() => merger.merge(
      job,
      cancelled: () => stop,
      progress: (value) => expect(value ?? 0, inInclusiveRange(0, 1)),
      committing: () {},
    );
    final opened = await open((await run()).path);
    debugPrint('20 files, ${opened.duration} in ${watch.elapsed}');
    expect(opened.duration.inSeconds, closeTo(300, 1));

    final before = await merger.recent();
    final second = expectLater(run(), throwsA(AppFailure.cancelled));
    await Future<void>.delayed(const Duration(seconds: 1));
    watch.reset();
    stop = true;
    await second;
    debugPrint('cancelled in ${watch.elapsed}');
    expect(await merger.recent(), before);
  });
}
