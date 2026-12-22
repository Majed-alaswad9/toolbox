import 'dart:math';
import 'dart:typed_data';

import '../domain/image_text.dart';
import 'text_boxes.dart';
import 'text_order.dart';

enum TextModel {
  detector('ppocrv5_det'),
  arabic('ppocrv5_arabic'),
  latin('ppocrv5_latin');

  const TextModel(this.file);
  final String file;
}

typedef Tensor = ({Float32List values, List<int> shape});
typedef RunModel = Future<Tensor> Function(TextModel model, Tensor input);
typedef _Line = ({String text, double confidence});

/// [at] is its horizontal position in the model's input.
typedef _Letter = ({String text, int at, double confidence});

/// [space] is false inside a word.
typedef _Cut = ({int at, bool space});

/// The narrowest gap between two words, at the height lines are read at.
const _wordGap = 9;

/// The recognizers give one answer for every eight pixels.
const _step = 8;

bool _isArabic(String letter) => letter.runes.any(isArabicLetter);

/// What a model saw, spelled from left to right. [gaps] are the positions of
/// likely spaces.
class _Reading {
  _Reading(this.letters, this.gaps);
  final List<_Letter> letters;
  final List<int> gaps;

  late final String text = letters.map((l) => l.text).join().trim();
  late final double confidence = text.isEmpty
      ? 0
      : letters.fold(0.0, (sum, l) => sum + l.confidence) / letters.length;

  _Reading between(int from, int to) => _Reading([
    for (final letter in letters)
      if (letter.at >= from && letter.at < to && letter.text != ' ') letter,
  ], const []);

  /// Safe to keep as read in the middle of an Arabic line.
  bool get isPlainArabic =>
      confidence >= .8 &&
      letters.any((l) => _isArabic(l.text)) &&
      !letters.any((l) => l.text.runes.any(isLatinLetter));
}

/// One line drawn for the recognizers, [width] pixels wide before padding.
class _Input {
  _Input(this.pixels, this.width, this.tensor);
  final Float32List pixels;
  final int width;
  final Tensor tensor;

  /// Columns with ink in them. Paper is even, letters are not. The first
  /// plane is enough to tell.
  late final List<bool> _ink = List.generate(width, (column) {
    var low = double.infinity, high = double.negativeInfinity;
    for (var at = column; at < pixels.length ~/ 3; at += width) {
      low = min(low, pixels[at]);
      high = max(high, pixels[at]);
    }
    return high - low > .3;
  });

  /// Runs of empty columns, from left to right.
  late final List<({int from, int to})> _blanks = () {
    final blanks = <({int from, int to})>[];
    var start = -1;
    for (var column = 0; column <= width; column++) {
      final blank = column < width && !_ink[column];
      if (blank && start < 0) start = column;
      if (!blank && start >= 0) {
        blanks.add((from: start, to: column));
        start = -1;
      }
    }
    return blanks;
  }();

  bool hasInk(int from, int to) =>
      _ink.getRange(max(0, from), min(width, to)).any((ink) => ink);

  /// Where to split [line]: at its spaces, and on both sides of ink that no
  /// letter accounts for.
  List<_Cut> cuts(_Reading line) {
    final cuts = <int, bool>{};
    for (final gap in line.gaps) {
      // The widest blank nearby, so a cut never runs through a letter.
      final near = _blanks.where(
        (b) => b.to > gap - _step * 3 / 2 && b.from < gap + _step * 3 / 2,
      );
      final blank = near.isEmpty
          ? (from: gap, to: gap)
          : near.reduce((a, b) => b.to - b.from > a.to - a.from ? b : a);
      cuts[(blank.from + blank.to) ~/ 2] = true;
    }
    final places = [
      -_step,
      for (final letter in line.letters)
        if (letter.text != ' ') letter.at,
      width + _step,
    ];
    for (var i = 0; i + 1 < places.length; i++) {
      final from = places[i], to = places[i + 1];
      if (to - from < _step * 7 / 2) continue;
      final inside = _blanks.where((b) => b.from > from && b.to < to);
      if (inside.isEmpty) continue;
      for (final blank in {inside.first, inside.last}) {
        final middle = (blank.from + blank.to) ~/ 2;
        if (cuts.keys.any((cut) => cut >= blank.from && cut <= blank.to)) {
          continue;
        }
        cuts[middle] = blank.to - blank.from >= _wordGap;
      }
    }
    return [
      for (final at in cuts.keys.toList()..sort())
        if (at > 0 && at < width) (at: at, space: cuts[at]!),
    ];
  }
}

