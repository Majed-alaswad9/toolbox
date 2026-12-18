import 'dart:math' show max, min;
import 'dart:ui' show Rect;

import 'package:equatable/equatable.dart';

import 'details.dart';
import 'merge.dart';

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

/// Part of a video as an animated GIF. Start and length move in tenths of a
/// second and always stay inside the video.
final class VideoGif extends Equatable implements VideoJob {
  const VideoGif._(
    this.source,
    this.duration,
    this.start,
    this.length,
    this.rate,
    this.edge,
  );

  factory VideoGif.initial(VideoSize source, Duration duration) {
    if (duration <= Duration.zero || min(source.width, source.height) < 1) {
      throw VideoFailure.gif;
    }
    final edges = _edges(source);
    final gif = VideoGif._(
      source,
      duration,
      Duration.zero,
      duration,
      10,
      edges.contains(480) ? 480 : edges.last,
    );
    return gif.lasting(defaultLength);
  }

  static const rates = [5, 10, 15, 20];
  static const sides = [240, 320, 480, 640];
  static const defaultLength = Duration(seconds: 5);
  static const maxLength = Duration(seconds: 10);
  static const minLength = Duration(milliseconds: 500);
  static const step = Duration(milliseconds: 100);

  /// Display size of the video, after its rotation.
  final VideoSize source;
  final Duration duration;
  final Duration start;
  final Duration length;

  /// Frames per second.
  final int rate;

  /// Longest side of the GIF in pixels.
  final int edge;

  Duration get end => start + length;
  Duration get shortest => duration < minLength ? duration : minLength;
  Duration get longest => duration < maxLength ? duration : maxLength;

  /// Never larger than the video. A small video keeps its own longest side.
  List<int> get edges => _edges(source);

  static List<int> _edges(VideoSize source) {
    final long = max(source.width, source.height);
    final own = max(2, long ~/ 2 * 2);
    return [
      for (final side in sides)
        if (side < own) side,
      if (own <= sides.last) own,
    ];
  }

  /// Even dimensions in the video's orientation, as the encoders expect.
  VideoSize get target {
    final (:width, :height) = source;
    final long = max(width, height), short = min(width, height);
    var other = max(2, (edge * short / long / 2).round() * 2);
    if (other > short && other > 2) other -= 2;
    return width >= height
        ? (width: edge, height: other)
        : (width: other, height: edge);
  }

  /// Expected frame count. The device may differ by one.
  int get frames => max(1, (length.inMilliseconds * rate / 1000).round());

  static Duration _round(Duration value) => Duration(
    milliseconds:
        (value.inMilliseconds / step.inMilliseconds).round() *
        step.inMilliseconds,
  );

  static Duration _clamp(Duration value, Duration low, Duration high) =>
      value < low ? low : (value > high ? high : value);

  VideoGif at(Duration start) => VideoGif._(
    source,
    duration,
    _clamp(_round(start), Duration.zero, duration - length),
    length,
    rate,
    edge,
  );

  /// Keeps [start] where possible and moves it back when the end would pass
  /// the video.
  VideoGif lasting(Duration length) {
    final next = _clamp(_round(length), shortest, longest);
    return VideoGif._(
      source,
      duration,
      _clamp(start, Duration.zero, duration - next),
      next,
      rate,
      edge,
    );
  }

  VideoGif withRate(int rate) {
    if (!rates.contains(rate)) throw VideoFailure.gif;
    return VideoGif._(source, duration, start, length, rate, edge);
  }

  VideoGif withEdge(int edge) {
    if (!edges.contains(edge)) throw VideoFailure.gif;
    return VideoGif._(source, duration, start, length, rate, edge);
  }

  @override
  List<Object?> get props => [source, duration, start, length, rate, edge];
}

enum AudioFormat {
  m4a('m4a', 'M4A', 'audio/mp4'),
  wav('wav', 'WAV', 'audio/wav');

  const AudioFormat(this.extension, this.label, this.mime);
  final String extension;
  final String label;
  final String mime;
}

/// The first sound track of a video. [aac] tracks can be copied into M4A.
typedef AudioTrack = ({
  Duration duration,
  bool aac,
  int sampleRate,
  int channels,
});

/// Saves the sound of a video without its picture.
final class VideoAudio extends Equatable implements VideoJob {
  const VideoAudio(this.track, [this.format = AudioFormat.m4a]);
  final AudioTrack track;
  final AudioFormat format;

  /// RIFF stores sizes in 32 bits. Leave room for the header.
  static const wavLimit = 4000000000;

  /// Size of 16-bit PCM at the source rate and channel count.
  int get wavBytes =>
      44 +
      (track.duration.inMicroseconds *
              track.sampleRate *
              track.channels *
              2 /
              Duration.microsecondsPerSecond)
          .round();

  List<AudioFormat> get formats => [
    AudioFormat.m4a,
    if (wavBytes < wavLimit) AudioFormat.wav,
  ];

  VideoAudio choose(AudioFormat format) {
    if (!formats.contains(format)) throw VideoFailure.audio;
    return VideoAudio(track, format);
  }

  @override
  List<Object?> get props => [track, format];
}

enum VideoTool { compress, resize, convert, gif, audio }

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
  gif,
  noAudio,
  audio,
  merge,
}

typedef VideoFile = ({String name, String path, int bytes});

abstract interface class VideoRepository {
  Future<VideoFile?> pick({bool fromFiles = false});
  Future<VideoConversion> conversion(String path);
  Future<VideoSize> inspect(String path);
  Future<VideoGif> gif(String path);
  Future<VideoAudio> audio(String path);

  /// Reads what [file] holds without changing it.
  Future<VideoDetails> details(VideoFile file);

  /// Videos for a merge, and how many of the chosen files were unusable.
  Future<({List<VideoFile> files, int failed})> pickMany({
    bool fromFiles = false,
  });
  Future<MergeClip> clip(VideoFile file);
  Future<VideoFile> merge(
    VideoMerge job, {
    required bool Function() cancelled,
    required void Function(double?) progress,
    required void Function() committing,
  });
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
