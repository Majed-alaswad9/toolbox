import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../domain/motion.dart';
import 'compass_dial.dart';
import 'detail_page.dart';
import 'live_cubit.dart';
import 'live_view.dart';

class CompassScreen extends StatelessWidget {
  const CompassScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final numbers = NumberFormat.decimalPatternDigits(
      locale: s.localeName,
      decimalDigits: 0,
    );
    String degrees(double value) => s.compassDegrees(numbers.format(value));
    return LivePage(
      title: s.compass,
      note: s.compassRules,
      children: [
        LiveView<CompassCubit, Heading>(
          missing: s.compassMissing,
          builder: (context, heading) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.lg,
            children: [
              CompassDial(
                degrees: heading.degrees,
                points: [s.compassN, s.compassE, s.compassS, s.compassW],
                child: MergeSemantics(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppText(
                        isolated(
                          degrees(heading.degrees.roundToDouble() % 360),
                        ),
                        role: TextRole.display,
                      ),
                      AppText(
                        s.pointName(CompassPoint.of(heading.degrees)),
                        role: TextRole.title,
                        heading: false,
                      ),
                    ],
                  ),
                ),
              ),
              if (heading.disturbed)
                _Warning(s.compassDisturbed)
              else if (heading.doubtful)
                _Warning(s.compassCalibrate),
              DetailCard([
                (
                  s.compassAccuracy,
                  switch (heading) {
                    Heading(:final margin?) => '±${degrees(margin)}',
                    Heading(accuracy: HeadingAccuracy.low) => s.compassLow,
                    Heading(accuracy: HeadingAccuracy.medium) =>
                      s.compassMedium,
                    Heading(accuracy: HeadingAccuracy.high) => s.compassHigh,
                    _ => s.compassUnknown,
                  },
                ),
                (
                  s.compassField,
                  switch (heading.field) {
                    final field? => s.compassTesla(numbers.format(field)),
                    null => null,
                  },
                ),
              ]),
            ],
          ),
        ),
      ],
    );
  }
}

class _Warning extends StatelessWidget {
  const _Warning(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: AppCard(
      child: Row(
        spacing: AppSpacing.md,
        children: [
          Icon(Icons.warning_amber_rounded, color: context.colors.error),
          Expanded(child: AppText(text)),
        ],
      ),
    ),
  );
}

extension CompassText on AppLocalizations {
  String pointName(CompassPoint point) => switch (point) {
    CompassPoint.north => compassNorth,
    CompassPoint.northEast => compassNorthEast,
    CompassPoint.east => compassEast,
    CompassPoint.southEast => compassSouthEast,
    CompassPoint.south => compassSouth,
    CompassPoint.southWest => compassSouthWest,
    CompassPoint.west => compassWest,
    CompassPoint.northWest => compassNorthWest,
  };
}
