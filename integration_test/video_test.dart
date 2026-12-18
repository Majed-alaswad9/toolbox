import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/features/videos/domain/details.dart';
import 'package:toolix/features/videos/domain/merge.dart';
import 'package:toolix/features/videos/domain/video.dart';

import 'video_fixture.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final services = configureDependencies();
  final videos = services<VideoRepository>();
  tearDownAll(services.reset);
  testWidgets('native MP4 export keeps the input and records a smaller copy', (
    tester,
  ) async {
    final folder = await Directory.systemTemp.createTemp();
    addTearDown(() => folder.delete(recursive: true));
    final input = File('${folder.path}/in.mp4');
    final original = Uint8List.fromList(
      gzip.decode(base64Decode(videoFixture)),
    );
    await input.writeAsBytes(original);
    for (final quality in VideoQuality.values) {
      final copy = await videos.process(
        (path: input.path, name: 'in.mp4', bytes: original.length),
        quality,
        cancelled: () => false,
        progress: (_) {},
        committing: () {},
      );
      debugPrint('$quality saved ${copy.bytes} of ${original.length} bytes');
      final file = File(copy.path);
      expect(await file.length(), copy.bytes);
      expect(copy.bytes, inInclusiveRange(1, original.length - 1));
      final mp4 = latin1.decode(await file.readAsBytes());
      expect(mp4.substring(4, 8), 'ftyp');
      expect(mp4, contains('vide'));
      expect(mp4, contains('soun'));
      expect(mp4, contains('mp4a'));
      expect(
        (await services<HistoryStore>().recent(operation: 'video.compress'))
            .first
            .output,
        endsWith(copy.name),
      );
      expect(await input.readAsBytes(), original);
    }
  });
  for (final portrait in [false, true]) {
    testWidgets('resize video with audio, portrait=$portrait', (tester) async {
      final folder = await Directory.systemTemp.createTemp();
      addTearDown(() => folder.delete(recursive: true));
      final input = File('${folder.path}/in.mp4');
      final original = Uint8List.fromList(
        gzip.decode(base64Decode(videoFixture)),
      );
      if (portrait) {
        // First tkhd is the video track. Apply a 90 degree display matrix.
        final offset = latin1.decode(original).indexOf('tkhd') + 44;
        ByteData.sublistView(original, offset)
          ..setInt32(0, 0)
          ..setInt32(4, 1 << 16)
          ..setInt32(12, -1 << 16)
          ..setInt32(16, 0)
          ..setInt32(24, 360 << 16);
      }
      await input.writeAsBytes(original);
      final source = await videos.inspect(input.path);
      expect(
        source,
        portrait ? (width: 360, height: 640) : (width: 640, height: 360),
      );
      final job = VideoResize(source, VideoResolution.p480);
      final copy = await videos.process(
        (path: input.path, name: 'in.mp4', bytes: original.length),
        job,
        cancelled: () => false,
        progress: (_) {},
        committing: () {},
      );
      expect(
        await videos.inspect(copy.path),
        portrait ? (width: 480, height: 854) : (width: 854, height: 480),
      );
      final mp4 = latin1.decode(await File(copy.path).readAsBytes());
      expect(mp4, contains('mp4a'));
      expect(mp4, contains('soun'));
      expect(
        (await services<HistoryStore>().recent(operation: 'video.resize'))
            .first
            .output,
        endsWith(copy.name),
      );
      final smaller = await videos.process(
        copy,
        VideoResize(job.target, VideoResolution.p360),
        cancelled: () => false,
        progress: (_) {},
        committing: () {},
      );
      expect(await videos.inspect(smaller.path), source);
      expect(await input.readAsBytes(), original);
    });
  }
  for (final target
      in Platform.isAndroid
          ? [VideoFormat.webm]
          : [VideoFormat.mov, VideoFormat.m4v]) {
    testWidgets('convert MP4 to ${target.label} and back with audio', (
      tester,
    ) async {
      final folder = await Directory.systemTemp.createTemp();
      addTearDown(() => folder.delete(recursive: true));
      final input = File('${folder.path}/in.mp4');
      final original = Uint8List.fromList(
        gzip.decode(base64Decode(videoFixture)),
      );
      await input.writeAsBytes(original);
      final options = await videos.conversion(input.path);
      expect(options.input, VideoFormat.mp4);
      expect(options.audio, isTrue);
      expect(options.outputs, isNot(contains(VideoFormat.mp4)));
      expect(options.outputs, contains(target));
      Future<VideoFile> convert(VideoFile file, VideoConversion job) =>
          videos.process(
            file,
            job,
            cancelled: () => false,
            progress: (_) {},
            committing: () {},
          );
      final copy = await convert((
        path: input.path,
        name: 'in.mp4',
        bytes: original.length,
      ), options.choose(target));
      expect(copy.name, endsWith('.${target.extension}'));
      final reverse = await videos.conversion(copy.path);
      expect(reverse.input, target);
      expect(reverse.audio, isTrue);
      final restored = await convert(copy, reverse.choose(VideoFormat.mp4));
      final result = await videos.conversion(restored.path);
      expect(result.input, VideoFormat.mp4);
      expect(result.size, options.size);
      expect(result.audio, isTrue);
      expect(await input.readAsBytes(), original);
      expect(
        (await services<HistoryStore>().recent(operation: 'video.convert'))
            .first
            .output,
        endsWith(restored.name),
      );
    });
  }

  testWidgets('GIF from part of a landscape and a rotated video', (
    tester,
  ) async {
    final folder = await Directory.systemTemp.createTemp();
    addTearDown(() => folder.delete(recursive: true));
    final gifs = <img.Image>[];
    for (final portrait in [false, true]) {
      final input = File('${folder.path}/in-$portrait.mp4');
      final original = Uint8List.fromList(
        gzip.decode(base64Decode(videoFixture)),
      );
      if (portrait) {
        final offset = latin1.decode(original).indexOf('tkhd') + 44;
        ByteData.sublistView(original, offset)
          ..setInt32(0, 0)
          ..setInt32(4, 1 << 16)
          ..setInt32(12, -1 << 16)
          ..setInt32(16, 0)
          ..setInt32(24, 360 << 16);
      }
      await input.writeAsBytes(original);
      final options = await videos.gif(input.path);
      expect(
        options.source,
        portrait ? (width: 360, height: 640) : (width: 640, height: 360),
      );
      expect(options.duration.inMilliseconds, inInclusiveRange(2400, 2600));
      final job = options
          .at(const Duration(milliseconds: 500))
          .lasting(const Duration(milliseconds: 1500))
          .withRate(10)
          .withEdge(320);
      final progress = <double?>[];
      final copy = await videos.process(
        (path: input.path, name: 'in.mp4', bytes: original.length),
        job,
        cancelled: () => false,
        progress: progress.add,
        committing: () {},
      );
      final gif = img.GifDecoder().decode(await File(copy.path).readAsBytes())!;
      final total = gif.frames.fold(0, (sum, f) => sum + f.frameDuration);
      debugPrint(
        'GIF portrait=$portrait ${gif.width}x${gif.height} '
        '${gif.numFrames} frames ${total}ms ${copy.bytes} bytes',
      );
      expect((gif.width, gif.height), portrait ? (180, 320) : (320, 180));
      expect(gif.numFrames, inInclusiveRange(13, 17));
      expect(total, inInclusiveRange(1300, 1750));
      expect(gif.loopCount, 0);
      expect(progress.whereType<double>().reduce(max), greaterThan(.5));
      expect(
        (await services<HistoryStore>().recent(operation: 'video.gif'))
            .first
            .output,
        endsWith(copy.name),
      );
      expect(await input.readAsBytes(), original);
      gifs.add(gif.frames.first);
    }
    // The rotated video must match the landscape picture turned a quarter,
    // not squeezed into portrait.
    double error(img.Image a, img.Image b) {
      var sum = 0;
      for (var y = 0; y < a.height; y++) {
        for (var x = 0; x < a.width; x++) {
          final p = a.getPixel(x, y), q = b.getPixel(x, y);
          sum +=
              (p.r - q.r).abs() + (p.g - q.g).abs() + (p.b - q.b).abs() as int;
        }
      }
      return sum / (a.width * a.height * 3);
    }

    final [landscape, portrait] = gifs;
    final turned = [
      for (final angle in [90, 270])
        error(portrait, img.copyRotate(landscape, angle: angle)),
    ].reduce(min);
    final squeezed = error(
      portrait,
      img.copyResize(landscape, width: 180, height: 320),
    );
    debugPrint('GIF orientation error $turned, squeezed $squeezed');
    expect(turned, lessThan(25));
    expect(turned, lessThan(squeezed / 2));
  });

  testWidgets('extract the sound to M4A and WAV', (tester) async {
    final folder = await Directory.systemTemp.createTemp();
    addTearDown(() => folder.delete(recursive: true));
    final input = File('${folder.path}/in.mp4');
    final original = Uint8List.fromList(
      gzip.decode(base64Decode(videoFixture)),
    );
    await input.writeAsBytes(original);
    final job = await videos.audio(input.path);
    debugPrint('audio track ${job.track}');
    expect(job.track.aac, isTrue);
    expect(job.formats, AudioFormat.values);
    for (final format in AudioFormat.values) {
      final copy = await videos.process(
        (path: input.path, name: 'in.mp4', bytes: original.length),
        job.choose(format),
        cancelled: () => false,
        progress: (_) {},
        committing: () {},
      );
      final bytes = await File(copy.path).readAsBytes();
      debugPrint('${format.label} ${copy.bytes} bytes');
      expect(copy.name, endsWith('.${format.extension}'));
      if (format == AudioFormat.m4a) {
        final header = latin1.decode(bytes);
        expect(header.substring(4, 8), 'ftyp');
        expect(header, contains('soun'));
        expect(header, isNot(contains('vide')));
        // About 1 KB of sound per second, with no reserved padding.
        expect(copy.bytes, lessThan(20000));
      } else {
        // The fixture's quiet tone decodes on macOS to RMS 316, peak 2134.
        final data = latin1.decode(bytes).indexOf('data') + 8;
        final samples = ByteData.sublistView(bytes, data);
        var sum = 0.0;
        var peak = 0;
        final count = samples.lengthInBytes ~/ 2;
        for (var i = 0; i < count; i++) {
          final value = samples.getInt16(i * 2, Endian.little);
          sum += value * value;
          peak = max(peak, value.abs());
        }
        final rms = sqrt(sum / count);
        debugPrint('WAV RMS $rms peak $peak');
        expect(rms, greaterThan(100));
        expect(peak, greaterThan(1000));
      }
      expect(
        (await services<HistoryStore>().recent(operation: 'video.audio'))
            .first
            .output,
        endsWith(copy.name),
      );
    }
    expect(await input.readAsBytes(), original);
  });

  testWidgets('merge landscape, rotated and silent videos on black', (
    tester,
  ) async {
    final folder = await Directory.systemTemp.createTemp();
    addTearDown(() => folder.delete(recursive: true));
    final original = Uint8List.fromList(
      gzip.decode(base64Decode(videoFixture)),
    );
    final clips = <MergeClip>[];
    for (final kind in ['landscape', 'portrait', 'silent']) {
      final bytes = Uint8List.fromList(original);
      final text = latin1.decode(bytes);
      if (kind == 'portrait') {
        final offset = text.indexOf('tkhd') + 44;
        ByteData.sublistView(bytes, offset)
          ..setInt32(0, 0)
          ..setInt32(4, 1 << 16)
          ..setInt32(12, -1 << 16)
          ..setInt32(16, 0)
          ..setInt32(24, 360 << 16);
      }
      if (kind == 'silent') {
        // Rename the sound track's box so readers skip it.
        final sound = text.indexOf('soun', text.indexOf('hdlr'));
        final track = text.lastIndexOf('trak', sound);
        expect(sound > 0 && track > 0, isTrue);
        bytes.setAll(track, 'free'.codeUnits);
      }
      final file = File('${folder.path}/$kind.mp4');
      await file.writeAsBytes(bytes);
      clips.add(
        await videos.clip((
          path: file.path,
          name: '$kind.mp4',
          bytes: bytes.length,
        )),
      );
    }
    debugPrint(
      'merge clips ${clips.map((c) => (c.size, c.duration, c.audio))}',
    );
    expect(clips.map((c) => c.audio), [true, true, false]);
    expect(clips[1].size, (width: 360, height: 640));
    final job = VideoMerge(clips);
    final progress = <double?>[];
    final copy = await videos.merge(
      job,
      cancelled: () => false,
      progress: progress.add,
      committing: () {},
    );
    final options = await videos.gif(copy.path);
    debugPrint(
      'merged ${copy.bytes} bytes ${options.source} ${options.duration}',
    );
    expect(options.source, (width: 640, height: 360));
    expect(
      (options.duration - job.duration).inMilliseconds.abs(),
      lessThan(400),
    );
    expect(progress.whereType<double>(), isNotEmpty);

    // Brightness of the left side and the middle at a point in each video.
    Future<(double, double)> look(int ms) async {
      final gif = await videos.process(
        (path: copy.path, name: copy.name, bytes: copy.bytes),
        // Set the length first: the start is kept within the video.
        options
            .lasting(const Duration(milliseconds: 500))
            .at(Duration(milliseconds: ms))
            .withRate(5)
            .withEdge(320),
        cancelled: () => false,
        progress: (_) {},
        committing: () {},
      );
      final frame = img.decodeGif(await File(gif.path).readAsBytes())!;
      double mean(int from, int to) {
        var sum = 0.0;
        var count = 0;
        for (var y = 20; y < 160; y += 4) {
          for (var x = from; x < to; x += 2) {
            sum += frame.getPixel(x, y).luminance;
            count++;
          }
        }
        return sum / count;
      }

      return (mean(0, 100), mean(120, 200));
    }

    final landscape = await look(1000);
    final portrait = await look(3700);
    final silent = await look(6200);
    debugPrint('brightness $landscape $portrait $silent');
    // The rotated video is fitted between black bars. The others fill it.
    expect(portrait.$1, lessThan(12));
    expect(portrait.$2, greaterThan(30));
    expect(landscape.$1, greaterThan(30));
    expect(silent.$1, greaterThan(30));
    expect(
      (await services<HistoryStore>().recent(operation: 'video.merge'))
          .first
          .output,
      endsWith(copy.name),
    );
  });

  testWidgets('read details of landscape, rotated and silent videos', (
    tester,
  ) async {
    final folder = await Directory.systemTemp.createTemp();
    addTearDown(() => folder.delete(recursive: true));
    final original = Uint8List.fromList(
      gzip.decode(base64Decode(videoFixture)),
    );
    for (final kind in ['landscape', 'portrait', 'silent']) {
      final bytes = Uint8List.fromList(original);
      final text = latin1.decode(bytes);
      if (kind == 'portrait') {
        final offset = text.indexOf('tkhd') + 44;
        ByteData.sublistView(bytes, offset)
          ..setInt32(0, 0)
          ..setInt32(4, 1 << 16)
          ..setInt32(12, -1 << 16)
          ..setInt32(16, 0)
          ..setInt32(24, 360 << 16);
      }
      if (kind == 'silent') {
        final sound = text.indexOf('soun', text.indexOf('hdlr'));
        bytes.setAll(text.lastIndexOf('trak', sound), 'free'.codeUnits);
      }
      final file = File('${folder.path}/$kind.mp4');
      await file.writeAsBytes(bytes);
      final details = await videos.details((
        path: file.path,
        name: '$kind.mp4',
        bytes: bytes.length,
      ));
      debugPrint(
        'details $kind ${details.size} ${details.duration} ${details.codec} '
        '${details.frameRate} hdr=${details.hdr} ${details.sound} '
        '${details.container}',
      );
      expect(details.container, VideoFormat.mp4);
      expect(
        details.size,
        kind == 'portrait'
            ? (width: 360, height: 640)
            : (width: 640, height: 360),
      );
      expect(details.duration.inMilliseconds, inInclusiveRange(2400, 2600));
      expect(VideoCodec.read(details.codec), VideoCodec.h264);
      expect(details.frameRate, closeTo(24, .5));
      expect(details.hdr, isFalse);
      if (kind == 'silent') {
        expect(details.sound, isNull);
      } else {
        expect(AudioCodec.read(details.sound!.codec), AudioCodec.aac);
        expect(details.sound!.sampleRate, 44100);
        expect(details.sound!.channels, 1);
      }
      expect(await file.readAsBytes(), bytes);
    }
  });
}
