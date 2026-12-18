import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../../images/presentation/photo_batch_cubit.dart';
import '../domain/pdf.dart';

enum PdfPhase { loading, idle, picking, creating, cancelling, committing }

/// A finished document and how many pages it has.
typedef PdfCopy = ({SavedPdf pdf, int pages});

final class ImagesToPdfState extends Equatable {
  const ImagesToPdfState({
    this.phase = PdfPhase.loading,
    this.photos = const [],
    this.options = const PdfOptions(),
    this.progress,
    this.copy,
    this.recent = const [],
    this.notice,
    this.failure,
  });
  final PdfPhase phase;

  /// One page each, in this order.
  final List<Photo> photos;
  final PdfOptions options;
  final double? progress;
  final PdfCopy? copy;
  final List<SavedPdf> recent;

  /// What happened while choosing photos.
  final BatchNotice? notice;

  /// A [PhotoFailure] or [PdfPageFailure] from the last attempt.
  final Exception? failure;

  bool get busy => phase != PdfPhase.idle;
  bool get canAdd => !busy && photos.length < batchLimit;
  bool get canCreate => !busy && photos.isNotEmpty && copy == null;
  bool get processing =>
      phase == PdfPhase.creating ||
      phase == PdfPhase.cancelling ||
      phase == PdfPhase.committing;

  ImagesToPdfState copyWith({
    PdfPhase? phase,
    List<Photo>? photos,
    PdfOptions? options,
    double? Function()? progress,
    PdfCopy? Function()? copy,
    List<SavedPdf>? recent,
    BatchNotice? Function()? notice,
    Exception? Function()? failure,
  }) => ImagesToPdfState(
    phase: phase ?? this.phase,
    photos: photos ?? this.photos,
    options: options ?? this.options,
    progress: progress == null ? this.progress : progress(),
    copy: copy == null ? this.copy : copy(),
    recent: recent ?? this.recent,
    notice: notice == null ? this.notice : notice(),
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => [
    phase,
    photos,
    options,
    progress,
    copy,
    recent,
    notice,
    failure,
  ];
}

@injectable
class ImagesToPdfCubit extends Cubit<ImagesToPdfState> {
  ImagesToPdfCubit(this._photos, this._pdfs) : super(const ImagesToPdfState());
  final PhotoRepository _photos;
  final PdfRepository _pdfs;
  bool _sharing = false;

  Future<void> initialize() async {
    List<SavedPdf> recent = const [];
    BatchNotice? notice;
    try {
      recent = await _pdfs.recent();
    } catch (_) {
      notice = const BatchNotice(failure: PhotoFailure.history);
    }
    if (isClosed) return;
    emit(
      state.copyWith(
        phase: PdfPhase.idle,
        recent: recent,
        notice: () => notice,
      ),
    );
    // Android can end the app while its picker is open.
    await _add(recover: true);
  }

  Future<void> add({bool fromFiles = false}) => _add(fromFiles: fromFiles);

  Future<void> _add({bool fromFiles = false, bool recover = false}) async {
    if (!state.canAdd) return;
    final before = state;
    if (!recover) {
      emit(state.copyWith(phase: PdfPhase.picking, notice: () => null));
    }
    final PhotoSelection selection;
    try {
      selection = await _photos.pickMany(
        limit: batchLimit - before.photos.length,
        recover: recover,
        fromFiles: fromFiles,
        anyFormat: true,
      );
    } catch (error) {
      if (!isClosed) {
        emit(
          before.copyWith(
            notice: () => BatchNotice(
              failure: error is PhotoFailure ? error : PhotoFailure.read,
            ),
          ),
        );
      }
      return;
    }
    if (isClosed) return _discardAll(selection.photos);
    // A picker may hand back one cached copy twice. Removing either entry
    // would delete the other's file.
    final paths = {for (final photo in before.photos) photo.path};
    final added = <Photo>[];
    var repeated = 0;
    for (final photo in selection.photos) {
      if (paths.add(photo.path)) {
        added.add(photo);
      } else {
        repeated++;
      }
    }
    final failed = selection.failed + repeated;
    emit(
      before.copyWith(
        photos: List.unmodifiable([...before.photos, ...added]),
        copy: added.isEmpty ? null : () => null,
        failure: added.isEmpty ? null : () => null,
        notice: () => failed > 0 || selection.limited
            ? BatchNotice(
                failure: selection.failure,
                failed: failed,
                limited: selection.limited,
              )
            : recover
            ? before.notice
            : null,
      ),
    );
  }

