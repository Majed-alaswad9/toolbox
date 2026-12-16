import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:path/path.dart' as p;

import '../domain/photo.dart';
import '../domain/watermark.dart';
import '../watermark_layout.dart';

typedef Stamp = ({String path, PixelRect bounds, int opacity});

/// Scale both axes equally and align within the inset image, in physical pixels.
PixelRect stampBounds(PixelSize output, Watermark mark, double aspect) {
  final width = output.width * (1 - 2 * markInset);
  final height = output.height * (1 - 2 * markInset);
  final w = min(width, height * aspect) * mark.size / 100;
  final h = w / aspect;
  return PixelRect(
    (output.width * markInset + (width - w) * mark.position.x).round().clamp(
      0,
      output.width - 1,
    ),
    (output.height * markInset + (height - h) * mark.position.y).round().clamp(
      0,
      output.height - 1,
    ),
    max(1, w.round()),
    max(1, h.round()),
  );
}

/// Only the small overlay is rasterized in Flutter. The source stays native.
Future<Stamp> prepareStamp(
  Watermark mark,
  PixelSize output,
  Directory scratch,
) async {
  if (!mark.ready) throw PhotoFailure.unsupported;
  final file = File(p.join(scratch.path, 'watermark'));
  late final PixelRect bounds;
  if (mark.useLogo) {
    final logo = mark.logo!;
    bounds = stampBounds(output, mark, logo.aspect);
    await file.writeAsBytes(logo.bytes);
  } else {
    final text = TextPainter(
      text: markSpan(mark),
      textDirection: markDirection(mark.text),
      maxLines: 1,
    );
    try {
      text.layout();
      final width = text.width + markPadding * 2;
      final height = text.height + markPadding * 2;
      bounds = stampBounds(output, mark, width / height);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)
        ..scale(bounds.width / width, bounds.height / height);
      text.paint(canvas, const Offset(markPadding, markPadding));
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(bounds.width, bounds.height);
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          if (data == null) throw PhotoFailure.process;
          await file.writeAsBytes(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          );
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      text.dispose();
    }
  }
  return (path: file.path, bounds: bounds, opacity: mark.opacity);
}
