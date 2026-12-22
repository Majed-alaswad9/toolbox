import 'dart:math' show max, min;
import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import '../../images/domain/photo.dart' show ShareOrigin;
import '../../videos/domain/video.dart';

typedef AudioFile = ({String name, String path, int bytes});

enum ClipFormat {
  mp3('mp3', 'MP3', 'audio/mpeg'),
  m4a('m4a', 'M4A', 'audio/mp4'),
  wav('wav', 'WAV', 'audio/wav');

  const ClipFormat(this.extension, this.label, this.mime);
  final String extension;
  final String label;
  final String mime;
}

/// How the chosen file stores its sound, read from its content.
enum SoundContainer { mp3, adts, wav, m4a, other }

/// The loudest sample of every 1/20 second, from 0 to 255.
final class Waveform {
  const Waveform(this.peaks);
  final Uint8List peaks;
  static const slotsPerSecond = 20;

  /// [count] heights from 0 to 1 for the part between [from] and [to]. The
  /// loudest moment of the whole file is 1, so quiet recordings stay visible.
  List<double> bars(Duration from, Duration to, int count) {
    double slot(Duration time) =>
        time.inMicroseconds * slotsPerSecond / Duration.microsecondsPerSecond;
    final first = slot(from), width = (slot(to) - first) / count;
    return [
      for (var i = 0; i < count; i++)
        _loudest(
              (first + i * width).floor(),
              (first + (i + 1) * width).ceil(),
            ) /
            max(1, _top),
    ];
  }

  int get _top => _tops[this] ??= _loudest(0, peaks.length);
  static final _tops = Expando<int>();

  int _loudest(int from, int to) {
    var top = 0;
    for (var i = max(0, from); i < min(to, peaks.length); i++) {
      top = max(top, peaks[i]);
    }
    return top;
  }
}

/// A sound file that has been read once from start to end.
final class AudioSource {
  const AudioSource({
    required this.file,
    required this.track,
    required this.container,
    required this.waveform,
  });
  final AudioFile file;
  final AudioTrack track;
  final SoundContainer container;
  final Waveform waveform;
  Duration get duration => track.duration;
}

/// The part of a sound file to keep. The start and end move in tenths of a
/// second, except that the end can be exactly the end of the file.
final class AudioTrim extends Equatable {
  const AudioTrim._(this.source, this.start, this.end, this.format);

  /// All of [source], in the format that keeps its quality where possible.
  factory AudioTrim.whole(AudioSource source) {
    if (source.duration < minLength) throw AudioFailure.tooShort;
    return AudioTrim._(
      source,
      Duration.zero,
      source.duration,
      switch (source.container) {
        SoundContainer.mp3 => ClipFormat.mp3,
        SoundContainer.wav => ClipFormat.wav,
        SoundContainer.adts ||
        SoundContainer.m4a ||
        SoundContainer.other => ClipFormat.m4a,
      },
    )._fitted();
  }

  static const step = Duration(milliseconds: 100);
  static const minLength = Duration(milliseconds: 500);

  final AudioSource source;
  final Duration start;
  final Duration end;
  final ClipFormat format;

  Duration get length => end - start;
  bool get whole => start == Duration.zero && end == source.duration;

  VideoAudio get _sound => VideoAudio((
    duration: length,
    aac: source.track.aac,
    sampleRate: source.track.sampleRate,
    channels: source.track.channels,
  ));

  /// Size of this part as 16-bit WAV.
  int get wavBytes => _sound.wavBytes;

  /// Neither platform can write MP3, so only an MP3 can be saved as one.
  List<ClipFormat> get formats => [
    if (source.container == SoundContainer.mp3) ClipFormat.mp3,
    ClipFormat.m4a,
    if (wavBytes < VideoAudio.wavLimit) ClipFormat.wav,
  ];

  /// The sound is copied as it is, without decoding and encoding it again.
  bool get copies => switch (format) {
    ClipFormat.mp3 => true,
    ClipFormat.m4a => source.track.aac,
    ClipFormat.wav => false,
  };

  AudioTrim startingAt(Duration time) =>
      _move(_clamp(_round(time), Duration.zero, _floor(end - minLength)), end);

  AudioTrim endingAt(Duration time) => _move(
    start,
    // The last part of a step belongs to the end of the file.
    source.duration - time < step ~/ 2
        ? source.duration
        : _clamp(_round(time), start + minLength, source.duration),
  );

  AudioTrim choose(ClipFormat format) {
    if (!formats.contains(format)) throw AudioFailure.trim;
    return AudioTrim._(source, start, end, format);
  }

  AudioTrim _move(Duration start, Duration end) =>
      AudioTrim._(source, start, end, format)._fitted();

  /// A longer part can outgrow what a WAV file can hold.
  AudioTrim _fitted() => formats.contains(format)
      ? this
      : AudioTrim._(source, start, end, ClipFormat.m4a);

  static Duration _round(Duration time) => _floor(time + step ~/ 2);
  static Duration _floor(Duration time) =>
      step * (time.inMicroseconds ~/ step.inMicroseconds);
  static Duration _clamp(Duration time, Duration low, Duration high) =>
      time < low ? low : (time > high ? high : time);

  @override
  List<Object?> get props => [source, start, end, format];
}

enum AudioFailure implements Exception {
  noSound,
  tooShort,
  trim,
  playback,
  history,

  /// A conversion failed.
  convert,

  /// The sound would not fit in a WAV file.
  tooLarge,

  /// An MP3 holds one or two channels.
  channels,

  /// Files could not be merged.
  merge,

  /// The merged sound would pass the size limit of the working file.
  mergeTooLong,

  /// Sound with more than two channels cannot be merged.
  surround,
}

abstract interface class AudioRepository {
  Future<AudioFile?> pick();

  /// Reads the whole file to draw it. Nothing is saved.
  Future<AudioSource> open(
    AudioFile file, {
    required bool Function() cancelled,
    required void Function(double? fraction) progress,
  });
  Future<AudioFile> trim(
    AudioTrim job, {
    required bool Function() cancelled,
    required void Function(double? fraction) progress,
    required void Function() committing,
  });

  /// Plays the chosen part. Completes once it can be heard.
  Future<void> play(AudioTrim part);

  /// Where the sound is in the whole file, or null once it stopped.
  Future<Duration?> position();
  Future<void> stop();
  Future<List<AudioFile>> recent();
  Future<void> share(AudioFile copy, ShareOrigin origin);
  Future<void> discard(AudioFile file);
}
