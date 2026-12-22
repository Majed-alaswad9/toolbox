import 'dart:math' show min;

import 'package:equatable/equatable.dart';

import '../../images/domain/photo.dart' show ShareOrigin;
import '../../videos/domain/video.dart' show AudioTrack, VideoAudio;
import 'audio_trim.dart';

/// The most files converted at once, one after another.
const convertLimit = 20;

/// Kilobits per second for stereo sound. MP3 needs more than AAC to sound
/// the same.
enum AudioQuality {
  small(aac: 96, mp3: 128),
  balanced(aac: 160, mp3: 192),
  high(aac: 256, mp3: 320);

  const AudioQuality({required this.aac, required this.mp3});
  final int aac;
  final int mp3;
}

/// A sound file waiting to be converted.
typedef ConvertSource = ({
  AudioFile file,
  AudioTrack track,
  SoundContainer container,
});

typedef ConvertSelection = ({
  List<ConvertSource> sources,
  int failed,

  /// Why the first file that failed was not added.
  Exception? failure,
  bool limited,
});

/// One set of options for every file.
final class AudioConversion extends Equatable {
  const AudioConversion({
    this.format = ClipFormat.mp3,
    this.quality = AudioQuality.balanced,
    this.keepAac = true,
  });
  final ClipFormat format;
  final AudioQuality quality;

  /// Copies AAC sound into M4A as it is, whatever the [quality].
  final bool keepAac;

  AudioConversion copyWith({
    ClipFormat? format,
    AudioQuality? quality,
    bool? keepAac,
  }) => AudioConversion(
    format: format ?? this.format,
    quality: quality ?? this.quality,
    keepAac: keepAac ?? this.keepAac,
  );

  /// The file is in this format already, so it is skipped.
  bool satisfiedBy(ConvertSource source) => switch (format) {
    ClipFormat.mp3 => source.container == SoundContainer.mp3,
    ClipFormat.wav => source.container == SoundContainer.wav,
    ClipFormat.m4a => source.container == SoundContainer.m4a && copies(source),
  };

  /// The sound is copied without decoding and encoding it again.
  bool copies(ConvertSource source) =>
      format == ClipFormat.m4a && keepAac && source.track.aac;

  /// Why this file cannot be saved in this format.
  AudioFailure? problem(ConvertSource source) {
    if (format == ClipFormat.m4a) return null;
    // An MP3 is encoded from a WAV file.
    if (VideoAudio(source.track).wavBytes >= VideoAudio.wavLimit) {
      return AudioFailure.tooLarge;
    }
    return format == ClipFormat.mp3 && source.track.channels > 2
        ? AudioFailure.channels
        : null;
  }

  /// The bitrate to encode [source] with. Mono sound gets half, and low
  /// sample rates only what the format allows. Null when the system chooses
  /// or nothing is encoded.
  int? kbps(ConvertSource source) {
    final (:sampleRate, :channels, duration: _, aac: _) = source.track;
    if (channels > 2 || copies(source)) return null;
    switch (format) {
      case ClipFormat.wav:
        return null;
      case ClipFormat.mp3:
        final limit = sampleRate < 16000
            ? 64
            : (sampleRate < 32000 ? 160 : 320);
        return min(quality.mp3 * channels ~/ 2, limit);
      case ClipFormat.m4a:
        // AAC allows 6 bits a sample. Encoders accept 4 at every rate.
        return min(quality.aac, sampleRate * 8 ~/ 1000) * channels ~/ 2;
    }
  }

  /// About how large the copy will be. Null when that is not known.
  int? bytes(ConvertSource source) => switch (kbps(source)) {
    final kbps? => source.track.duration.inMilliseconds * kbps ~/ 8,
    null when format == ClipFormat.wav => VideoAudio(source.track).wavBytes,
    null when copies(source) => source.file.bytes,
    null => null,
  };

  @override
  List<Object?> get props => [format, quality, keepAac];
}

abstract interface class AudioConverter {
  /// Lets the user choose files and reads what each one holds. The files at
  /// [kept] are listed already, so they are left alone.
  Future<ConvertSelection> pick({
    required int limit,
    Set<String> kept = const {},
  });
  Future<AudioFile> convert(
    ConvertSource source,
    AudioConversion conversion, {
    required bool Function() cancelled,
    required void Function(double? fraction) progress,
  });
  Future<List<AudioFile>> recent();
  Future<void> share(List<AudioFile> copies, ShareOrigin origin);
  Future<void> discard(AudioFile file);
}
