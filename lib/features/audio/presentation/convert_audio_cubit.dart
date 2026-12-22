import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../core/services/errors.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../../videos/domain/video.dart' show VideoFailure;
import '../domain/audio_convert.dart';
import '../domain/audio_trim.dart';
import 'sound_notice.dart';

enum ConvertPhase { loading, ready, picking, running, cancelling, done }

/// One chosen file and, once the conversion has run, what became of it.
final class ConvertItem extends Equatable {
  const ConvertItem(
    this.source, {
    this.copy,
    this.failure,
    this.skipped = false,
  });
  final ConvertSource source;
  final AudioFile? copy;
  final Exception? failure;

  /// The file was in the chosen format already.
  final bool skipped;

  bool get finished => copy != null || failure != null || skipped;

  @override
  List<Object?> get props => [source, copy, failure, skipped];
}

final class ConvertAudioState extends Equatable {
  const ConvertAudioState({
    this.phase = ConvertPhase.loading,
    this.conversion = const AudioConversion(),
    this.items = const [],
    this.current,
    this.progress,
    this.recent = const [],
    this.notice,
    this.failure,
  });
  final ConvertPhase phase;
  final AudioConversion conversion;
  final List<ConvertItem> items;

  /// The index of the file being converted.
  final int? current;
  final double? progress;
  final List<AudioFile> recent;
  final SoundNotice? notice;

  /// Ended the run early, such as a cancellation or full storage.
  final Exception? failure;

  bool get processing =>
      phase == ConvertPhase.running || phase == ConvertPhase.cancelling;
  bool get canAdd => phase == ConvertPhase.ready && items.length < convertLimit;
  List<AudioFile> get copies => [for (final item in items) ?item.copy];

  /// The files that this conversion has something to do for.
  Iterable<ConvertSource> get pending => [
    for (final ConvertItem(:source) in items)
      if (!conversion.satisfiedBy(source) && conversion.problem(source) == null)
        source,
  ];
  bool get canRun => phase == ConvertPhase.ready && pending.isNotEmpty;

  /// Share of all files converted, counting the current one.
  double get overall {
    if (items.isEmpty) return 0;
    final done = items.where((item) => item.finished).length;
    return ((done + (progress ?? 0)) / items.length).clamp(0, 1);
  }

  ConvertAudioState copyWith({
    ConvertPhase? phase,
    AudioConversion? conversion,
    List<ConvertItem>? items,
    int? Function()? current,
    double? Function()? progress,
    List<AudioFile>? recent,
    SoundNotice? Function()? notice,
    Exception? Function()? failure,
  }) => ConvertAudioState(
    phase: phase ?? this.phase,
    conversion: conversion ?? this.conversion,
    items: items ?? this.items,
    current: current == null ? this.current : current(),
    progress: progress == null ? this.progress : progress(),
    recent: recent ?? this.recent,
    notice: notice == null ? this.notice : notice(),
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => [
    phase,
    conversion,
    items,
    current,
    progress,
    recent,
    notice,
    failure,
  ];
}

@injectable
class ConvertAudioCubit extends Cubit<ConvertAudioState> {
  ConvertAudioCubit(this._converter) : super(const ConvertAudioState());
  final AudioConverter _converter;
  bool _sharing = false;

  Future<void> initialize() async {
    List<AudioFile> recent = const [];
    SoundNotice? notice;
    try {
      recent = await _converter.recent();
    } catch (_) {
      notice = const SoundNotice(failure: AudioFailure.history);
    }
    if (isClosed) return;
    emit(
      state.copyWith(
        phase: ConvertPhase.ready,
        recent: recent,
        notice: () => notice,
      ),
    );
  }

  static Exception _failure(Object error, Exception fallback) =>
      error is AudioFailure || error is AppFailure || error is VideoFailure
      ? error as Exception
      : fallback;

