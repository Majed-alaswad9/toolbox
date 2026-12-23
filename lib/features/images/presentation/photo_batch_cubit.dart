import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show protected;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/photo.dart';

/// The most photos in one batch. Each one keeps a private copy and a preview
/// until the batch is cleared.
const batchLimit = 20;

enum BatchPhase { loading, idle, picking, ready, running, cancelling, done }

/// One chosen photo and, once the batch has run, what became of it.
final class BatchItem extends Equatable {
  const BatchItem(
    this.source, {
    this.copy,
    this.size,
    this.failure,
    this.skipped = false,
  });
  final Photo source;
  final SavedPhoto? copy;

  /// Dimensions of [copy].
  final PixelSize? size;
  final PhotoFailure? failure;

  /// The tool had nothing to do for this photo, such as a format it is in.
  final bool skipped;

  bool get finished => copy != null || failure != null || skipped;

  @override
  List<Object?> get props => [source, copy, size, failure, skipped];
}

/// The picking problem, if any, that the page reports.
final class BatchNotice extends Equatable {
  const BatchNotice({this.failure, this.failed = 0, this.limited = false});
  final PhotoFailure? failure;
  final int failed;
  final bool limited;

  @override
  List<Object?> get props => [failure, failed, limited];
}

/// [T] holds one tool's options for every photo in the batch.
final class PhotoBatchState<T> extends Equatable {
  const PhotoBatchState(
    this.phase, {
    required this.settings,
    this.items = const [],
    this.current,
    this.progress,
    this.recent = const [],
    this.notice,
    this.failure,
    this.pack,
  });
  final BatchPhase phase;
  final T settings;
  final List<BatchItem> items;

  /// The index of the photo being processed.
  final int? current;

  /// How much of the current photo's copy is written.
  final double? progress;
  final List<SavedPhoto> recent;
  final BatchNotice? notice;

  /// Ends the batch early, such as a cancellation or full storage.
  final PhotoFailure? failure;

  /// One saved file that holds every copy, for tools that pack them. The
  /// copies are then not saved on their own.
  final SavedPhoto? pack;

  bool get processing =>
      phase == BatchPhase.running || phase == BatchPhase.cancelling;
  bool get canAdd =>
      (phase == BatchPhase.idle || phase == BatchPhase.ready) &&
      items.length < batchLimit;
  List<SavedPhoto> get copies => [for (final item in items) ?item.copy];

  /// Share of the whole batch processed, counting the current photo's file.
  double get overall {
    if (items.isEmpty) return 0;
    final done = items.where((item) => item.finished).length;
    return ((done + (progress ?? 0)) / items.length).clamp(0, 1);
  }

  PhotoBatchState<T> copyWith({
    BatchPhase? phase,
    T? settings,
    List<BatchItem>? items,
    int? Function()? current,
    double? Function()? progress,
    List<SavedPhoto>? recent,
    BatchNotice? Function()? notice,
    PhotoFailure? Function()? failure,
  }) => PhotoBatchState(
    phase ?? this.phase,
    settings: settings ?? this.settings,
    items: items ?? this.items,
    current: current == null ? this.current : current(),
    progress: progress == null ? this.progress : progress(),
    recent: recent ?? this.recent,
    notice: notice == null ? this.notice : notice(),
    failure: failure == null ? this.failure : failure(),
    pack: pack,
  );

  @override
  List<Object?> get props => [
    phase,
    settings,
    items,
    current,
    progress,
    recent,
    notice,
    failure,
    pack,
  ];
}

/// The shared flow for tools that process several photos one after another
/// with the same options. A tool turns its options into a [PhotoJob].
abstract class PhotoBatchCubit<T> extends Cubit<PhotoBatchState<T>> {
  PhotoBatchCubit(
    this._repository,
    this.operation,
    T settings, {
    this.anyFormat = false,
  }) : super(PhotoBatchState(BatchPhase.loading, settings: settings));
  final PhotoRepository _repository;
  final String operation;

  /// Accepts every readable format, and files outside the photo library.
  final bool anyFormat;
  bool _sharing = false;

