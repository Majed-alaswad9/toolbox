import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';

import '../domain/pdf.dart';
import '../domain/pdf_pages.dart';

/// Draws PDF pages with the system's PDF engine on a native background queue:
/// PdfRenderer on Android and Core Graphics on iOS.
@lazySingleton
class PdfPageRenderer {
  static const _channel = MethodChannel('com.ma.toolix/pdf');

  /// Each page's displayed size in points.
  Future<List<PdfSize>> open(String source) => _guard(() async {
    final reply = await _channel.invokeMapMethod<String, Object?>('open', {
      'source': source,
    });
    if (reply case {'sizes': final Float64List sizes}
        when sizes.length.isEven) {
      return [
        for (var i = 0; i < sizes.length; i += 2)
          if (sizes[i] > 0 && sizes[i + 1] > 0)
            (width: sizes[i], height: sizes[i + 1])
          else
            throw PdfPagesFailure.unsupported,
      ];
    }
    throw PdfPagesFailure.unsupported;
  });

  /// Writes [target] when given, or returns the encoded image.
  Future<Uint8List?> render({
    required String source,
    required int page,
    required int width,
    required int height,
    required PdfImageFormat format,
    String? target,
  }) => _guard(
    () => _channel.invokeMethod<Uint8List>('render', {
      'source': source,
      'page': page,
      'width': width,
      'height': height,
      'format': format == PdfImageFormat.png ? 'png' : 'jpg',
      'quality': PdfImageFormat.quality,
      'target': ?target,
    }),
  );

  /// Lets the native side release the document.
  Future<void> close(String source) async {
    try {
      await _channel.invokeMethod<void>('close', {'source': source});
    } on PlatformException {
      // Nothing to release.
    }
  }

  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PlatformException catch (error) {
      throw switch (error.code) {
        'locked' => PdfPagesFailure.locked,
        'unsupported' => PdfPagesFailure.unsupported,
        'tooLarge' => PdfPagesFailure.tooLarge,
        'ENOSPC' => PdfPagesFailure.storageFull,
        _ => PdfPagesFailure.render,
      };
    }
  }
}