  /// Adds files to the list.
  Future<void> pick() async {
    if (!state.canAdd) return;
    final before = state.copyWith(notice: () => null);
    emit(before.copyWith(phase: ConvertPhase.picking));
    try {
      final (:sources, :failed, :failure, :limited) = await _converter.pick(
        limit: convertLimit - before.items.length,
        kept: {for (final item in before.items) item.source.file.path},
      );
      if (isClosed) return _discardAll(sources);
      emit(
        before.copyWith(
          items: List.unmodifiable([
            ...before.items,
            ...sources.map(ConvertItem.new),
          ]),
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

  void select(AudioConversion conversion) {
    if (state.phase != ConvertPhase.ready) return;
    emit(state.copyWith(conversion: conversion));
  }

  void remove(ConvertItem item) {
    if (state.phase != ConvertPhase.ready) return;
    _discardAll([item.source]);
    emit(
      state.copyWith(
        items: List.unmodifiable([...state.items]..remove(item)),
        notice: () => null,
      ),
    );
  }

  /// Releases every file and starts over with the same options.
  void clear() {
    if (state.phase != ConvertPhase.ready && state.phase != ConvertPhase.done) {
      return;
    }
    _discardAll(_sources);
    emit(
      ConvertAudioState(
        phase: ConvertPhase.ready,
        conversion: state.conversion,
        recent: state.recent,
      ),
    );
  }

  void cancel() {
    if (state.phase == ConvertPhase.running) {
      emit(state.copyWith(phase: ConvertPhase.cancelling));
    }
  }

  bool _cancelled() => isClosed || state.phase == ConvertPhase.cancelling;

  /// Converts the files one at a time. One that fails does not stop the
  /// others, except when storage is full.
  Future<void> run() async {
    if (!state.canRun) return;
    final conversion = state.conversion;
    final items = [for (final item in state.items) ConvertItem(item.source)];
    emit(
      state.copyWith(
        phase: ConvertPhase.running,
        items: List.unmodifiable(items),
        notice: () => null,
        failure: () => null,
      ),
    );
    Exception? stopped;
    for (final (i, ConvertItem(:source)) in items.indexed.toList()) {
      if (_cancelled()) break;
      if (conversion.satisfiedBy(source)) {
        items[i] = ConvertItem(source, skipped: true);
        continue;
      }
      if (conversion.problem(source) case final problem?) {
        items[i] = ConvertItem(source, failure: problem);
        continue;
      }
      emit(
        state.copyWith(
          items: List.unmodifiable(items),
          current: () => i,
          progress: () => null,
        ),
      );
      try {
        final copy = await _converter.convert(
          source,
          conversion,
          cancelled: _cancelled,
          progress: (fraction) {
            if (!_cancelled()) emit(state.copyWith(progress: () => fraction));
          },
        );
        items[i] = ConvertItem(source, copy: copy);
      } catch (error) {
        if (_cancelled()) break;
        final failure = _failure(error, AudioFailure.convert);
        items[i] = ConvertItem(source, failure: failure);
        if (failure == AppFailure.storageFull) {
          stopped = failure;
          break;
        }
      }
    }
    // The converter may have been reading a file until convert() returned.
    if (isClosed) return _discardAll([for (final item in items) item.source]);
    final saved = [for (final item in items) ?item.copy];
    emit(
      ConvertAudioState(
        phase: ConvertPhase.done,
        conversion: conversion,
        items: List.unmodifiable(items),
        recent: List.unmodifiable([...saved.reversed, ...state.recent].take(5)),
        failure: state.phase == ConvertPhase.cancelling
            ? AppFailure.cancelled
            : stopped,
      ),
    );
  }

  /// False only when the copies could not be handed to the platform.
  Future<bool> share(List<AudioFile> copies, ShareOrigin origin) async {
    if (_sharing) return true; // The sheet from the first tap is opening.
    if (copies.isEmpty) return false;
    _sharing = true;
    try {
      await _converter.share(copies, origin);
      return true;
    } catch (_) {
      return false;
    } finally {
      _sharing = false;
    }
  }

  List<ConvertSource> get _sources => [
    for (final item in state.items) item.source,
  ];

  void _discardAll(Iterable<ConvertSource> sources) {
    for (final source in sources) {
      unawaited(_converter.discard(source.file));
    }
  }

  @override
  Future<void> close() {
    if (!isClosed && !state.processing) _discardAll(_sources);
    return super.close();
  }
}
