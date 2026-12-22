import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../domain/image_text.dart';

enum ImageTextPhase { loading, idle, picking, ready, reading, cancelling, done }

enum PhotoOrigin { library, camera, files }

final class ImageTextState extends Equatable {
  const ImageTextState(
    this.phase, {
    this.photo,
    this.progress,
    this.text,
    this.recent = const [],
    this.failure,
  });
  final ImageTextPhase phase;
  final Photo? photo;
  final double? progress;

  /// As read from the photo. Corrections stay in the text field.
  final String? text;
  final List<SavedText> recent;
  final PhotoFailure? failure;

  bool get reading =>
      phase == ImageTextPhase.reading || phase == ImageTextPhase.cancelling;

  ImageTextState to(
    ImageTextPhase phase, {
    double? progress,
    String? text,
    List<SavedText>? recent,
    PhotoFailure? failure,
  }) => ImageTextState(
    phase,
    photo: photo,
    progress: progress,
    text: text ?? this.text,
    recent: recent ?? this.recent,
    failure: failure,
  );

  @override
  List<Object?> get props => [phase, photo, progress, text, recent, failure];
}

@injectable
class ImageTextCubit extends Cubit<ImageTextState> {
  ImageTextCubit(this._photos, this._texts)
    : super(const ImageTextState(ImageTextPhase.loading));
  final PhotoRepository _photos;
  final ImageTextRepository _texts;
  bool _sharing = false;
  bool _saving = false;

  Future<void> initialize() async {
    List<SavedText> recent = const [];
    PhotoFailure? failure;
    try {
      recent = await _texts.recent();
    } catch (_) {
      failure = PhotoFailure.history;
    }
    Photo? recovered;
    try {
      recovered = await _photos.pick(recover: true, anyFormat: true);
    } catch (error) {
      failure = _failure(error, PhotoFailure.read);
    }
    if (isClosed) return _discard(recovered);
    emit(
      ImageTextState(
        recovered == null ? ImageTextPhase.idle : ImageTextPhase.ready,
        photo: recovered,
        recent: recent,
        failure: failure,
      ),
    );
    if (recovered != null) await read();
  }

  /// Reads the photo right away, because there is nothing to set up first.
  Future<void> pick(PhotoOrigin origin) async {
    if (state.phase != ImageTextPhase.idle &&
        state.phase != ImageTextPhase.ready) {
      return;
    }
    final previous = state;
    emit(state.to(ImageTextPhase.picking));
    final Photo? photo;
    try {
      photo = await _photos.pick(
        fromFiles: origin == PhotoOrigin.files,
        fromCamera: origin == PhotoOrigin.camera,
        anyFormat: true,
      );
    } catch (error) {
      if (isClosed) return;
      return emit(
        previous.to(
          previous.phase,
          failure: _failure(error, PhotoFailure.read),
        ),
      );
    }
    if (isClosed) return _discard(photo);
    if (photo == null) return emit(previous);
    if (photo.path != previous.photo?.path) _discard(previous.photo);
    emit(
      ImageTextState(
        ImageTextPhase.ready,
        photo: photo,
        recent: previous.recent,
      ),
    );
    await read();
  }

  Future<void> read() async {
    final photo = state.photo;
    if (photo == null || state.phase != ImageTextPhase.ready) return;
    emit(state.to(ImageTextPhase.reading));
    try {
      final text = await _texts.read(
        photo,
        cancelled: () => _cancelled,
        progress: (fraction) {
          if (!_cancelled) {
            emit(state.to(ImageTextPhase.reading, progress: fraction));
          }
        },
      );
      if (isClosed) return;
      if (_cancelled) throw PhotoFailure.cancelled;
      emit(state.to(ImageTextPhase.done, text: text));
    } catch (error) {
      if (isClosed) return;
      emit(
        state.to(
          ImageTextPhase.ready,
          failure: _cancelled
              ? PhotoFailure.cancelled
              : _failure(error, PhotoFailure.process),
        ),
      );
    } finally {
      // The reader may still use the picker's copy until it returns.
      if (isClosed) await _photos.discard(photo);
    }
  }

  bool get _cancelled => isClosed || state.phase == ImageTextPhase.cancelling;

  void cancel() {
    if (state.phase == ImageTextPhase.reading) {
      emit(state.to(ImageTextPhase.cancelling));
    }
  }

  void clear() {
    if (state.phase != ImageTextPhase.ready &&
        state.phase != ImageTextPhase.done) {
      return;
    }
    _discard(state.photo);
    emit(ImageTextState(ImageTextPhase.idle, recent: state.recent));
  }

  /// Saves [text] as a file. Returns what went wrong, or null.
  Future<PhotoFailure?> save(String text) async {
    if (_saving || state.phase != ImageTextPhase.done) return null;
    _saving = true;
    try {
      final file = await _texts.save(text);
      if (!isClosed) {
        emit(
          state.to(
            state.phase,
            recent: List.unmodifiable([file, ...state.recent.take(4)]),
          ),
        );
      }
      return null;
    } catch (error) {
      return _failure(error, PhotoFailure.process);
    } finally {
      _saving = false;
    }
  }

  Future<bool> shareText(String text, ShareOrigin origin) =>
      _share(() => _texts.shareText(text, origin));

  Future<bool> share(SavedText file, ShareOrigin origin) =>
      _share(() => _texts.share(file, origin));

  /// False only when nothing could be handed to the platform.
  Future<bool> _share(Future<void> Function() open) async {
    if (_sharing) return true; // The sheet from the first tap is opening.
    _sharing = true;
    try {
      await open();
      return true;
    } catch (_) {
      return false;
    } finally {
      _sharing = false;
    }
  }

  void _discard(Photo? photo) {
    if (photo != null) unawaited(_photos.discard(photo));
  }

  @override
  Future<void> close() {
    if (!isClosed && !state.reading) _discard(state.photo);
    return super.close();
  }

  static PhotoFailure _failure(Object error, PhotoFailure fallback) =>
      error is PhotoFailure ? error : fallback;
}
