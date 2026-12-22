import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../core/services/errors.dart';
import '../../audio/domain/audio_trim.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../domain/speech.dart';

enum SpeechPhase { loading, idle, creating, saving, cancelling }

final class SpeechState extends Equatable {
  const SpeechState({
    this.phase = SpeechPhase.loading,
    this.language = 'en',
    this.voices = const [],
    this.text = '',
    this.picked,
    this.speed = 1,
    this.pitch = SpeechPitch.normal,
    this.format = ClipFormat.mp3,
    this.progress,
    this.speech,
    this.playing = false,
    this.position = Duration.zero,
    this.copy,
    this.recent = const [],
    this.failure,
  });
  final SpeechPhase phase;

  /// The app's language.
  final String language;
  final List<Voice> voices;
  final String text;

  /// The user's choice. Null follows the text.
  final Voice? picked;
  final double speed;
  final SpeechPitch pitch;
  final ClipFormat format;
  final double? progress;

  /// The sound of exactly this text, voice, speed and pitch.
  final AudioSource? speech;
  final bool playing;
  final Duration position;
  final AudioFile? copy;
  final List<AudioFile> recent;
  final Exception? failure;

  bool get busy => phase != SpeechPhase.idle;
  Voice? get voice => picked ?? suggestVoice(text, voices, language);
  bool get empty => text.trim().isEmpty;
  bool get tooLong => text.length > SpeechRequest.limit;
  bool get canCreate => !busy && !empty && !tooLong && voice != null;

  /// The chosen voice passes over part of the text.
  bool get skipsArabic =>
      picked != null && !picked!.readsArabicLetters && hasArabic(text);

  SpeechState copyWith({
    SpeechPhase? phase,
    List<Voice>? voices,
    String? text,
    Voice? Function()? picked,
    double? speed,
    SpeechPitch? pitch,
    ClipFormat? format,
    double? Function()? progress,
    AudioSource? Function()? speech,
    bool? playing,
    Duration? position,
    AudioFile? Function()? copy,
    List<AudioFile>? recent,
    Exception? Function()? failure,
  }) => SpeechState(
    phase: phase ?? this.phase,
    language: language,
    voices: voices ?? this.voices,
    text: text ?? this.text,
    picked: picked == null ? this.picked : picked(),
    speed: speed ?? this.speed,
    pitch: pitch ?? this.pitch,
    format: format ?? this.format,
    progress: progress == null ? this.progress : progress(),
    speech: speech == null ? this.speech : speech(),
    playing: playing ?? this.playing,
    position: position ?? this.position,
    copy: copy == null ? this.copy : copy(),
    recent: recent ?? this.recent,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => [
    phase,
    language,
    voices,
    text,
    picked,
    speed,
    pitch,
    format,
    progress,
    speech,
    playing,
    position,
    copy,
    recent,
    failure,
  ];
}

@injectable
class SpeechCubit extends Cubit<SpeechState> {
  SpeechCubit(this._speeches, this._audio) : super(const SpeechState());
  final SpeechRepository _speeches;

  /// Only plays what this tool made.
  final AudioRepository _audio;
  AppLifecycleListener? _lifecycle;
  Timer? _ticker;

  /// The playback in progress. A new one or a stop outdates it.
  Object? _turn;
  bool _hidden = false;
  bool _resume = false;
  bool _cancelling = false;
  bool _sharing = false;

  bool get hasVoiceSettings => _speeches.hasVoiceSettings;