/// The PP-OCRv5 pipeline: find lines, straighten each one, read it, then put
/// them in order. [run] performs the inference.
class TextReader {
  TextReader(this.run, {required this.arabic, required this.latin});
  final RunModel run;

  /// What each model's outputs stand for, after the blank.
  final List<String> arabic;
  final List<String> latin;

  static const _detectorEdge = 1280, _detectorSmall = 640;
  static const _lineHeight = 48, _lineWidth = 320, _longest = 3200;

  /// How likely a space must be to look for a gap between words there.
  static const _spaceLikely = .25;

  /// PaddleOCR drops lines the model is less sure of than this.
  static const _confident = .5;

  /// Below this, another alphabet or direction may fit a line better.
  static const _certain = .85;

  Future<String> read(
    Uint8List rgba,
    int width,
    int height,
    void Function(double fraction) progress,
  ) async {
    final page = _Pixels(rgba, width, height);
    final boxes = await _find(page);
    if (boxes.isEmpty) return '';
    const found = .2;
    progress(found);
    final turns = await _turns(page, boxes);
    final lines = <(TextBox, _Line)>[];
    for (final (i, box) in boxes.indexed) {
      final upright = box.turned(turns);
      final line = await _recognize(page, upright);
      if (line.text.isNotEmpty && line.confidence >= _confident) {
        lines.add((upright, line));
      }
      progress(found + (1 - found) * (i + 1) / boxes.length);
    }
    return layOut(_straighten(lines));
  }

  Future<List<TextBox>> _find(_Pixels page) async {
    final longest = max(page.width, page.height);
    final scale = longest < _detectorSmall
        ? min(2.0, _detectorSmall / longest)
        : min(1.0, _detectorEdge / longest);
    // The network halves its input five times.
    int edge(int size) => max(32, (size * scale / 32).round() * 32);
    final width = edge(page.width), height = edge(page.height);
    final input = page.sample(
      TextBox(
        Point(page.width / 2, page.height / 2),
        Point(page.width / 2, 0),
        Point(0, page.height / 2),
      ),
      width,
      height,
      // ImageNet statistics in the blue, green, red order it was trained with.
      mean: const [.485, .456, .406],
      deviation: const [.229, .224, .225],
    );
    final map = await run(TextModel.detector, (
      values: input,
      shape: [1, 3, height, width],
    ));
    if (map.values.length != width * height) throw const FormatException();
    final x = page.width / width, y = page.height / height;
    Point<double> grow(Point<double> p) => Point(p.x * x, p.y * y);
    return [
      for (final box in findBoxes(map.values, width, height))
        TextBox(grow(box.center), grow(box.right), grow(box.down)),
    ];
  }

  /// How far the page has to turn clockwise to be upright, judged by its
  /// longest lines. Photos of a page often have the wrong orientation.
  Future<int> _turns(_Pixels page, List<TextBox> boxes) async {
    final tall = boxes.where((box) => box.height > box.width * 1.5).length;
    final sideways = tall * 2 > boxes.length;
    final sample = ([
      ...boxes,
    ]..sort((a, b) => _length(b).compareTo(_length(a)))).take(3);
    final options = sideways ? [1, 3] : [0, 2];
    var best = options.first, highest = -1.0;
    for (final turns in options) {
      var sum = 0.0;
      for (final box in sample) {
        sum += await _confidence(page, box.turned(turns));
      }
      if (sum > highest) (best, highest) = (turns, sum);
      if (sum >= _certain * sample.length) break;
    }
    return best;
  }

  static double _length(TextBox box) => max(box.width, box.height);

  Future<double> _confidence(_Pixels page, TextBox box) async {
    final tensor = _input(page, box).tensor;
    final first = await _run(TextModel.arabic, tensor);
    if (first.confidence >= _certain) return first.confidence;
    final second = await _run(TextModel.latin, tensor);
    return max(first.confidence, second.confidence);
  }

