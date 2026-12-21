import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../domain/pdf.dart';
import '../domain/pdf_reorder.dart';
import 'images_to_pdf_cubit.dart' show PdfCopy, PdfPhase;
import 'pdf_thumbnail_queue.dart';
import 'pdf_to_images_cubit.dart' show PdfThumbnails;

final class ReorderPdfState extends Equatable {
  const ReorderPdfState({
    this.phase = PdfPhase.loading,
    this.file,
    this.pages = const [],
    this.thumbnails = const PdfThumbnails(),
    this.progress,
    this.copy,
    this.recent = const [],
    this.failure,
  });
  final PdfPhase phase;
  final PdfReorderFile? file;

  /// The new document's pages in order. Thumbnails are keyed by the
  /// original page.
  final List<PdfPageEdit> pages;
  final PdfThumbnails thumbnails;
  final double? progress;
  final PdfCopy? copy;
  final List<SavedPdf> recent;
  final PdfReorderFailure? failure;

  bool get busy => phase != PdfPhase.idle;
  bool get changed =>
      file != null && pagesChanged(pages, file?.pages.length ?? 0);
  bool get canEdit => !busy && file != null;
  bool get canSave => canEdit && changed && pages.isNotEmpty && copy == null;
  bool get processing =>
      phase == PdfPhase.creating ||
      phase == PdfPhase.cancelling ||
      phase == PdfPhase.committing;

  ReorderPdfState copyWith({
    PdfPhase? phase,
    PdfReorderFile? Function()? file,
    List<PdfPageEdit>? pages,
    PdfThumbnails? thumbnails,
    double? Function()? progress,
    PdfCopy? Function()? copy,
    List<SavedPdf>? recent,
    PdfReorderFailure? Function()? failure,
  }) => ReorderPdfState(
    phase: phase ?? this.phase,
    file: file == null ? this.file : file(),
    pages: pages ?? this.pages,
    thumbnails: thumbnails ?? this.thumbnails,
    progress: progress == null ? this.progress : progress(),
    copy: copy == null ? this.copy : copy(),
    recent: recent ?? this.recent,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => [
    phase,
    file,
    pages,
    thumbnails,
    progress,
    copy,
    recent,
    failure,
  ];
}

@injectable
class ReorderPdfCubit extends Cubit<ReorderPdfState>
    with PdfThumbnailQueue<ReorderPdfState> {
  ReorderPdfCubit(this._pdfs) : super(const ReorderPdfState());
  final PdfReorderRepository _pdfs;
  bool _sharing = false;

  Future<void> initialize() async {
    List<SavedPdf> recent = const [];
    PdfReorderFailure? failure;
    try {
      recent = await _pdfs.recent();
    } catch (_) {
      failure = PdfReorderFailure.history;
    }
    if (isClosed) return;
    emit(
      state.copyWith(
        phase: PdfPhase.idle,
        recent: recent,
        failure: () => failure,
      ),
    );
  }

  /// Opens a PDF. A cancelled or failed pick keeps the open one.
  Future<void> pick() async {
    if (state.busy) return;
    final before = state;
    emit(state.copyWith(phase: PdfPhase.picking, failure: () => null));
    final PdfReorderFile? file;
    try {
      file = await _pdfs.pick();
    } catch (error) {
      if (!isClosed) {
        emit(
          before.copyWith(
            failure: () =>
                error is PdfReorderFailure ? error : PdfReorderFailure.read,
          ),
        );
      }
      return;
    }
    if (isClosed) {
      if (file != null) unawaited(_pdfs.discard(file));
      return;
    }
    if (file == null) {
      emit(before.copyWith(failure: () => null));
      return;
    }
    if (before.file case final old?) unawaited(_pdfs.discard(old));
    clearThumbnailRequests();
    emit(
      ReorderPdfState(
        phase: PdfPhase.idle,
        file: file,
        pages: originalPages(file.pages.length),
        recent: before.recent,
      ),
    );
  }

  @override
  PdfReorderFile? get thumbnailFile => state.file;

  @override
  PdfThumbnails get thumbnails => state.thumbnails;

  @override
  ReorderPdfState withThumbnails(PdfThumbnails thumbnails) =>
      state.copyWith(thumbnails: thumbnails);

  @override
  Future<Uint8List> drawThumbnail(PdfReorderFile file, int page) =>
      _pdfs.thumbnail(file, page);

  /// Moves the page at [from] to [to], both positions in the new order.
  void move(int from, int to) {
    final pages = state.pages;
    if (from == to || !_valid(from) || to < 0 || to >= pages.length) return;
    _edit(
      [...pages]
        ..removeAt(from)
        ..insert(to, pages[from]),
    );
  }

  /// Turns the page at [index] a quarter turn, clockwise when [by] is
  /// positive.
  void rotate(int index, int by) {
    if (!_valid(index)) return;
    _edit([...state.pages]..[index] = state.pages[index].turned(by));
  }

  /// Leaves the page at [index] out of the copy. The last page stays.
  void remove(int index) {
    if (!_valid(index) || state.pages.length < 2) return;
    _edit([...state.pages]..removeAt(index));
  }

  void reverse() {
    if (state.pages.length > 1) _edit(state.pages.reversed.toList());
  }

  /// Back to the original pages.
  void reset() {
    final file = state.file;
    if (file != null && state.changed) _edit(originalPages(file.pages.length));
  }

  bool _valid(int index) =>
      state.canEdit && index >= 0 && index < state.pages.length;

  void _edit(List<PdfPageEdit> pages) {
    if (!state.canEdit) return;
    emit(
      state.copyWith(
        pages: List.unmodifiable(pages),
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

  Future<void> save() async {
    final file = state.file;
    if (!state.canSave || file == null) return;
    emit(
      state.copyWith(
        phase: PdfPhase.creating,
        progress: () => 0,
        failure: () => null,
      ),
    );
    try {
      final copy = await _pdfs.save(
        file,
        state.pages,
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
              ? PdfReorderFailure.cancelled
              : error is PdfReorderFailure
              ? error
              : PdfReorderFailure.save,
        ),
      );
    } finally {
      // The save may have been reading the copy until it returned.
      if (isClosed) unawaited(_pdfs.discard(file));
    }
  }

  /// Releases the file to start again.
  void clear() {
    if (state.busy) return;
    if (state.file case final file?) unawaited(_pdfs.discard(file));
    clearThumbnailRequests();
    emit(ReorderPdfState(phase: PdfPhase.idle, recent: state.recent));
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

  @override
  Future<void> close() {
    // A running save discards its file once it stops.
    if (!isClosed && !state.processing) {
      if (state.file case final file?) unawaited(_pdfs.discard(file));
    }
    return super.close();
  }
}
