import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../domain/pdf_pages.dart';

enum PdfPagesPhase { loading, idle, opening, running, cancelling }

/// Page thumbnails, replaced as a whole so states compare by identity
/// instead of by every byte.
final class PdfThumbnails {
  const PdfThumbnails([this.images = const {}, this.failed = const {}]);
  final Map<int, Uint8List> images;

  /// Pages whose thumbnail could not be drawn.
  final Set<int> failed;
}

final class PdfToImagesState extends Equatable {
  const PdfToImagesState({
    this.phase = PdfPagesPhase.loading,
    this.file,
    this.selected = const {},
    this.thumbnails = const PdfThumbnails(),
    this.options = const PdfPagesOptions(),
    this.progress,
    this.requested = 0,
    this.saved = const [],
    this.recent = const [],
    this.failure,
    this.failedPage,
    this.limited = false,
  });
  final PdfPagesPhase phase;
  final PdfFile? file;

  /// Pages to save, counted from zero.
  final Set<int> selected;
  final PdfThumbnails thumbnails;
  final PdfPagesOptions options;
  final double? progress;

  /// Pages in the last run, and the copies it saved.
  final int requested;
  final List<SavedPhoto> saved;
  final List<SavedPhoto> recent;
  final PdfPagesFailure? failure;

  /// The page, counted from zero, that stopped the last run.
  final int? failedPage;

  /// A page was refused because [pdfPageLimit] were already selected.
  final bool limited;

  bool get busy => phase != PdfPagesPhase.idle;
  bool get running =>
      phase == PdfPagesPhase.running || phase == PdfPagesPhase.cancelling;

  /// Images were saved and can be shared.
  bool get finished => !running && saved.isNotEmpty;
  bool get canRun => !busy && file != null && selected.isNotEmpty;

  /// Selected pages in document order.
  List<int> get pages => selected.toList()..sort();

  PdfToImagesState copyWith({
    PdfPagesPhase? phase,
    PdfFile? Function()? file,
    Set<int>? selected,
    PdfThumbnails? thumbnails,
    PdfPagesOptions? options,
    double? Function()? progress,
    int? requested,
    List<SavedPhoto>? saved,
    List<SavedPhoto>? recent,
    PdfPagesFailure? Function()? failure,
    int? Function()? failedPage,
    bool? limited,
  }) => PdfToImagesState(
    phase: phase ?? this.phase,
    file: file == null ? this.file : file(),
    selected: selected ?? this.selected,
    thumbnails: thumbnails ?? this.thumbnails,
    options: options ?? this.options,
    progress: progress == null ? this.progress : progress(),
    requested: requested ?? this.requested,
    saved: saved ?? this.saved,
    recent: recent ?? this.recent,
    failure: failure == null ? this.failure : failure(),
    failedPage: failedPage == null ? this.failedPage : failedPage(),
    limited: limited ?? this.limited,
  );

  @override
  List<Object?> get props => [
    phase,
    file,
    selected,
    thumbnails,
    options,
    progress,
    requested,
    saved,
    recent,
    failure,
    failedPage,
    limited,
  ];
}

@injectable
class PdfToImagesCubit extends Cubit<PdfToImagesState> {
  PdfToImagesCubit(this._pdfs, this._photos) : super(const PdfToImagesState());
  final PdfPagesRepository _pdfs;
  final PhotoRepository _photos;

  /// Thumbnails asked for and not yet drawn. The newest is drawn first,
  /// because it is most likely on screen.
  final _waiting = <int>[];
  bool _drawing = false;
  bool _sharing = false;

  Future<void> initialize() async {
    List<SavedPhoto> recent = const [];
    PdfPagesFailure? failure;
    try {
      recent = await _photos.recent(pdfPagesOperation);
    } catch (_) {
      failure = PdfPagesFailure.history;
    }
    if (isClosed) return;
    emit(
      state.copyWith(
        phase: PdfPagesPhase.idle,
        recent: recent,
        failure: () => failure,
      ),
    );
  }

  /// Opens a PDF in place of the current one.
  Future<void> pick() async {
    if (state.busy) return;
    final before = state;
    emit(state.copyWith(phase: PdfPagesPhase.opening, failure: () => null));
    final PdfFile? file;
    try {
      file = await _pdfs.pick();
    } catch (error) {
      if (!isClosed) {
        emit(
          before.copyWith(
            failure: () =>
                error is PdfPagesFailure ? error : PdfPagesFailure.read,
          ),
        );
      }
      return;
    }
    if (isClosed) {
      if (file != null) await _pdfs.discard(file);
      return;
    }
    if (file == null) return emit(before.copyWith(phase: PdfPagesPhase.idle));
    if (before.file case final previous?) unawaited(_pdfs.discard(previous));
    _waiting.clear();
    emit(
      PdfToImagesState(
        phase: PdfPagesPhase.idle,
        file: file,
        selected: Set.unmodifiable({
          for (var page = 0; page < file.pages.length; page++)
            if (page < pdfPageLimit) page,
        }),
        options: before.options,
        recent: before.recent,
      ),
    );
  }

