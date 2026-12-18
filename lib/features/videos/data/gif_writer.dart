import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../../core/services/errors.dart';
import '../domain/video.dart';

/// GIF delays are in hundredths of a second. Rounding the running time rather
/// than each gap keeps the total length right at rates such as 15 fps.
/// Viewers replace delays under 2 with a slow default, so 2 is the minimum.
List<int> gifDelays(List<int> timestampsMs, int rate) {
  if (timestampsMs.isEmpty) return const [];
  final first = timestampsMs.first;
  int at(num ms) => ((ms - first) / 10).round();
  return [
    for (var i = 0; i < timestampsMs.length; i++)
      max(
        2,
        (i + 1 < timestampsMs.length
                ? at(timestampsMs[i + 1])
                : at(timestampsMs[i] + 1000 / rate)) -
            at(timestampsMs[i]),
      ),
  ];
}

/// Bytes of one packed RGB frame as the native readers write it.
int gifFrameBytes(VideoSize size) => size.width * size.height * 3;

/// Reads packed, top-down RGB frames from [frames] and writes a GIF that loops
/// forever. Each frame gets its own 256-color octree palette without
/// dithering: dither noise changes every frame, which shimmers and roughly
/// doubles the size. Octree is faster than the neural quantizer and, unlike
/// it, keeps the colors of very small frames.
/// Synchronous and CPU bound. Run it in an isolate.
void writeGif(
  String frames,
  String output,
  VideoSize size,
  List<int> delays,
  void Function(int done) onFrame,
) {
  final bytes = gifFrameBytes(size);
  final input = File(frames).openSync();
  try {
    if (delays.isEmpty || input.lengthSync() != bytes * delays.length) {
      throw VideoFailure.gif;
    }
    final encoder = img.GifEncoder(
      quantizerType: img.QuantizerType.octree,
      dither: img.DitherKernel.none,
      dispose: 1,
    );
    for (var i = 0; i < delays.length; i++) {
      final frame = Uint8List(bytes);
      if (input.readIntoSync(frame) != bytes) throw VideoFailure.gif;
      encoder.addFrame(
        img.Image.fromBytes(
          width: size.width,
          height: size.height,
          bytes: frame.buffer,
          numChannels: 3,
        ),
        duration: delays[i],
      );
      onFrame(i + 1);
    }
    File(output).writeAsBytesSync(encoder.finish()!, flush: true);
  } finally {
    input.closeSync();
  }
}

/// The size in a GIF header, or null for anything else.
Future<VideoSize?> gifSize(File file) async {
  final stream = await file.open();
  try {
    final header = await stream.read(10);
    if (header.length < 10 ||
        String.fromCharCodes(header.take(6)) != 'GIF89a') {
      return null;
    }
    final data = ByteData.sublistView(header);
    return (
      width: data.getUint16(6, Endian.little),
      height: data.getUint16(8, Endian.little),
    );
  } finally {
    await stream.close();
  }
}

/// Runs [writeGif] in another isolate. Cancelling kills it. The future
/// completes only after the isolate has exited, so its files can be removed.
Future<void> encodeGif({
  required String frames,
  required String output,
  required VideoSize size,
  required List<int> delays,
  required bool Function() cancelled,
  required void Function(double fraction) progress,
}) async {
  final port = ReceivePort();
  final Isolate isolate;
  try {
    isolate = await Isolate.spawn(
      _encode,
      (port.sendPort, frames, output, size.width, size.height, delays),
      onExit: port.sendPort,
      onError: port.sendPort,
    );
  } catch (_) {
    port.close();
    rethrow;
  }
  var killed = false;
  var written = false;
  Exception? failure;
  await for (final message in port) {
    switch (message) {
      case final int done:
        if (!killed && cancelled()) {
          killed = true;
          isolate.kill(priority: Isolate.immediate);
        } else if (!killed) {
          progress(done / delays.length);
        }
      case true:
        written = true;
      case final Exception error:
        failure = error;
      case null:
        port.close();
      default:
        // Uncaught errors arrive as two strings.
        failure ??= VideoFailure.gif;
    }
  }
  if (killed || cancelled()) throw AppFailure.cancelled;
  if (failure != null) throw failure;
  if (!written) throw VideoFailure.gif;
}

void _encode((SendPort, String, String, int, int, List<int>) job) {
  final (port, frames, output, width, height, delays) = job;
  try {
    writeGif(frames, output, (width: width, height: height), delays, port.send);
    port.send(true);
  } catch (e) {
    port.send(
      AppFailure.from(e) == AppFailure.storageFull
          ? AppFailure.storageFull
          : VideoFailure.gif,
    );
  }
}
