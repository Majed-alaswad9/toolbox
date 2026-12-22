import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/errors.dart';
import '../../../core/services/local_files.dart';
import '../../videos/data/native_media.dart';
import '../../videos/domain/video.dart' show VideoFailure;
import '../domain/audio_convert.dart';
import '../domain/audio_trim.dart';
import 'frame_cutter.dart';
import 'sound_files.dart';

/// The path is null when the system could not hand over the file.
typedef PickedSound = ({String name, String? path});

/// Lets the user choose several files in the system picker.
Future<List<PickedSound>> chooseSounds() async => [
  for (final file in await FilePicker.pickFiles(type: FileType.audio))
    (name: file.name, path: file.path),
];

/// Reads what each picked file holds and releases the ones left out.
/// [refuse] says why a readable file does not suit the tool.
Future<ConvertSelection> pickSounds(
  List<PickedSound> picked,
  LocalFiles files, {
  required int limit,
  Set<String> kept = const {},
  Exception? Function(ConvertSource source)? refuse,
}) async {
  final seen = {...kept};
  final sources = <ConvertSource>[];
  var failed = 0;
  Exception? failure;
  var limited = false;
  for (final (:name, :path) in picked) {
    if (path == null) {
      failed++;
      failure ??= AppFailure.unreadable;
      continue;
    }
    // One cached copy may be handed over twice. Dropping either would
    // delete the file of both.
    if (!seen.add(path)) continue;
    if (sources.length >= limit) {
      limited = true;
      await files.discardPicked(path);
      continue;
    }
    try {
      final source = await _read(name, File(path));
      if (refuse?.call(source) case final reason?) {
        failed++;
        failure ??= reason;
        await files.discardPicked(path);
        continue;
      }
      sources.add(source);
    } catch (error) {
      failed++;
      failure ??= error is AudioFailure || error is VideoFailure
          ? error as Exception
          : AppFailure.from(error);
      await files.discardPicked(path);
    }
  }
  return (
    sources: List<ConvertSource>.unmodifiable(sources),
    failed: failed,
    failure: failure,
    limited: limited,
  );
}

Future<ConvertSource> _read(String name, File file) async {
  final bytes = await file.length();
  if (bytes == 0) throw AppFailure.unsupported;
  final info = await readSound(file.path);
  final track = info.track ?? (throw AudioFailure.noSound);
  var container = await soundContainer(file);
  if (info.video && container == SoundContainer.m4a) {
    container = SoundContainer.other;
  }
  // Neither format states its length, so the system may only guess it.
  final duration = switch (container) {
    SoundContainer.mp3 ||
    SoundContainer.adts => (await countFrames(file)).duration,
    _ => track.duration,
  };
  if (duration == Duration.zero) throw AppFailure.unsupported;
  return (
    file: (name: name, path: file.path, bytes: bytes),
    track: (
      duration: duration,
      aac: track.aac,
      sampleRate: track.sampleRate,
      channels: track.channels,
    ),
    container: container,
  );
}

/// The system decodes the sound to a 16-bit WAV file at [output].
Future<void> decodeSound(
  ConvertSource source,
  File output,
  Directory scratch, {
  required bool Function() cancelled,
  required void Function(double?) progress,
  required double share,
}) => runNative(
  videoChannel,
  'audio',
  {
    'input': source.file.path,
    // WAV is captured while a throwaway M4A is encoded.
    'output': p.join(scratch.path, 'audio.m4a'),
    'wav': output.path,
    'format': ClipFormat.wav.extension,
    'aac': source.track.aac,
  },
  cancelled: cancelled,
  progress: progress,
  failure: AudioFailure.convert,
  share: share,
);
