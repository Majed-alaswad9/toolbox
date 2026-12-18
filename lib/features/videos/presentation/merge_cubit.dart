import 'dart:ui' show Rect;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../core/services/errors.dart';
import '../domain/merge.dart';
import '../domain/video.dart';

enum MergePhase { idle, picking, merging, cancelling, committing, sharing }

class MergeState extends Equatable {
  const MergeState({
    this.clips = const [],
    this.phase = MergePhase.idle,
    this.progress,
    this.copy,
    this.failure,
    this.failed = 0,
    this.limited = false,
  });
  final List<MergeClip> clips;
  final MergePhase phase;
  final int? progress;
  final VideoFile? copy;
  final Exception? failure;

  /// Chosen files that could not be read in the last pick.
  final int failed;

  /// The last pick passed [mergeLimit].
  final bool limited;

  VideoMerge get job => VideoMerge(clips);
  bool get busy => phase != MergePhase.idle;
  bool get canAdd => !busy && clips.length < mergeLimit;

  MergeState copyWith({
    List<MergeClip>? clips,
    MergePhase? phase,
    int? Function()? progress,
    VideoFile? Function()? copy,
    Exception? Function()? failure,
    int? failed,
    bool? limited,
  }) => MergeState(
    clips: clips ?? this.clips,
    phase: phase ?? this.phase,
    progress: progress == null ? this.progress : progress(),
    copy: copy == null ? this.copy : copy(),
    failure: failure == null ? this.failure : failure(),
    failed: failed ?? this.failed,
    limited: limited ?? this.limited,
  );

  @override
  List<Object?> get props => [
    clips,
    phase,
    progress,
    copy,
    failure,
    failed,
    limited,
  ];
}

@injectable
class VideoMergeCubit extends Cubit<MergeState> {
  VideoMergeCubit(this._videos) : super(const MergeState());
  final VideoRepository _videos;

  /// Adds videos after the current ones, up to [mergeLimit].
  Future<void> add({bool fromFiles = false}) async {
    if (!state.canAdd) return;
    emit(
      state.copyWith(
        phase: MergePhase.picking,
        failure: () => null,
        failed: 0,
        limited: false,
      ),
    );
    final added = <MergeClip>[];
    var failed = 0;
    var limited = false;
    Exception? failure;
    try {
      final picked = await _videos.pickMany(fromFiles: fromFiles);
      failed = picked.failed;
      final paths = {for (final clip in state.clips) clip.file.path};
      for (final file in picked.files) {
        // Pickers may hand back one cached copy for the same video. Removing
        // either entry would delete the other's file.
        if (!paths.add(file.path)) {
          failed++;
          continue;
        }
        if (isClosed || state.clips.length + added.length >= mergeLimit) {
          limited = !isClosed;
          await _videos.discard(file);
          continue;
        }
        try {
          added.add(await _videos.clip(file));
        } on VideoFailure catch (e) {
          // A missing reader affects every file. Stop and say so.
          await _videos.discard(file);
          if (e == VideoFailure.readerMissing) failure = e;
          failed++;
        } catch (e) {
          await _videos.discard(file);
          if (AppFailure.from(e) == AppFailure.storageFull) {
            failure = AppFailure.storageFull;
          }
          failed++;
        }
      }
    } catch (e) {
      failure = AppFailure.from(e);
    }
    if (isClosed) {
      for (final clip in added) {
        await _videos.discard(clip.file);
      }
      return;
    }
    emit(
      state.copyWith(
        clips: [...state.clips, ...added],
        phase: MergePhase.idle,
        copy: added.isEmpty ? null : () => null,
        failure: () => failure,
        failed: failure == null ? failed : 0,
        limited: limited,
      ),
    );
  }

  Future<void> remove(MergeClip clip) async {
    if (state.busy || !state.clips.contains(clip)) return;
    emit(
      state.copyWith(
        clips: [...state.clips]..remove(clip),
        copy: () => null,
        failure: () => null,
        failed: 0,
        limited: false,
      ),
    );
    await _videos.discard(clip.file);
  }

  /// Moves the video at [from] so that it ends up at [to].
  void move(int from, int to) {
    if (state.busy || from == to || from < 0 || from >= state.clips.length) {
      return;
    }
    final clips = [...state.clips];
    final clip = clips.removeAt(from);
    clips.insert(to.clamp(0, clips.length), clip);
    emit(state.copyWith(clips: clips, copy: () => null, failure: () => null));
  }

  void cancel() {
    if (state.phase == MergePhase.merging) {
      emit(state.copyWith(phase: MergePhase.cancelling));
    }
  }

  Future<void> merge() async {
    final job = state.job;
    if (state.busy || !job.ready || state.copy != null) return;
    emit(
      state.copyWith(
        phase: MergePhase.merging,
        progress: () => null,
        failure: () => null,
        failed: 0,
        limited: false,
      ),
    );
    bool cancelled() => isClosed || state.phase == MergePhase.cancelling;
    try {
      final copy = await _videos.merge(
        job,
        cancelled: cancelled,
        progress: (value) {
          if (cancelled()) return;
          final percent = value == null
              ? null
              : (100 * value).floor().clamp(0, 99);
          if (state.progress != percent) {
            emit(state.copyWith(progress: () => percent));
          }
        },
        committing: () {
          if (!isClosed) emit(state.copyWith(phase: MergePhase.committing));
        },
      );
      if (!isClosed) {
        emit(state.copyWith(phase: MergePhase.idle, copy: () => copy));
      }
    } catch (e) {
      if (!isClosed) {
        emit(
          state.copyWith(
            phase: MergePhase.idle,
            progress: () => null,
            failure: () => cancelled()
                ? AppFailure.cancelled
                : e is VideoFailure
                ? e
                : AppFailure.from(e),
          ),
        );
      }
    } finally {
      if (isClosed) {
        for (final clip in job.clips) {
          await _videos.discard(clip.file);
        }
      }
    }
  }

  Future<void> share(Rect origin) async {
    final copy = state.copy;
    if (copy == null || state.busy) return;
    emit(state.copyWith(phase: MergePhase.sharing));
    try {
      await _videos.share(copy, origin);
      if (!isClosed) emit(state.copyWith(phase: MergePhase.idle));
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            phase: MergePhase.idle,
            failure: () => VideoFailure.share,
          ),
        );
      }
    }
  }

  @override
  Future<void> close() async {
    final clips = state.clips;
    final processing =
        state.phase == MergePhase.merging ||
        state.phase == MergePhase.cancelling ||
        state.phase == MergePhase.committing;
    await super.close();
    // A running merge discards its inputs once the encoder stops.
    if (!processing) {
      for (final clip in clips) {
        await _videos.discard(clip.file);
      }
    }
  }
}