  Future<_Line> _recognize(_Pixels page, TextBox box) async {
    final input = _input(page, box);
    final first = await _run(TextModel.arabic, input.tensor);
    final arabic = first.letters.any((l) => _isArabic(l.text));
    if (!arabic || first.confidence < _certain) {
      // Both models know Latin letters, but one was trained on them.
      final second = await _run(TextModel.latin, input.tensor);
      if (!arabic) {
        final best = second.confidence >= first.confidence ? second : first;
        return (text: best.text, confidence: best.confidence);
      }
      if (second.confidence >= .9 &&
          second.confidence > first.confidence &&
          second.letters.length >= first.letters.length) {
        return (text: second.text, confidence: second.confidence);
      }
    }
    return _readWords(page, box, input, first);
  }

  /// The Arabic model skips numbers and Latin words inside an Arabic line.
  /// Whatever it left out or was unsure of is read again on its own.
  Future<_Line> _readWords(
    _Pixels page,
    TextBox box,
    _Input input,
    _Reading line,
  ) async {
    final cuts = [
      (at: 0, space: false),
      ...input.cuts(line),
      (at: input.width, space: false),
    ];
    // Splitting a number that was only partly read would make it harder to
    // read, so cuts inside words need a clear neighbour.
    for (var i = cuts.length - 2; i > 0; i--) {
      if (cuts[i].space) continue;
      final (from, at, to) = (cuts[i - 1].at, cuts[i].at, cuts[i + 1].at);
      if (!line.between(from, at).isPlainArabic &&
          !line.between(at, to).isPlainArabic) {
        cuts.removeAt(i);
      }
    }
    final text = StringBuffer();
    var sum = 0.0, count = 0;
    for (var i = 0; i + 1 < cuts.length; i++) {
      if (cuts[i].space && text.isNotEmpty) text.write(' ');
      final from = cuts[i].at, to = cuts[i + 1].at;
      if (!input.hasInk(from, to)) continue;
      var word = line.between(from, to);
      if (cuts.length > 2 && !word.isPlainArabic) {
        final part = _input(
          page,
          box.part(from / input.width, to / input.width),
        ).tensor;
        final arabic = await _run(TextModel.arabic, part);
        final latin = await _run(TextModel.latin, part);
        final best = _better(arabic, latin);
        if (best.confidence >= word.confidence) word = best;
      }
      if (word.confidence < _confident) continue;
      text.write(word.text);
      for (final letter in word.letters) {
        sum += letter.confidence;
        count++;
      }
    }
    return (
      text: logicalOrder(text.toString()),
      confidence: count == 0 ? 0.0 : sum / count,
    );
  }

  /// Chooses between two readings of one word from an Arabic line.
  static _Reading _better(_Reading arabic, _Reading latin) {
    // To the Latin model a short Arabic word is just an odd digit.
    if (arabic.confidence >= .6 &&
        arabic.letters.every((l) => _isArabic(l.text))) {
      return arabic;
    }
    // Both know Latin letters, but one was trained on them.
    if (latin.confidence >= .8 &&
        arabic.letters.any((l) => l.text.runes.any(isLatinLetter))) {
      return latin;
    }
    return latin.confidence > arabic.confidence ? latin : arabic;
  }

  _Input _input(_Pixels page, TextBox box) {
    final width =
        ((_lineHeight * box.width / box.height / _step).ceil() * _step).clamp(
          _step,
          _longest,
        );
    final padded = max(_lineWidth, width);
    final pixels = page.sample(box, width, _lineHeight);
    final values = Float32List(3 * _lineHeight * padded);
    for (var row = 0; row < 3 * _lineHeight; row++) {
      values.setRange(row * padded, row * padded + width, pixels, row * width);
    }
    return _Input(pixels, width, (
      values: values,
      shape: [1, 3, _lineHeight, padded],
    ));
  }

