import 'dart:io';
import 'dart:ui' show Rect;

import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/services/errors.dart';
import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../../images/data/photo_transcoder.dart';
import '../../images/domain/photo.dart';
import '../domain/pdf.dart';
import 'pdf_writer.dart';

@LazySingleton(as: PdfRepository)
class LocalPdfs implements PdfRepository {
  LocalPdfs(this._files, this._history, this._paths, this._transcoder);
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;
  final PhotoTranscoder _transcoder;

  @override
  Future<({SavedPdf pdf, int pages})> create(
    List<Photo> photos,
    PdfOptions options, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  }) async {
    if (photos.isEmpty) throw PhotoFailure.unsupported;
    // Writing the copy counts as one more step after the pages.
    final steps = photos.length + 1;
    try {
      return await _files.withWorkspace((scratch) async {
        final document = File(p.join(scratch.path, 'document.pdf'));
        final writer = await PdfWriter.create(document);
        try {
          for (final (index, photo) in photos.indexed) {
            if (cancelled()) throw PhotoFailure.cancelled;
            await _addPage(writer, photo, options, scratch, index, cancelled);
            progress((index + 1) / steps);
          }
          await writer.finish();
        } finally {
          await writer.close();
        }
        if (cancelled()) throw PhotoFailure.cancelled;
        final pages = await checkPdf(document);
        if (pages != photos.length) throw PhotoFailure.process;
        final bytes = await document.length();
        // A generic filename keeps the photos' names out of history and shares.
        final name = 'toolix-${DateTime.now().microsecondsSinceEpoch}.pdf';
        final saved = await _files.save(
          operation: imagesToPdfOperation,
          name: name,
          chunks: document.openRead(),
          isCancelled: cancelled,
          onProgress: (written) =>
              progress((photos.length + written / bytes) / steps),
          onCommitting: committing,
        );
        return (
          pdf: (name: name, path: saved.path, bytes: bytes),
          pages: pages,
        );
      });
    } on PdfPageFailure {
      rethrow;
    } catch (error) {
      throw _failure(error, PhotoFailure.process);
    }
  }

  /// Each page gets its own folder, because the codecs never overwrite.
  Future<void> _addPage(
    PdfWriter writer,
    Photo photo,
    PdfOptions options,
    Directory scratch,
    int index,
    bool Function() cancelled,
  ) async {
    final folder = await Directory(p.join(scratch.path, 'page-$index'))
        .create();
    try {
      final job = options.jobFor(photo);
      final jpeg = File(p.join(folder.path, 'page.jpg'));
      final JpegInfo info;
      try {
        await _transcoder.encode(
          photo,
          job,
          scratch: folder,
          output: jpeg,
          cancelled: cancelled,
        );
        if (cancelled()) throw PhotoFailure.cancelled;
        info = await readJpegInfo(jpeg);
      } catch (error) {
        final failure = _failure(error, PhotoFailure.process);
        // These stop the whole document rather than point at one photo.
        if (failure == PhotoFailure.cancelled ||
            failure == PhotoFailure.busy ||
            failure == PhotoFailure.storageFull) {
          throw failure;
        }
        throw PdfPageFailure(index, failure);
      }
      // The codec must have kept the photo upright at the requested size.
      if (info.width != job.size.width || info.height != job.size.height) {
        throw PdfPageFailure(index, PhotoFailure.process);
      }
      await writer.addJpegPage(jpeg, info, options.place(job.size));
    } finally {
      try {
        await folder.delete(recursive: true);
      } on FileSystemException {
        // The workspace is removed afterwards anyway.
      }
    }
  }

  static PhotoFailure _failure(Object error, PhotoFailure fallback) {
    if (error is PhotoFailure) return error;
    if (error is OutOfMemoryError) return PhotoFailure.tooLarge;
    if (error is FormatException) return PhotoFailure.process;
    return switch (AppFailure.from(error)) {
      AppFailure.cancelled => PhotoFailure.cancelled,
      AppFailure.busy => PhotoFailure.busy,
      AppFailure.unsupported => PhotoFailure.unsupported,
      AppFailure.storageFull => PhotoFailure.storageFull,
      AppFailure.unreadable => fallback,
    };
  }

  @override
  Future<List<SavedPdf>> recent() =>
      recentPdfs(_history, _paths, imagesToPdfOperation);

  @override
  Future<void> share(SavedPdf pdf, ShareOrigin origin) => sharePdf(pdf, origin);
}

/// The last five saved PDFs of [operation] that still exist.
Future<List<SavedPdf>> recentPdfs(
  HistoryStore history,
  AppDirectories paths,
  String operation,
) async {
  final entries = await history.recent(limit: 5, operation: operation);
  final root = await paths.documents();
  final pdfs = <SavedPdf>[];
  for (final entry in entries) {
    final path = p.normalize(p.join(root.path, entry.output));
    if (!p.isWithin(root.path, path) || !await File(path).exists()) continue;
    pdfs.add((name: p.basename(path), path: path, bytes: entry.bytes));
  }
  return List.unmodifiable(pdfs);
}

Future<void> sharePdf(SavedPdf pdf, ShareOrigin origin) async {
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(pdf.path, mimeType: 'application/pdf')],
      sharePositionOrigin: Rect.fromLTWH(
        origin.x,
        origin.y,
        origin.width,
        origin.height,
      ),
    ),
  );
}
