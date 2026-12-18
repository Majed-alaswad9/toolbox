import 'dart:math' show max, min;

import 'package:equatable/equatable.dart';

import 'video.dart';

/// The most videos in one merge. Each keeps a private copy until removed.
const mergeLimit = 10;

/// One video to merge, with its display size after rotation.
final class MergeClip extends Equatable {
  const MergeClip(this.file, this.size, this.duration, {required this.audio});
  final VideoFile file;
  final VideoSize size;
  final Duration duration;
  final bool audio;

  @override
  List<Object?> get props => [file, size, duration, audio];
}

/// Videos in playback order. The first one sets the frame.
final class VideoMerge extends Equatable {
  const VideoMerge(this.clips);
  final List<MergeClip> clips;

  /// Short side of the frame at most, so large first videos stay practical.
  static const maxShortSide = 1080;

  bool get ready => clips.length >= 2;

  /// The first video's orientation and proportions in even pixels, with the
  /// short side capped at [maxShortSide]. Other videos fit inside it.
  VideoSize get frame {
    final (:width, :height) = clips.first.size;
    final scale = min(1.0, maxShortSide / min(width, height));
    int even(int side) => max(2, (side * scale / 2).round() * 2);
    return (width: even(width), height: even(height));
  }

  Duration get duration =>
      clips.fold(Duration.zero, (total, clip) => total + clip.duration);

  /// The copy has sound when any video has it. The others play silent.
  bool get audio => clips.any((clip) => clip.audio);

  @override
  List<Object?> get props => [clips];
}
