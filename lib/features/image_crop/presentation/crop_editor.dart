import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../images/domain/photo.dart';
import '../../images/presentation/photo_tool_cubit.dart';
import '../domain/crop.dart';
import 'crop_cubit.dart';

/// The photo with a frame that is moved from inside and resized from its
/// corners, and from its edges when the shape is free.
class CropEditor extends StatefulWidget {
  const CropEditor({super.key, required this.source, required this.enabled});
  final Photo source;
  final bool enabled;

  @override
  State<CropEditor> createState() => _CropEditorState();
}

/// Holds only the drag in progress. The frame itself lives in [CropCubit].
class _CropEditorState extends State<CropEditor> {
  final _area = GlobalKey();
  CropHandle? _handle;
  Rect _start = Rect.zero;
  Offset _origin = Offset.zero;

  RenderBox? get _box => _area.currentContext?.findRenderObject() as RenderBox?;

  /// Display pixels per source pixel, read from the laid out photo.
  double get _scale {
    final box = _box;
    return box == null || !box.hasSize
        ? 1
        : box.size.width / widget.source.size.width;
  }

  bool _claims(Offset position) {
    final box = _box;
    return box != null && _grab(box.globalToLocal(position)) != null;
  }

  CropHandle? _grab(Offset local) {
    if (!widget.enabled) return null;
    final settings = context.read<CropCubit>().state.settings;
    final free = settings.aspect.ratioFor(widget.source.size) == null;
    return grabbedHandle(local, _scaled(settings.frame, _scale), edges: free);
  }

  void _begin(DragStartDetails details) {
    _handle = _grab(details.localPosition);
    _start = context.read<CropCubit>().state.settings.frame;
    _origin = details.localPosition;
  }

  void _update(DragUpdateDetails details) {
    final handle = _handle;
    if (handle == null) return;
    context.read<CropCubit>().drag(
      handle,
      _start,
      (details.localPosition - _origin) / _scale,
    );
  }

  void _end() => _handle = null;

  @override
  Widget build(BuildContext context) {
    final size = widget.source.size;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Fit the photo's shape within the width and a bounded height.
        final height = MediaQuery.sizeOf(context).height * .55;
        final ratio = size.width / size.height;
        final width = constraints.maxWidth / ratio > height
            ? height * ratio
            : constraints.maxWidth;
        return Center(
          child: SizedBox(
            width: width,
            height: width / ratio,
            child: Semantics(
              label: context.l10n.cropEditorLabel,
              child: RawGestureDetector(
                key: _area,
                gestures: {
                  _FrameDrag: GestureRecognizerFactoryWithHandlers<_FrameDrag>(
                    () => _FrameDrag(_claims),
                    (drag) => drag
                      ..onStart = _begin
                      ..onUpdate = _update
                      ..onEnd = ((_) => _end())
                      ..onCancel = _end,
                  ),
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(
                      widget.source.preview,
                      fit: BoxFit.fill,
                      gaplessPlayback: true,
                      semanticLabel: context.l10n.photoPreview,
                    ),
                    BlocSelector<
                      CropCubit,
                      PhotoToolState<CropSettings>,
                      CropSettings
                    >(
                      selector: (state) => state.settings,
                      builder: (context, settings) => CustomPaint(
                        painter: _FramePainter(
                          frame: _scaled(settings.frame, width / size.width),
                          edges: settings.aspect.ratioFor(size) == null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

Rect _scaled(Rect frame, double scale) => Rect.fromLTRB(
  frame.left * scale,
  frame.top * scale,
  frame.right * scale,
  frame.bottom * scale,
);

/// Touch targets around the frame, in display pixels.
const _reach = 24.0;

/// The handle under [point], preferring corners, then edges, then the inside.
CropHandle? grabbedHandle(Offset point, Rect frame, {required bool edges}) {
  bool near(double a, double b) => (a - b).abs() <= _reach;
  final left = near(point.dx, frame.left);
  final right = near(point.dx, frame.right) && !left;
  final top = near(point.dy, frame.top);
  final bottom = near(point.dy, frame.bottom) && !top;
  final across =
      point.dx > frame.left - _reach && point.dx < frame.right + _reach;
  final down =
      point.dy > frame.top - _reach && point.dy < frame.bottom + _reach;
  if (top && left) return CropHandle.topLeft;
  if (top && right) return CropHandle.topRight;
  if (bottom && right) return CropHandle.bottomRight;
  if (bottom && left) return CropHandle.bottomLeft;
  if (edges) {
    if (top && across) return CropHandle.top;
    if (bottom && across) return CropHandle.bottom;
    if (left && down) return CropHandle.left;
    if (right && down) return CropHandle.right;
  }
  return frame.contains(point) ? CropHandle.move : null;
}

/// Claims a touch on the frame at once, before the page can scroll. Touches
/// elsewhere are left to the page.
class _FrameDrag extends PanGestureRecognizer {
  _FrameDrag(this._claims) {
    dragStartBehavior = DragStartBehavior.down;
  }
  final bool Function(Offset position) _claims;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      _claims(event.position) && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _FramePainter extends CustomPainter {
  const _FramePainter({required this.frame, required this.edges});
  final Rect frame;
  final bool edges;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRect(frame),
      Paint()..color = AppEditorColors.shade,
    );
    final line = Paint()
      ..color = AppEditorColors.guide
      ..strokeWidth = 1;
    for (final third in [1 / 3, 2 / 3]) {
      final x = frame.left + frame.width * third;
      final y = frame.top + frame.height * third;
      canvas
        ..drawLine(Offset(x, frame.top), Offset(x, frame.bottom), line)
        ..drawLine(Offset(frame.left, y), Offset(frame.right, y), line);
    }
    canvas.drawRect(
      frame,
      Paint()
        ..color = AppEditorColors.frame
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final handle = Paint()
      ..color = AppEditorColors.frame
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const arm = 18.0;
    for (final (corner, x, y) in [
      (frame.topLeft, 1.0, 1.0),
      (frame.topRight, -1.0, 1.0),
      (frame.bottomRight, -1.0, -1.0),
      (frame.bottomLeft, 1.0, -1.0),
    ]) {
      canvas
        ..drawLine(corner, corner.translate(arm * x, 0), handle)
        ..drawLine(corner, corner.translate(0, arm * y), handle);
    }
    if (!edges) return;
    for (final (middle, horizontal) in [
      (frame.topCenter, true),
      (frame.bottomCenter, true),
      (frame.centerLeft, false),
      (frame.centerRight, false),
    ]) {
      final half = horizontal
          ? const Offset(arm / 2, 0)
          : const Offset(0, arm / 2);
      canvas.drawLine(middle - half, middle + half, handle);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      frame != old.frame || edges != old.edges;
}
