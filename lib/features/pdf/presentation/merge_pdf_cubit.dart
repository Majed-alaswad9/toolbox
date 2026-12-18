import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../domain/pdf.dart';
import '../domain/pdf_merge.dart';
import 'images_to_pdf_cubit.dart' show PdfCopy, PdfPhase;

/// What happened while choosing files.
final class MergeNotice extends Equatable {
  const MergeNotice({this.failure, this.failed = 0, this.limited = false});
  final PdfMergeFailure? failure;
  final int failed;
  final bool limited;

  @override
  List<Object?> get props => [failure, failed, limited];
}

final class MergePdfState extends Equatable {
  const MergePdfState({
    this.phase = PdfPhase.loading,
    this.files = const [],
    this.progress,
    this.copy,
    this.recent = const [],
    this.notice,
    this.failure,
  });
  final PdfPhase phase;

  /// Merged in this order.
  final List<PdfDocumentFile> files;
  final double? progress;
  final PdfCopy? copy;
  final List<SavedPdf> recent;
  final MergeNotice? notice;

  /// A [PdfMergeFailure] or [PdfFileFailure] from the last merge.
  final Exception? failure;

  bool get busy => phase != PdfPhase.idle;
  bool get canAdd => !busy && files.length < pdfMergeLimit;
  bool get canMerge => !busy && files.length >= 2 && copy == null;
  bool get processing =>
      phase == PdfPhase.creating ||
      phase == PdfPhase.cancelling ||
      phase == PdfPhase.committing;
  int get pages => files.fold(0, (sum, file) => sum + file.pages);

  MergePdfState copyWith({
    PdfPhase? phase,
    List<PdfDocumentFile>? files,
    double? Function()? progress,
    PdfCopy? Function()? copy,
    List<SavedPdf>? recent,
    MergeNotice? Function()? notice,
    Exception? Function()? failure,
  }) => MergePdfState(
    phase: phase ?? this.phase,
    files: files ?? this.files,
    progress: progress == null ? this.progress : progress(),
    copy: copy == null ? this.copy : copy(),
    recent: recent ?? this.recent,
    notice: notice == null ? this.notice : notice(),
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => [
    phase,
    files,
    progress,
    copy,
    recent,
    notice,
    failure,
  ];
}

@injectable
class MergePdfCubit extends Cubit<MergePdfState> {
  MergePdfCubit(this._pdfs) : super(const MergePdfState());
  final PdfMergeRepository _pdfs;
  bool _sharing = false;

  Future<void> initialize() async {
    List<SavedPdf> recent = const [];
    MergeNotice? notice;
    try {
      recent = await _pdfs.recent();
    } catch (_) {
      notice = const MergeNotice(failure: PdfMergeFailure.history);
    }
    if (isClosed) return;
    emit(
      state.copyWith(
        phase: PdfPhase.idle,
        recent: recent,
        notice: () => notice,
      ),
    );
  }

  Future<void> add() async {
    if (!state.canAdd) return;
    final before = state;
    emit(state.copyWith(phase: PdfPhase.picking, notice: () => null));
    final PdfFileSelection selection;
    try {
      selection = await _pdfs.pickMany(
        limit: pdfMergeLimit - before.files.length,
      );
    } catch (error) {
      if (!isClosed) {
        emit(
          before.copyWith(
            notice: () => MergeNotice(
              failure: error is PdfMergeFailure ? error : PdfMergeFailure.read,
            ),
          ),
        );
      }
      return;
    }
    if (isClosed) return _discardAll(selection.files);
    final added = selection.files;
    emit(
      before.copyWith(
        files: List.unmodifiable([...before.files, ...added]),
        copy: added.isEmpty ? null : () => null,
        failure: added.isEmpty ? null : () => null,
        notice: () => selection.failed > 0 || selection.limited
            ? MergeNotice(
                failure: selection.failure,
                failed: selection.failed,
                limited: selection.limited,
              )
            : null,
      ),
    );
  }

  void remove(PdfDocumentFile file) {
    if (state.busy || !state.files.contains(file)) return;
    emit(
      state.copyWith(
        files: List.unmodifiable([...state.files]..remove(file)),
        copy: () => null,
        failure: () => null,
        notice: () => null,
      ),
    );
    unawaited(_pdfs.discard(file));
  }

  /// Moves the file at [from] so that it ends up at [to].
  void move(int from, int to) {
    if (state.busy || from == to || from < 0 || from >= state.files.length) {
      return;
    }
    final files = [...state.files];
    final file = files.removeAt(from);
    files.insert(to.clamp(0, files.length), file);
    emit(
      state.copyWith(
        files: List.unmodifiable(files),
        copy: () => null,
        failure: () => null,
      ),
    );
  }

  void cancel() {
    if (state.phase == PdfPhase.creating) {
      emit(state.copyWith(phase: PdfPhase.cancelling));
    }
  }

  bool _cancelled() => isClosed || state.phase == PdfPhase.cancelling;

  Future<void> merge() async {
    if (!state.canMerge) return;
    final files = state.files;
    emit(
      state.copyWith(
        phase: PdfPhase.creating,
        progress: () => 0,
        failure: () => null,
        notice: () => null,
      ),
    );
    try {
      final copy = await _pdfs.merge(
        files,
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
              ? PdfMergeFailure.cancelled
              : switch (error) {
                  final PdfFileFailure file => file,
                  final PdfMergeFailure merge => merge,
                  _ => PdfMergeFailure.merge,
                },
        ),
      );
    } finally {
      // The merge may have been reading the copies until it returned.
      if (isClosed) _discardAll(files);
    }
  }

  /// Releases every file to start a new merge.
  void clear() {
    if (state.busy) return;
    _discardAll(state.files);
    emit(MergePdfState(phase: PdfPhase.idle, recent: state.recent));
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

  void _discardAll(Iterable<PdfDocumentFile> files) {
    for (final file in files) {
      unawaited(_pdfs.discard(file));
    }
  }

  @override
  Future<void> close() {
    // A running merge discards its files once it stops.
    if (!isClosed && !state.processing) _discardAll(state.files);
    return super.close();
  }
}
