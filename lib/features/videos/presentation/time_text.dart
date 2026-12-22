/// Minutes, seconds and tenths, such as 1:05.3. Hours only when needed.
String clock(Duration time) {
  final tenths = time.inMilliseconds ~/ 100;
  final seconds = tenths ~/ 10 % 60;
  final minutes = tenths ~/ 600 % 60;
  final hours = tenths ~/ 36000;
  String two(int n) => n.toString().padLeft(2, '0');
  final rest = '${two(seconds)}.${tenths % 10}';
  return hours > 0 ? '$hours:${two(minutes)}:$rest' : '$minutes:$rest';
}

/// Without the tenths, for a time that keeps running.
String wholeClock(Duration time) => clock(time).split('.').first;