  /// Null when this photo needs no work, which skips it.
  @protected
  PhotoJob? jobFor(Photo source, T settings);

  /// Makes and saves one copy.
  @protected
  Future<({SavedPhoto file, PixelSize size})> process(
    Photo source,
    PhotoJob job,
    T settings, {
    required bool Function() cancelled,
    required void Function(double fraction) saving,
  }) async => (
    file: await _repository.process(
      source,
      job,
      cancelled: cancelled,
      saving: saving,
      committing: () {},
    ),
    size: job.size,
  );

  /// Whether [pack] gathers the copies instead of saving each one.
  @protected
  bool packs(T settings) => false;

  /// Saves one file that holds [copies].
  @protected
  Future<SavedPhoto> pack(
    List<SavedPhoto> copies, {
    required bool Function() cancelled,
    required void Function(double fraction) saving,
  }) => throw UnsupportedError('This tool saves separate copies');

  /// Opens the share sheet for saved [files].
  @protected
  Future<void> deliver(List<SavedPhoto> files, ShareOrigin origin) =>
      files.length == 1
      ? _repository.share(files.single, origin)
      : _repository.shareAll(files, origin);

  /// Options after the selection changed. May inspect the new photos.
  @protected
  Future<T> settingsFor(List<Photo> photos, T current) async => current;

  @protected
  void update(T Function(T settings) change) {
    if (state.phase != BatchPhase.ready) return;
    emit(state.copyWith(settings: change(state.settings)));
  }

  bool get canRun =>
      !isClosed &&
      state.phase == BatchPhase.ready &&
      state.items.any((item) => jobFor(item.source, state.settings) != null);

  Future<void> initialize() async {
    List<SavedPhoto> recent = const [];
    PhotoFailure? warning;
    try {
      recent = await _repository.recent(operation);
    } catch (_) {
      warning = PhotoFailure.history;
    }
    if (isClosed) return;
    emit(
      state.copyWith(
        phase: BatchPhase.idle,
        recent: recent,
        notice: () => warning == null ? null : BatchNotice(failure: warning),
      ),
    );
    await _add(recover: true);
  }

  Future<void> pick({bool fromFiles = false}) => _add(fromFiles: fromFiles);

