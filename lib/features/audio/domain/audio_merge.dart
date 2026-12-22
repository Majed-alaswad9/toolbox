import 'dart:math' show max, min;

import 'package:equatable/equatable.dart';

import '../../images/domain/photo.dart' show ShareOrigin;
import '../../videos/domain/video.dart' show VideoAudio;
import 'audio_convert.dart';
import 'audio_trim.dart';

/// The most files in one merge.
const audioMergeLimit = 20;

/// Files joined in order into one, with the same options for the whole result.
final class AudioMerge extends Equatable {
  const AudioMerge({
    this.sources = const [],
    this.format = ClipFormat.mp3,
    this.quality = AudioQuality.balanced,
    this.gap = Duration.zero,
    this.level = false,
  });
  final List<ConvertSource> sources;
  final ClipFormat format;
  final AudioQuality quality;

  /// Silence between one file and the next.
  final Duration gap;

  /// Brings the files to about the same loudness.
  final bool level;

  static const gaps = [
    Duration.zero,
    Duration(milliseconds: 500),
    Duration(seconds: 1),
    Duration(seconds: 2),
  ];

  /// Rates that AAC and MP3 both have.
  static const _rates = [
    8000, 11025, 12000, 16000, 22050, 24000, 32000, 44100, 48000, //
  ];

  AudioMerge copyWith({
    List<ConvertSource>? sources,
    ClipFormat? format,
    AudioQuality? quality,
    Duration? gap,
    bool? level,
  }) => AudioMerge(
    sources: sources ?? this.sources,
    format: format ?? this.format,
    quality: quality ?? this.quality,
    gap: gap ?? this.gap,
    level: level ?? this.level,
  );

  /// The highest rate of any file, up to 48 kHz, so none loses detail.
  int get sampleRate {
    final top = sources.fold(0, (top, s) => max(top, s.track.sampleRate));
    return _rates.firstWhere((rate) => rate >= top, orElse: () => _rates.last);
  }

  /// Stereo as soon as one file is.
  int get channels =>
      sources.fold(1, (top, s) => max(top, min(2, s.track.channels)));

  Duration get duration => sources.fold(
    gap * max(0, sources.length - 1),
    (total, source) => total + source.track.duration,
  );

  AudioFailure? get problem =>
      VideoAudio(_joined.track).wavBytes >= VideoAudio.wavLimit
      ? AudioFailure.mergeTooLong
      : null;

  bool get ready =>
      sources.length >= 2 &&
      sources.length <= audioMergeLimit &&
      problem == null;

  /// The bitrate to encode with. Null for WAV.
  int? get kbps => _conversion.kbps(_joined);

  /// About how large the copy will be.
  int get bytes => _conversion.bytes(_joined)!;

  AudioConversion get _conversion =>
      AudioConversion(format: format, quality: quality, keepAac: false);

  ConvertSource get _joined => (
    file: (name: '', path: '', bytes: 0),
    track: (
      duration: duration,
      aac: false,
      sampleRate: sampleRate,
      channels: channels,
    ),
    container: SoundContainer.wav,
  );

  @override
  List<Object?> get props => [sources, format, quality, gap, level];
}

/// One file stopped the whole merge.
final class MergeFileFailure extends Equatable implements Exception {
  const MergeFileFailure(this.name);
  final String name;

  @override
  List<Object?> get props => [name];
}

abstract interface class AudioMerger {
  /// Lets the user choose files with one or two channels. The files at [kept]
  /// are listed already, so they are left alone.
  Future<ConvertSelection> pick({
    required int limit,
    Set<String> kept = const {},
  });
  Future<AudioFile> merge(
    AudioMerge job, {
    required bool Function() cancelled,
    required void Function(double? fraction) progress,
    required void Function() committing,
  });
  Future<List<AudioFile>> recent();
  Future<void> share(AudioFile copy, ShareOrigin origin);
  Future<void> discard(AudioFile file);
}
