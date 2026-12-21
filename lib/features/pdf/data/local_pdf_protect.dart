import 'dart:async';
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
import '../domain/pdf_protect.dart';
import 'local_pdf_pages.dart' show isPdf;
import 'local_pdfs.dart';
import 'pdf_protector.dart';
import 'pdf_reader.dart';
import 'pdf_reorderer.dart' show inspectPdf;

@LazySingleton(as: PdfProtectRepository)
class LocalPdfProtect implements PdfProtectRepository {
  LocalPdfProtect(this._files, this._history, this._paths);
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;

  /// The system picker; replaced in tests.
  Future<({String name, String? path})?> Function() choose = () async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    return picked == null ? null : (name: picked.name, path: picked.path);
  };

  @override
  Future<PdfProtectFile?> pick() async {
    final ({String name, String? path})? picked;
    try {
      picked = await choose();
    } catch (error) {
      throw _failure(error, PdfProtectFailure.read);
    }
    if (picked == null) return null;
    final path = picked.path;
    if (path == null) throw PdfProtectFailure.read;
    try {
      final file = File(path);
      final bytes = await file.length();
      if (bytes > pdfProtectFileBytes) throw PdfProtectFailure.tooBig;
      // Picker names can be missing or wrong, so the content decides.
      if (!await isPdf(file)) throw PdfProtectFailure.unsupported;
      final (:pages, :signed) = await Isolate.run(() => inspectPdf(path));
      return PdfProtectFile(
        path: path,
        name: picked.name,
        bytes: bytes,
        pages: pages,
        signed: signed,
      );
    } catch (error) {
      await _files.discardPicked(path);
      throw _failure(error, PdfProtectFailure.read);
    }
  }

  @override
  Future<void> discard(PdfProtectFile file) => _files.discardPicked(file.path);

  @override
  Future<({SavedPdf pdf, int pages})> protect(
    PdfProtectFile file,
    String password, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  }) async {
    // Saving the copy is the last tenth.
    const work = .9;
    try {
      return await _files.withWorkspace((scratch) async {
        final document = File(p.join(scratch.path, 'protected.pdf'));
        final pages = await _run(
          file.path,
          document.path,
          password,
          cancelled: cancelled,
          progress: (fraction) => progress(fraction * work),
        );
        if (cancelled()) throw PdfProtectFailure.cancelled;
        final bytes = await document.length();
        // A generic filename keeps the file's name out of history.
        final name = 'toolix-${DateTime.now().microsecondsSinceEpoch}.pdf';
        final saved = await _files.save(
          operation: pdfProtectOperation,
          name: name,
          chunks: document.openRead(),
          isCancelled: cancelled,
          onProgress: (written) =>
              progress(work + (1 - work) * written / bytes),
          onCommitting: committing,
        );
        return (
          pdf: (name: name, path: saved.path, bytes: bytes),
          pages: pages,
        );
      });
    } catch (error) {
      throw _failure(error, PdfProtectFailure.save);
    }
  }

  @override
  Future<List<SavedPdf>> recent() =>
      recentPdfs(_history, _paths, pdfProtectOperation);

  @override
  Future<void> share(SavedPdf pdf, ShareOrigin origin) => sharePdf(pdf, origin);

  static PdfProtectFailure _failure(Object error, PdfProtectFailure fallback) {
    if (error is PdfProtectFailure) return error;
    if (error is PdfStructureError) {
      return switch (error) {
        PdfStructureError.encrypted => PdfProtectFailure.locked,
        PdfStructureError.damaged => PdfProtectFailure.unsupported,
        PdfStructureError.empty => PdfProtectFailure.empty,
      };
    }
    if (error is OutOfMemoryError) return PdfProtectFailure.tooLarge;
    if (error is FormatException) return PdfProtectFailure.unsupported;
    return switch (AppFailure.from(error)) {
      AppFailure.cancelled => PdfProtectFailure.cancelled,
      AppFailure.busy => PdfProtectFailure.busy,
      AppFailure.storageFull => PdfProtectFailure.storageFull,
      AppFailure.unsupported => PdfProtectFailure.unsupported,
      AppFailure.unreadable => fallback,
    };
  }
}

/// How often a running job looks for a cancel.
const _cancelCheck = Duration(milliseconds: 100);

/// Runs [protectPdf] in another isolate. Cancelling kills it. Completes
/// only after the isolate has exited, so the workspace can be removed.
Future<int> _run(
  String source,
  String output,
  String password, {
  required bool Function() cancelled,
  required void Function(double fraction) progress,
}) async {
  final port = ReceivePort();
  final Isolate isolate;
  try {
    isolate = await Isolate.spawn(
      _protect,
      (port.sendPort, source, output, password),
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
        case final PdfProtectFailure error:
          failure = error;
        case final PdfStructureError error:
          failure = error;
        case null:
          port.close();
        default:
          // Uncaught errors arrive as two strings.
          failure ??= PdfProtectFailure.save;
      }
    }
  } finally {
    timer.cancel();
  }
  if (killed || cancelled()) throw PdfProtectFailure.cancelled;
  if (failure != null) throw failure;
  if (pages == null) throw PdfProtectFailure.save;
  return pages;
}

void _protect((SendPort, String, String, String) job) {
  final (port, source, output, password) = job;
  try {
    port.send((pages: protectPdf(source, output, password, port.send)));
  } on PdfStructureError catch (error) {
    port.send(error);
  } on OutOfMemoryError {
    port.send(PdfProtectFailure.tooLarge);
  } catch (error) {
    port.send(
      AppFailure.from(error) == AppFailure.storageFull
          ? PdfProtectFailure.storageFull
          : PdfProtectFailure.save,
    );
  }
}
