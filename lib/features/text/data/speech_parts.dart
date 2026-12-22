import 'dart:math';
import 'dart:typed_data';

/// Recognition works at this rate, on one channel.
const speechRate = 16000;

/// Samples in one step of [SpeechLevels].
const levelStep = speechRate ~/ 50;

/// A piece of the sound that holds speech, in samples. [paragraph] is true
/// after a long pause.
typedef SpeechPart = ({int start, int end, bool paragraph});

/// The loudness of every 20 ms, in decibels below full scale.
final class SpeechLevels {
  final _levels = <double>[];
  var _sum = 0.0, _count = 0;

  void add(Int16List samples) {
    for (final sample in samples) {
      _sum += sample * sample;
      if (++_count == levelStep) _flush();
    }
  }

  Float64List finish() {
    if (_count > 0) _flush();
    return Float64List.fromList(_levels);
  }

  void _flush() {
    final power = _sum / _count / (32768 * 32768);
    _levels.add(power < 1e-10 ? -100 : 10 * log(power) / ln10);
    _sum = 0;
    _count = 0;
  }
}

/// The longest piece the model hears at once. Its makers use the same.
const _longest = 15 * 50;

/// A cut is looked for once a piece is this long.
const _enough = 6 * 50;

/// Pauses that end a piece, and that start a new paragraph.
const _pause = 20, _longPause = 100;

/// Sound kept around speech, so that soft first and last letters stay.
const _margin = 15;

/// Nobody says a word in less.
const _shortest = 5;

/// Finds speech in [levels] and cuts it into pieces at pauses, or at the
/// quietest moment when nobody pauses. [samples] is the length of the sound.
List<SpeechPart> speechParts(Float64List levels, int samples) {
  if (levels.isEmpty) return const [];
  final thresholds = [
    for (var at = 0; at < levels.length; at += _block)
      _threshold(
        Float64List.sublistView(
          levels,
          max(0, at - _around),
          min(levels.length, at + _block + _around),
        ),
      ),
  ];

  // Runs of loud steps, where short gaps between syllables don't count.
  final runs = <(int, int)>[];
  for (var i = 0; i < levels.length; i++) {
    if (levels[i] < thresholds[i ~/ _block]) continue;
    if (runs.isNotEmpty && i - runs.last.$2 < _pause) {
      runs.last = (runs.last.$1, i + 1);
    } else {
      runs.add((i, i + 1));
    }
  }
  // A click is not speech.
  runs.removeWhere((run) => run.$2 - run.$1 < _shortest);

  // Short runs that follow each other are heard together, because words are
  // easier to tell apart in a sentence.
  final joined = <(int, int)>[];
  for (final run in runs) {
    if (joined.isNotEmpty) {
      final (start, end) = joined.last;
      if (run.$1 - end < _longPause &&
          end - start < _enough &&
          run.$2 - start <= _longest) {
        joined.last = (start, run.$2);
        continue;
      }
    }
    joined.add(run);
  }

  final parts = <SpeechPart>[];
  for (final (i, (first, last)) in joined.indexed) {
    final before = i == 0 ? 0 : joined[i - 1].$2;
    final after = i + 1 == joined.length ? levels.length : joined[i + 1].$1;
    // Neighbours share the silence between them.
    final lead = min(_margin, i == 0 ? first : (first - before) ~/ 2);
    final trail = min(
      _margin,
      i + 1 == joined.length ? after - last : (after - last) ~/ 2,
    );
    var start = first - lead;
    var paragraph = i > 0 && first - before >= _longPause;
    // Pieces cut inside speech don't overlap, or a word is heard twice.
    while (last - start > _longest) {
      final cut = _quietest(levels, start + _enough, start + _longest);
      parts.add((
        start: start * levelStep,
        end: cut * levelStep,
        paragraph: paragraph,
      ));
      start = cut;
      paragraph = false;
    }
    parts.add((
      start: start * levelStep,
      end: min(samples, (last + trail) * levelStep),
      paragraph: paragraph,
    ));
  }
  return parts;
}

/// Loudness is judged for this many steps at a time, together with this many
/// around them, because one speaker can sit much farther away than another.
const _block = 2 * 50, _around = 4 * 50;

/// Between the noise of the room and the voice. Infinite without a voice.
double _threshold(Float64List levels) {
  final sorted = Float64List.fromList(levels)..sort();
  double at(double share) => sorted[((sorted.length - 1) * share).round()];
  final floor = at(.1), voice = at(.95);
  // Syllables rise and fall. Silence and steady noise do not.
  if (voice < -75 || voice - floor < 6) return double.infinity;
  // Speech without pauses has no quiet moments to measure the room with.
  return min(max(floor + 8, voice - 35), voice - 12);
}

int _quietest(Float64List levels, int from, int to) {
  // The middle of the quietest tenth of a second.
  var best = from, lowest = double.infinity;
  for (var i = from; i + 5 <= to; i++) {
    var sum = 0.0;
    for (var k = i; k < i + 5; k++) {
      sum += levels[k];
    }
    if (sum < lowest) {
      lowest = sum;
      best = i + 2;
    }
  }
  return best;
}
