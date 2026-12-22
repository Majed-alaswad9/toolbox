import 'package:equatable/equatable.dart';

import '../../audio/domain/audio_trim.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import 'image_text.dart' show isArabicLetter, isLatinLetter;

/// Groups this tool's saved files in history.
const speechOperation = 'text.speech';

/// A voice that is installed on the device and works without a connection.
final class Voice extends Equatable {
  const Voice({
    required this.id,
    required this.language,
    required this.languageName,
    this.name,
    this.quality = 0,
  });
  final String id;

  /// A language tag such as ar-001 or en-US.
  final String language;

  /// In the app's language.
  final String languageName;

  /// Null when the system only has a code for the voice.
  final String? name;

  /// Higher is better. Only comparable on one device.
  final int quality;

  /// The language without its region.
  String get code => language.split('-').first.toLowerCase();

  /// Languages written with Arabic letters. Other voices skip those.
  bool get readsArabicLetters => const {
    'ar', 'fa', 'ur', 'ps', 'ckb', 'sd', 'ug', 'pa', 'ks', //
  }.contains(code);

  @override
  List<Object?> get props => [id, language, languageName, name, quality];
}

bool hasArabic(String text) => text.runes.any(isArabicLetter);

/// The best voice for [text]. Arabic voices also read Latin words, but Latin
/// voices skip Arabic ones, so any Arabic letter asks for an Arabic voice.
/// [language] decides when there are no letters. Null when no voice fits.
Voice? suggestVoice(String text, List<Voice> voices, String language) {
  final code = hasArabic(text)
      ? 'ar'
      : text.runes.any(isLatinLetter)
      ? 'en'
      : language;
  Voice? best;
  for (final voice in voices) {
    if (voice.code != code) continue;
    if (best == null ||
        voice.quality > best.quality ||
        voice.quality == best.quality &&
            voice.language == 'en-US' &&
            best.language != 'en-US') {
      best = voice;
    }
  }
  return best;
}

enum SpeechPitch {
  low(.8),
  normal(1),
  high(1.25);

  const SpeechPitch(this.factor);
  final double factor;
}

final class SpeechRequest extends Equatable {
  const SpeechRequest({
    required this.text,
    required this.voice,
    this.speed = 1,
    this.pitch = SpeechPitch.normal,
  });
  final String text;
  final Voice voice;
  final double speed;
  final SpeechPitch pitch;

  /// About 25 minutes of speech.
  static const limit = 20000;
  static const speeds = [.75, 1.0, 1.25, 1.5, 2.0];

  @override
  List<Object?> get props => [text, voice, speed, pitch];
}

enum SpeechFailure implements Exception {
  /// The system did not list its voices.
  voices,

  /// The chosen voice stayed silent, because it doesn't know these letters.
  unreadable,
  speak,
}

/// Turns text into sound with the system's own voices.
abstract interface class SpeechRepository {
  /// Whether [openVoiceSettings] can lead to the system's voices.
  bool get hasVoiceSettings;

  /// The installed voices, named in [language].
  Future<List<Voice>> voices(String language);

  /// Writes the speech to a temporary WAV file, which [discard] removes.
  Future<AudioSource> speak(
    SpeechRequest request, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
  });

  Future<AudioFile> save(
    AudioSource speech,
    ClipFormat format, {
    required bool Function() cancelled,
    required void Function(double? fraction) progress,
  });
  Future<void> discard(AudioSource speech);
  Future<List<AudioFile>> recent();
  Future<void> share(AudioFile copy, ShareOrigin origin);
  Future<bool> openVoiceSettings();

  /// Lets go of the system's speech engine.
  Future<void> release();
}