  Future<void> initialize(String language) async {
    // Nobody asked for background playback. Voices may have been installed
    // while the user was in the system's settings.
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _hidden = true;
        pause();
      },
      onShow: () {
        _hidden = false;
        unawaited(_refresh());
      },
    );
    List<AudioFile> recent = const [];
    List<Voice> voices = const [];
    Exception? failure;
    try {
      recent = await _speeches.recent();
    } catch (_) {
      failure = AudioFailure.history;
    }
    try {
      voices = await _speeches.voices(language);
    } catch (_) {
      failure = SpeechFailure.voices;
    }
    if (isClosed) return;
    emit(
      SpeechState(
        phase: SpeechPhase.idle,
        language: language,
        voices: voices,
        recent: recent,
        failure: failure,
      ),
    );
  }

  Future<void> _refresh() async {
    if (state.phase == SpeechPhase.loading) return;
    final List<Voice> voices;
    try {
      voices = await _speeches.voices(state.language);
    } catch (_) {
      return;
    }
    if (isClosed) return;
    final before = state.voice;
    final picked = voices.contains(state.picked) ? state.picked : null;
    emit(
      state.copyWith(
        voices: voices,
        picked: () => picked,
        failure: state.failure == SpeechFailure.voices ? () => null : null,
      ),
    );
    if (!state.busy && state.voice != before) _outdate();
  }

  /// Reads the voices again after a failure.
  Future<void> retryVoices() async {
    await _refresh();
  }

  void edit(String text) {
    if (state.busy || text == state.text) return;
    emit(state.copyWith(text: text));
    _outdate();
  }

  /// Null follows the text again.
  void selectVoice(Voice? voice) {
    if (state.busy || voice == state.picked) return;
    emit(state.copyWith(picked: () => voice));
    _outdate();
  }

  void selectSpeed(double speed) {
    if (state.busy || speed == state.speed) return;
    emit(state.copyWith(speed: speed));
    _outdate();
  }

  void selectPitch(SpeechPitch pitch) {
    if (state.busy || pitch == state.pitch) return;
    emit(state.copyWith(pitch: pitch));
    _outdate();
  }

  void selectFormat(ClipFormat format) {
    if (state.busy || format == state.format) return;
    emit(state.copyWith(format: format, copy: () => null, failure: () => null));
  }

  /// The sound no longer matches what the page shows.
  void _outdate() {
    pause();
    if (state.speech case final speech?) unawaited(_speeches.discard(speech));
    emit(
      state.copyWith(
        speech: () => null,
        position: Duration.zero,
        copy: () => null,
        failure: () => null,
      ),
    );
  }

  bool _cancelled() => isClosed || _cancelling;

  static Exception _failure(Object error, Exception fallback) =>
      error is SpeechFailure || error is AudioFailure || error is AppFailure
      ? error as Exception
      : fallback;

  /// Creates the sound and plays it.
  Future<void> create() async {
    final voice = state.voice;
    if (!state.canCreate || voice == null || state.speech != null) return;
    _cancelling = false;
    emit(
      state.copyWith(
        phase: SpeechPhase.creating,
        progress: () => null,
        failure: () => null,
      ),
    );
    try {
      final speech = await _speeches.speak(
        SpeechRequest(
          text: state.text,
          voice: voice,
          speed: state.speed,
          pitch: state.pitch,
        ),
        cancelled: _cancelled,
        progress: _report,
      );
      if (isClosed) return unawaited(_speeches.discard(speech));
      if (_cancelling) {
        unawaited(_speeches.discard(speech));
        throw AppFailure.cancelled;
      }
      emit(
        state.copyWith(
          phase: SpeechPhase.idle,
          progress: () => null,
          speech: () => speech,
          position: Duration.zero,
        ),
      );
    } catch (error) {
      return _stopped(error, SpeechFailure.speak);
    }
    if (!_hidden) await play();
  }

  void _report(double? fraction) {
    if (!_cancelled()) emit(state.copyWith(progress: () => fraction));
  }

  void _stopped(Object error, Exception fallback) {
    if (isClosed) return;
    emit(
      state.copyWith(
        phase: SpeechPhase.idle,
        progress: () => null,
        failure: () =>
            _cancelling ? AppFailure.cancelled : _failure(error, fallback),
      ),
    );
  }

  void cancel() {
    if (state.phase case SpeechPhase.creating || SpeechPhase.saving) {
      _cancelling = true;
      emit(state.copyWith(phase: SpeechPhase.cancelling));
    }
  }

  /// Plays from the current position to the end.
  Future<void> play() async {
    final speech = state.speech;
    if (state.busy || speech == null || state.playing) return;
    final turn = _turn = Object();
    emit(state.copyWith(playing: true, failure: () => null));
    try {
      await _audio.play(AudioTrim.whole(speech).startingAt(state.position));
    } catch (_) {
      if (_turn != turn) return;
      _still();
      emit(state.copyWith(failure: () => AudioFailure.playback));
      return;
    }
    if (_turn != turn) {
      // Stopped while it was still starting.
      if (_turn == null) await _audio.stop();
      return;
    }
    _ticker = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _follow(turn),
    );
  }

  Future<void> _follow(Object turn) async {
    final time = await _audio.position();
    if (_turn != turn) return;
    if (time == null) {
      // It reached the end, or another app took the sound.
      final left = state.speech!.duration - state.position;
      _still();
      if (left < const Duration(milliseconds: 500)) {
        emit(state.copyWith(position: Duration.zero));
      }
    } else {
      emit(state.copyWith(position: time));
    }
  }

  void _still() {
    _turn = null;
    _ticker?.cancel();
    _ticker = null;
    if (state.playing) emit(state.copyWith(playing: false));
  }

  void pause() {
    if (!state.playing) return;
    _still();
    unawaited(_audio.stop());
  }

  /// Moves to [position], silent until [settle].
  void seek(Duration position) {
    if (state.busy || state.speech == null) return;
    if (state.playing) {
      pause();
      _resume = true;
    }
    emit(state.copyWith(position: position));
  }

  /// Goes on playing after a move, if it was playing before.
  Future<void> settle() async {
    if (!_resume) return;
    _resume = false;
    await play();
  }

  Future<void> save() async {
    final speech = state.speech;
    if (state.busy || speech == null || state.copy != null) return;
    pause();
    _cancelling = false;
    emit(
      state.copyWith(
        phase: SpeechPhase.saving,
        progress: () => null,
        failure: () => null,
      ),
    );
    try {
      final copy = await _speeches.save(
        speech,
        state.format,
        cancelled: _cancelled,
        progress: _report,
      );
      if (isClosed) return;
      emit(
        state.copyWith(
          phase: SpeechPhase.idle,
          progress: () => null,
          copy: () => copy,
          recent: List.unmodifiable([copy, ...state.recent].take(5)),
        ),
      );
    } catch (error) {
      _stopped(error, AudioFailure.convert);
    } finally {
      // The export may have been reading the file until it returned.
      if (isClosed) unawaited(_speeches.discard(speech));
    }
  }

  /// False only when the copy could not be handed to the platform.
  Future<bool> share(AudioFile copy, ShareOrigin origin) async {
    if (_sharing) return true; // The sheet from the first tap is opening.
    _sharing = true;
    try {
      await _speeches.share(copy, origin);
      return true;
    } catch (_) {
      return false;
    } finally {
      _sharing = false;
    }
  }

  Future<bool> openVoiceSettings() => _speeches.openVoiceSettings();

  @override
  Future<void> close() {
    if (!isClosed) {
      _lifecycle?.dispose();
      _ticker?.cancel();
      _turn = null;
      if (state.playing) unawaited(_audio.stop());
      // A running export releases the sound once it stops.
      if (state.speech case final speech? when !state.busy) {
        unawaited(_speeches.discard(speech));
      }
      unawaited(_speeches.release());
    }
    return super.close();
  }
}
