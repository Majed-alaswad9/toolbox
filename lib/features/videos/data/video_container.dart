import 'dart:convert';
import 'dart:io';

import '../domain/video.dart';

/// Picker names can be misleading. Read a bounded header, never the payload.
Future<VideoFormat?> videoContainer(File file) async {
  final stream = await file.open();
  try {
    return _container(await stream.read(4096));
  } finally {
    await stream.close();
  }
}

/// The container of a file of unknown kind that starts with [bytes], or null
/// for sound and pictures, which share MP4's structure.
VideoFormat? videoFormat(List<int> bytes) {
  if (bytes.length >= 12 && latin1.decode(bytes.sublist(4, 8)) == 'ftyp') {
    final brand = latin1.decode(bytes.sublist(8, 12)).toLowerCase();
    const others = ['m4a', 'm4b', 'm4p', 'hei', 'hev', 'mif1', 'msf1', 'avi'];
    if (brand == 'crx ' || others.any(brand.startsWith)) return null;
  }
  return _container(bytes);
}

VideoFormat? _container(List<int> bytes) {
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
}
