import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../images/domain/photo.dart';
import '../../images/presentation/photo_tool_cubit.dart';
import 'rotate_cubit.dart';

class RotationEditor extends StatefulWidget {
  const RotationEditor({
    super.key,
    required this.source,
    required this.enabled,
  });
  final Photo source;
  final bool enabled;

  @override
  State<RotationEditor> createState() => _RotationEditorState();
}

class _RotationEditorState extends State<RotationEditor> {
  final _dragging = ValueNotifier(false);

  @override
  void dispose() {
    _dragging.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final photo = Image.memory(
      source.preview,
      fit: BoxFit.fill,
      semanticLabel: context.l10n.photoPreview,
      gaplessPlayback: true,
    );
    return Column(
      spacing: AppSpacing.sm,
      children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: Center(
            child:
                BlocSelector<
                  RotateCubit,
                  PhotoToolState<PhotoRotation>,
                  PhotoRotation
                >(
                  selector: (state) => state.settings,
                  builder: (context, angle) {
                    final size = angle.apply(
                      source.size.within(photoEdgeLimit),
                    );
                    return AspectRatio(
                      aspectRatio: size.width / size.height,
                      child: ClipRect(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Transform.flip(
                              flipX: angle.flipX,
                              flipY: angle.flipY,
                              child: Transform.rotate(
                                angle: angle.radians,
                                child: Transform.scale(
                                  scale: angle.zoom(size),
                                  child: RotatedBox(
                                    quarterTurns: angle.quarterTurns,
                                    child: photo,
                                  ),
                                ),
                              ),
                            ),
                            ValueListenableBuilder(
                              valueListenable: _dragging,
                              builder: (_, active, _) => active
                                  ? const CustomPaint(painter: _Grid())
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
          ),
        ),
        _Controls(enabled: widget.enabled, dragging: _dragging),
        _FlipControls(enabled: widget.enabled),
      ],
    );
  }
}

class _FlipControls extends StatelessWidget {
  const _FlipControls({required this.enabled});
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<RotateCubit>();
    final (horizontal, vertical) = context.select(
      (RotateCubit c) => (c.state.settings.flipX, c.state.settings.flipY),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        FilterChip(
          avatar: const Icon(Icons.flip_rounded, size: AppSpacing.iconSmall),
          label: Text(context.l10n.flipHorizontal),
          selected: horizontal,
          onSelected: enabled ? cubit.flipHorizontal : null,
        ),
        FilterChip(
          avatar: const RotatedBox(
            quarterTurns: 1,
            child: Icon(Icons.flip_rounded, size: AppSpacing.iconSmall),
          ),
          label: Text(context.l10n.flipVertical),
          selected: vertical,
          onSelected: enabled ? cubit.flipVertical : null,
        ),
      ],
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.enabled, required this.dragging});
  final bool enabled;
  final ValueNotifier<bool> dragging;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<RotateCubit>();
    final angle = context.select((RotateCubit c) => c.state.settings);
    final strings = context.l10n;
    final marker = Theme.of(context).brightness == Brightness.dark
        ? AppEditorColors.rotationMarker
        : AppEditorColors.rotationMarkerLight;
    return Column(
      children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: AppText(
            _degrees(angle.quarterTurns * 900 + angle.tenths),
            role: TextRole.title,
            heading: false,
            color: marker,
          ),
        ),
        Row(
          textDirection: TextDirection.ltr,
          children: [
            IconButton(
              tooltip: strings.resetRotation,
              onPressed: enabled && !angle.atDefault ? cubit.reset : null,
              icon: const Icon(Icons.restart_alt_rounded),
            ),
            Expanded(
              child: Semantics(
                slider: true,
                label: strings.rotationAngle,
                value: _degrees(angle.tenths),
                increasedValue: angle.tenths < 450
                    ? _degrees(angle.tenths + 1)
                    : null,
                decreasedValue: angle.tenths > -450
                    ? _degrees(angle.tenths - 1)
                    : null,
                onIncrease: enabled && angle.tenths < 450
                    ? () => cubit.adjust(angle.tenths + 1)
                    : null,
                onDecrease: enabled && angle.tenths > -450
                    ? () => cubit.adjust(angle.tenths - 1)
                    : null,
                child: RotationRuler(
                  enabled: enabled,
                  dragging: dragging,
                  marker: marker,
                  tenths: angle.tenths,
                ),
              ),
            ),
            IconButton(
              tooltip: strings.quarterTurn,
              onPressed: enabled ? cubit.turn : null,
              icon: const Icon(Icons.rotate_90_degrees_cw_rounded),
            ),
          ],
        ),
      ],
    );
  }

  String _degrees(int value) => '${(value / 10).toStringAsFixed(1)}°';
}

/// The ticks follow the finger. Accumulate subpixel motion until it rounds
/// to a tenth of a degree. Only the Cubit owns the selected angle.
class RotationRuler extends StatefulWidget {
  const RotationRuler({
    super.key,
    required this.enabled,
    required this.dragging,
    required this.marker,
    required this.tenths,
  });
  final bool enabled;
  final ValueNotifier<bool> dragging;
  final Color marker;
  final int tenths;

  @override
  State<RotationRuler> createState() => _RotationRulerState();
}

class _RotationRulerState extends State<RotationRuler> {
  double _position = 0;

  void _stop() => widget.dragging.value = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTapUp: !widget.enabled
        ? null
        : (details) {
            final step = details.localPosition.dx < context.size!.width / 2
                ? -1
                : 1;
            context.read<RotateCubit>().adjust(widget.tenths + step);
          },
    dragStartBehavior: DragStartBehavior.down,
    onHorizontalDragStart: !widget.enabled
        ? null
        : (_) {
            _position = widget.tenths.toDouble();
            widget.dragging.value = true;
          },
    onHorizontalDragUpdate: !widget.enabled
        ? null
        : (details) {
            _position = (_position - details.delta.dx).clamp(-450.0, 450.0);
            context.read<RotateCubit>().adjust(_position.round());
          },
    onHorizontalDragEnd: widget.enabled ? (_) => _stop() : null,
    onHorizontalDragCancel: widget.enabled ? _stop : null,
    child: RepaintBoundary(
      child: CustomPaint(
        size: const Size(double.infinity, AppSpacing.iconTile),
        painter: _Scale(widget.tenths, widget.marker, context.colors.onSurface),
      ),
    ),
  );
}

class _Scale extends CustomPainter {
  const _Scale(this.tenths, this.marker, this.ink);
  final int tenths;
  final Color marker;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var degree = -45; degree <= 45; degree++) {
      final dx = degree * 10 - tenths;
      final x = center.dx + dx;
      if (x < 1 || x > size.width - 1) continue;
      final major = degree % 5 == 0;
      final fade = 1 - (dx.abs() / center.dx).clamp(0, 1);
      paint.color = ink.withValues(alpha: (major ? .85 : .45) * fade);
      final half = major ? 10.0 : 7.0;
      canvas.drawLine(
        Offset(x, center.dy - half),
        Offset(x, center.dy + half),
        paint,
      );
    }
    paint
      ..color = marker
      ..strokeWidth = 3;
    canvas.drawLine(center.translate(0, -16), center.translate(0, 16), paint);
  }

  @override
  bool shouldRepaint(_Scale old) =>
      old.tenths != tenths || old.marker != marker || old.ink != ink;
}

class _Grid extends CustomPainter {
  const _Grid();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppEditorColors.guide
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      final x = size.width * i / 3, y = size.height * i / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_Grid old) => false;
}
