import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../videos/presentation/time_text.dart';
import '../domain/audio_trim.dart';

/// The part of the file on screen.
typedef _Span = ({Duration from, Duration to});

/// The waveform with a handle at each end of the chosen part. Time runs from
/// left to right in every language, as in other players.
///
/// The zoom and the drag in progress stay here. The chosen part does not.
class WaveformEditor extends StatefulWidget {
  const WaveformEditor({
    super.key,
    required this.trim,
    required this.playhead,
    required this.onChanged,
  });
  final AudioTrim trim;
  final Duration? playhead;

  /// Null while the part can't be changed.
  final ValueChanged<AudioTrim>? onChanged;

  @override
  State<WaveformEditor> createState() => _WaveformEditorState();
}

class _WaveformEditorState extends State<WaveformEditor> {
  static const _zoom = 4;
  static const _closest = Duration(seconds: 10);

  /// How far from a handle a touch still takes it.
  static const _reach = AppSpacing.xxl;

  late final _view = ValueNotifier<_Span>((from: Duration.zero, to: _duration));

  /// The end that was moved last. Zooming keeps it in the middle.
  bool _atEnd = false;

  /// What the current drag moves, with the time under the finger at its start.
  ({bool? end, Duration origin, double x})? _drag;

  Duration get _duration => widget.trim.source.duration;

