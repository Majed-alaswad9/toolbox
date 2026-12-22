import 'dart:io';

import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/errors.dart';
import '../../../core/services/local_files.dart';
import '../domain/transcript.dart';
import 'local_transcripts.dart';

/// A tap by mistake is shorter.
const _shortest = Duration(milliseconds: 500);

@LazySingleton(as: SpeechRecorder)
class LocalRecorder implements SpeechRecorder {
  LocalRecorder(this._files);
  final LocalFiles _files;
  static const _channel = MethodChannel('com.ma.toolix/recorder');
  File? _output;

  @override
  Future<void> start() async {
    if (_output != null) throw AppFailure.busy;
    final folder = await _files.createDraft();
    final output = _output = File(p.join(folder.path, 'recording.wav'));
    try {
      await _channel.invokeMethod<void>('start', {'output': output.path});
    } catch (error) {
      _output = null;
      await discardRecording(output.path);
      throw _failure(error);
    }
  }

  @override
  Future<({Duration time, double level})?> status() async {
    try {
      final status = await _channel.invokeMapMethod<String, Object?>('status');
      if (status case {'time': final int time, 'level': final num level}) {
        return (
          time: Duration(milliseconds: time),
          level: level.toDouble().clamp(0.0, 1.0),
        );
      }
    } on PlatformException {
      // Stopping reports what went wrong.
    }
    return null;
  }

  @override
  Future<SpokenSound> stop() async {
    final output = _output;
    if (output == null) throw TranscriptFailure.record;
    _output = null;
    try {
      final time = await _channel.invokeMethod<int>('stop') ?? 0;
      final duration = Duration(milliseconds: time);
      if (duration < _shortest) throw TranscriptFailure.tooShort;
      return (
        name: '',
        path: output.path,
        bytes: await output.length(),
        duration: duration,
        recorded: true,
      );
    } catch (error) {
      await discardRecording(output.path);
      throw _failure(error);
    }
  }

  @override
  Future<void> cancel() async {
    final output = _output;
    if (output == null) return;
    _output = null;
    try {
      await _channel.invokeMethod<int>('stop');
    } on PlatformException {
      // It had not heard anything yet.
    }
    await discardRecording(output.path);
  }

  @override
  Future<void> openSettings() => _channel.invokeMethod<void>('openSettings');

  static Exception _failure(Object error) => switch (error) {
    TranscriptFailure() => error,
    PlatformException(code: 'denied') => TranscriptFailure.denied,
    PlatformException(code: 'blocked') => TranscriptFailure.blocked,
    PlatformException(code: 'busy') => AppFailure.busy,
    _ =>
      AppFailure.from(error) == AppFailure.storageFull
          ? AppFailure.storageFull
          : TranscriptFailure.record,
  };
}
