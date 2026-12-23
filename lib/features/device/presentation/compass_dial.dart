import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../domain/motion.dart';

/// A compass card that turns under a fixed mark at the top, with [child] in
/// its middle. It jumps when the system asks for reduced motion.
class CompassDial extends StatefulWidget {
  const CompassDial({
    super.key,
    required this.degrees,
    required this.points,
    required this.child,
  });
  final double degrees;

  /// The letters for north, east, south and west.
  final List<String> points;
  final Widget child;

  @override
  State<CompassDial> createState() => _CompassDialState();
}

/// Owns only the card's angle, which keeps counting past a full turn.
class _CompassDialState extends State<CompassDial> {
  late double _turn = widget.degrees;

  @override
  void didUpdateWidget(CompassDial old) {
    super.didUpdateWidget(old);
    _turn = nearestTurn(_turn, widget.degrees);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = min(constraints.maxWidth, AppSpacing.gauge);
        return Center(
          child: SizedBox.square(
            dimension: side,
            child: Stack(
              alignment: Alignment.center,
              children: [
                ExcludeSemantics(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: _turn),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : AppDurations.change,
                    builder: (context, turn, card) =>
                        Transform.rotate(angle: -turn * pi / 180, child: card),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.square(side),
                        painter: _CardPainter(
                          points: widget.points,
                          north: AppCategoryColors.device,
                          strong: colors.onSurface,
                          weak: colors.outline,
                          letters: Theme.of(context).textTheme.titleMedium,
                          scaler: MediaQuery.textScalerOf(context)
                              .clamp(maxScaleFactor: 1.3),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  child: SizedBox(
                    width: AppSpacing.xs,
                    height: side * _CardPainter.edge,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.onSurface,
                        borderRadius: AppRadius.control,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: side * .46,
                  child: FittedBox(fit: BoxFit.scaleDown, child: widget.child),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CardPainter extends CustomPainter {
  const _CardPainter({
    required this.points,
    required this.north,
    required this.strong,
    required this.weak,
    required this.letters,
    required this.scaler,
  });
  final List<String> points;
  final Color north;
  final Color strong;
  final Color weak;
  final TextStyle? letters;
  final TextScaler scaler;

  /// The space above the card for the fixed mark, for a side of 1.
  static const edge = .06;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width * (.5 - edge) - 4;
    canvas.translate(size.width / 2, size.height / 2);
    for (var degrees = 0; degrees < 360; degrees += 5) {
      final main = degrees % 90 == 0, middle = degrees % 45 == 0;
      canvas.drawLine(
        Offset(0, -radius),
        Offset(
          0,
          -radius *
              (main
                  ? .88
                  : middle
                  ? .9
                  : .94),
        ),
        Paint()
          ..color = degrees == 0
              ? north
              : middle
              ? strong
              : weak
          ..strokeWidth = main ? 4 : 2
          ..strokeCap = StrokeCap.round,
      );
      if (main) {
        final letter = TextPainter(
          text: TextSpan(
            text: points[degrees ~/ 90],
            style: letters?.copyWith(color: degrees == 0 ? north : strong),
          ),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout();
        letter.paint(
          canvas,
          Offset(-letter.width / 2, -radius * .75 - letter.height / 2),
        );
        letter.dispose();
      }
      canvas.rotate(5 * pi / 180);
    }
  }

  @override
  bool shouldRepaint(_CardPainter old) =>
      !listEquals(old.points, points) ||
      old.north != north ||
      old.strong != strong ||
      old.weak != weak ||
      old.letters != letters ||
      old.scaler != scaler;
}
