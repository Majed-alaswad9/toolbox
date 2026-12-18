import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

import '../../../core/services/errors.dart';
import '../../../core/services/local_files.dart';
import '../../images/domain/photo.dart';
import '../domain/pdf_pages.dart';
import 'pdf_renderer.dart';
import 'pdf_writer.dart';

@LazySingleton(as: PdfPagesRepository)
class LocalPdfPages implements PdfPagesRepository {
  LocalPdfPages(this._files, this._renderer);
  final LocalFiles _files;
  final PdfPageRenderer _renderer;

  /// The system picker; replaced in tests.
  Future<({String name, String? path})?> Function() choose = () async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    return picked == null ? null : (name: picked.name, path: picked.path);
  };

  @override
  Future<PdfFile?> pick() async {
    final ({String name, String? path})? picked;
    try {
      picked = await choose();
    } catch (error) {
      throw _failure(error, PdfPagesFailure.read);
    }
    if (picked == null) return null;
    final path = picked.path;
    if (path == null) throw PdfPagesFailure.read;
    try {
      // Picker names can be missing or wrong, so the content decides.
      if (!await isPdf(File(path))) throw PdfPagesFailure.unsupported;
      final pages = await _renderer.open(path);
      if (pages.isEmpty) throw PdfPagesFailure.empty;
      return PdfFile(
        path: path,
        name: picked.name,
        bytes: await File(path).length(),
        pages: List.unmodifiable(pages),
      );
    } catch (error) {
      await _renderer.close(path);
      await _files.discardPicked(path);
      throw _failure(error, PdfPagesFailure.read);
    }
  }

  @override
  Future<void> discard(PdfFile file) async {
    await _renderer.close(file.path);
    await _files.discardPicked(file.path);
  }

  @override
  Future<Uint8List> thumbnail(PdfFile file, int page) async {
    final size = thumbnailPixels(file.pages[page]);
    try {
      final bytes = await _renderer.render(
        source: file.path,
        page: page,
        width: size.width,
        height: size.height,
        format: PdfImageFormat.png,
      );
      if (bytes == null || bytes.isEmpty) throw PdfPagesFailure.render;
      return bytes;
    } catch (error) {
      throw _failure(error, PdfPagesFailure.render);
    }
  }

  @override
  Future<void> render(
    PdfFile file,
    List<int> pages,
    PdfPagesOptions options, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function(SavedPhoto copy) saved,
  }) async {
    if (pages.isEmpty || pages.length > pdfPageLimit) {
      throw PdfPagesFailure.unsupported;
    }
    final extension = options.format.photo.extension;
    try {
      await _files.withWorkspace((scratch) async {
        for (final (index, page) in pages.indexed) {
          if (cancelled()) throw PdfPagesFailure.cancelled;
          final size = options.pixels(file.pages[page]);
          final image = File(p.join(scratch.path, 'page-$page.$extension'));
          await _renderer.render(
            source: file.path,
            page: page,
            width: size.width,
            height: size.height,
            format: options.format,
            target: image.path,
          );
          if (cancelled()) throw PdfPagesFailure.cancelled;
          // The image must open at exactly the requested size.
          final written = switch (options.format) {
            PdfImageFormat.jpeg => switch (await readJpegInfo(image)) {
              (:final width, :final height, components: _) => (
                width: width,
                height: height,
              ),
            },
            PdfImageFormat.png => await readPngSize(image),
          };
          if (written.width != size.width || written.height != size.height) {
            throw PdfPagesFailure.render;
          }
          final bytes = await image.length();
          // A generic name keeps the PDF's name out of history and shares.
          final name =
              'toolix-${DateTime.now().microsecondsSinceEpoch}'
              '-page-${page + 1}.$extension';
          final copy = await _files.save(
            operation: pdfPagesOperation,
            name: name,
            chunks: image.openRead(),
            isCancelled: cancelled,
          );
          await image.delete();
          saved((name: name, path: copy.path, bytes: bytes));
          progress((index + 1) / pages.length);
        }
      });
    } catch (error) {
      throw _failure(error, PdfPagesFailure.render);
    }
  }

  static PdfPagesFailure _failure(Object error, PdfPagesFailure fallback) {
    if (error is PdfPagesFailure) return error;
    if (error is OutOfMemoryError) return PdfPagesFailure.tooLarge;
    if (error is FormatException) return PdfPagesFailure.render;
    return switch (AppFailure.from(error)) {
      AppFailure.cancelled => PdfPagesFailure.cancelled,
      AppFailure.busy => PdfPagesFailure.busy,
      AppFailure.storageFull => PdfPagesFailure.storageFull,
      AppFailure.unsupported => PdfPagesFailure.unsupported,
      AppFailure.unreadable => fallback,
    };
  }
}

/// PDF files start with `%PDF-`, after at most some leading bytes.
Future<bool> isPdf(File file) async {
  final input = await file.open();
  try {
    final head = await input.read(1024);
    return String.fromCharCodes(head).contains('%PDF-');
  } finally {
    await input.close();
  }
}

/// Reads a PNG's size from its header chunk.
Future<({int width, int height})> readPngSize(File file) async {
  final input = await file.open();
  try {
    final head = await input.read(24);
    const signature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
    if (head.length < 24 ||
        !Iterable<int>.generate(8).every((i) => head[i] == signature[i]) ||
        String.fromCharCodes(head.sublist(12, 16)) != 'IHDR') {
      throw const FormatException('Not a PNG');
    }
    final data = ByteData.sublistView(head);
    return (width: data.getUint32(16), height: data.getUint32(20));
  } finally {
    await input.close();
  }
}
