import 'dart:io';
import 'dart:ui' show Rect;

import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/services/errors.dart';
import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../domain/metadata.dart';
import '../domain/photo.dart';
import 'photo_picker.dart';
import 'photo_transcoder.dart';

@LazySingleton(as: PhotoRepository)
class LocalPhotos implements PhotoRepository {
  LocalPhotos(
    this._files,
    this._history,
    this._paths,
    this._transcoder,
    this._picker,
  );
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;
  final PhotoTranscoder _transcoder;
  final PhotoPicker _picker;

  @override
  Future<Photo?> pick({
    bool recover = false,
    bool fromFiles = false,
    bool fromCamera = false,
    bool anyFormat = false,
  }) async {
    PickedPhoto? picked;
    try {
      picked = await (recover
          ? _picker.recover()
          : fromFiles
          ? _picker.pickFile()
          : fromCamera
          ? _picker.capture()
          : _picker.pick());
      return picked == null ? null : await _prepare(picked, anyFormat);
    } catch (error) {
      if (picked != null) await _files.discardTemporary(picked.path);
      throw failureOf(error, PhotoFailure.read);
    }
  }

  @override
  Future<PhotoSelection> pickMany({
    required int limit,
    bool recover = false,
    bool fromFiles = false,
    bool anyFormat = false,
  }) async {
    final List<PickedPhoto?> picked;
    try {
      picked = recover
          ? await _picker.recoverMany()
          : fromFiles
          ? await _picker.pickFiles()
          // The library pickers need room for at least two photos.
          : limit < 2
          ? [?await _picker.pick()]
          : await _picker.pickMany(limit);
    } catch (error) {
      throw failureOf(error, PhotoFailure.read);
    }
    final photos = <Photo>[];
    var failed = 0;
    PhotoFailure? failure;
    for (final (index, file) in picked.indexed) {
      if (file == null) {
        failed++;
        failure ??= PhotoFailure.read;
      } else if (index >= limit) {
        await _files.discardTemporary(file.path);
      } else {
        try {
          photos.add(await _prepare(file, anyFormat));
        } catch (error) {
          await _files.discardTemporary(file.path);
          failed++;
          failure ??= failureOf(error, PhotoFailure.read);
        }
      }
    }
    return (
      photos: List<Photo>.unmodifiable(photos),
      failed: failed,
      failure: failure,
      limited: picked.length > limit,
    );
  }

  @override
  Future<Set<MetadataKind>> metadata(Photo source) async {
    try {
      return await _transcoder.metadata(source);
    } catch (error) {
      throw failureOf(error, PhotoFailure.read);
    }
  }

  /// Bound preview bytes independently from the original's dimensions.
  Future<Photo> _prepare(PickedPhoto file, bool anyFormat) =>
      _files.withWorkspace((scratch) async {
        final bytes = await File(file.path).length();
        if (bytes == 0) throw PhotoFailure.unsupported;
        final preview = File(p.join(scratch.path, 'preview'));
        final info = await _transcoder.inspect(
          file.path,
          preview: preview,
          anyFormat: anyFormat,
        );
        return Photo(
          path: file.path,
          name: file.name,
          bytes: bytes,
          size: info.size,
          format: info.format,
          frames: info.frames,
          canWriteHeic: anyFormat && await _transcoder.canWriteHeic(scratch),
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
        final preview = await _transcoder.encode(
          source,
          job,
          scratch: scratch,
          output: encoded,
          cancelled: cancelled,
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
          preview: preview,
          isCancelled: cancelled,
          onProgress: (written) => saving(written / bytes),
          onCommitting: committing,
        );
        return (name: name, path: result.path, bytes: bytes);
      });
    } catch (error) {
      throw failureOf(error, PhotoFailure.process);
    }
  }

  static PhotoFailure failureOf(Object error, PhotoFailure fallback) {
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
  Future<void> share(SavedPhoto photo, ShareOrigin origin) =>
      shareAll([photo], origin);

  @override
  Future<void> shareAll(List<SavedPhoto> photos, ShareOrigin origin) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          for (final photo in photos)
            XFile(photo.path, mimeType: photo.format.mimeType),
        ],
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
