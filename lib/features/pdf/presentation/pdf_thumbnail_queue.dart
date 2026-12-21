import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/pdf_reorder.dart';
import 'pdf_to_images_cubit.dart' show PdfThumbnails;

/// Draws the thumbnails of an open PDF one at a time, newest request first,
/// because the newest is most likely on screen.
mixin PdfThumbnailQueue<S> on Cubit<S> {
  final _waiting = <int>[];
  bool _drawing = false;

  /// The page being drawn, which needs no second request.
  int? _current;

  /// The PDF the thumbnails belong to.
  PdfReorderFile? get thumbnailFile;
  PdfThumbnails get thumbnails;

  /// [state] with [thumbnails] in place of its own.
  S withThumbnails(PdfThumbnails thumbnails);
  Future<Uint8List> drawThumbnail(PdfReorderFile file, int page);

  /// Draws [page]'s thumbnail, counted from zero, unless it is drawn or
  /// waiting. Never emits before its first await, so a page may ask for it
  /// while building.
  void requestThumbnail(int page) {
    final file = thumbnailFile;
    final thumbnails = this.thumbnails;
    if (file == null ||
        page < 0 ||
        page >= file.pages.length ||
        thumbnails.images.containsKey(page) ||
        thumbnails.failed.contains(page) ||
        page == _current) {
      return;
    }
    _waiting
      ..remove(page)
      ..add(page);
    if (!_drawing) unawaited(_draw());
  }

  /// Forgets requests for the PDF that was open.
  void clearThumbnailRequests() => _waiting.clear();

  Future<void> _draw() async {
    _drawing = true;
    try {
      while (_waiting.isNotEmpty && !isClosed) {
        final page = _current = _waiting.removeLast();
        final file = thumbnailFile;
        if (file == null) break;
        Uint8List? image;
        try {
          image = await drawThumbnail(file, page);
        } catch (_) {
          image = null;
        }
        // A newer PDF replaced this one while drawing.
        if (isClosed || thumbnailFile != file) continue;
        final current = thumbnails;
        emit(
          withThumbnails(
            image == null
                ? PdfThumbnails(current.images, {...current.failed, page})
                : PdfThumbnails({
                    ...current.images,
                    page: image,
                  }, current.failed),
          ),
        );
      }
    } finally {
      _drawing = false;
      _current = null;
    }
  }
}
