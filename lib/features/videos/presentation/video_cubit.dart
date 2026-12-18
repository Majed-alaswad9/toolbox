import 'dart:ui' show Rect;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../core/services/errors.dart';
import '../domain/video.dart';

enum VideoPhase { idle, picking, encoding, cancelling, committing, sharing }

class VideoState extends Equatable {
  const VideoState({
    this.source,
    this.job = VideoQuality.balanced,
    this.phase = VideoPhase.idle,
    this.copy,
    this.failure,
    this.progress,
  });
  final VideoFile? source;
  final VideoJob job;
  final VideoPhase phase;
  final VideoFile? copy;
  final Exception? failure;
  final int? progress;
  bool get busy => phase != VideoPhase.idle;
  @override
  List<Object?> get props => [source, job, phase, copy, failure, progress];
}

@injectable
class VideoCubit extends Cubit<VideoState> {
  VideoCubit(this._videos) : super(const VideoState());
  final VideoRepository _videos;

  Future<void> pick({
    VideoTool tool = VideoTool.compress,
    bool fromFiles = false,
  }) async {
    if (state.busy || state.source != null) return;
    emit(const VideoState(phase: VideoPhase.picking));
    VideoFile? source;
    try {
      source = await _videos.pick(fromFiles: fromFiles);
      VideoJob job = VideoQuality.balanced;
      if (source != null && !isClosed) {
        job = switch (tool) {
          VideoTool.convert => await _videos.conversion(source.path),
          VideoTool.resize => VideoResize.initial(
            await _videos.inspect(source.path),
          ),
          VideoTool.gif => await _videos.gif(source.path),
          VideoTool.audio => await _videos.audio(source.path),
          VideoTool.compress => job,
        };
      }
      if (isClosed) {
        if (source != null) await _videos.discard(source);
        return;
      }
      emit(VideoState(source: source, job: job));
    } catch (e) {
      if (source != null) await _videos.discard(source);
      if (!isClosed) {
        emit(VideoState(failure: e is VideoFailure ? e : AppFailure.from(e)));
      }
    }
  }

  Future<void> remove() async {
    final source = state.source;
    if (state.busy || source == null) return;
    emit(const VideoState());
    await _videos.discard(source);
  }

  void select(VideoJob job) {
    if (!state.busy && state.source != null && state.copy == null) {
      emit(VideoState(source: state.source, job: job));
    }
  }

  VideoState _stage(
    VideoPhase phase, {
    int? progress,
    Exception? failure,
    VideoFile? copy,
  }) => VideoState(
    source: state.source,
    job: state.job,
    phase: phase,
    progress: progress,
    failure: failure,
    copy: copy,
  );

  void cancel() {
    if (state.phase == VideoPhase.encoding) emit(_stage(VideoPhase.cancelling));
  }

  Future<void> process() async {
    final source = state.source;
    if (source == null || state.busy || state.copy != null) return;
    if (state.job case VideoResize(unchanged: true)) return;
    emit(_stage(VideoPhase.encoding));
    bool cancelled() => isClosed || state.phase == VideoPhase.cancelling;
    try {
      final copy = await _videos.process(
        source,
        state.job,
        cancelled: cancelled,
        progress: (value) {
          if (cancelled()) return;
          final percent = value == null
              ? null
              : (100 * value).floor().clamp(0, 99);
          if (state.progress != percent) {
            emit(_stage(VideoPhase.encoding, progress: percent));
          }
        },
        committing: () {
          if (!isClosed) emit(_stage(VideoPhase.committing));
        },
      );
      if (!isClosed) emit(_stage(VideoPhase.idle, copy: copy));
    } catch (e) {
      if (!isClosed) {
        emit(
          _stage(
            VideoPhase.idle,
            failure: cancelled()
                ? AppFailure.cancelled
                : e is VideoFailure
                ? e
                : AppFailure.from(e),
          ),
        );
      }
    } finally {
      if (isClosed) await _videos.discard(source);
    }
  }

  Future<void> share(Rect origin) async {
    final copy = state.copy;
    if (copy == null || state.busy) return;
    emit(_stage(VideoPhase.sharing, copy: copy));
    try {
      await _videos.share(copy, origin);
      if (!isClosed) emit(_stage(VideoPhase.idle, copy: copy));
    } catch (_) {
      if (!isClosed) {
        emit(_stage(VideoPhase.idle, copy: copy, failure: VideoFailure.share));
      }
    }
  }

  @override
  Future<void> close() async {
    final source = state.source;
    final processing =
        state.phase == VideoPhase.encoding ||
        state.phase == VideoPhase.cancelling ||
        state.phase == VideoPhase.committing;
    await super.close();
    if (source != null && !processing) await _videos.discard(source);
  }
}
