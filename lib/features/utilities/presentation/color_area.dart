import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';

/// Picks saturation from left to right and brightness from bottom to top, the
/// same way in both reading directions. Screen readers use the sliders.
class ColorArea extends StatelessWidget {
  const ColorArea({super.key, required this.color, required this.onChanged});
  final HSVColor color;
  final void Function(double saturation, double brightness) onChanged;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, AppSpacing.colorArea);
        void pick(Offset at) => onChanged(
          (at.dx / size.width).clamp(0, 1),
          (1 - at.dy / size.height).clamp(0, 1),
        );
        return GestureDetector(
          onTapDown: (details) => pick(details.localPosition),
          // Both axes, because a pan would lose vertical drags to the page.
          onVerticalDragUpdate: (details) => pick(details.localPosition),
          onHorizontalDragUpdate: (details) => pick(details.localPosition),
          child: RepaintBoundary(
            child: CustomPaint(size: size, painter: _AreaPainter(color)),
          ),
        );
      },
    ),
  );
}

class _AreaPainter extends CustomPainter {
  const _AreaPainter(this.color);
  final HSVColor color;

  static const _thumb = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    final shape = AppRadius.control.toRRect(area);
    HSVColor corner(double saturation, double value) =>
        HSVColor.fromAHSV(1, color.hue, saturation, value);
    final black = corner(0, 0).toColor();
    canvas
      ..drawRRect(
        shape,
        Paint()
          ..shader = LinearGradient(
            colors: [corner(0, 1).toColor(), corner(1, 1).toColor()],
          ).createShader(area),
      )
      ..drawRRect(
        shape,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [black.withValues(alpha: 0), black],
          ).createShader(area),
      );
    // Held inside, so the ring is whole at the edges.
    final at = Offset(
      (color.saturation * size.width).clamp(_thumb, size.width - _thumb),
      ((1 - color.value) * size.height).clamp(_thumb, size.height - _thumb),
    );
    canvas
      ..drawCircle(at, _thumb, Paint()..color = AppEditorColors.shade)
      ..drawCircle(at, _thumb - 1, Paint()..color = AppEditorColors.frame)
      ..drawCircle(at, _thumb - 3, Paint()..color = color.toColor());
  }

  @override
  bool shouldRepaint(_AreaPainter old) => old.color != color;
}
