import 'dart:io';
import 'dart:math' show min;
import 'dart:typed_data';

import 'package:lame/lame.dart';

import '../../../core/services/errors.dart';
import '../../videos/data/wav_reader.dart';
import '../domain/audio_trim.dart';

/// Encodes a 16-bit WAV file with LAME, a few seconds at a time. LAME runs in
/// a helper isolate.
Future<void> encodeMp3(
  File wav,
  File output, {
  required int kbps,
  required bool Function() cancelled,
  required void Function(double fraction) progress,
}) async {
  final info = await wavInfo(wav) ?? (throw AudioFailure.convert);
  final input = await wav.open();
  final sink = await output.open(mode: FileMode.writeOnly);
  LameEncoder? encoder;
  try {
    encoder = await Lame.openEncoder(
      sampleRate: info.sampleRate,
      channels: info.channels,
      bitrate: Mp3Bitrate.constant(kbps),
      // The setting that LAME itself uses for a constant bitrate.
      quality: 3,
    );
    await input.setPosition(info.start);
    final step = info.sampleRate * 10 * info.channels * 2;
    for (var done = 0; done < info.bytes;) {
      if (cancelled()) throw AppFailure.cancelled;
      final piece = await input.read(min(step, info.bytes - done));
      if (piece.isEmpty) throw AudioFailure.convert;
      done += piece.length;
      await sink.writeFrom(await encoder.encode(Int16List.sublistView(piece)));
      progress(done / info.bytes);
    }
    final end = await encoder.finish();
    await sink.writeFrom(end.tail);
    // The first frame waits for the length, which is only known now.
    await sink.setPosition(0);
    await sink.writeFrom(end.tagFrame);
    await sink.flush();
  } on LameException {
    throw AudioFailure.convert;
  } finally {
    await encoder?.release();
    await input.close();
    await sink.close();
  }
}