  /// Draws [page]'s thumbnail unless it is drawn or waiting. Never emits
  /// before its first await, so a page may ask for it while building.
  void requestThumbnail(int page) {
    final file = state.file;
    final thumbnails = state.thumbnails;
    if (file == null ||
        page < 0 ||
        page >= file.pages.length ||
        thumbnails.images.containsKey(page) ||
        thumbnails.failed.contains(page)) {
      return;
    }
    _waiting
      ..remove(page)
      ..add(page);
    if (!_drawing) unawaited(_draw());
  }

  Future<void> _draw() async {
    _drawing = true;
    try {
      while (_waiting.isNotEmpty && !isClosed) {
        final page = _waiting.removeLast();
        final file = state.file;
        if (file == null) break;
        Uint8List? image;
        try {
          image = await _pdfs.thumbnail(file, page);
        } catch (_) {
          image = null;
        }
        // A newer PDF replaced this one while drawing.
        if (isClosed || state.file != file) continue;
        final current = state.thumbnails;
        emit(
          state.copyWith(
            thumbnails: image == null
                ? PdfThumbnails(current.images, {...current.failed, page})
                : PdfThumbnails({
                    ...current.images,
                    page: image,
                  }, current.failed),
          ),
        );
      }
    } finally {
      _drawing = false;
    }
  }

  void toggle(int page) {
    final file = state.file;
    if (state.busy || file == null || page < 0 || page >= file.pages.length) {
      return;
    }
    final selected = {...state.selected};
    if (!selected.remove(page)) {
      if (selected.length >= pdfPageLimit) {
        return emit(state.copyWith(limited: true));
      }
      selected.add(page);
    }
    _select(selected);
  }

  /// Selects pages from the first, up to [pdfPageLimit].
  void selectAll() {
    final file = state.file;
    if (state.busy || file == null) return;
    final selected = {...state.selected};
    for (var page = 0; page < file.pages.length; page++) {
      if (selected.length >= pdfPageLimit) break;
      selected.add(page);
    }
    _select(selected);
  }

  void selectNone() {
    if (!state.busy && state.file != null) _select({});
  }

  void _select(Set<int> selected) => emit(
    state.copyWith(
      selected: Set.unmodifiable(selected),
      limited: false,
      saved: const [],
      requested: 0,
      failure: () => null,
      failedPage: () => null,
    ),
  );

  void setFormat(PdfImageFormat format) =>
      _update(state.options.copyWith(format: format));
  void setResolution(PdfResolution resolution) =>
      _update(state.options.copyWith(resolution: resolution));

  void _update(PdfPagesOptions options) {
    if (state.busy || options == state.options) return;
    emit(
      state.copyWith(
        options: options,
        saved: const [],
        requested: 0,
        failure: () => null,
        failedPage: () => null,
      ),
    );
  }

  void cancel() {
    if (state.phase == PdfPagesPhase.running) {
      emit(state.copyWith(phase: PdfPagesPhase.cancelling));
    }
  }

  bool _cancelled() => isClosed || state.phase == PdfPagesPhase.cancelling;

  /// Saves the selected pages one at a time. Copies saved before a failure
  /// or cancellation are kept.
  Future<void> run() async {
    final file = state.file;
    if (!state.canRun || file == null) return;
    final pages = state.pages;
    final saved = <SavedPhoto>[];
    emit(
      state.copyWith(
        phase: PdfPagesPhase.running,
        progress: () => 0,
        requested: pages.length,
        saved: const [],
        failure: () => null,
        failedPage: () => null,
        limited: false,
      ),
    );
    PdfPagesFailure? failure;
    try {
      await _pdfs.render(
        file,
        pages,
        state.options,
        cancelled: _cancelled,
        progress: (fraction) {
          if (!_cancelled()) emit(state.copyWith(progress: () => fraction));
        },
        saved: (copy) {
          saved.add(copy);
          if (!isClosed) emit(state.copyWith(saved: List.unmodifiable(saved)));
        },
      );
    } catch (error) {
      failure = _cancelled()
          ? PdfPagesFailure.cancelled
          : error is PdfPagesFailure
          ? error
          : PdfPagesFailure.render;
    }
    if (isClosed) {
      // The renderer may have been reading the PDF until render() returned.
      return _pdfs.discard(file);
    }
    emit(
      state.copyWith(
        phase: PdfPagesPhase.idle,
        progress: () => null,
        saved: List.unmodifiable(saved),
        recent: List.unmodifiable([...saved.reversed, ...state.recent].take(5)),
        failure: () => failure,
        failedPage: () =>
            failure == null ||
                failure == PdfPagesFailure.cancelled ||
                saved.length >= pages.length
            ? null
            : pages[saved.length],
      ),
    );
  }

  /// False only when the images could not be handed to the platform.
  Future<bool> share(List<SavedPhoto> copies, ShareOrigin origin) async {
    if (_sharing) return true; // The sheet from the first tap is opening.
    final known = {...state.recent, ...state.saved};
    if (copies.isEmpty || !copies.every(known.contains)) return false;
    _sharing = true;
    try {
      await (copies.length == 1
          ? _photos.share(copies.single, origin)
          : _photos.shareAll(copies, origin));
      return true;
    } catch (_) {
      return false;
    } finally {
      _sharing = false;
    }
  }

  @override
  Future<void> close() {
    final file = state.file;
    // A running render releases the PDF once it returns.
    if (!isClosed && !state.running && file != null) {
      unawaited(_pdfs.discard(file));
    }
    return super.close();
  }
}
