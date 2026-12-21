import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/errors.dart';
import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../../images/domain/photo.dart';
import '../domain/pdf.dart';
import '../domain/pdf_extract.dart';
import '../domain/pdf_pages.dart';
import '../domain/pdf_reorder.dart';
import 'local_pdf_pages.dart' show isPdf;
import 'local_pdfs.dart';
import 'pdf_reader.dart';
import 'pdf_renderer.dart';
import 'pdf_reorderer.dart';

@LazySingleton(as: PdfReorderRepository)
class LocalPdfReorder implements PdfReorderRepository {
  LocalPdfReorder(this._files, this._history, this._paths, this._renderer);
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;
  final PdfPageRenderer _renderer;

  /// Groups the copies in history.
  String get operation => pdfReorderOperation;

  /// The system picker; replaced in tests.
  Future<({String name, String? path})?> Function() choose = () async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    return picked == null ? null : (name: picked.name, path: picked.path);
  };

  @override
  Future<PdfReorderFile?> pick() async {
    final ({String name, String? path})? picked;
    try {
      picked = await choose();
    } catch (error) {
      throw _failure(error, PdfReorderFailure.read);
    }
    if (picked == null) return null;
    final path = picked.path;
    if (path == null) throw PdfReorderFailure.read;
    try {
      final file = File(path);
      final bytes = await file.length();
      if (bytes > pdfReorderFileBytes) throw PdfReorderFailure.tooBig;
      // Picker names can be missing or wrong, so the content decides.
      if (!await isPdf(file)) throw PdfReorderFailure.unsupported;
      final (:pages, :signed) = await Isolate.run(() => inspectPdf(path));
      if (pages > pdfReorderPageLimit) throw PdfReorderFailure.tooManyPages;
      final sizes = await _renderer.open(path);
      // The thumbnails must show the pages the copy is written from.
      if (sizes.length != pages) throw PdfReorderFailure.unsupported;
      return PdfReorderFile(
        path: path,
        name: picked.name,
        bytes: bytes,
        pages: List.unmodifiable(sizes),
        signed: signed,
      );
    } catch (error) {
      await _renderer.close(path);
      await _files.discardPicked(path);
      throw _failure(error, PdfReorderFailure.read);
    }
  }

  @override
  Future<void> discard(PdfReorderFile file) async {
    await _renderer.close(file.path);
    await _files.discardPicked(file.path);
  }

  @override
  Future<Uint8List> thumbnail(PdfReorderFile file, int page) async {
    final size = thumbnailPixels(file.pages[page]);
    final bytes = await _renderer.render(
      source: file.path,
      page: page,
      width: size.width,
      height: size.height,
      format: PdfImageFormat.png,
    );
    if (bytes == null || bytes.isEmpty) throw PdfReorderFailure.unsupported;
    return bytes;
  }

  @override
  Future<({SavedPdf pdf, int pages})> save(
    PdfReorderFile file,
    List<PdfPageEdit> pages, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  }) async {
    // Saving the copy is the last tenth.
    const work = .9;
    try {
      return await _files.withWorkspace((scratch) async {
        final document = File(p.join(scratch.path, 'copy.pdf'));
        final count = await _run(
          file.path,
          document.path,
          [for (final edit in pages) (edit.page, edit.turns)],
          cancelled: cancelled,
          progress: (fraction) => progress(fraction * work),
        );
        if (cancelled()) throw PdfReorderFailure.cancelled;
        final bytes = await document.length();
        // A generic filename keeps the file's name out of history.
        final name = 'toolix-${DateTime.now().microsecondsSinceEpoch}.pdf';
        final saved = await _files.save(
          operation: operation,
          name: name,
          chunks: document.openRead(),
          isCancelled: cancelled,
          onProgress: (written) =>
              progress(work + (1 - work) * written / bytes),
          onCommitting: committing,
        );
        return (
          pdf: (name: name, path: saved.path, bytes: bytes),
          pages: count,
        );
      });
    } catch (error) {
      throw _failure(error, PdfReorderFailure.save);
    }
  }

  @override
  Future<List<SavedPdf>> recent() => recentPdfs(_history, _paths, operation);

  @override
  Future<void> share(SavedPdf pdf, ShareOrigin origin) => sharePdf(pdf, origin);

  static PdfReorderFailure _failure(Object error, PdfReorderFailure fallback) {
    if (error is PdfReorderFailure) return error;
    if (error is PdfStructureError) {
      return switch (error) {
        PdfStructureError.encrypted => PdfReorderFailure.locked,
        PdfStructureError.damaged => PdfReorderFailure.unsupported,
        PdfStructureError.empty => PdfReorderFailure.empty,
      };
    }
    if (error is PdfPagesFailure) {
      return switch (error) {
        PdfPagesFailure.locked => PdfReorderFailure.locked,
        PdfPagesFailure.empty => PdfReorderFailure.empty,
        PdfPagesFailure.tooLarge => PdfReorderFailure.tooLarge,
        PdfPagesFailure.storageFull => PdfReorderFailure.storageFull,
        PdfPagesFailure.busy => PdfReorderFailure.busy,
        PdfPagesFailure.cancelled => PdfReorderFailure.cancelled,
        PdfPagesFailure.read => PdfReorderFailure.read,
        PdfPagesFailure.unsupported ||
        PdfPagesFailure.render ||
        PdfPagesFailure.history => PdfReorderFailure.unsupported,
      };
    }
    if (error is OutOfMemoryError) return PdfReorderFailure.tooLarge;
    if (error is FormatException) return PdfReorderFailure.unsupported;
    return switch (AppFailure.from(error)) {
      AppFailure.cancelled => PdfReorderFailure.cancelled,
      AppFailure.busy => PdfReorderFailure.busy,
      AppFailure.storageFull => PdfReorderFailure.storageFull,
      AppFailure.unsupported => PdfReorderFailure.unsupported,
      AppFailure.unreadable => fallback,
    };
  }
}

