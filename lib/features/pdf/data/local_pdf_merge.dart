import 'dart:io';
import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/errors.dart';
import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../../images/domain/photo.dart';
import '../domain/pdf.dart';
import '../domain/pdf_merge.dart';
import 'local_pdf_pages.dart' show isPdf;
import 'local_pdfs.dart';
import 'pdf_merger.dart';
import 'pdf_reader.dart';

@LazySingleton(as: PdfMergeRepository)
class LocalPdfMerge implements PdfMergeRepository {
  LocalPdfMerge(this._files, this._history, this._paths);
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;

  /// The system picker; replaced in tests.
  Future<List<({String name, String? path})>> Function() choose = () async => [
    for (final file in await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    ))
      (name: file.name, path: file.path),
  ];

  @override
  Future<PdfFileSelection> pickMany({required int limit}) async {
    final List<({String name, String? path})> picked;
    try {
      picked = await choose();
    } catch (_) {
      throw PdfMergeFailure.read;
    }
    final files = <PdfDocumentFile>[];
    var failed = 0;
    PdfMergeFailure? failure;
    var limited = false;
    for (final entry in picked) {
      final path = entry.path;
      if (path == null) {
        failed++;
        failure ??= PdfMergeFailure.read;
        continue;
      }
      if (files.length >= limit) {
        limited = true;
        await _files.discardPicked(path);
        continue;
      }
      try {
        final file = File(path);
        final bytes = await file.length();
        if (bytes > pdfMergeFileBytes) throw PdfMergeFailure.tooBig;
        // Picker names can be missing or wrong, so the content decides.
        if (!await isPdf(file)) throw PdfMergeFailure.unsupported;
        final pages = await Isolate.run(() => countPdfPages(path));
        files.add(
          PdfDocumentFile(
            path: path,
            name: entry.name,
            bytes: bytes,
            pages: pages,
          ),
        );
      } catch (error) {
        failed++;
        failure ??= _failure(error);
        await _files.discardPicked(path);
      }
    }
    return (
      files: List<PdfDocumentFile>.unmodifiable(files),
      failed: failed,
      failure: failure,
      limited: limited,
    );
  }

  @override
  Future<void> discard(PdfDocumentFile file) => _files.discardPicked(file.path);

  @override
  Future<({SavedPdf pdf, int pages})> merge(
    List<PdfDocumentFile> files, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  }) async {
    if (files.length < 2 || files.length > pdfMergeLimit) {
      throw PdfMergeFailure.merge;
    }
    // Saving the copy counts as one more step after the files.
    final steps = files.length + 1;
    try {
      return await _files.withWorkspace((scratch) async {
        final document = File(p.join(scratch.path, 'merged.pdf'));
        final pages = await _run(
          [
            for (final file in files)
              (path: file.path, title: p.basenameWithoutExtension(file.name)),
          ],
          document.path,
          cancelled: cancelled,
          progress: (done) => progress(done / steps),
        );
        if (cancelled()) throw PdfMergeFailure.cancelled;
        final bytes = await document.length();
        // A generic filename keeps the files' names out of history.
        final name = 'toolix-${DateTime.now().microsecondsSinceEpoch}.pdf';
        final saved = await _files.save(
          operation: pdfMergeOperation,
          name: name,
          chunks: document.openRead(),
          isCancelled: cancelled,
          onProgress: (written) =>
              progress((files.length + written / bytes) / steps),
          onCommitting: committing,
        );
        return (
          pdf: (name: name, path: saved.path, bytes: bytes),
          pages: pages,
        );
      });
    } on PdfFileFailure {
      rethrow;
    } catch (error) {
      throw _failure(error, PdfMergeFailure.merge);
    }
  }

  @override
  Future<List<SavedPdf>> recent() =>
      recentPdfs(_history, _paths, pdfMergeOperation);

  @override
  Future<void> share(SavedPdf pdf, ShareOrigin origin) => sharePdf(pdf, origin);

  static PdfMergeFailure _failure(
    Object error, [
    PdfMergeFailure fallback = PdfMergeFailure.read,
  ]) {
    if (error is PdfMergeFailure) return error;
    if (error is PdfStructureError) return structureFailure(error);
    if (error is OutOfMemoryError) return PdfMergeFailure.tooLarge;
    if (error is FormatException) return PdfMergeFailure.unsupported;
    return switch (AppFailure.from(error)) {
      AppFailure.cancelled => PdfMergeFailure.cancelled,
      AppFailure.busy => PdfMergeFailure.busy,
      AppFailure.storageFull => PdfMergeFailure.storageFull,
      AppFailure.unsupported => PdfMergeFailure.unsupported,
      AppFailure.unreadable => fallback,
    };
  }
}

PdfMergeFailure structureFailure(PdfStructureError error) => switch (error) {
  PdfStructureError.encrypted => PdfMergeFailure.locked,
  PdfStructureError.damaged => PdfMergeFailure.unsupported,
  PdfStructureError.empty => PdfMergeFailure.empty,
};

/// The number of pages in the PDF at [path]. Throws [PdfStructureError].
int countPdfPages(String path) {
  final pages = PdfDocument.open(path).pages().length;
  if (pages == 0) throw PdfStructureError.empty;
  return pages;
}

/// Runs [mergePdfs] and [checkMergedPdf] in another isolate. Cancelling
/// kills it. Completes only after the isolate has exited, so the workspace
/// can be removed.
Future<int> _run(
  List<PdfMergeSource> sources,
  String output, {
  required bool Function() cancelled,
  required void Function(int done) progress,
}) async {
  final port = ReceivePort();
  final Isolate isolate;
  try {
    isolate = await Isolate.spawn(
      _merge,
      (port.sendPort, sources, output),
      onExit: port.sendPort,
      onError: port.sendPort,
    );
  } catch (_) {
    port.close();
    rethrow;
  }
  var killed = false;
  int? pages;
  Exception? failure;
  await for (final message in port) {
    switch (message) {
      case final int done:
        if (!killed && cancelled()) {
          killed = true;
          isolate.kill(priority: Isolate.immediate);
        } else if (!killed) {
          progress(done);
        }
      case (pages: final int count):
        pages = count;
      case final Exception error:
        failure = error;
      case null:
        port.close();
      default:
        // Uncaught errors arrive as two strings.
        failure ??= PdfMergeFailure.merge;
    }
  }
  if (killed || cancelled()) throw PdfMergeFailure.cancelled;
  if (failure != null) throw failure;
  if (pages == null) throw PdfMergeFailure.merge;
  return pages;
}

void _merge((SendPort, List<PdfMergeSource>, String) job) {
  final (port, sources, output) = job;
  try {
    final pages = mergePdfs(sources, output, port.send);
    if (checkMergedPdf(output) != pages) throw const FormatException('Check');
    port.send((pages: pages));
  } on PdfMergeSourceError catch (error) {
    port.send(PdfFileFailure(error.index, structureFailure(error.reason)));
  } on OutOfMemoryError {
    port.send(PdfMergeFailure.tooLarge);
  } catch (error) {
    port.send(
      AppFailure.from(error) == AppFailure.storageFull
          ? PdfMergeFailure.storageFull
          : PdfMergeFailure.merge,
    );
  }
}
