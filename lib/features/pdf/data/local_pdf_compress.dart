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
import '../domain/pdf_compress.dart';
import 'local_pdf_pages.dart' show isPdf;
import 'local_pdfs.dart';
import 'pdf_compressor.dart';
import 'pdf_reader.dart';

@LazySingleton(as: PdfCompressRepository)
class LocalPdfCompress implements PdfCompressRepository {
  LocalPdfCompress(this._files, this._history, this._paths);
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
  Future<PdfCompressFile?> pick() async {
    final ({String name, String? path})? picked;
    try {
      picked = await choose();
    } catch (error) {
      throw _failure(error, PdfCompressFailure.read);
    }
    if (picked == null) return null;
    final path = picked.path;
    if (path == null) throw PdfCompressFailure.read;
    try {
      final file = File(path);
      if (await file.length() > pdfCompressFileBytes) {
        throw PdfCompressFailure.tooBig;
      }
      // Picker names can be missing or wrong, so the content decides.
      if (!await isPdf(file)) throw PdfCompressFailure.unsupported;
      final content = await Isolate.run(() => analyzePdf(path));
      return PdfCompressFile(path: path, name: picked.name, content: content);
    } catch (error) {
      await _files.discardPicked(path);
      throw _failure(error, PdfCompressFailure.read);
    }
  }

  @override
  Future<void> discard(PdfCompressFile file) => _files.discardPicked(file.path);

  @override
  Future<({SavedPdf pdf, int pages})> compress(
    PdfCompressFile file,
    PdfCompressLevel level, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  }) async {
    // Saving the copy is the last tenth.
    const work = .9;
    try {
      return await _files.withWorkspace((scratch) async {
        final document = File(p.join(scratch.path, 'compressed.pdf'));
        final pages = await _run(
          file.path,
          document.path,
          level,
          cancelled: cancelled,
          progress: (fraction) => progress(fraction * work),
        );
        if (cancelled()) throw PdfCompressFailure.cancelled;
        final bytes = await document.length();
        if (bytes >= file.bytes) throw PdfCompressFailure.notSmaller;
        // A generic filename keeps the file's name out of history.
        final name = 'toolix-${DateTime.now().microsecondsSinceEpoch}.pdf';
        final saved = await _files.save(
          operation: pdfCompressOperation,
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
      throw _failure(error, PdfCompressFailure.compress);
    }
  }

  @override
  Future<List<SavedPdf>> recent() =>
      recentPdfs(_history, _paths, pdfCompressOperation);

  @override
  Future<void> share(SavedPdf pdf, ShareOrigin origin) => sharePdf(pdf, origin);

  static PdfCompressFailure _failure(
    Object error,
    PdfCompressFailure fallback,
  ) {
    if (error is PdfCompressFailure) return error;
    if (error is PdfStructureError) {
      return switch (error) {
        PdfStructureError.encrypted => PdfCompressFailure.locked,
        PdfStructureError.damaged => PdfCompressFailure.unsupported,
        PdfStructureError.empty => PdfCompressFailure.empty,
      };
    }
    if (error is OutOfMemoryError) return PdfCompressFailure.tooLarge;
    if (error is FormatException) return PdfCompressFailure.unsupported;
    return switch (AppFailure.from(error)) {
      AppFailure.cancelled => PdfCompressFailure.cancelled,
      AppFailure.busy => PdfCompressFailure.busy,
      AppFailure.storageFull => PdfCompressFailure.storageFull,
      AppFailure.unsupported => PdfCompressFailure.unsupported,
      AppFailure.unreadable => fallback,
    };
  }
}

/// How often a running compression looks for a cancel, since one large
/// picture can take a while between progress reports.
const _cancelCheck = Duration(milliseconds: 100);

/// Runs [compressPdf] in another isolate. Cancelling kills it. Completes
/// only after the isolate has exited, so the workspace can be removed.
Future<int> _run(
  String source,
  String output,
  PdfCompressLevel level, {
  required bool Function() cancelled,
  required void Function(double fraction) progress,
}) async {
  final port = ReceivePort();
  final Isolate isolate;
  try {
    isolate = await Isolate.spawn(
      _compress,
      (port.sendPort, source, output, level),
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
        case final PdfCompressFailure error:
          failure = error;
        case final PdfStructureError error:
          failure = error;
        case null:
          port.close();
        default:
          // Uncaught errors arrive as two strings.
          failure ??= PdfCompressFailure.compress;
      }
    }
  } finally {
    timer.cancel();
  }
  if (killed || cancelled()) throw PdfCompressFailure.cancelled;
  if (failure != null) throw failure;
  if (pages == null) throw PdfCompressFailure.compress;
  return pages;
}

void _compress((SendPort, String, String, PdfCompressLevel) job) {
  final (port, source, output, level) = job;
  try {
    port.send((pages: compressPdf(source, output, level, port.send)));
  } on PdfStructureError catch (error) {
    port.send(error);
  } on OutOfMemoryError {
    port.send(PdfCompressFailure.tooLarge);
  } catch (error) {
    port.send(
      AppFailure.from(error) == AppFailure.storageFull
          ? PdfCompressFailure.storageFull
          : PdfCompressFailure.compress,
    );
  }
}
