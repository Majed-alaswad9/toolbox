import 'dart:math' show min;

import 'package:equatable/equatable.dart';

import 'video.dart';

/// Picture codecs by their common names. Android reports MIME types and iOS
/// reports four-character codes. [read] accepts both.
enum VideoCodec {
  h264('H.264 (AVC)', ['video/avc', 'avc1', 'avc3']),
  hevc('H.265 (HEVC)', ['video/hevc', 'hvc1', 'hev1']),
  dolbyVision('Dolby Vision', ['video/dolby-vision', 'dvh1', 'dvhe', 'dvav']),
  vp8('VP8', ['video/x-vnd.on2.vp8', 'vp08']),
  vp9('VP9', ['video/x-vnd.on2.vp9', 'vp09']),
  av1('AV1', ['video/av01', 'av01']),
  mpeg4('MPEG-4 Part 2', ['video/mp4v-es', 'mp4v']),
  h263('H.263', ['video/3gpp', 's263', 'h263']),
  proRes('Apple ProRes', ['apco', 'apcs', 'apcn', 'apch', 'ap4h', 'ap4x']),
  motionJpeg('Motion JPEG', ['video/mjpeg', 'jpeg', 'mjpa', 'mjpb']);

  const VideoCodec(this.label, this.ids);
  final String label;
  final List<String> ids;

  static VideoCodec? read(String id) {
    final key = id.trim().toLowerCase();
    for (final codec in values) {
      if (codec.ids.contains(key)) return codec;
    }
    return null;
  }
}

enum AudioCodec {
  aac('AAC', ['audio/mp4a-latm', 'aac ', 'aach', 'aacl', 'aacp']),
  opus('Opus', ['audio/opus', 'opus']),
  vorbis('Vorbis', ['audio/vorbis']),
  mp3('MP3', ['audio/mpeg', '.mp3']),
  amr('AMR', ['audio/3gpp', 'audio/amr-wb', 'samr', 'sawb']),
  ac3('Dolby Digital (AC-3)', ['audio/ac3', 'ac-3']),
  eac3('Dolby Digital Plus (E-AC-3)', ['audio/eac3', 'ec-3']),
  flac('FLAC', ['audio/flac', 'flac']),
  alac('Apple Lossless', ['audio/alac', 'alac']),
  pcm('PCM', ['audio/raw', 'lpcm', 'sowt', 'twos', 'in24', 'in32', 'fl32']);

  const AudioCodec(this.label, this.ids);
  final String label;
  final List<String> ids;

  static AudioCodec? read(String id) {
    final key = id.toLowerCase();
    for (final codec in values) {
      if (codec.ids.contains(key)) return codec;
    }
    return null;
  }
}

typedef SoundDetails = ({String codec, int sampleRate, int channels});

/// What a video file holds, read on the device. Nothing is changed.
final class VideoDetails extends Equatable {
  const VideoDetails({
    required this.file,
    required this.size,
    required this.duration,
    required this.codec,
    this.container,
    this.frameRate,
    this.hdr = false,
    this.sound,
  });
  final VideoFile file;
  final VideoFormat? container;

  /// Display dimensions, after any rotation.
  final VideoSize size;
  final Duration duration;

  /// The picture codec as reported. See [VideoCodec.read] for its name.
  final String codec;

  /// Average frames per second, when the file reports it.
  final double? frameRate;
  final bool hdr;
  final SoundDetails? sound;

  String get codecName => VideoCodec.read(codec)?.label ?? codec;
  String? get soundName => sound == null
      ? null
      : AudioCodec.read(sound!.codec)?.label ?? sound!.codec;

  /// Average bits per second over the whole file.
  int? get bitrate => duration.inMicroseconds <= 0
      ? null
      : (file.bytes * 8 * 1e6 / duration.inMicroseconds).round();

  /// The usual name for the short side, such as 1080p.
  String? get resolutionName {
    final short = min(size.width, size.height);
    return switch (short) {
      >= 4320 => '8K',
      >= 2160 => '4K',
      >= 1440 => '1440p',
      >= 1080 => '1080p',
      >= 720 => '720p',
      >= 480 => '480p',
      >= 360 => '360p',
      _ => null,
    };
  }

  @override
  List<Object?> get props => [
    file,
    container,
    size,
    duration,
    codec,
    frameRate,
    hdr,
    sound,
  ];
}