  Future<void> _add({bool fromFiles = false, bool recover = false}) async {
    if (!state.canAdd) return;
    final previous = state;
    if (!recover) {
      emit(state.copyWith(phase: BatchPhase.picking, notice: () => null));
    }
    try {
      final selection = await _repository.pickMany(
        limit: batchLimit - previous.items.length,
        recover: recover,
        fromFiles: fromFiles,
        anyFormat: anyFormat,
      );
      if (isClosed) return _discardAll(selection.photos);
      final photos = [
        for (final item in previous.items) item.source,
        ...selection.photos,
      ];
      final settings = selection.photos.isEmpty
          ? previous.settings
          : await settingsFor(photos, previous.settings);
      if (isClosed) return _discardAll(selection.photos);
      final notice = selection.failed > 0 || selection.limited
          ? BatchNotice(
              failure: selection.failure,
              failed: selection.failed,
              limited: selection.limited,
            )
          : previous.notice;
      emit(
        PhotoBatchState(
          photos.isEmpty ? BatchPhase.idle : BatchPhase.ready,
          settings: settings,
          items: List.unmodifiable(photos.map(BatchItem.new)),
          recent: previous.recent,
          notice: recover && selection.photos.isEmpty
              ? previous.notice
              : notice,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        previous.copyWith(
          notice: () =>
              BatchNotice(failure: _failure(error, PhotoFailure.read)),
        ),
      );
    }
  }

  /// Takes one photo out of the batch before it runs.
  void remove(BatchItem item) {
    if (state.phase != BatchPhase.ready) return;
    final items = [...state.items]..remove(item);
    unawaited(_repository.discard(item.source));
    emit(
      state.copyWith(
        phase: items.isEmpty ? BatchPhase.idle : BatchPhase.ready,
        items: List.unmodifiable(items),
        notice: () => null,
      ),
    );
  }

  /// Releases every photo and starts over.
  void clear() {
    if (state.phase != BatchPhase.ready && state.phase != BatchPhase.done) {
      return;
    }
    _discardAll([for (final item in state.items) item.source]);
    emit(
      PhotoBatchState(
        BatchPhase.idle,
        settings: state.settings,
        recent: state.recent,
      ),
    );
  }

  void cancel() {
    if (state.phase == BatchPhase.running) {
      emit(state.copyWith(phase: BatchPhase.cancelling));
    }
  }

  bool get _cancelled => isClosed || state.phase == BatchPhase.cancelling;

  /// Processes the photos one at a time. A photo that fails does not stop the
  /// others, except when storage is full.
  Future<void> run() async {
    if (!canRun) return;
    final settings = state.settings;
    final items = [for (final item in state.items) BatchItem(item.source)];
    emit(
      state.copyWith(
        phase: BatchPhase.running,
        items: List.unmodifiable(items),
        notice: () => null,
        failure: () => null,
      ),
    );
    PhotoFailure? stopped;
    for (var i = 0; i < items.length; i++) {
      if (_cancelled) break;
      final source = items[i].source;
      final job = jobFor(source, settings);
      if (job == null) {
        items[i] = BatchItem(source, skipped: true);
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
        final copy = await process(
          source,
          job,
          settings,
          cancelled: () => _cancelled,
          saving: _saving,
        );
        items[i] = BatchItem(source, copy: copy.file, size: copy.size);
      } catch (error) {
        if (_cancelled) break;
        final failure = _failure(error, PhotoFailure.process);
        items[i] = BatchItem(source, failure: failure);
        if (failure == PhotoFailure.storageFull) {
          stopped = failure;
          break;
        }
      }
    }
    SavedPhoto? packed;
    if (packs(settings)) {
      final copies = [for (final item in items) ?item.copy];
      if (!_cancelled && stopped == null && copies.isNotEmpty) {
        try {
          packed = await pack(
            copies,
            cancelled: () => _cancelled,
            saving: _saving,
          );
        } catch (error) {
          stopped = _failure(error, PhotoFailure.process);
        }
      }
      if (packed == null) {
        // Nothing was saved, so no photo may look finished.
        for (final (i, item) in items.indexed) {
          if (item.copy != null) items[i] = BatchItem(item.source);
        }
      }
    }
    if (isClosed) {
      // The codec may have been reading a copy until process() returned.
      return _discardAll([for (final item in items) item.source]);
    }
    final saved = [
      if (packed == null)
        for (final item in items) ?item.copy,
    ];
    emit(
      PhotoBatchState(
        BatchPhase.done,
        settings: settings,
        items: List.unmodifiable(items),
        recent: List.unmodifiable([...saved.reversed, ...state.recent].take(5)),
        // A file that was finished before the tap on Cancel counts.
        failure: state.phase == BatchPhase.cancelling && packed == null
            ? PhotoFailure.cancelled
            : stopped,
        pack: packed,
      ),
    );
  }

  void _saving(double fraction) {
    if (!_cancelled) emit(state.copyWith(progress: () => fraction));
  }

  /// False only when the copies could not be handed to the platform.
  Future<bool> share(List<SavedPhoto> photos, ShareOrigin origin) async {
    if (_sharing) return true; // The sheet from the first tap is opening.
    final known = {...state.recent, ...state.copies, ?state.pack};
    if (photos.isEmpty || !photos.every(known.contains)) return false;
    _sharing = true;
    try {
      await deliver(photos, origin);
      return true;
    } catch (_) {
      return false;
    } finally {
      _sharing = false;
    }
  }

  void _discardAll(Iterable<Photo> photos) {
    for (final photo in photos) {
      unawaited(_repository.discard(photo));
    }
  }

  @override
  Future<void> close() {
    if (!isClosed && !state.processing) {
      _discardAll([for (final item in state.items) item.source]);
    }
    return super.close();
  }

  static PhotoFailure _failure(Object error, PhotoFailure fallback) =>
      error is PhotoFailure ? error : fallback;
}
