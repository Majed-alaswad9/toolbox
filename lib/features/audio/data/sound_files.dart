import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Rect;

import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../../videos/data/native_media.dart';
import '../../videos/data/video_container.dart';
import '../../videos/data/wav_reader.dart';
import '../../videos/domain/video.dart' show VideoFormat;
import '../domain/audio_trim.dart';
import 'frame_cutter.dart';

/// Read from the content, because names can be wrong. An MP4 file counts as
/// M4A here, so the caller must know that it holds no picture.
Future<SoundContainer> soundContainer(File file) async {
  switch (await frameKind(file)) {
    case FrameKind.mp3:
      return SoundContainer.mp3;
    case FrameKind.adts:
      return SoundContainer.adts;
    case null:
  }
  final stream = await file.open();
  try {
    final head = latin1.decode(await stream.read(12));
    if (head.startsWith('RIFF') && head.endsWith('WAVE')) {
      return SoundContainer.wav;
    }
  } finally {
    await stream.close();
  }
  return await videoContainer(file) == VideoFormat.mp4
      ? SoundContainer.m4a
      : SoundContainer.other;
}

/// A copy must hold only sound, in the right format and length.
Future<bool> checkSound(
  File output,
  ClipFormat format, {
  required Duration expected,
  required int sampleRate,
}) async {
  // A few coded blocks may be added or dropped at either end.
  final slack = Duration(milliseconds: 150 + 4 * 1024 * 1000 ~/ sampleRate);
  bool close(Duration length) => (length - expected).abs() <= slack;
  if (format == ClipFormat.wav) {
    final info = await wavInfo(output);
    return info != null && close(info.duration);
  }
  final info = await readSound(output.path);
  return !info.video &&
      info.track != null &&
      close(info.track!.duration) &&
      (format == ClipFormat.mp3
          ? await frameKind(output) == FrameKind.mp3
          : await videoContainer(output) == VideoFormat.mp4);
}

/// The last five copies of one tool that still exist.
Future<List<AudioFile>> recentSounds(
  HistoryStore history,
  AppDirectories paths,
  String operation,
) async {
  final entries = await history.recent(limit: 5, operation: operation);
  final root = await paths.documents();
  final copies = <AudioFile>[];
  for (final entry in entries) {
    final path = p.normalize(p.join(root.path, entry.output));
    if (!p.isWithin(root.path, path) || !await File(path).exists()) continue;
    copies.add((name: p.basename(path), path: path, bytes: entry.bytes));
  }
  return List.unmodifiable(copies);
}

Future<void> shareSounds(List<AudioFile> copies, ShareOrigin origin) async {
  await SharePlus.instance.share(
    ShareParams(
      files: [
        for (final copy in copies)
          XFile(
            copy.path,
            mimeType: ClipFormat.values
                .firstWhere(
                  (format) => copy.name.endsWith('.${format.extension}'),
                )
                .mime,
          ),
      ],
      sharePositionOrigin: Rect.fromLTWH(
        origin.x,
        origin.y,
        origin.width,
        origin.height,
      ),
    ),
  );
}
