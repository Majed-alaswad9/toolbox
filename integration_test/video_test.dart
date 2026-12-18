import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/core/services/history.dart';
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
}
