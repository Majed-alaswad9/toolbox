import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../core/services/errors.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../../videos/domain/video.dart' show VideoFailure;
import '../domain/audio_convert.dart';
import '../domain/audio_merge.dart';
import '../domain/audio_trim.dart';
import 'sound_notice.dart';

enum MergeAudioPhase { loading, idle, picking, merging, cancelling, committing }

final class MergeAudioState extends Equatable {
  const MergeAudioState({
    this.phase = MergeAudioPhase.loading,
    this.job = const AudioMerge(),
    this.progress,
    this.copy,
    this.recent = const [],
    this.notice,
    this.failure,
  });
  final MergeAudioPhase phase;
  final AudioMerge job;
  final double? progress;

  /// The saved result of [job]. Any change to the job clears it.
  final AudioFile? copy;
  final List<AudioFile> recent;

  /// What the page reports about the last pick.
  final SoundNotice? notice;
  final Exception? failure;

  bool get busy => phase != MergeAudioPhase.idle;
  bool get canAdd => !busy && job.sources.length < audioMergeLimit;
  bool get canMerge => !busy && copy == null && job.ready;

  MergeAudioState copyWith({
    MergeAudioPhase? phase,
    AudioMerge? job,
    double? Function()? progress,
    AudioFile? Function()? copy,
    List<AudioFile>? recent,
    SoundNotice? Function()? notice,
    Exception? Function()? failure,
  }) => MergeAudioState(
    phase: phase ?? this.phase,
    job: job ?? this.job,
    progress: progress == null ? this.progress : progress(),
    copy: copy == null ? this.copy : copy(),
    recent: recent ?? this.recent,
    notice: notice == null ? this.notice : notice(),
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => [
    phase,
    job,
    progress,
    copy,
    recent,
    notice,
    failure,
  ];
}

@injectable
class MergeAudioCubit extends Cubit<MergeAudioState> {
  MergeAudioCubit(this._merger) : super(const MergeAudioState());
  final AudioMerger _merger;
  bool _merging = false;
  bool _sharing = false;

  Future<void> initialize() async {
    List<AudioFile> recent = const [];
    SoundNotice? notice;
    try {
      recent = await _merger.recent();
    } catch (_) {
      notice = const SoundNotice(failure: AudioFailure.history);
    }
    if (isClosed) return;
    emit(
      state.copyWith(
        phase: MergeAudioPhase.idle,
        recent: recent,
        notice: () => notice,
      ),
    );
  }

  static Exception _failure(Object error, Exception fallback) =>
      error is AudioFailure ||
          error is AppFailure ||
          error is VideoFailure ||
          error is MergeFileFailure
      ? error as Exception
      : fallback;

  /// Adds files after the ones in the list.
  Future<void> pick() async {
    if (!state.canAdd) return;
    final before = state.copyWith(notice: () => null, failure: () => null);
    final listed = before.job.sources;
    emit(before.copyWith(phase: MergeAudioPhase.picking));
    try {
      final (:sources, :failed, :failure, :limited) = await _merger.pick(
        limit: audioMergeLimit - listed.length,
        kept: {for (final source in listed) source.file.path},
      );
      if (isClosed) return _discardAll(sources);
      emit(
        before.copyWith(
          job: before.job.copyWith(
            sources: List.unmodifiable([...listed, ...sources]),
          ),
          copy: sources.isEmpty ? null : () => null,
          notice: () => failed > 0 || limited
              ? SoundNotice(failure: failure, failed: failed, limited: limited)
              : null,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        before.copyWith(
          notice: () =>
              SoundNotice(failure: _failure(error, AppFailure.unreadable)),
        ),
      );
    }
  }

  void _change(AudioMerge job) => emit(
    state.copyWith(
      job: job,
      copy: () => null,
      notice: () => null,
      failure: () => null,
    ),
  );

  /// Changes the options, not the files.
  void select(AudioMerge job) {
    if (state.busy || job == state.job || job.sources != state.job.sources) {
      return;
    }
    _change(job);
  }

  void remove(ConvertSource source) {
    final sources = state.job.sources;
    if (state.busy || !sources.contains(source)) return;
    _change(
      state.job.copyWith(
        sources: List.unmodifiable([...sources]..remove(source)),
      ),
    );
    _discardAll([source]);
  }

  /// Moves the file at [from] so that it ends up at [to].
  void move(int from, int to) {
    final sources = [...state.job.sources];
    if (state.busy || from == to || from < 0 || from >= sources.length) return;
    final source = sources.removeAt(from);
    sources.insert(to.clamp(0, sources.length), source);
    _change(state.job.copyWith(sources: List.unmodifiable(sources)));
  }

  /// Releases every file and starts over with the same options.
  void clear() {
    if (state.busy) return;
    final sources = state.job.sources;
    _change(state.job.copyWith(sources: const []));
    _discardAll(sources);
  }

  void cancel() {
    if (state.phase == MergeAudioPhase.merging) {
      emit(state.copyWith(phase: MergeAudioPhase.cancelling));
    }
  }

  bool _cancelled() => isClosed || state.phase == MergeAudioPhase.cancelling;

  Future<void> merge() async {
    if (!state.canMerge) return;
    final job = state.job;
    _merging = true;
    emit(
      state.copyWith(
        phase: MergeAudioPhase.merging,
        progress: () => null,
        notice: () => null,
        failure: () => null,
      ),
    );
    try {
      final copy = await _merger.merge(
        job,
        cancelled: _cancelled,
        progress: (fraction) {
          if (!_cancelled()) emit(state.copyWith(progress: () => fraction));
        },
        committing: () {
          if (!isClosed) {
            emit(state.copyWith(phase: MergeAudioPhase.committing));
          }
        },
      );
      if (isClosed) return;
      emit(
        state.copyWith(
          phase: MergeAudioPhase.idle,
          copy: () => copy,
          recent: List.unmodifiable([copy, ...state.recent].take(5)),
        ),
      );
    } catch (error) {
      if (isClosed) return;
      final failure = _cancelled()
          ? AppFailure.cancelled
          : _failure(error, AudioFailure.merge);
      emit(state.copyWith(phase: MergeAudioPhase.idle, failure: () => failure));
    } finally {
      _merging = false;
      // The merger may have been reading the files until now.
      if (isClosed) _discardAll(job.sources);
    }
  }

  /// False only when the copy could not be handed to the platform.
  Future<bool> share(AudioFile copy, ShareOrigin origin) async {
    if (_sharing) return true; // The sheet from the first tap is opening.
    _sharing = true;
    try {
      await _merger.share(copy, origin);
      return true;
    } catch (_) {
      return false;
    } finally {
      _sharing = false;
    }
  }

  void _discardAll(Iterable<ConvertSource> sources) {
    for (final source in sources) {
      unawaited(_merger.discard(source.file));
    }
  }

  @override
  Future<void> close() {
    if (!isClosed && !_merging) _discardAll(state.job.sources);
    return super.close();
  }
}
