import 'dart:io';
import 'dart:isolate';
import 'dart:ui' show Rect;

import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/services/local_files.dart';
import '../../images/data/local_photos.dart';
import '../../images/data/photo_transcoder.dart';
import '../../images/domain/photo.dart';
import '../domain/workflow.dart';
import 'zip_files.dart';

@LazySingleton(as: WorkflowRunner)
class LocalWorkflowRunner implements WorkflowRunner {
  LocalWorkflowRunner(this._files, this._transcoder);
  final LocalFiles _files;
  final PhotoTranscoder _transcoder;

  @override
  Future<WorkflowCopy> process(
    Photo source,
    PhotoJob job, {
    int? maxBytes,
    String? folder,
    required bool Function() cancelled,
    required void Function(double fraction) saving,
  }) => _guard(
    () => _files.withWorkspace((scratch) async {
      if (cancelled()) throw PhotoFailure.cancelled;
      final output = File(p.join(scratch.path, 'output'));
      var size = job.size;
      final fits = maxBytes == null || source.bytes <= maxBytes;
      final same = job.format == source.format && job.size == source.size;
      if (same && fits && !job.stripMetadata) {
        await File(source.path).copy(output.path);
      } else if (maxBytes != null && !job.stripMetadata) {
        size = await _transcoder.encodeWithin(
          source,
          job,
          maxBytes,
          scratch: scratch,
          output: output,
          cancelled: cancelled,
        );
      } else {
        await _transcoder.encode(
          source,
          job,
          scratch: scratch,
          output: output,
          cancelled: cancelled,
        );
      }
      if (cancelled()) throw PhotoFailure.cancelled;
      final preview = await _check(output, job.format, size, scratch);
      final bytes = await output.length();
      if (maxBytes != null && bytes > maxBytes) throw PhotoFailure.targetSize;
      if (cancelled()) throw PhotoFailure.cancelled;

      // A generic filename keeps the original name out of history and shares.
      final name =
          'toolix-${DateTime.now().microsecondsSinceEpoch}'
          '.${job.format.extension}';
      saving(0);
      final File saved;
      if (folder != null) {
        saved = await output.rename(p.join(folder, name));
      } else {
        saved = await _files.save(
          operation: job.operation,
          name: name,
          chunks: output.openRead(),
          preview: job.format.needsPreview ? preview : null,
          isCancelled: cancelled,
          onProgress: (written) => saving(written / bytes),
        );
      }
      return (file: (name: name, path: saved.path, bytes: bytes), size: size);
    }),
  );

  /// Proves that the copy opens in the promised format and dimensions.
  Future<File> _check(
    File output,
    PhotoFormat format,
    PixelSize size,
    Directory scratch,
  ) async {
    final preview = File(p.join(scratch.path, 'checked-preview'));
    final PhotoInfo info;
    try {
      info = await _transcoder.inspect(
        output.path,
        preview: preview,
        anyFormat: true,
      );
    } on PhotoFailure {
      throw PhotoFailure.process;
    }
    if (info.format != format || info.size != size) throw PhotoFailure.process;
    return preview;
  }

  @override
  Future<String> openFolder() =>
      _guard(() async => (await _files.createDraft()).path);

  @override
  Future<void> closeFolder(String folder) async {
    try {
      await Directory(folder).delete(recursive: true);
    } on FileSystemException {
      // The next launch sweeps drafts.
    }
  }

  @override
  Future<SavedPhoto> pack(
    List<SavedPhoto> images, {
    required bool Function() cancelled,
    required void Function(double fraction) saving,
  }) => _guard(
    () => _files.withWorkspace((scratch) async {
      if (cancelled()) throw PhotoFailure.cancelled;
      final archive = File(p.join(scratch.path, 'images.zip'));
      await _write([for (final image in images) image.path], archive.path);
      if (cancelled()) throw PhotoFailure.cancelled;
      final bytes = await archive.length();
      final name = 'toolix-${DateTime.now().microsecondsSinceEpoch}.zip';
      final saved = await _files.save(
        operation: workflowPackOperation,
        name: name,
        chunks: archive.openRead(),
        isCancelled: cancelled,
        onProgress: (written) => saving(written / bytes),
      );
      return (name: name, path: saved.path, bytes: bytes);
    }),
  );

  // Static, so the isolate's message holds no services or callbacks.
  static Future<void> _write(List<String> files, String target) =>
      Isolate.run(() => writeImageZip(files, target));

  @override
  Future<void> sharePack(SavedPhoto pack, ShareOrigin origin) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(pack.path, mimeType: 'application/zip')],
        sharePositionOrigin: Rect.fromLTWH(
          origin.x,
          origin.y,
          origin.width,
          origin.height,
        ),
      ),
    );
  }

  static Future<T> _guard<T>(Future<T> Function() work) async {
    try {
      return await work();
    } catch (error) {
      throw LocalPhotos.failureOf(error, PhotoFailure.process);
    }
  }
}
