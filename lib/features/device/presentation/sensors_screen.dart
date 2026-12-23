import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../utilities/presentation/utility_views.dart' show FactRow;
import '../domain/motion.dart';
import 'detail_page.dart';
import 'live_cubit.dart';
import 'live_view.dart';

class SensorsScreen extends StatelessWidget {
  const SensorsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return LivePage(
      title: s.sensorInfo,
      note: s.sensorRules,
      children: [
        MotionCard<AccelerometerCubit>(
          icon: Icons.open_with_rounded,
          title: s.sensorAccelerometer,
          missing: s.sensorNoAccelerometer,
          unit: s.sensorAcceleration,
          digits: 1,
          full: 20,
        ),
        MotionCard<GyroscopeCubit>(
          icon: Icons.threesixty_rounded,
          title: s.sensorGyroscope,
          missing: s.sensorNoGyroscope,
          unit: s.sensorRotation,
          digits: 0,
          full: 360,
        ),
      ],
    );
  }
}

/// One motion sensor: its total, its three axes and what its maker says.
class MotionCard<C extends LiveCubit<MotionReading>> extends StatelessWidget {
  const MotionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.missing,
    required this.unit,
    required this.digits,
    required this.full,
  });
  final IconData icon;
  final String title;
  final String missing;

  /// Adds the unit to a number.
  final String Function(String value) unit;
  final int digits;

  /// The value that fills an axis's bar.
  final double full;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final numbers = NumberFormat.decimalPatternDigits(
      locale: s.localeName,
      decimalDigits: digits,
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Row(
            spacing: AppSpacing.md,
            children: [
              ExcludeSemantics(child: AppGlyph(icon)),
              Expanded(child: AppText(title, role: TextRole.title)),
            ],
          ),
          LiveView<C, MotionReading>(
            missing: missing,
            builder: (context, reading) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                AppText(
                  isolated(unit(numbers.format(reading.total))),
                  role: TextRole.headline,
                ),
                for (final (axis, value) in [
                  ('X', reading.x),
                  ('Y', reading.y),
                  ('Z', reading.z),
                ])
                  _Axis(
                    axis,
                    text: isolated(numbers.format(steady(value, digits))),
                    share: value / full,
                  ),
                if (reading.sensor.name case final name?)
                  FactRow(s.sensorName, [isolated(name)]),
                if (reading.sensor.maker case final maker?)
                  FactRow(s.sensorMaker, [isolated(maker)]),
                if (reading.sensor.range case final range?)
                  FactRow(s.sensorRange, [
                    isolated('±${unit(numbers.format(range))}'),
                  ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// [value] without the sign that a rounded zero would keep.
double steady(double value, int digits) {
  final rounded = double.parse(value.toStringAsFixed(digits));
  return rounded == 0 ? 0 : rounded;
}

/// An axis with a bar that grows from its middle: to the right for positive
/// values, in every language, as the axes are drawn.
class _Axis extends StatelessWidget {
  const _Axis(this.axis, {required this.text, required this.share});
  final String axis;
  final String text;
  final double share;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      spacing: AppSpacing.md,
      children: [
        AppText(axis, role: TextRole.label),
        Expanded(
          child: RepaintBoundary(
            child: CustomPaint(
              size: const Size.fromHeight(AppSpacing.sm),
              painter: _AxisPainter(
                share: share.clamp(-1, 1),
                color: AppCategoryColors.device,
                track: context.colors.outlineVariant,
                middle: context.colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
        // Wide enough for every value, so the bars don't move.
        Stack(
          alignment: AlignmentDirectional.centerEnd,
          children: [
            const ExcludeSemantics(
              child: Visibility.maintain(
                visible: false,
                child: AppText('−0000', role: TextRole.label),
              ),
            ),
            AppText(text, role: TextRole.label),
          ],
        ),
      ],
    ),
  );
}

class _AxisPainter extends CustomPainter {
  const _AxisPainter({
    required this.share,
    required this.color,
    required this.track,
    required this.middle,
  });

  /// From -1 to 1.
  final double share;
  final Color color;
  final Color track;
  final Color middle;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.width / 2;
    final radius = Radius.circular(size.height / 2);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, radius),
        Paint()..color = track,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromPoints(
            Offset(center, 0),
            Offset(center + center * share, size.height),
          ),
          radius,
        ),
        Paint()..color = color,
      )
      ..drawRect(
        Rect.fromCenter(
          center: Offset(center, size.height / 2),
          width: 2,
          height: size.height,
        ),
        Paint()..color = middle,
      );
  }

  @override
  bool shouldRepaint(_AxisPainter old) =>
      old.share != share ||
      old.color != color ||
      old.track != track ||
      old.middle != middle;
}
