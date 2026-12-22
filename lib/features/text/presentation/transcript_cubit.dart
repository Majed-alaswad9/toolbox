import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../core/services/errors.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../domain/image_text.dart' show SavedText;
import '../domain/transcript.dart';

enum TranscriptPhase {
  loading,
  idle,

  /// The system's file picker or microphone question is open.
  waiting,
  recording,
  ready,
  listening,
  cancelling,
  done,
}

final class TranscriptState extends Equatable {
  const TranscriptState(
    this.phase, {
    this.language = SpokenLanguage.english,
    this.sound,
    this.time = Duration.zero,
    this.level = 0,
    this.progress,
    this.text = '',
    this.recent = const [],
    this.failure,
  });
  final TranscriptPhase phase;
  final SpokenLanguage language;
  final SpokenSound? sound;

  /// How long the recording is, and how loud it is now.
  final Duration time;
  final double level;
  final double? progress;

  /// Grows while listening. Corrections stay in the text field.
  final String text;
  final List<SavedText> recent;
  final Exception? failure;

  bool get listening =>
      phase == TranscriptPhase.listening || phase == TranscriptPhase.cancelling;

  /// Nothing is running, so the page can start something.
  bool get still =>
      phase == TranscriptPhase.idle ||
      phase == TranscriptPhase.ready ||
      phase == TranscriptPhase.done;

  TranscriptState copyWith({
    TranscriptPhase? phase,
    SpokenLanguage? language,
    SpokenSound? Function()? sound,
    Duration? time,
    double? level,
    double? Function()? progress,
    String? text,
    List<SavedText>? recent,
    Exception? Function()? failure,
  }) => TranscriptState(
    phase ?? this.phase,
    language: language ?? this.language,
    sound: sound == null ? this.sound : sound(),
    time: time ?? this.time,
    level: level ?? this.level,
    progress: progress == null ? this.progress : progress(),
    text: text ?? this.text,
    recent: recent ?? this.recent,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => [
    phase,
    language,
    sound,
    time,
    level,
    progress,
    text,
    recent,
    failure,
  ];
}

@injectable
class TranscriptCubit extends Cubit<TranscriptState> {
  TranscriptCubit(this._transcripts, this._recorder)
    : super(const TranscriptState(TranscriptPhase.loading));
  final TranscriptRepository _transcripts;
  final SpeechRecorder _recorder;
  AppLifecycleListener? _lifecycle;
  Timer? _ticker;
  bool _hidden = false;
  bool _sharing = false;
  bool _saving = false;

