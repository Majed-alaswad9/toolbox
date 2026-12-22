import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';

/// Marks on the dial in Mbps, evenly spaced so slow and fast connections
/// both move the arc visibly.
const gaugeMarks = [0, 1, 5, 10, 25, 50, 100, 250, 500, 1000];

/// Where [bitsPerSecond] falls on the dial, from 0 to 1.
double gaugeFraction(double bitsPerSecond) {
  final mbps = bitsPerSecond / 1e6;
  if (mbps.isNaN || mbps <= 0) return 0;
  for (var i = 1; i < gaugeMarks.length; i++) {
    if (mbps <= gaugeMarks[i]) {
      final low = gaugeMarks[i - 1];
      final part = (mbps - low) / (gaugeMarks[i] - low);
      return (i - 1 + part) / (gaugeMarks.length - 1);
    }
  }
  return 1;
}

/// A speedometer dial with [child] in its middle. The arc eases toward
/// [rate], or jumps when the system asks for reduced motion.
class SpeedGauge extends StatelessWidget {
  const SpeedGauge({
    super.key,
    required this.rate,
    required this.color,
    required this.child,
  });
  final double rate;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final still = MediaQuery.disableAnimationsOf(context);
    final marks = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: colors.onSurfaceVariant);
    // Dial numbers stay legible without crowding each other.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = min(constraints.maxWidth, AppSpacing.gauge);
        final size = Size(side, side * _DialPainter.height);
        return Center(
          child: SizedBox.fromSize(
            size: size,
            child: Stack(
              // The tip's glow may reach past the dial's edge.
              clipBehavior: Clip.none,
              children: [
                ExcludeSemantics(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: gaugeFraction(rate)),
                    duration: still ? Duration.zero : AppDurations.gauge,
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => CustomPaint(
                      size: size,
                      painter: _DialPainter(
                        value: value,
                        color: color,
                        track: colors.outlineVariant,
                        tip: colors.surface,
                        marks: marks,
                        scaler: scaler,
                      ),
                    ),
                  ),
                ),
                // A square around the dial's center, which sits above the
                // middle of the cropped box.
                Positioned(
                  left: 0,
                  top: 0,
                  width: side,
                  height: side,
                  child: Center(child: child),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.value,
    required this.color,
    required this.track,
    required this.tip,
    required this.marks,
    required this.scaler,
  });
  final double value;
  final Color color;
  final Color track;
  final Color tip;
  final TextStyle? marks;
  final TextScaler scaler;

  /// The dial opens at the bottom, where the reading's label sits.
  static const _start = 150 * pi / 180;
  static const _sweep = 240 * pi / 180;

  /// Height for a width of 1. The open bottom is cropped below the arc's
  /// ends and their glow.
  static const height = .8;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .055;
    final center = Offset(size.width / 2, size.width / 2);
    final radius = size.width / 2 - stroke;
    final rect = Rect.fromCircle(center: center, radius: radius);
    Offset at(double angle, double distance) =>
        center + Offset(cos(angle), sin(angle)) * distance;

    canvas.drawArc(
      rect,
      _start,
      _sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = track,
    );

    final ticks = Paint()
      ..color = track
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < gaugeMarks.length; i++) {
      final angle = _start + _sweep * i / (gaugeMarks.length - 1);
      canvas.drawLine(
        at(angle, radius - stroke * 1.1),
        at(angle, radius - stroke * 1.6),
        ticks,
      );
      final label = TextPainter(
        text: TextSpan(text: '${gaugeMarks[i]}', style: marks),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      label.paint(
        canvas,
        at(angle, radius - stroke * 2.4) -
            Offset(label.width / 2, label.height / 2),
      );
      label.dispose();
    }

    if (value <= 0) return;
    // Starts a little before the arc, so the round cap is faded too.
    const lead = .2;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        colors: [color.withValues(alpha: .25), color],
        stops: const [0, (_sweep + lead) / (2 * pi)],
        transform: const GradientRotation(_start - lead),
      ).createShader(rect);
    final end = _start + _sweep * value;
    canvas.drawArc(rect, _start, _sweep * value, false, arc);

    final point = at(end, radius);
    canvas
      ..drawCircle(
        point,
        stroke,
        Paint()
          ..color = color.withValues(alpha: .4)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, stroke * .6),
      )
      ..drawCircle(point, stroke * .3, Paint()..color = tip);
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.value != value ||
      old.color != color ||
      old.track != track ||
      old.tip != tip ||
      old.marks != marks ||
      old.scaler != scaler;
}

/// A round start button whose halo breathes a few times, then rests.
class SpeedStartButton extends StatefulWidget {
  const SpeedStartButton({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.onPressed,
  });
  final String label;
  final String semanticLabel;
  final VoidCallback onPressed;

  @override
  State<SpeedStartButton> createState() => _SpeedStartButtonState();
}

/// Owns only the halo's animation.
class _SpeedStartButtonState extends State<SpeedStartButton>
    with SingleTickerProviderStateMixin {
  late final _halo = AnimationController(
    vsync: this,
    duration: AppDurations.breathe,
  );
  late final _scale = Tween(
    begin: 1.0,
    end: 1.1,
  ).animate(CurvedAnimation(parent: _halo, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _halo
        ..stop()
        ..value = 0;
    } else if (!_halo.isAnimating && _halo.value == 0) {
      _halo.repeat(reverse: true, count: 6);
    }
  }

  @override
  void dispose() {
    _halo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // The brand color in both modes, as on the home header.
    final fill = dark ? colors.primaryContainer : colors.primary;
    final ink = dark ? colors.onPrimaryContainer : colors.onPrimary;
    return FractionallySizedBox(
      widthFactor: .4,
      heightFactor: .4,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ScaleTransition(
            scale: _scale,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppSpeedColors.download.withValues(alpha: .16),
                border: Border.all(
                  color: AppSpeedColors.download.withValues(alpha: .5),
                  width: 2,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Semantics(
              container: true,
              button: true,
              label: widget.semanticLabel,
              excludeSemantics: true,
              child: Material(
                color: fill,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: widget.onPressed,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.speed_rounded, color: ink),
                            AppText(
                              widget.label,
                              role: TextRole.title,
                              color: ink,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A live line of rates, filled underneath, scaled to its own peak. It
/// grows from the left across [slots] updates, like a time axis.
class SpeedTrace extends StatelessWidget {
  const SpeedTrace(
    this.rates, {
    super.key,
    required this.color,
    required this.slots,
  });
  final List<double> rates;
  final Color color;
  final int slots;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.infinite,
      painter: _TracePainter(rates, color, slots),
    ),
  );
}

class _TracePainter extends CustomPainter {
  _TracePainter(this.rates, this.color, this.slots);
  final List<double> rates;
  final Color color;
  final int slots;

  @override
  void paint(Canvas canvas, Size size) {
    if (rates.length < 2) return;
    final peak = rates.reduce(max);
    if (peak <= 0) return;
    final step = size.width / (max(slots, rates.length) - 1);
    final line = Path();
    for (var i = 0; i < rates.length; i++) {
      final point = Offset(
        i * step,
        size.height - rates[i] / peak * size.height * .9,
      );
      i == 0
          ? line.moveTo(point.dx, point.dy)
          : line.lineTo(point.dx, point.dy);
    }
    final area = Path.from(line)
      ..lineTo((rates.length - 1) * step, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas
      ..drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: .28), color.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      )
      ..drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(_TracePainter old) =>
      old.rates != rates || old.color != color || old.slots != slots;
}
