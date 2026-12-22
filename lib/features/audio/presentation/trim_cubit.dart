import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../core/services/errors.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../../videos/domain/video.dart' show VideoFailure;
import '../domain/audio_trim.dart';

enum TrimPhase {
  loading,
  idle,
  picking,
  reading,
  saving,
  cancelling,
  committing,
}

final class TrimState extends Equatable {
  const TrimState({
    this.phase = TrimPhase.loading,
    this.trim,
    this.progress,
    this.playhead,
    this.copy,
    this.recent = const [],
    this.failure,
  });
  final TrimPhase phase;
  final AudioTrim? trim;
  final double? progress;

  /// Where the chosen part is playing. Null when nothing plays.
  final Duration? playhead;
  final AudioFile? copy;
  final List<AudioFile> recent;
  final Exception? failure;

  bool get busy => phase != TrimPhase.idle;
  bool get playing => playhead != null;
  bool get canSave => !busy && copy == null && trim != null && !trim!.whole;

  TrimState copyWith({
    TrimPhase? phase,
    AudioTrim? Function()? trim,
    double? Function()? progress,
    Duration? Function()? playhead,
    AudioFile? Function()? copy,
    List<AudioFile>? recent,
    Exception? Function()? failure,
  }) => TrimState(
    phase: phase ?? this.phase,
    trim: trim == null ? this.trim : trim(),
    progress: progress == null ? this.progress : progress(),
    playhead: playhead == null ? this.playhead : playhead(),
    copy: copy == null ? this.copy : copy(),
    recent: recent ?? this.recent,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => [
    phase,
    trim,
    progress,
    playhead,
    copy,
    recent,
    failure,
  ];
}

@injectable
class TrimCubit extends Cubit<TrimState> {
  TrimCubit(this._audio) : super(const TrimState());
  final AudioRepository _audio;
  AppLifecycleListener? _lifecycle;
  Timer? _ticker;

  /// The playback in progress. A new one or a stop outdates it.
  Object? _turn;
  bool _saving = false;
  bool _cancelling = false;
  bool _sharing = false;

  Future<void> initialize() async {
    // The system suspends the app soon after, and nobody asked for
    // background playback.
    _lifecycle = AppLifecycleListener(onHide: stop);
    List<AudioFile> recent = const [];
    AudioFailure? failure;
    try {
      recent = await _audio.recent();
    } catch (_) {
      failure = AudioFailure.history;
    }
    if (isClosed) return;
    emit(
      state.copyWith(
        phase: TrimPhase.idle,
        recent: recent,
        failure: () => failure,
      ),
    );
  }

  bool _cancelled() => isClosed || _cancelling;

  static Exception _failure(Object error, Exception fallback) =>
      error is AudioFailure || error is AppFailure || error is VideoFailure
      ? error as Exception
      : fallback;

  /// Opens a file. A cancelled or failed pick keeps the open one.
  Future<void> pick() async {
    if (state.busy) return;
    stop();
    final before = state.copyWith(failure: () => null);
    emit(before.copyWith(phase: TrimPhase.picking));
    _cancelling = false;
    AudioFile? file;
    try {
      file = await _audio.pick();
      if (file == null || isClosed) {
        if (file != null) await _audio.discard(file);
        if (!isClosed) emit(before);
        return;
      }
      emit(state.copyWith(phase: TrimPhase.reading));
      final source = await _audio.open(
        file,
        cancelled: _cancelled,
        progress: _report,
      );
      final trim = AudioTrim.whole(source);
      if (_cancelled()) throw AppFailure.cancelled;
      if (before.trim case final old?) {
        unawaited(_audio.discard(old.source.file));
      }
      emit(
        before.copyWith(
          phase: TrimPhase.idle,
          trim: () => trim,
          copy: () => null,
        ),
      );
    } catch (error) {
      if (file != null) unawaited(_audio.discard(file));
      if (isClosed) return;
      emit(
        before.copyWith(
          failure: () =>
              _cancelling ? null : _failure(error, AppFailure.unreadable),
        ),
      );
    }
  }

