import 'dart:convert';
import 'dart:io';

import '../domain/video.dart';

/// Picker names can be misleading. Read a bounded header, never the payload.
Future<VideoFormat?> videoContainer(File file) async {
  final stream = await file.open();
  try {
    final bytes = await stream.read(4096);
    if (bytes.length < 12) return null;
    final header = latin1.decode(bytes);
    if (header.startsWith('ftyp', 4)) {
      final brand = header.substring(8, 12);
      if (brand == 'qt  ') return VideoFormat.mov;
      if (brand.startsWith('3gp') || brand.startsWith('3g2')) {
        return VideoFormat.threeGp;
      }
      if (brand.startsWith('M4V')) return VideoFormat.m4v;
      return VideoFormat.mp4;
    }
    if (header.startsWith('\x1a\x45\xdf\xa3')) {
      if (header.contains('\x42\x82\x84webm')) return VideoFormat.webm;
      if (header.contains('matroska')) return VideoFormat.mkv;
    }
    if (header.startsWith('RIFF') && header.startsWith('AVI ', 8)) {
      return VideoFormat.avi;
    }
    return null;
  } finally {
    await stream.close();
  }
}