  Future<void> initialize(SpokenLanguage language) async {
    // Nobody expects the microphone to stay on behind another app.
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _hidden = true;
        unawaited(finishRecording());
      },
      onShow: () => _hidden = false,
    );
    List<SavedText> recent = const [];
    Exception? failure;
    try {
      recent = await _transcripts.recent();
    } catch (_) {
      failure = TranscriptFailure.history;
    }
    if (isClosed) return;
    emit(
      TranscriptState(
        TranscriptPhase.idle,
        language: language,
        recent: recent,
        failure: failure,
      ),
    );
  }

  void selectLanguage(SpokenLanguage language) {
    if (state.phase == TranscriptPhase.idle ||
        state.phase == TranscriptPhase.ready) {
      emit(state.copyWith(language: language));
    }
  }

  Future<void> pick() async {
    if (state.phase != TranscriptPhase.idle) return;
    emit(state.copyWith(phase: TranscriptPhase.waiting, failure: () => null));
    final SpokenSound? sound;
    try {
      sound = await _transcripts.pick();
    } catch (error) {
      return _back(_failure(error));
    }
    if (isClosed) return _discard(sound);
    if (sound == null) return _back(null);
    await _take(sound);
  }

  Future<void> record() async {
    if (state.phase != TranscriptPhase.idle) return;
    emit(state.copyWith(phase: TranscriptPhase.waiting, failure: () => null));
    try {
      await _recorder.start();
    } catch (error) {
      return _back(_failure(error));
    }
    if (isClosed) return unawaited(_recorder.cancel());
    emit(
      state.copyWith(
        phase: TranscriptPhase.recording,
        time: Duration.zero,
        level: 0,
      ),
    );
    if (_hidden) return finishRecording();
    _ticker = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _follow(),
    );
  }

  Future<void> _follow() async {
    final status = await _recorder.status();
    if (isClosed || state.phase != TranscriptPhase.recording) return;
    if (status == null || status.time >= transcriptLimit) {
      return finishRecording();
    }
    emit(state.copyWith(time: status.time, level: status.level));
  }

  /// Ends the recording and writes it down.
  Future<void> finishRecording() async {
    if (state.phase != TranscriptPhase.recording) return;
    _ticker?.cancel();
    emit(state.copyWith(phase: TranscriptPhase.waiting));
    final SpokenSound sound;
    try {
      sound = await _recorder.stop();
    } catch (error) {
      return _back(_failure(error));
    }
    if (isClosed) return _discard(sound);
    await _take(sound);
  }

  Future<void> cancelRecording() async {
    if (state.phase != TranscriptPhase.recording) return;
    _ticker?.cancel();
    emit(state.copyWith(phase: TranscriptPhase.waiting));
    await _recorder.cancel();
    _back(null);
  }

  void _back(Exception? failure) {
    if (isClosed) return;
    emit(state.copyWith(phase: TranscriptPhase.idle, failure: () => failure));
  }

  /// Listens right away, because the language was chosen before.
  Future<void> _take(SpokenSound sound) {
    emit(state.copyWith(phase: TranscriptPhase.ready, sound: () => sound));
    return listen();
  }

  /// Also listens again, in another [language] when the first was wrong.
  Future<void> listen([SpokenLanguage? language]) async {
    final sound = state.sound;
    if (sound == null || !state.still) return;
    emit(
      state.copyWith(
        phase: TranscriptPhase.listening,
        language: language,
        progress: () => null,
        text: '',
        failure: () => null,
      ),
    );
    try {
      final text = await _transcripts.listen(
        sound,
        state.language,
        cancelled: () => _cancelled,
        progress: (fraction) {
          if (!_cancelled) emit(state.copyWith(progress: () => fraction));
        },
        heard: (text) {
          if (!_cancelled) emit(state.copyWith(text: text));
        },
      );
      if (isClosed) return;
      if (_cancelled) throw AppFailure.cancelled;
      emit(
        state.copyWith(
          phase: TranscriptPhase.done,
          progress: () => null,
          text: text,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          phase: TranscriptPhase.ready,
          progress: () => null,
          text: '',
          failure: () => _cancelled ? AppFailure.cancelled : _failure(error),
        ),
      );
    } finally {
      // The job may still read the file until it returns.
      if (isClosed) _discard(sound);
    }
  }

  bool get _cancelled => isClosed || state.phase == TranscriptPhase.cancelling;

  void cancel() {
    if (state.phase == TranscriptPhase.listening) {
      emit(state.copyWith(phase: TranscriptPhase.cancelling));
    }
  }

  void clear() {
    if (state.phase != TranscriptPhase.ready &&
        state.phase != TranscriptPhase.done) {
      return;
    }
    _discard(state.sound);
    emit(
      TranscriptState(
        TranscriptPhase.idle,
        language: state.language,
        recent: state.recent,
      ),
    );
  }

  /// Saves [text] as a file. Returns what went wrong, or null.
  Future<Exception?> save(String text) async {
    if (_saving || state.phase != TranscriptPhase.done) return null;
    _saving = true;
    try {
      final file = await _transcripts.save(text);
      if (!isClosed) {
        emit(
          state.copyWith(
            recent: List.unmodifiable([file, ...state.recent.take(4)]),
          ),
        );
      }
      return null;
    } catch (error) {
      return _failure(error, TranscriptFailure.save);
    } finally {
      _saving = false;
    }
  }

  Future<bool> shareText(String text, ShareOrigin origin) =>
      _share(() => _transcripts.shareText(text, origin));

  Future<bool> share(SavedText file, ShareOrigin origin) =>
      _share(() => _transcripts.share(file, origin));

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

  Future<void> openSettings() => _recorder.openSettings();

  void _discard(SpokenSound? sound) {
    if (sound != null) unawaited(_transcripts.discard(sound));
  }

  static Exception _failure(
    Object error, [
    Exception fallback = TranscriptFailure.listen,
  ]) => error is TranscriptFailure || error is AppFailure
      ? error as Exception
      : fallback;

  @override
  Future<void> close() {
    if (!isClosed) {
      _lifecycle?.dispose();
      _ticker?.cancel();
      if (state.phase == TranscriptPhase.recording) {
        unawaited(_recorder.cancel());
      }
      if (!state.listening) _discard(state.sound);
    }
    return super.close();
  }
}