  void _report(double? fraction) {
    if (!_cancelled()) emit(state.copyWith(progress: () => fraction));
  }

  /// Changes the part or the format, which outdates the saved copy.
  void select(AudioTrim trim) {
    final old = state.trim;
    if (state.busy || old == null || trim == old) return;
    if (trim.start != old.start || trim.end != old.end) stop();
    emit(
      state.copyWith(trim: () => trim, copy: () => null, failure: () => null),
    );
  }

  Future<void> play() async {
    final trim = state.trim;
    if (state.busy || trim == null || state.playing) return;
    final turn = _turn = Object();
    emit(state.copyWith(playhead: () => trim.start, failure: () => null));
    try {
      await _audio.play(trim);
    } catch (_) {
      if (_turn != turn) return;
      _still();
      emit(state.copyWith(failure: () => AudioFailure.playback));
      return;
    }
    if (_turn != turn) {
      // Stopped while it was still starting.
      if (_turn == null) await _audio.stop();
      return;
    }
    _ticker = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _follow(turn),
    );
  }

  Future<void> _follow(Object turn) async {
    final time = await _audio.position();
    if (_turn != turn) return;
    if (time == null) {
      _still();
    } else {
      emit(state.copyWith(playhead: () => time));
    }
  }

  void _still() {
    _turn = null;
    _ticker?.cancel();
    _ticker = null;
    if (state.playing) emit(state.copyWith(playhead: () => null));
  }

  void stop() {
    if (!state.playing) return;
    _still();
    unawaited(_audio.stop());
  }

  void cancel() {
    if (state.phase case TrimPhase.reading || TrimPhase.saving) {
      _cancelling = true;
      emit(state.copyWith(phase: TrimPhase.cancelling));
    }
  }

  Future<void> save() async {
    final trim = state.trim;
    if (!state.canSave || trim == null) return;
    stop();
    _cancelling = false;
    _saving = true;
    emit(
      state.copyWith(
        phase: TrimPhase.saving,
        progress: () => null,
        failure: () => null,
      ),
    );
    try {
      final copy = await _audio.trim(
        trim,
        cancelled: _cancelled,
        progress: _report,
        committing: () {
          if (!isClosed) emit(state.copyWith(phase: TrimPhase.committing));
        },
      );
      if (isClosed) return;
      emit(
        state.copyWith(
          phase: TrimPhase.idle,
          progress: () => null,
          copy: () => copy,
          recent: List.unmodifiable([copy, ...state.recent].take(5)),
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          phase: TrimPhase.idle,
          progress: () => null,
          failure: () => _cancelling
              ? AppFailure.cancelled
              : _failure(error, AudioFailure.trim),
        ),
      );
    } finally {
      _saving = false;
      // The export may have been reading the file until it returned.
      if (isClosed) unawaited(_audio.discard(trim.source.file));
    }
  }

  /// Releases the file to start again.
  void clear() {
    if (state.busy) return;
    stop();
    if (state.trim case final trim?) {
      unawaited(_audio.discard(trim.source.file));
    }
    emit(TrimState(phase: TrimPhase.idle, recent: state.recent));
  }

  /// False only when the copy could not be handed to the platform.
  Future<bool> share(AudioFile copy, ShareOrigin origin) async {
    if (_sharing) return true; // The sheet from the first tap is opening.
    if (copy != state.copy && !state.recent.contains(copy)) return false;
    _sharing = true;
    try {
      await _audio.share(copy, origin);
      return true;
    } catch (_) {
      return false;
    } finally {
      _sharing = false;
    }
  }

  @override
  Future<void> close() {
    if (!isClosed) {
      _lifecycle?.dispose();
      _ticker?.cancel();
      _turn = null;
      if (state.playing) unawaited(_audio.stop());
      // A running export releases its file once it stops.
      if (state.trim case final trim? when !_saving) {
        unawaited(_audio.discard(trim.source.file));
      }
    }
    return super.close();
  }
}