  /// Keeps the likeliest character of each step, without repeats and blanks.
  Future<_Reading> _run(TextModel model, Tensor input) async {
    final output = await run(model, input);
    final characters = model == TextModel.arabic ? arabic : latin;
    final [_, steps, classes] = output.shape;
    // A blank before the list and a space after it.
    if (classes != characters.length + 2) throw const FormatException();
    final letters = <_Letter>[];
    final gaps = <int>[];
    var previous = 0, gapStart = -1;
    for (var step = 0; step <= steps; step++) {
      final from = step * classes;
      final gap =
          step < steps && output.values[from + classes - 1] > _spaceLikely;
      if (gap && gapStart < 0) gapStart = step;
      if (!gap && gapStart >= 0) {
        // The middle of the run, in pixels.
        gaps.add((gapStart + step) * _step ~/ 2);
        gapStart = -1;
      }
      if (step == steps) break;
      var best = 0;
      for (var i = 1; i < classes; i++) {
        if (output.values[from + i] > output.values[from + best]) best = i;
      }
      if (best != 0 && best != previous) {
        letters.add((
          text: best == classes - 1 ? ' ' : characters[best - 1],
          at: step * _step + _step ~/ 2,
          confidence: output.values[from + best],
        ));
      }
      previous = best;
    }
    return _Reading(letters, gaps);
  }

  /// Measures lines along the page's own slant, so that a tilted photo keeps
  /// its rows.
  static List<PlacedText> _straighten(List<(TextBox, _Line)> lines) {
    final angles = [
      for (final (box, _) in lines)
        if (box.width > box.height * 2) atan2(box.right.y, box.right.x),
    ];
    // Average as vectors, because angles jump at half a turn.
    final middle = angles.isEmpty && lines.isNotEmpty
        ? atan2(lines.first.$1.right.y, lines.first.$1.right.x)
        : atan2(
            angles.fold(0, (sum, angle) => sum + sin(angle)),
            angles.fold(0, (sum, angle) => sum + cos(angle)),
          );
    final x = cos(middle), y = sin(middle);
    return [
      for (final (box, line) in lines)
        (
          text: line.text,
          x: box.center.x * x + box.center.y * y,
          y: box.center.y * x - box.center.x * y,
          width: box.width,
          height: box.height,
        ),
    ];
  }
}

/// Opaque RGBA pixels.
class _Pixels {
  const _Pixels(this.rgba, this.width, this.height);
  final Uint8List rgba;
  final int width;
  final int height;

  /// Draws [box] at [columns] × [rows] as normalized blue, green and red
  /// planes. Shrinking averages every source pixel it covers.
  Float32List sample(
    TextBox box,
    int columns,
    int rows, {
    List<double> mean = const [.5, .5, .5],
    List<double> deviation = const [.5, .5, .5],
  }) {
    final plane = columns * rows;
    final output = Float32List(plane * 3);
    final origin = box.center - box.right - box.down;
    final across = max(1, (box.width / columns).round());
    final along = max(1, (box.height / rows).round());
    final dx = box.right * (2 / columns), dy = box.down * (2 / rows);
    final parts = across * along;
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        var red = 0.0, green = 0.0, blue = 0.0;
        for (var j = 0; j < along; j++) {
          final v = row + (j + .5) / along;
          for (var i = 0; i < across; i++) {
            final u = column + (i + .5) / across;
            // Bilinear between the four nearest pixel centers.
            final x = (origin.x + dx.x * u + dy.x * v - .5).clamp(
              0.0,
              width - 1.0,
            );
            final y = (origin.y + dx.y * u + dy.y * v - .5).clamp(
              0.0,
              height - 1.0,
            );
            final left = x.toInt(), top = y.toInt();
            final fx = x - left, fy = y - top;
            final a = (top * width + left) * 4;
            final b = left + 1 < width ? a + 4 : a;
            final below = top + 1 < height ? width * 4 : 0;
            final wa = (1 - fx) * (1 - fy), wb = fx * (1 - fy);
            final wc = (1 - fx) * fy, wd = fx * fy;
            final c = a + below, d = b + below;
            red += rgba[a] * wa + rgba[b] * wb + rgba[c] * wc + rgba[d] * wd;
            green +=
                rgba[a + 1] * wa +
                rgba[b + 1] * wb +
                rgba[c + 1] * wc +
                rgba[d + 1] * wd;
            blue +=
                rgba[a + 2] * wa +
                rgba[b + 2] * wb +
                rgba[c + 2] * wc +
                rgba[d + 2] * wd;
          }
        }
        final at = row * columns + column;
        output[at] = (blue / parts / 255 - mean[0]) / deviation[0];
        output[plane + at] = (green / parts / 255 - mean[1]) / deviation[1];
        output[plane * 2 + at] = (red / parts / 255 - mean[2]) / deviation[2];
      }
    }
    return output;
  }
}
