import 'dart:io';
import 'dart:ui' show Rect;

import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/services/errors.dart';
import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../domain/photo.dart';
import 'image_codec.dart';
import 'photo_picker.dart';

@LazySingleton(as: PhotoRepository)
class LocalPhotos implements PhotoRepository {
  LocalPhotos(
    this._files,
    this._history,
    this._paths,
    this._codec,
    this._picker,
  );
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;
  final ImageCodec _codec;
  final PhotoPicker _picker;

  @override
  Future<Photo?> pick({bool recover = false}) async {
    PickedPhoto? picked;
    try {
      picked = await (recover ? _picker.recover() : _picker.pick());
      return picked == null ? null : await _prepare(picked);
    } catch (error) {
      if (picked != null) await _files.discardTemporary(picked.path);
      throw _failure(error, PhotoFailure.read);
    }
  }

  /// Bound preview bytes independently from the original's dimensions.
  Future<Photo> _prepare(PickedPhoto file) =>
      _files.withWorkspace((scratch) async {
        final bytes = await File(file.path).length();
        if (bytes == 0) throw PhotoFailure.unsupported;
        final preview = File(p.join(scratch.path, 'preview'));
        final info = await _codec.preview(
          source: file.path,
          target: preview.path,
          edge: 960,
        );
        return Photo(
          path: file.path,
          name: file.name,
          bytes: bytes,
          size: info.size,
          format: info.format,
          preview: (await preview.readAsBytes()).asUnmodifiableView(),
        );
      });

  @override
  Future<SavedPhoto> process(
    Photo source,
    PhotoJob job, {
    required bool Function() cancelled,
    required void Function(double fraction) saving,
    required void Function() committing,
  }) async {
    try {
      return await _files.withWorkspace((scratch) async {
        if (cancelled()) throw PhotoFailure.cancelled;
        final encoded = File(p.join(scratch.path, 'output'));
        await _codec.encode(
          source: source.path,
          target: encoded.path,
          size: job.size,
          format: job.format,
          quality: job.quality,
        );
        if (cancelled()) throw PhotoFailure.cancelled;
        final bytes = await encoded.length();
        if (bytes == 0) throw PhotoFailure.process;
        if (job.mustShrink && bytes >= source.bytes) {
          throw PhotoFailure.noReduction;
        }

        // A generic filename keeps the original name out of history and shares.
        final name =
            'toolix-${DateTime.now().microsecondsSinceEpoch}'
            '.${job.format.extension}';
        saving(0);
        final result = await _files.save(
          operation: job.operation,
          name: name,
          chunks: encoded.openRead(),
          isCancelled: cancelled,
          onProgress: (written) => saving(written / bytes),
          onCommitting: committing,
        );
        return (name: name, path: result.path, bytes: bytes);
      });
    } catch (error) {
      throw _failure(error, PhotoFailure.process);
    }
  }

  static PhotoFailure _failure(Object error, PhotoFailure fallback) {
    if (error is PhotoFailure) return error;
    return switch (AppFailure.from(error)) {
      AppFailure.cancelled => PhotoFailure.cancelled,
      AppFailure.busy => PhotoFailure.busy,
      AppFailure.unsupported => PhotoFailure.unsupported,
      AppFailure.storageFull => PhotoFailure.storageFull,
      AppFailure.unreadable => fallback,
    };
  }

  @override
  Future<void> discard(Photo source) => _files.discardTemporary(source.path);

  @override
  Future<List<SavedPhoto>> recent(String operation) async {
    final entries = await _history.recent(limit: 5, operation: operation);
    final root = await _paths.documents();
    final photos = <SavedPhoto>[];
    for (final entry in entries) {
      final path = p.normalize(p.join(root.path, entry.output));
      if (!p.isWithin(root.path, path) || !await File(path).exists()) continue;
      photos.add((name: p.basename(path), path: path, bytes: entry.bytes));
    }
    return List.unmodifiable(photos);
  }

  @override
  Future<void> share(SavedPhoto photo, ShareOrigin origin) async {
    final png = p.extension(photo.path) == '.${PhotoFormat.png.extension}';
    final format = png ? PhotoFormat.png : PhotoFormat.jpeg;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(photo.path, mimeType: format.mimeType)],
        sharePositionOrigin: Rect.fromLTWH(
          origin.x,
          origin.y,
          origin.width,
          origin.height,
        ),
      ),
    );
  }
}
