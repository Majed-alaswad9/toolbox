import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';

import '../../../core/services/errors.dart';
import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../../images/data/photo_transcoder.dart';
import '../../images/domain/photo.dart';
import '../domain/image_text.dart';
import 'text_files.dart';
import 'text_reader.dart';

const _channel = MethodChannel('com.ma.toolix/text');

/// Small print on a full page is still legible to the models at this size.
const _readingEdge = 2560;

@LazySingleton(as: ImageTextRepository)
class LocalImageText implements ImageTextRepository {
  LocalImageText(this._files, this._history, this._paths, this._transcoder);
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;
  final PhotoTranscoder _transcoder;

  @override
  Future<String> read(
    Photo photo, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
  }) async {
    try {
      return await _files.withWorkspace((scratch) async {
        final raster = await _transcoder.flatten(
          photo,
          edge: _readingEdge,
          scratch: scratch,
          cancelled: cancelled,
        );
        if (cancelled()) throw PhotoFailure.cancelled;
        final job = (
          token: RootIsolateToken.instance!,
          pixels: TransferableTypedData.fromList([raster.frames.first.rgba]),
          width: raster.size.width,
          height: raster.size.height,
          arabic: await _characters(TextModel.arabic),
          latin: await _characters(TextModel.latin),
        );
        try {
          final text = await _run(job, cancelled, progress);
          if (text.isEmpty) throw PhotoFailure.noText;
          return text;
        } finally {
          // Queued behind a run that was still going, so nothing outlives
          // this job.
          await _channel.invokeMethod<void>('close');
        }
      });
    } catch (error) {
      throw _failure(error, PhotoFailure.process);
    }
  }

  static Future<List<String>> _characters(TextModel model) async =>
      (await rootBundle.loadString(
        'assets/models/${model.file}.txt',
        cache: false,
      )).split('\n');

  @override
  Future<SavedText> save(String text) async {
    try {
      return await saveText(_files, text, operation: imageTextOperation);
    } catch (error) {
      throw _failure(error, PhotoFailure.process);
    }
  }

  @override
  Future<List<SavedText>> recent() =>
      recentTexts(_history, _paths, operation: imageTextOperation);

  @override
  Future<void> share(SavedText file, ShareOrigin origin) =>
      shareTextFile(file, origin);

  @override
  Future<void> shareText(String text, ShareOrigin origin) =>
      shareWords(text, origin);

  static PhotoFailure _failure(Object error, PhotoFailure fallback) {
    if (error is PhotoFailure) return error;
    if (error is OutOfMemoryError) return PhotoFailure.tooLarge;
    return switch (AppFailure.from(error)) {
      AppFailure.cancelled => PhotoFailure.cancelled,
      AppFailure.busy => PhotoFailure.busy,
      AppFailure.unsupported => PhotoFailure.unsupported,
      AppFailure.storageFull => PhotoFailure.storageFull,
      AppFailure.unreadable => fallback,
    };
  }
}

typedef _Job = ({
  RootIsolateToken token,
  TransferableTypedData pixels,
  int width,
  int height,
  List<String> arabic,
  List<String> latin,
});

/// How often a running job looks for a cancel.
const _cancelCheck = Duration(milliseconds: 100);

/// Reads in another isolate. Cancelling kills it. Completes only after the
/// isolate has exited.
Future<String> _run(
  _Job job,
  bool Function() cancelled,
  void Function(double fraction) progress,
) async {
  final port = ReceivePort();
  final Isolate isolate;
  try {
    isolate = await Isolate.spawn(
      _work,
      (port.sendPort, job),
      onExit: port.sendPort,
      onError: port.sendPort,
    );
  } catch (_) {
    port.close();
    rethrow;
  }
  var killed = false;
  void check() {
    if (!killed && cancelled()) {
      killed = true;
      isolate.kill(priority: Isolate.immediate);
    }
  }

  final timer = Timer.periodic(_cancelCheck, (_) => check());
  String? text;
  Object? failure;
  try {
    await for (final message in port) {
      switch (message) {
        case final double fraction:
          check();
          if (!killed) progress(fraction);
        case final String result:
          text = result;
        case final PhotoFailure error:
          failure = error;
        case null:
          port.close();
        default:
          // Uncaught errors arrive as two strings.
          failure ??= PhotoFailure.process;
      }
    }
  } finally {
    timer.cancel();
  }
  if (killed || cancelled()) throw PhotoFailure.cancelled;
  if (failure != null) throw failure;
  return text ?? (throw PhotoFailure.process);
}

Future<void> _work((SendPort, _Job) message) async {
  final (port, job) = message;
  try {
    BackgroundIsolateBinaryMessenger.ensureInitialized(job.token);
    final reader = TextReader(_infer, arabic: job.arabic, latin: job.latin);
    final text = await reader.read(
      job.pixels.materialize().asUint8List(),
      job.width,
      job.height,
      port.send,
    );
    // The messenger's own port would keep this isolate alive.
    Isolate.exit(port, text);
  } on OutOfMemoryError {
    Isolate.exit(port, PhotoFailure.tooLarge);
  } on PlatformException catch (error) {
    Isolate.exit(
      port,
      error.code == 'tooLarge' ? PhotoFailure.tooLarge : PhotoFailure.process,
    );
  } catch (_) {
    Isolate.exit(port, PhotoFailure.process);
  }
}

Future<Tensor> _infer(TextModel model, Tensor input) async {
  final output = await _channel.invokeMapMethod<String, Object?>('run', {
    'model': model.file,
    'input': input.values,
    'shape': input.shape,
  });
  if (output case {
    'values': final Float32List values,
    'shape': final List<Object?> shape,
  }) {
    return (values: values, shape: shape.cast<int>().toList());
  }
  throw const FormatException();
}
