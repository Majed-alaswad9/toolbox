import 'dart:async';

import 'package:flutter/services.dart';

import '../../../core/services/errors.dart';
import '../domain/video.dart';

const videoChannel = MethodChannel('com.ma.toolix/video');

/// The first sound track, if any, and whether the file also has a picture.
Future<({AudioTrack? track, bool video})> readSound(String path) async {
  try {
    final result = await videoChannel.invokeMapMethod<String, Object?>(
      'audioInfo',
      {'input': path},
    );
    if (result case {'audio': final bool audio, 'video': final bool video}) {
      if (!audio) return (track: null, video: video);
      if (result
          case {
            'duration': final int duration,
            'aac': final bool aac,
            'rate': final int rate,
            'channels': final int channels,
          }
          when duration > 0 && rate > 0 && channels > 0) {
        return (
          track: (
            duration: Duration(milliseconds: duration),
            aac: aac,
            sampleRate: rate,
            channels: channels,
          ),
          video: video,
        );
      }
    }
  } on MissingPluginException {
    throw VideoFailure.readerMissing;
  } on PlatformException catch (e) {
    if (e.code == 'ENOSPC') throw AppFailure.storageFull;
  }
  throw AppFailure.unsupported;
}

/// Runs a long native job on [channel], which must answer `progress` and
/// `cancel` while [method] is running.
///
/// Polls only during the job. Awaits its terminal reply before returning, so
/// the workspace is never released early, even if the screen was closed.
Future<Object?> runNative(
  MethodChannel channel,
  String method,
  Map<String, Object?> arguments, {
  required bool Function() cancelled,
  required void Function(double?) progress,
  required Exception failure,
  double share = .9,
}) async {
  var polling = false;
  final timer = Timer.periodic(const Duration(milliseconds: 250), (
    timer,
  ) async {
    if (polling) return;
    polling = true;
    try {
      if (cancelled()) {
        await channel.invokeMethod<void>('cancel');
        timer.cancel();
      } else {
        final value = await channel.invokeMethod<double>('progress');
        if (timer.isActive && value != null) progress(share * value);
      }
    } on PlatformException {
      // The job's own reply is authoritative.
    } finally {
      polling = false;
    }
  });
  try {
    return await channel.invokeMethod<Object?>(method, arguments);
  } on MissingPluginException {
    throw VideoFailure.readerMissing;
  } on PlatformException catch (e) {
    if (cancelled()) throw AppFailure.cancelled;
    if (e.code == 'ENOSPC') throw AppFailure.storageFull;
    throw failure;
  } finally {
    timer.cancel();
  }
}
