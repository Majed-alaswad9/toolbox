import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../domain/pdf.dart';
import '../domain/pdf_compress.dart';
import 'images_to_pdf_cubit.dart' show PdfCopy, PdfPhase;

final class CompressPdfState extends Equatable {
  const CompressPdfState({
    this.phase = PdfPhase.loading,
    this.file,
    this.level = PdfCompressLevel.balanced,
    this.progress,
    this.copy,
    this.recent = const [],
    this.failure,
  });
  final PdfPhase phase;
  final PdfCompressFile? file;

  /// Starts at the file's recommended level.
  final PdfCompressLevel level;
  final double? progress;
  final PdfCopy? copy;
  final List<SavedPdf> recent;
  final PdfCompressFailure? failure;

  bool get busy => phase != PdfPhase.idle;
  bool get canCompress => !busy && file != null && copy == null;
  bool get processing =>
      phase == PdfPhase.creating ||
      phase == PdfPhase.cancelling ||
      phase == PdfPhase.committing;

  CompressPdfState copyWith({
    PdfPhase? phase,
    PdfCompressFile? Function()? file,
    PdfCompressLevel? level,
    double? Function()? progress,
    PdfCopy? Function()? copy,
    List<SavedPdf>? recent,
    PdfCompressFailure? Function()? failure,
  }) => CompressPdfState(
    phase: phase ?? this.phase,
    file: file == null ? this.file : file(),
    level: level ?? this.level,
    progress: progress == null ? this.progress : progress(),
    copy: copy == null ? this.copy : copy(),
    recent: recent ?? this.recent,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => [
    phase,
    file,
    level,
    progress,
    copy,
    recent,
    failure,
  ];
}

@injectable
class CompressPdfCubit extends Cubit<CompressPdfState> {
  CompressPdfCubit(this._pdfs) : super(const CompressPdfState());
  final PdfCompressRepository _pdfs;
  bool _sharing = false;

  Future<void> initialize() async {
    List<SavedPdf> recent = const [];
    PdfCompressFailure? failure;
    try {
      recent = await _pdfs.recent();
    } catch (_) {
      failure = PdfCompressFailure.history;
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
    final PdfCompressFile? file;
    try {
      file = await _pdfs.pick();
    } catch (error) {
      if (!isClosed) {
        emit(
          before.copyWith(
            failure: () =>
                error is PdfCompressFailure ? error : PdfCompressFailure.read,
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
    emit(
      before.copyWith(
        file: () => file,
        level: file.content.recommended,
        copy: () => null,
        failure: () => null,
      ),
    );
  }

  void select(PdfCompressLevel level) {
    if (state.busy || level == state.level) return;
    emit(state.copyWith(level: level, copy: () => null, failure: () => null));
  }

  void cancel() {
    if (state.phase == PdfPhase.creating) {
      emit(state.copyWith(phase: PdfPhase.cancelling));
    }
  }

  bool _cancelled() => isClosed || state.phase == PdfPhase.cancelling;

  Future<void> compress() async {
    final file = state.file;
    if (!state.canCompress || file == null) return;
    emit(
      state.copyWith(
        phase: PdfPhase.creating,
        progress: () => 0,
        failure: () => null,
      ),
    );
    try {
      final copy = await _pdfs.compress(
        file,
        state.level,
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
              ? PdfCompressFailure.cancelled
              : error is PdfCompressFailure
              ? error
              : PdfCompressFailure.compress,
        ),
      );
    } finally {
      // The compression may have been reading the copy until it returned.
      if (isClosed) unawaited(_pdfs.discard(file));
    }
  }

  /// Releases the file to start again.
  void clear() {
    if (state.busy) return;
    if (state.file case final file?) unawaited(_pdfs.discard(file));
    emit(CompressPdfState(phase: PdfPhase.idle, recent: state.recent));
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
    // A running compression discards its file once it stops.
    if (!isClosed && !state.processing) {
      if (state.file case final file?) unawaited(_pdfs.discard(file));
    }
    return super.close();
  }
}
