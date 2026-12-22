import '../../images/domain/photo.dart' show ShareOrigin;
import 'image_text.dart' show SavedText;

/// Groups this tool's saved files in history.
const transcriptOperation = 'text.transcript';

/// One model hears one language.
enum SpokenLanguage {
  arabic('ar'),
  english('en');

  const SpokenLanguage(this.code);
  final String code;
}

/// Sound that waits to be written down. Always a private copy.
typedef SpokenSound = ({
  String name,
  String path,
  int bytes,
  Duration duration,

  /// Made with the microphone, not picked.
  bool recorded,
});

/// Longer sound is refused, and a recording stops there by itself.
const transcriptLimit = Duration(hours: 1);

enum TranscriptFailure implements Exception {
  noSound,
  noSpeech,
  tooLong,
  listen,

  /// More speakers than stereo.
  surround,

  /// The microphone was refused this time.
  denied,

  /// Only the system's settings can allow the microphone now.
  blocked,
  record,

  /// The recording holds next to nothing.
  tooShort,
  save,
  history,
}

/// Writes down speech on the device. Failures are [TranscriptFailure]s or
/// AppFailures.
abstract interface class TranscriptRepository {
  /// Lets the user choose a sound file. Null when nothing was chosen.
  Future<SpokenSound?> pick();

  /// The words of [sound]. [heard] gets the text so far. Throws
  /// [TranscriptFailure.noSpeech] when there are none.
  Future<String> listen(
    SpokenSound sound,
    SpokenLanguage language, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function(String text) heard,
  });

  /// Removes the private copy.
  Future<void> discard(SpokenSound sound);

  Future<SavedText> save(String text);
  Future<List<SavedText>> recent();
  Future<void> share(SavedText file, ShareOrigin origin);
  Future<void> shareText(String text, ShareOrigin origin);
}

/// Records the microphone. One recording at a time.
abstract interface class SpeechRecorder {
  /// Asks for the microphone when needed. Completes once it records.
  Future<void> start();

  /// Null once the system ended the recording, for example for a call.
  /// The level goes from 0 to 1.
  Future<({Duration time, double level})?> status();

  /// Ends the recording and returns it.
  Future<SpokenSound> stop();

  /// Ends the recording and deletes it.
  Future<void> cancel();
  Future<void> openSettings();
}
