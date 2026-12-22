import 'dart:math';
import 'dart:typed_data';

/// A rectangle around one line of text. [right] and [down] run from its
/// center to the middle of those edges.
final class TextBox {
  const TextBox(this.center, this.right, this.down);
  final Point<double> center;
  final Point<double> right;
  final Point<double> down;

  double get width => right.magnitude * 2;
  double get height => down.magnitude * 2;

  /// The part between two fractions of the width.
  TextBox part(double from, double to) =>
      TextBox(center + right * (from + to - 1), right * (to - from), down);

  /// The same box with its reading direction turned clockwise.
  TextBox turned(int quarterTurns) => switch (quarterTurns % 4) {
    1 => TextBox(center, down, right * -1.0),
    2 => TextBox(center, right * -1.0, down * -1.0),
    3 => TextBox(center, down * -1.0, right),
    _ => this,
  };
}

const _pixelThreshold = .3;
const _boxThreshold = .6;
const _boxLimit = 1000;
const _smallest = 3.0;

/// The detector marks a thin core of each line. This much grows it back.
const _growth = 1.5;

/// Finds lines in the detector's probability [map], in the map's pixels,
/// lying within 45° of horizontal or standing upright.
List<TextBox> findBoxes(Float32List map, int width, int height) {
  final seen = Uint8List(map.length);
  final stack = <int>[];
  final boxes = <TextBox>[];
  for (var start = 0; start < map.length; start++) {
    if (seen[start] != 0 || map[start] <= _pixelThreshold) continue;
    // The leftmost and rightmost pixel of each row are enough for the hull.
    final edges = <int, (int, int)>{};
    seen[start] = 1;
    stack.add(start);
    while (stack.isNotEmpty) {
      final at = stack.removeLast();
      final x = at % width, y = at ~/ width;
      final (low, high) = edges[y] ?? (x, x);
      edges[y] = (min(low, x), max(high, x));
      for (var ny = max(0, y - 1); ny <= min(height - 1, y + 1); ny++) {
        for (var nx = max(0, x - 1); nx <= min(width - 1, x + 1); nx++) {
          final next = ny * width + nx;
          if (seen[next] == 0 && map[next] > _pixelThreshold) {
            seen[next] = 1;
            stack.add(next);
          }
        }
      }
    }
    final box = _tightest([
      for (final MapEntry(key: y, value: (low, high)) in edges.entries) ...[
        Point(low.toDouble(), y.toDouble()),
        if (high != low) Point(high.toDouble(), y.toDouble()),
      ],
    ]);
    if (box == null || min(box.width, box.height) < _smallest) continue;
    if (_score(map, width, height, box) < _boxThreshold) continue;
    final grown =
        box.width * box.height * _growth / (2 * (box.width + box.height));
    boxes.add(
      TextBox(
        // Pixel centers are half a pixel in.
        box.center + const Point(.5, .5),
        box.right * (1 + grown / box.right.magnitude),
        box.down * (1 + grown / box.down.magnitude),
      ),
    );
    if (boxes.length == _boxLimit) break;
  }
  return boxes;
}

/// The smallest rectangle around [points], at any angle.
TextBox? _tightest(List<Point<double>> points) {
  final hull = _hull(points);
  if (hull.length < 3) return null;
  var smallest = double.infinity;
  TextBox? best;
  for (var i = 0; i < hull.length; i++) {
    final edge = hull[(i + 1) % hull.length] - hull[i];
    final u = edge * (1 / edge.magnitude), v = Point(-u.y, u.x);
    var (left, right) = (double.infinity, double.negativeInfinity);
    var (top, bottom) = (left, right);
    for (final point in hull) {
      final x = _dot(point, u), y = _dot(point, v);
      left = min(left, x);
      right = max(right, x);
      top = min(top, y);
      bottom = max(bottom, y);
    }
    final area = (right - left) * (bottom - top);
    if (area >= smallest || right == left || bottom == top) continue;
    smallest = area;
    var across = u * ((right - left) / 2), along = v * ((bottom - top) / 2);
    // Read the axis nearer to horizontal from left to right.
    if (u.x.abs() < v.x.abs()) (across, along) = (along, across);
    if (across.x < 0) across = across * -1.0;
    if (along.y < 0) along = along * -1.0;
    best = TextBox(
      u * ((left + right) / 2) + v * ((top + bottom) / 2),
      across,
      along,
    );
  }
  return best;
}

double _dot(Point<double> a, Point<double> b) => a.x * b.x + a.y * b.y;

List<Point<double>> _hull(List<Point<double>> points) {
  final sorted = [...points]
    ..sort((a, b) => a.x == b.x ? a.y.compareTo(b.y) : a.x.compareTo(b.x));
  List<Point<double>> half(Iterable<Point<double>> points) {
    final chain = <Point<double>>[];
    for (final point in points) {
      while (chain.length > 1) {
        final a = chain.last - chain[chain.length - 2];
        final b = point - chain.last;
        if (a.x * b.y - a.y * b.x > 0) break;
        chain.removeLast();
      }
      chain.add(point);
    }
    return chain..removeLast();
  }

  return sorted.length < 3
      ? sorted
      : [...half(sorted), ...half(sorted.reversed)];
}

/// The mean probability inside [box].
double _score(Float32List map, int width, int height, TextBox box) {
  final reach = Point(
    box.right.x.abs() + box.down.x.abs(),
    box.right.y.abs() + box.down.y.abs(),
  );
  final across = _dot(box.right, box.right), along = _dot(box.down, box.down);
  final top = max(0, (box.center.y - reach.y).floor());
  final bottom = min(height - 1, (box.center.y + reach.y).ceil());
  final left = max(0, (box.center.x - reach.x).floor());
  final right = min(width - 1, (box.center.x + reach.x).ceil());
  var sum = 0.0, count = 0;
  for (var y = top; y <= bottom; y++) {
    for (var x = left; x <= right; x++) {
      final offset = Point(x - box.center.x, y - box.center.y);
      if (_dot(offset, box.right).abs() > across ||
          _dot(offset, box.down).abs() > along) {
        continue;
      }
      sum += map[y * width + x];
      count++;
    }
  }
  return count == 0 ? 0 : sum / count;
}