  @override
  void didUpdateWidget(WaveformEditor old) {
    super.didUpdateWidget(old);
    final (now, before) = (widget.trim, old.trim);
    if (now.end != before.end) _atEnd = true;
    if (now.start != before.start) _atEnd = false;
    if (now == before || _drag != null) return;
    // A handle moved with the buttons stays in sight.
    final time = _atEnd ? now.end : now.start;
    final view = _view.value;
    if (time < view.from || time > view.to) _show(view.to - view.from, time);
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  /// Shows [span] around [middle], kept inside the file.
  void _show(Duration span, Duration middle) {
    final width = span > _duration ? _duration : span;
    var from = middle - width ~/ 2;
    if (from + width > _duration) from = _duration - width;
    if (from < Duration.zero) from = Duration.zero;
    _view.value = (from: from, to: from + width);
  }

  void _zoomTo(Duration span) =>
      _show(span, _atEnd ? widget.trim.end : widget.trim.start);

  void _down(double x, double width) {
    final view = _view.value;
    double at(Duration time) =>
        (time - view.from).inMicroseconds *
        width /
        (view.to - view.from).inMicroseconds;
    final (start, end) = (at(widget.trim.start), at(widget.trim.end));
    final (toStart, toEnd) = ((x - start).abs(), (x - end).abs());
    // Outside the part, the nearer handle is also the only one that can come.
    final takesEnd = toEnd < toStart || (toEnd == toStart && x >= end);
    final near = (takesEnd ? toEnd : toStart) <= _reach;
    _drag = (
      end: near ? takesEnd : null,
      origin: near
          ? (takesEnd ? widget.trim.end : widget.trim.start)
          : view.from,
      x: x,
    );
  }

  void _move(double x, double width) {
    final drag = _drag;
    if (drag == null) return;
    final view = _view.value;
    final moved = (view.to - view.from) * ((x - drag.x) / width);
    switch (drag.end) {
      case null:
        // Pulling the waveform right shows what comes before.
        final span = view.to - view.from;
        _show(span, drag.origin - moved + span ~/ 2);
      case true:
        widget.onChanged?.call(widget.trim.endingAt(drag.origin + moved));
      case false:
        widget.onChanged?.call(widget.trim.startingAt(drag.origin + moved));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final trim = widget.trim;
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: LayoutBuilder(
            builder: (context, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragDown: widget.onChanged == null
                  ? null
                  : (details) => _down(details.localPosition.dx, box.maxWidth),
              onHorizontalDragUpdate: widget.onChanged == null
                  ? null
                  : (details) => _move(details.localPosition.dx, box.maxWidth),
              onHorizontalDragEnd: (_) => _drag = null,
              onHorizontalDragCancel: () => _drag = null,
              // The buttons below move the part without sight or dragging.
              child: ExcludeSemantics(
                child: ValueListenableBuilder(
                  valueListenable: _view,
                  builder: (context, view, _) => Column(
                    spacing: AppSpacing.xs,
                    children: [
                      SizedBox(
                        height: AppSpacing.waveform,
                        width: double.infinity,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: _WavePainter(
                              waveform: trim.source.waveform,
                              view: view,
                              start: trim.start,
                              end: trim.end,
                              kept: context.palette.accent,
                              left: colors.outlineVariant,
                              handle: colors.primary,
                              grip: colors.onPrimary,
                            ),
                            foregroundPainter: _PlayheadPainter(
                              view: view,
                              time: widget.playhead,
                              color: colors.error,
                            ),
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          AppText(clock(view.from), role: TextRole.hint),
                          AppText(clock(view.to), role: TextRole.hint),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_duration > _closest)
          ValueListenableBuilder(
            valueListenable: _view,
            builder: (context, view, _) {
              final span = view.to - view.from;
              final closer = span ~/ _zoom;
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: AppSpacing.sm,
                children: [
                  AppIconButton(
                    Icons.zoom_out_rounded,
                    tooltip: s.audioZoomOut,
                    onPressed: span < _duration
                        ? () => _zoomTo(span * _zoom)
                        : null,
                  ),
                  AppIconButton(
                    Icons.zoom_in_rounded,
                    tooltip: s.audioZoomIn,
                    onPressed: span > _closest
                        ? () => _zoomTo(closer < _closest ? _closest : closer)
                        : null,
                  ),
                ],
              );
            },
          ),
      ],
    );
  }
}

double _x(Duration time, _Span view, double width) =>
    (time - view.from).inMicroseconds *
    width /
    (view.to - view.from).inMicroseconds;

class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.waveform,
    required this.view,
    required this.start,
    required this.end,
    required this.kept,
    required this.left,
    required this.handle,
    required this.grip,
  });
  final Waveform waveform;
  final _Span view;
  final Duration start;
  final Duration end;
  final Color kept;
  final Color left;
  final Color handle;
  final Color grip;

  static const _bar = 3.0, _pitch = 5.0, _line = 2.0;

  List<Object> get _looks => [
    waveform,
    view,
    start,
    end,
    kept,
    left,
    handle,
    grip,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final count = (size.width / _pitch).floor();
    if (count < 1) return;
    final (from, to) = (_x(start, view, size.width), _x(end, view, size.width));
    final middle = size.height / 2;
    final paint = Paint()
      ..strokeWidth = _bar
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(
      Rect.fromLTRB(from, 0, to, size.height),
      Paint()..color = kept.withValues(alpha: .1),
    );
    for (final (i, level) in waveform.bars(view.from, view.to, count).indexed) {
      final x = (i + .5) * size.width / count;
      final reach = level * (middle - _bar) + .5;
      canvas.drawLine(
        Offset(x, middle - reach),
        Offset(x, middle + reach),
        paint..color = x >= from && x <= to ? kept : left,
      );
    }
    canvas.restore();
    for (final x in [from, to]) {
      // A handle at the very end of the view still shows.
      if (x < -_line || x > size.width + _line) continue;
      final at = x.clamp(_line / 2, size.width - _line / 2);
      final knob = Offset(
        x.clamp(AppSpacing.sm, size.width - AppSpacing.sm),
        middle,
      );
      canvas.drawLine(
        Offset(at, 0),
        Offset(at, size.height),
        Paint()
          ..color = handle
          ..strokeWidth = _line,
      );
      canvas.drawRRect(
        AppRadius.control.toRRect(
          Rect.fromCenter(
            center: knob,
            width: AppSpacing.lg,
            height: AppSpacing.xxl,
          ),
        ),
        Paint()..color = handle,
      );
      canvas.drawLine(
        knob.translate(0, -AppSpacing.xs),
        knob.translate(0, AppSpacing.xs),
        Paint()
          ..color = grip
          ..strokeWidth = _line
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => !listEquals(_looks, old._looks);
}

class _PlayheadPainter extends CustomPainter {
  _PlayheadPainter({
    required this.view,
    required this.time,
    required this.color,
  });
  final _Span view;
  final Duration? time;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final time = this.time;
    if (time == null || time < view.from || time > view.to) return;
    final x = _x(time, view, size.width);
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()
        ..color = color
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_PlayheadPainter old) =>
      time != old.time || view != old.view || color != old.color;
}
