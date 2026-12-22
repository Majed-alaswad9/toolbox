import 'package:injectable/injectable.dart';

import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../domain/audio_convert.dart';
import '../domain/audio_trim.dart';
import 'sound_export.dart';
import 'sound_files.dart';
import 'sound_input.dart';

const audioConvertOperation = 'audio.convert';

@LazySingleton(as: AudioConverter)
class LocalAudioConvert implements AudioConverter {
  LocalAudioConvert(this._files, this._history, this._paths);
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;

  /// The system picker; replaced in tests.
  Future<List<PickedSound>> Function() choose = chooseSounds;

  @override
  Future<ConvertSelection> pick({
    required int limit,
    Set<String> kept = const {},
  }) async => pickSounds(await choose(), _files, limit: limit, kept: kept);

  @override
  Future<void> discard(AudioFile file) => _files.discardPicked(file.path);

  @override
  Future<AudioFile> convert(
    ConvertSource source,
    AudioConversion conversion, {
    required bool Function() cancelled,
    required void Function(double?) progress,
  }) => exportSound(
    _files,
    source,
    conversion,
    operation: audioConvertOperation,
    cancelled: cancelled,
    progress: progress,
  );

  @override
  Future<List<AudioFile>> recent() =>
      recentSounds(_history, _paths, audioConvertOperation);

  @override
  Future<void> share(List<AudioFile> copies, ShareOrigin origin) =>
      shareSounds(copies, origin);
}
