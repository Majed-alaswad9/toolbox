import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/features/videos/data/gif_writer.dart';
import 'package:toolix/features/videos/domain/video.dart';

void main() {
  const landscape = (width: 1920, height: 1080);
  const seconds30 = Duration(seconds: 30);

  test('GIF defaults to 5 s at 10 fps and 480 px without enlarging', () {
    final gif = VideoGif.initial(landscape, seconds30);
    expect(
      (gif.start, gif.length, gif.rate, gif.edge),
      (Duration.zero, const Duration(seconds: 5), 10, 480),
    );
    expect(gif.edges, VideoGif.sides);
    expect(gif.target, (width: 480, height: 270));
    expect(gif.frames, 50);
    expect(VideoGif.initial((width: 1080, height: 1920), seconds30).target, (
      width: 270,
      height: 480,
    ));

    final small = VideoGif.initial((
      width: 401,
      height: 301,
    ), const Duration(seconds: 2));
    expect(small.edges, [240, 320, 400]);
    expect((small.edge, small.length), (400, const Duration(seconds: 2)));
    expect(small.target, (width: 400, height: 300));
    expect(small.withEdge(240).target, (width: 240, height: 180));
    expect(() => small.withEdge(480), throwsA(VideoFailure.gif));
    expect(() => small.withRate(12), throwsA(VideoFailure.gif));
    expect(
      () => VideoGif.initial(landscape, Duration.zero),
      throwsA(VideoFailure.gif),
    );
  });

  test('GIF range stays inside the video and within 0.5 to 10 s', () {
    final gif = VideoGif.initial(
      landscape,
      const Duration(milliseconds: 12340),
    );
    expect(gif.lasting(const Duration(seconds: 20)).length, VideoGif.maxLength);
    expect(
      gif.lasting(const Duration(milliseconds: 120)).length,
      VideoGif.minLength,
    );
    expect(
      gif.lasting(const Duration(milliseconds: 3260)).length,
      const Duration(milliseconds: 3300),
    );
    final late = gif.at(const Duration(seconds: 9));
    expect(late.start, const Duration(milliseconds: 7340));
    expect(late.end, gif.duration);
    // Lengthening near the end moves the start back.
    final longer = late.lasting(VideoGif.maxLength);
    expect(
      (longer.start, longer.end),
      (const Duration(milliseconds: 2340), gif.duration),
    );
    expect(gif.at(const Duration(milliseconds: -5)).start, Duration.zero);

    final blink = VideoGif.initial(
      landscape,
      const Duration(milliseconds: 300),
    );
    expect(
      (blink.shortest, blink.longest, blink.length),
      (blink.duration, blink.duration, blink.duration),
    );
    expect(blink.frames, 3);
  });

  test('delays follow timestamps and keep the total length', () {
    expect(gifDelays([0, 100, 200], 10), [10, 10, 10]);
    expect(gifDelays([1000, 1067, 1133, 1200], 15), [7, 6, 7, 7]);
    // Slower sources keep their own timing. Delays stay at least 2.
    expect(gifDelays([0, 200, 205], 20), [20, 2, 5]);
    expect(gifDelays([], 10), isEmpty);
  });

  late Directory folder;
  setUp(() async => folder = await Directory.systemTemp.createTemp('gif-'));
  tearDown(() => folder.delete(recursive: true));

  const size = (width: 6, height: 4);
  const colors = [
    [230, 30, 40],
    [20, 200, 60],
    [30, 40, 220],
  ];
  Future<String> frames(int count, {int extra = 0}) async {
    final bytes = BytesBuilder();
    for (var i = 0; i < count; i++) {
      for (var p = 0; p < size.width * size.height; p++) {
        // The top row is white, so the frame orientation is visible.
        bytes.add(p < size.width ? [255, 255, 255] : colors[i % 3]);
      }
    }
    bytes.add(Uint8List(extra));
    final path = '${folder.path}/frames.rgb';
    await File(path).writeAsBytes(bytes.takeBytes());
    return path;
  }

  test('writes a looping GIF with each frame, delay and row order', () async {
    final output = '${folder.path}/out.gif';
    final done = <int>[];
    writeGif(await frames(3), output, size, [10, 20, 30], done.add);
    expect(done, [1, 2, 3]);
    expect(await gifSize(File(output)), size);
    final gif = img.GifDecoder().decode(await File(output).readAsBytes())!;
    expect(gif.numFrames, 3);
    expect(gif.loopCount, 0);
    for (final (i, frame) in gif.frames.indexed) {
      expect(frame.frameDuration, (i + 1) * 100);
      final top = frame.getPixel(2, 0), body = frame.getPixel(2, 3);
      expect([top.r, top.g, top.b], everyElement(closeTo(255, 8)));
      for (final (c, value) in [body.r, body.g, body.b].indexed) {
        expect(value, closeTo(colors[i][c], 8));
      }
    }
  });

  test('frame data must match the reported count exactly', () async {
    for (final (count, extra) in [(2, 0), (3, 5)]) {
      final path = await frames(count, extra: extra);
      expect(
        () =>
            writeGif(path, '${folder.path}/x.gif', size, [10, 10, 10], (_) {}),
        throwsA(VideoFailure.gif),
      );
    }
    expect(await gifSize(File(await frames(1))), isNull);
  });

  test('isolate encoding reports progress and completes', () async {
    final output = '${folder.path}/out.gif';
    final progress = <double>[];
    await encodeGif(
      frames: await frames(3),
      output: output,
      size: size,
      delays: const [5, 5, 5],
      cancelled: () => false,
      progress: progress.add,
    );
    expect(progress.last, 1);
    expect(await gifSize(File(output)), size);
  });

  test('cancelling kills the isolate before the call returns', () async {
    final output = '${folder.path}/out.gif';
    await expectLater(
      encodeGif(
        frames: await frames(30),
        output: output,
        size: size,
        delays: List.filled(30, 5),
        cancelled: () => true,
        progress: (_) => fail('no progress after cancelling'),
      ),
      throwsA(AppFailure.cancelled),
    );
    // The isolate has exited, so the workspace can be removed at once.
    await folder.delete(recursive: true);
    await folder.create();
  });

  test('isolate failures surface as GIF failures', () async {
    await expectLater(
      encodeGif(
        frames: await frames(2),
        output: '${folder.path}/out.gif',
        size: size,
        delays: const [5, 5, 5],
        cancelled: () => false,
        progress: (_) {},
      ),
      throwsA(VideoFailure.gif),
    );
  });
}
