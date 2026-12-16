import 'dart:math';
import 'dart:typed_data';

import '../domain/photo.dart';
import 'raster.dart';

const modelEdge = 320;
const _plane = modelEdge * modelEdge;

/// U²-Net expects planar RGB normalized to the image peak, then ImageNet.
Float32List modelInput(Uint8List rgba) {
  if (rgba.length != _plane * 4) throw PhotoFailure.process;
  var peak = 0;
  var varies = false;
  for (var i = 0; i < rgba.length; i += 4) {
    for (var c = 0; c < 3; c++) {
      final value = rgba[i + c];
      peak = max(peak, value);
      if (value != rgba[c]) varies = true;
    }
  }
  if (!varies) throw PhotoFailure.noSubject;
  final input = Float32List(_plane * 3);
  for (var i = 0; i < _plane; i++) {
    input[i] = (rgba[4 * i] / peak - .485) / .229;
    input[_plane + i] = (rgba[4 * i + 1] / peak - .456) / .224;
    input[_plane * 2 + i] = (rgba[4 * i + 2] / peak - .406) / .225;
  }
  return input;
}

/// Avoid amplifying a flat prediction into a seemingly successful cutout.
void normalizeMask(Float32List mask) {
  if (mask.length != _plane) throw PhotoFailure.process;
  var low = 1.0, high = 0.0;
  for (final value in mask) {
    if (!value.isFinite) throw PhotoFailure.process;
    low = min(value, low);
    high = max(value, high);
  }
  if (high < .5 || high - low < .25) throw PhotoFailure.noSubject;
  for (var i = 0; i < mask.length; i++) {
    mask[i] = (mask[i] - low) / (high - low);
  }
}

/// Bilinear sampling at pixel centers preserves soft edges. Never restore
/// opacity in a transparent source or retain RGB in fully removed pixels.
void applyMask(Raster raster, Float32List mask) {
  final width = raster.size.width;
  final height = raster.size.height;
  final pixels = raster.frames.single.rgba;
  var kept = false, removed = false;
  for (var y = 0; y < height; y++) {
    final sy = ((y + .5) * modelEdge / height - .5).clamp(0.0, modelEdge - 1.0);
    final top = sy.floor() * modelEdge;
    final bottom = min(top + modelEdge, _plane - modelEdge);
    final fy = sy - sy.floor();
    for (var x = 0; x < width; x++) {
      final sx = ((x + .5) * modelEdge / width - .5).clamp(
        0.0,
        modelEdge - 1.0,
      );
      final left = sx.floor(), right = min(left + 1, modelEdge - 1);
      final fx = sx - left;
      final a = mask[top + left] * (1 - fx) + mask[top + right] * fx;
      final b = mask[bottom + left] * (1 - fx) + mask[bottom + right] * fx;
      final value = a * (1 - fy) + b * fy;
      final offset = (y * width + x) * 4;
      final alpha = pixels[offset + 3];
      final factor = value < .02
          ? 0.0
          : value > .98
          ? 1.0
          : value;
      final result = (alpha * factor).round();
      if (result > 0) kept = true;
      if (result == 0) {
        if (alpha > 0) removed = true;
        pixels[offset] = pixels[offset + 1] = pixels[offset + 2] = 0;
      }
      pixels[offset + 3] = result;
    }
  }
  if (!kept || !removed) throw PhotoFailure.noSubject;
}

void saveCutout(Raster raster, Float32List mask, String path) {
  applyMask(raster, mask);
  writeRaster(raster, PhotoFormat.png, path);
}
