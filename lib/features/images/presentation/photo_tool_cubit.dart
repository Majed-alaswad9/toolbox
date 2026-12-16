import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show protected;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/photo.dart';

enum PhotoPhase {
  loading,
  idle,
  picking,
  ready,
  encoding,
  saving,
  committing,
  cancelling,
  done,
}

/// [T] holds one tool's options, such as a quality or a target size.
final class PhotoToolState<T> extends Equatable {
  const PhotoToolState(
    this.phase, {
    required this.settings,
    this.source,
    this.progress,
    this.recent = const [],
    this.failure,
  });
  final PhotoPhase phase;
  final T settings;
  final Photo? source;
  final double? progress;
  final List<SavedPhoto> recent;
  final PhotoFailure? failure;

  bool get processing => switch (phase) {
    PhotoPhase.encoding ||
    PhotoPhase.saving ||
    PhotoPhase.committing ||
    PhotoPhase.cancelling => true,
    _ => false,
  };

  PhotoToolState<T> transition(
    PhotoPhase next, {
    PhotoFailure? failure,
    double? progress,
  }) => PhotoToolState(
    next,
    settings: settings,
    source: source,
    progress: progress,
    recent: recent,
    failure: failure,
  );

  @override
  List<Object?> get props => [
    phase,
    settings,
    source,
    progress,
    recent,
    failure,
  ];
}

/// The shared pick, process, save and share flow. A tool supplies its options
/// and turns them into a [PhotoJob].
abstract class PhotoToolCubit<T> extends Cubit<PhotoToolState<T>> {
  PhotoToolCubit(
    this._repository,
    this.operation,
    T settings, {
    this.anyFormat = false,
  }) : super(PhotoToolState(PhotoPhase.loading, settings: settings));
  final PhotoRepository _repository;
  final String operation;

  /// Accepts every readable format, and files outside the photo library.
  final bool anyFormat;
  bool _sharing = false;

  /// Null while the current options cannot be used.
  @protected
  PhotoJob? jobFor(Photo source, T settings);

  /// Options for a newly chosen photo. Keeps the current ones by default.
  @protected
  T settingsFor(Photo source) => state.settings;

  PhotoJob? get _readyJob => !isClosed && state.phase == PhotoPhase.ready
      ? jobFor(state.source!, state.settings)
      : null;

  bool get canRun => _readyJob != null;

  @protected
  void update(T Function(Photo source) settings) {
    if (state.phase != PhotoPhase.ready) return;
    emit(
      PhotoToolState(
        PhotoPhase.ready,
        settings: settings(state.source!),
        source: state.source,
        recent: state.recent,
      ),
    );
  }

  Future<void> initialize() async {
    List<SavedPhoto> recent = const [];
    PhotoFailure? warning;
    try {
      recent = await _repository.recent(operation);
    } catch (_) {
      warning = PhotoFailure.history;
    }
    if (isClosed) return;
    try {
      final recovered = await _repository.pick(
        recover: true,
        anyFormat: anyFormat,
      );
      if (isClosed) return _discard(recovered);
      emit(
        PhotoToolState(
          recovered == null ? PhotoPhase.idle : PhotoPhase.ready,
          settings: recovered == null ? state.settings : settingsFor(recovered),
          source: recovered,
          recent: recent,
          failure: warning,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        PhotoToolState(
          PhotoPhase.idle,
          settings: state.settings,
          recent: recent,
          failure: _failure(error, PhotoFailure.read),
        ),
      );
    }
  }

  Future<void> pick({bool fromFiles = false}) async {
    if (state.phase != PhotoPhase.idle && state.phase != PhotoPhase.ready) {
      return;
    }
    final previous = state;
    emit(state.transition(PhotoPhase.picking));
    try {
      final source = await _repository.pick(
        fromFiles: fromFiles,
        anyFormat: anyFormat,
      );
      if (isClosed) return _discard(source);
      if (source == null) return emit(previous);
      if (source.path != previous.source?.path) _discard(previous.source);
      emit(
        PhotoToolState(
          PhotoPhase.ready,
          settings: settingsFor(source),
          source: source,
          recent: previous.recent,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        previous.transition(
          previous.phase,
          failure: _failure(error, PhotoFailure.read),
        ),
      );
    }
  }

  void clear() {
    if (state.phase != PhotoPhase.done && state.phase != PhotoPhase.ready) {
      return;
    }
    _discard(state.source);
    emit(
      PhotoToolState(
        PhotoPhase.idle,
        settings: state.settings,
        recent: state.recent,
      ),
    );
  }

  void cancel() {
    if (state.phase == PhotoPhase.encoding ||
        state.phase == PhotoPhase.saving) {
      emit(state.transition(PhotoPhase.cancelling));
    }
  }

  bool get _cancelled => isClosed || state.phase == PhotoPhase.cancelling;

  Future<void> run() async {
    final job = _readyJob;
    if (job == null) return;
    final source = state.source!;
    emit(state.transition(PhotoPhase.encoding));
    try {
      final result = await _repository.process(
        source,
        job,
        cancelled: () => _cancelled,
        saving: (fraction) {
          if (!_cancelled) {
            emit(state.transition(PhotoPhase.saving, progress: fraction));
          }
        },
        committing: () {
          if (!isClosed) emit(state.transition(PhotoPhase.committing));
        },
      );
      if (isClosed) return;
      emit(
        PhotoToolState(
          PhotoPhase.done,
          settings: state.settings,
          source: source,
          recent: List.unmodifiable([result, ...state.recent.take(4)]),
        ),
      );
    } catch (error) {
      if (isClosed) return;
      final failure = _cancelled
          ? PhotoFailure.cancelled
          : _failure(error, PhotoFailure.process);
      emit(state.transition(PhotoPhase.ready, failure: failure));
    } finally {
      // Closing requests cancellation immediately, but the native codec can
      // still be reading the picker's copy until process() returns.
      if (isClosed) await _repository.discard(source);
    }
  }

  /// False only when the copy could not be handed to the platform.
  Future<bool> share(SavedPhoto photo, ShareOrigin origin) async {
    if (_sharing) return true; // The sheet from the first tap is opening.
    if (!state.recent.contains(photo)) return false;
    _sharing = true;
    try {
      await _repository.share(photo, origin);
      return true;
    } catch (_) {
      return false;
    } finally {
      _sharing = false;
    }
  }

  void _discard(Photo? source) {
    if (source != null) unawaited(_repository.discard(source));
  }

  @override
  Future<void> close() {
    if (!isClosed && !state.processing) _discard(state.source);
    return super.close();
  }

  static PhotoFailure _failure(Object error, PhotoFailure fallback) =>
      error is PhotoFailure ? error : fallback;
}