/// Extract Pages: the same files and writer, with its own history.
@LazySingleton(as: PdfExtractRepository)
class LocalPdfExtract extends LocalPdfReorder implements PdfExtractRepository {
  LocalPdfExtract(super.files, super.history, super.paths, super.renderer);

  @override
  String get operation => pdfExtractOperation;
}

/// How often a running save looks for a cancel.
const _cancelCheck = Duration(milliseconds: 100);

/// Runs [reorderPdf] in another isolate. Cancelling kills it. Completes
/// only after the isolate has exited, so the workspace can be removed.
Future<int> _run(
  String source,
  String output,
  List<PageEdit> edits, {
  required bool Function() cancelled,
  required void Function(double fraction) progress,
}) async {
  final port = ReceivePort();
  final Isolate isolate;
  try {
    isolate = await Isolate.spawn(
      _reorder,
      (port.sendPort, source, output, edits),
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
  int? pages;
  Object? failure;
  try {
    await for (final message in port) {
      switch (message) {
        case final double fraction:
          check();
          if (!killed) progress(fraction);
        case (pages: final int count):
          pages = count;
        case final PdfReorderFailure error:
          failure = error;
        case final PdfStructureError error:
          failure = error;
        case null:
          port.close();
        default:
          // Uncaught errors arrive as two strings.
          failure ??= PdfReorderFailure.save;
      }
    }
  } finally {
    timer.cancel();
  }
  if (killed || cancelled()) throw PdfReorderFailure.cancelled;
  if (failure != null) throw failure;
  if (pages == null) throw PdfReorderFailure.save;
  return pages;
}

void _reorder((SendPort, String, String, List<PageEdit>) job) {
  final (port, source, output, edits) = job;
  try {
    port.send((pages: reorderPdf(source, output, edits, port.send)));
  } on PdfStructureError catch (error) {
    port.send(error);
  } on OutOfMemoryError {
    port.send(PdfReorderFailure.tooLarge);
  } catch (error) {
    port.send(
      AppFailure.from(error) == AppFailure.storageFull
          ? PdfReorderFailure.storageFull
          : PdfReorderFailure.save,
    );
  }
}