  void remove(Photo photo) {
    if (state.busy || !state.photos.contains(photo)) return;
    emit(
      state.copyWith(
        photos: List.unmodifiable([...state.photos]..remove(photo)),
        copy: () => null,
        failure: () => null,
        notice: () => null,
      ),
    );
    unawaited(_photos.discard(photo));
  }

  /// Moves the photo at [from] so that it ends up at [to].
  void move(int from, int to) {
    if (state.busy || from == to || from < 0 || from >= state.photos.length) {
      return;
    }
    final photos = [...state.photos];
    final photo = photos.removeAt(from);
    photos.insert(to.clamp(0, photos.length), photo);
    emit(
      state.copyWith(
        photos: List.unmodifiable(photos),
        copy: () => null,
        failure: () => null,
      ),
    );
  }

  void setPageSize(PdfPageSize size) =>
      _update(state.options.copyWith(pageSize: size));
  void setMargin(bool margin) =>
      _update(state.options.copyWith(margin: margin));
  void setQuality(PdfQuality quality) =>
      _update(state.options.copyWith(quality: quality));

  void _update(PdfOptions options) {
    if (state.busy || options == state.options) return;
    emit(
      state.copyWith(options: options, copy: () => null, failure: () => null),
    );
  }

  void cancel() {
    if (state.phase == PdfPhase.creating) {
      emit(state.copyWith(phase: PdfPhase.cancelling));
    }
  }

  bool _cancelled() => isClosed || state.phase == PdfPhase.cancelling;

  Future<void> create() async {
    if (!state.canCreate) return;
    final photos = state.photos;
    emit(
      state.copyWith(
        phase: PdfPhase.creating,
        progress: () => 0,
        failure: () => null,
        notice: () => null,
      ),
    );
    try {
      final copy = await _pdfs.create(
        photos,
        state.options,
        cancelled: _cancelled,
        progress: (fraction) {
          if (!_cancelled()) emit(state.copyWith(progress: () => fraction));
        },
        committing: () {
          if (!isClosed) emit(state.copyWith(phase: PdfPhase.committing));
        },
      );
      if (isClosed) return;
      emit(
        state.copyWith(
          phase: PdfPhase.idle,
          progress: () => null,
          copy: () => copy,
          recent: List.unmodifiable([copy.pdf, ...state.recent].take(5)),
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          phase: PdfPhase.idle,
          progress: () => null,
          failure: () => state.phase == PdfPhase.cancelling
              ? PhotoFailure.cancelled
              : switch (error) {
                  final PdfPageFailure page => page,
                  final PhotoFailure photo => photo,
                  _ => PhotoFailure.process,
                },
        ),
      );
    } finally {
      // The codecs may have been reading the copies until create() returned.
      if (isClosed) _discardAll(photos);
    }
  }

  /// Releases every photo to start a new document.
  void clear() {
    if (state.busy) return;
    _discardAll(state.photos);
    emit(
      ImagesToPdfState(
        phase: PdfPhase.idle,
        options: state.options,
        recent: state.recent,
      ),
    );
  }

  /// False only when the document could not be handed to the platform.
  Future<bool> share(SavedPdf pdf, ShareOrigin origin) async {
    if (_sharing) return true; // The sheet from the first tap is opening.
    if (pdf != state.copy?.pdf && !state.recent.contains(pdf)) return false;
    _sharing = true;
    try {
      await _pdfs.share(pdf, origin);
      return true;
    } catch (_) {
      return false;
    } finally {
      _sharing = false;
    }
  }

  void _discardAll(Iterable<Photo> photos) {
    for (final photo in photos) {
      unawaited(_photos.discard(photo));
    }
  }

  @override
  Future<void> close() {
    // A running document discards its photos once the codec stops.
    if (!isClosed && !state.processing) _discardAll(state.photos);
    return super.close();
  }
}
