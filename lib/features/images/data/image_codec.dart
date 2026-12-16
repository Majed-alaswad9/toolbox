import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';

import '../domain/photo.dart';
import 'watermark_renderer.dart';

typedef SourceInfo = ({PixelSize size, PhotoFormat format});

/// Runs codecs and fixed-size model inference on the native background queue.
@lazySingleton
class ImageCodec {
  static const _channel = MethodChannel('com.ma.toolix/images');

  Future<bool>? _heic;

  Future<bool> canWriteHeic(String probe) => _heic ??= _probeHeic(probe);

  Future<bool> _probeHeic(String path) async {
    try {
      return await _channel.invokeMethod<bool>('canWriteHeic', {
            'target': path,
          }) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  /// Writes a bounded preview and describes the source.
  Future<SourceInfo> preview({
    required String source,
    required String target,
    required int edge,
  }) => _guard(() async {
    final info = await _channel.invokeMapMethod<String, Object?>('preview', {
      'source': source,
      'target': target,
      'edge': edge,
    });
    if (info case {
      'width': final int width && > 0,
      'height': final int height && > 0,
      'mimeType': final String mimeType,
    }) {
      return (
        size: PixelSize(width, height),
        format: switch (mimeType) {
          'image/png' => PhotoFormat.png,
          'image/jpeg' => PhotoFormat.jpeg,
          'image/heic' || 'image/heif' => PhotoFormat.heif,
          _ => throw PhotoFailure.unsupported,
        },
      );
    }
    throw PhotoFailure.read;
  });

  Future<Float32List> segment(Float32List input) => _guard(() async {
    final mask = await _channel.invokeMethod<Float32List>('segment', {
      'input': input,
    });
    if (mask == null) throw PhotoFailure.process;
    return mask;
  });

  /// Fails when the pre-rotation size exceeds [crop], the source or 4,096 px, or when
  /// [target] exists. [crop] is in displayed pixels.
  Future<void> encode({
    required String source,
    required String target,
    required PixelSize size,
    required PhotoFormat format,
    required int quality,
    PixelRect? crop,
    PhotoRotation? rotation,
    Stamp? stamp,
  }) {
    // The decoders scale before rotating. Swapping axes undoes an odd turn.
    final decoded = rotation?.apply(size) ?? size;
    return _guard(
      () => _channel.invokeMethod<void>('encode', {
        'source': source,
        'target': target,
        if (stamp != null) ...{
          'stamp': stamp.path,
          'stampLeft': stamp.bounds.left,
          'stampTop': stamp.bounds.top,
          'stampWidth': stamp.bounds.width,
          'stampHeight': stamp.bounds.height,
          'stampOpacity': stamp.opacity,
        },
        'width': decoded.width,
        'height': decoded.height,
        if (rotation != null) ...{
          'quarterTurns': rotation.quarterTurns,
          'radians': rotation.radians,
          'zoom': rotation.zoom(size),
          'flipX': rotation.flipX,
          'flipY': rotation.flipY,
        },
        'format': format.extension,
        'quality': quality,
        if (crop != null) ...{
          'cropLeft': crop.left,
          'cropTop': crop.top,
          'cropWidth': crop.width,
          'cropHeight': crop.height,
        },
      }),
    );
  }

  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PlatformException catch (error) {
      throw switch (error.code) {
        'unsupported' => PhotoFailure.unsupported,
        'tooLarge' => PhotoFailure.tooLarge,
        'ENOSPC' => PhotoFailure.storageFull,
        _ => PhotoFailure.process,
      };
    }
  }
}
