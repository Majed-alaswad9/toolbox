import 'dart:math' show min;
import 'dart:ui' show Rect;

import 'package:equatable/equatable.dart';

sealed class VideoJob {
  const VideoJob();
}

enum VideoQuality implements VideoJob { small, balanced, clear }

typedef VideoSize = ({int width, int height});

enum VideoResolution {
  p360(360),
  p480(480),
  p720(720),
  p1080(1080);

  const VideoResolution(this.pixels);
  final int pixels;
  String get label => '${pixels}p';
}

/// A resolution describes the short display edge in either orientation.
final class VideoResize extends Equatable implements VideoJob {
  const VideoResize(this.source, this.resolution);
  final VideoSize source;
  final VideoResolution resolution;

  factory VideoResize.initial(VideoSize source) {
    final short = min(source.width, source.height);
    final resolution = switch (short) {
      > 720 => VideoResolution.p720,
      > 480 => VideoResolution.p480,
      > 360 => VideoResolution.p360,
      360 => VideoResolution.p480,
      _ => VideoResolution.p360,
    };
    return VideoResize(source, resolution);
  }

  VideoSize get target {
    final pixels = resolution.pixels;
    // Round only the long edge for encoders that require even dimensions.
    int scale(int longer, int shorter) =>
        (pixels * longer / (2 * shorter)).round() * 2;
    final (:width, :height) = source;
    return width >= height
        ? (width: scale(width, height), height: pixels)
        : (width: pixels, height: scale(height, width));
  }

  bool get enlarges => resolution.pixels > min(source.width, source.height);
  bool get unchanged => resolution.pixels == min(source.width, source.height);

  @override
  List<Object?> get props => [source, resolution];
}

enum VideoTool { compress, resize, convert }

enum VideoFormat {
  mp4('mp4', 'MP4', 'video/mp4'),
  webm('webm', 'WebM', 'video/webm'),
  mov('mov', 'MOV', 'video/quicktime'),
  m4v('m4v', 'M4V', 'video/x-m4v'),
  threeGp('3gp', '3GP', 'video/3gpp'),
  mkv('mkv', 'MKV', 'video/x-matroska'),
  avi('avi', 'AVI', 'video/x-msvideo');

  const VideoFormat(this.extension, this.label, this.mime);
  final String extension;
  final String label;
  final String mime;
}

final class VideoConversion extends Equatable implements VideoJob {
  factory VideoConversion({
    required VideoFormat? input,
    required VideoSize size,
    required bool audio,
    required Iterable<VideoFormat> formats,
  }) {
    final outputs = List<VideoFormat>.unmodifiable(
      formats.where((format) => format != input),
    );
    if (outputs.isEmpty) throw VideoFailure.noFormats;
    return VideoConversion._(input, size, audio, outputs, outputs.first);
  }

  const VideoConversion._(
    this.input,
    this.size,
    this.audio,
    this.outputs,
    this.output,
  );

  final VideoFormat? input;
  final VideoSize size;
  final bool audio;
  final List<VideoFormat> outputs;
  final VideoFormat output;

  VideoConversion choose(VideoFormat format) {
    if (!outputs.contains(format)) throw VideoFailure.convert;
    return VideoConversion._(input, size, audio, outputs, format);
  }

  @override
  List<Object?> get props => [input, size, audio, outputs, output];
}

enum VideoFailure implements Exception {
  noReduction,
  encoding,
  share,
  resize,
  readerMissing,
  noFormats,
  convert,
}

typedef VideoFile = ({String name, String path, int bytes});

abstract interface class VideoRepository {
  Future<VideoFile?> pick({bool fromFiles = false});
  Future<VideoConversion> conversion(String path);
  Future<VideoSize> inspect(String path);
  Future<void> discard(VideoFile source);
  Future<VideoFile> process(
    VideoFile source,
    VideoJob job, {
    required bool Function() cancelled,
    required void Function(double? fraction) progress,
    required void Function() committing,
  });
  Future<void> share(VideoFile copy, Rect origin);
}
