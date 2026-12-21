import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../domain/pdf.dart';
import '../domain/pdf_extract.dart';
import '../domain/pdf_reorder.dart';
import 'images_to_pdf_cubit.dart' show PdfCopy, PdfPhase;
import 'pdf_thumbnail_queue.dart';
import 'pdf_to_images_cubit.dart' show PdfThumbnails;

final class ExtractPdfState extends Equatable {
  const ExtractPdfState({
    this.phase = PdfPhase.loading,
    this.file,
    this.selected = const {},
    this.ranges = '',
    this.rangeError,
    this.thumbnails = const PdfThumbnails(),
    this.progress,
    this.copy,
    this.recent = const [],
    this.failure,
  });
  final PdfPhase phase;
  final PdfReorderFile? file;

  /// The pages to keep, counted from zero. They keep their original order.
  final Set<int> selected;

  /// The text of the page ranges field. It names [selected] unless
  /// [rangeError] is set, when [selected] is the last pages it named.
  final String ranges;
  final PageRangeError? rangeError;
  final PdfThumbnails thumbnails;
  final double? progress;
  final PdfCopy? copy;
  final List<SavedPdf> recent;
  final PdfReorderFailure? failure;

  int get total => file?.pages.length ?? 0;
  bool get busy => phase != PdfPhase.idle;
  bool get canEdit => !busy && file != null;

  /// Every page would only copy the file.
  bool get everyPage => file != null && selected.length == total;
  bool get canSave =>
      canEdit &&
      selected.isNotEmpty &&
      !everyPage &&
      rangeError == null &&
      copy == null;
  bool get processing =>
      phase == PdfPhase.creating ||
      phase == PdfPhase.cancelling ||
      phase == PdfPhase.committing;

  ExtractPdfState copyWith({
    PdfPhase? phase,
    PdfReorderFile? Function()? file,
    Set<int>? selected,
    String? ranges,
    PageRangeError? Function()? rangeError,
    PdfThumbnails? thumbnails,
    double? Function()? progress,
    PdfCopy? Function()? copy,
    List<SavedPdf>? recent,
    PdfReorderFailure? Function()? failure,
  }) => ExtractPdfState(
    phase: phase ?? this.phase,
    file: file == null ? this.file : file(),
    selected: selected ?? this.selected,
    ranges: ranges ?? this.ranges,
    rangeError: rangeError == null ? this.rangeError : rangeError(),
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
    selected,
    ranges,
    rangeError,
    thumbnails,
    progress,
    copy,
    recent,
    failure,
  ];
}

@injectable
class ExtractPdfCubit extends Cubit<ExtractPdfState>
    with PdfThumbnailQueue<ExtractPdfState> {
  ExtractPdfCubit(this._pdfs) : super(const ExtractPdfState());
  final PdfExtractRepository _pdfs;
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

  /// Opens a PDF with no page selected. A cancelled or failed pick keeps
  /// the open one.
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
      ExtractPdfState(phase: PdfPhase.idle, file: file, recent: before.recent),
    );
  }

  @override
  PdfReorderFile? get thumbnailFile => state.file;

  @override
  PdfThumbnails get thumbnails => state.thumbnails;

  @override
  ExtractPdfState withThumbnails(PdfThumbnails thumbnails) =>
      state.copyWith(thumbnails: thumbnails);

  @override
  Future<Uint8List> drawThumbnail(PdfReorderFile file, int page) =>
      _pdfs.thumbnail(file, page);

  /// Selects [page], counted from zero, or leaves it out.
  void toggle(int page) {
    if (!state.canEdit || page < 0 || page >= state.total) return;
    final selected = {...state.selected};
    if (!selected.remove(page)) selected.add(page);
    _select(selected);
  }

  void selectAll() =>
      _select({for (var page = 0; page < state.total; page++) page});

  void selectNone() => _select(const {});

  /// Selects the pages [text] names. Text that names no valid pages keeps
  /// the last selection and shows why.
  void typeRanges(String text) {
    if (!state.canEdit || text == state.ranges) return;
    PageRangeError? error;
    Set<int>? selected;
    try {
      selected = parsePageRanges(text, state.total);
    } on PageRangeError catch (failure) {
      error = failure;
    }
    emit(
      state.copyWith(
        ranges: text,
        selected: selected == null ? null : Set.unmodifiable(selected),
        rangeError: () => error,
        copy: selected == null ? null : () => null,
        failure: () => null,
      ),
    );
  }

  /// Selects [pages] and writes them in the field.
  void _select(Set<int> pages) {
    if (!state.canEdit) return;
    emit(
      state.copyWith(
        selected: Set.unmodifiable(pages),
        ranges: formatPageRanges(pages),
        rangeError: () => null,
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

  /// Saves the selected pages, in their original order, as a new PDF.
  Future<void> save() async {
    final file = state.file;
    if (!state.canSave || file == null) return;
    final pages = state.selected.toList()..sort();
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
        [for (final page in pages) PdfPageEdit(page)],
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
    emit(ExtractPdfState(phase: PdfPhase.idle, recent: state.recent));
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
