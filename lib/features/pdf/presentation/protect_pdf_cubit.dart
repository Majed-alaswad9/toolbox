import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../domain/pdf.dart';
import '../domain/pdf_protect.dart';
import 'images_to_pdf_cubit.dart' show PdfCopy, PdfPhase;

/// The password is held only in memory, never saved or logged.
final class ProtectPdfState extends Equatable {
  const ProtectPdfState({
    this.phase = PdfPhase.loading,
    this.file,
    this.password = '',
    this.confirmation = '',
    this.progress,
    this.copy,
    this.recent = const [],
    this.failure,
  });
  final PdfPhase phase;
  final PdfProtectFile? file;
  final String password;
  final String confirmation;
  final double? progress;
  final PdfCopy? copy;
  final List<SavedPdf> recent;
  final PdfProtectFailure? failure;

  PdfPasswordProblem? get problem => checkPdfPassword(password, confirmation);

  /// The problem worth showing under the password: none before typing.
  PdfPasswordProblem? get passwordProblem => switch (problem) {
    PdfPasswordProblem.mismatch || null => null,
    _ when password.isEmpty => null,
    final problem => problem,
  };

  /// A mismatch, once the confirmation is being typed.
  bool get mismatch =>
      problem == PdfPasswordProblem.mismatch && confirmation.isNotEmpty;

  bool get busy => phase != PdfPhase.idle;
  bool get canEdit => !busy && file != null;
  bool get canProtect => canEdit && problem == null && copy == null;
  bool get processing =>
      phase == PdfPhase.creating ||
      phase == PdfPhase.cancelling ||
      phase == PdfPhase.committing;

  ProtectPdfState copyWith({
    PdfPhase? phase,
    PdfProtectFile? Function()? file,
    String? password,
    String? confirmation,
    double? Function()? progress,
    PdfCopy? Function()? copy,
    List<SavedPdf>? recent,
    PdfProtectFailure? Function()? failure,
  }) => ProtectPdfState(
    phase: phase ?? this.phase,
    file: file == null ? this.file : file(),
    password: password ?? this.password,
    confirmation: confirmation ?? this.confirmation,
    progress: progress == null ? this.progress : progress(),
    copy: copy == null ? this.copy : copy(),
    recent: recent ?? this.recent,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => [
    phase,
    file,
    password,
    confirmation,
    progress,
    copy,
    recent,
    failure,
  ];
}

@injectable
class ProtectPdfCubit extends Cubit<ProtectPdfState> {
  ProtectPdfCubit(this._pdfs) : super(const ProtectPdfState());
  final PdfProtectRepository _pdfs;
  bool _sharing = false;

  Future<void> initialize() async {
    List<SavedPdf> recent = const [];
    PdfProtectFailure? failure;
    try {
      recent = await _pdfs.recent();
    } catch (_) {
      failure = PdfProtectFailure.history;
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

  /// Opens a PDF. A cancelled or failed pick keeps the open one. The typed
  /// password stays for the next file.
  Future<void> pick() async {
    if (state.busy) return;
    final before = state;
    emit(state.copyWith(phase: PdfPhase.picking, failure: () => null));
    final PdfProtectFile? file;
    try {
      file = await _pdfs.pick();
    } catch (error) {
      if (!isClosed) {
        emit(
          before.copyWith(
            failure: () =>
                error is PdfProtectFailure ? error : PdfProtectFailure.read,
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
      before.copyWith(file: () => file, copy: () => null, failure: () => null),
    );
  }

  void typePassword(String text) {
    if (!state.canEdit || text == state.password) return;
    emit(state.copyWith(password: text, copy: () => null, failure: () => null));
  }

  void typeConfirmation(String text) {
    if (!state.canEdit || text == state.confirmation) return;
    emit(
      state.copyWith(confirmation: text, copy: () => null, failure: () => null),
    );
  }

  void cancel() {
    if (state.phase == PdfPhase.creating) {
      emit(state.copyWith(phase: PdfPhase.cancelling));
    }
  }

  bool _cancelled() => isClosed || state.phase == PdfPhase.cancelling;

  /// Saves a copy that opens only with the password, then forgets it.
  Future<void> protect() async {
    final file = state.file;
    if (!state.canProtect || file == null) return;
    emit(
      state.copyWith(
        phase: PdfPhase.creating,
        progress: () => 0,
        failure: () => null,
      ),
    );
    try {
      final copy = await _pdfs.protect(
        file,
        state.password,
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
          password: '',
          confirmation: '',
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
              ? PdfProtectFailure.cancelled
              : error is PdfProtectFailure
              ? error
              : PdfProtectFailure.save,
        ),
      );
    } finally {
      // The work may have been reading the copy until it returned.
      if (isClosed) unawaited(_pdfs.discard(file));
    }
  }

  /// Releases the file and forgets the password to start again.
  void clear() {
    if (state.busy) return;
    if (state.file case final file?) unawaited(_pdfs.discard(file));
    emit(ProtectPdfState(phase: PdfPhase.idle, recent: state.recent));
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
    // A running job discards its file once it stops.
    if (!isClosed && !state.processing) {
      if (state.file case final file?) unawaited(_pdfs.discard(file));
    }
    return super.close();
  }
}
