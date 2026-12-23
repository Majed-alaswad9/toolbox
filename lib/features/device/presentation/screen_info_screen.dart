import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../domain/device_details.dart';
import 'detail_cubit.dart';
import 'detail_page.dart';

class ScreenInfoScreen extends StatelessWidget {
  const ScreenInfoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return DetailPage<ScreenCubit, ScreenFacts>(
      title: s.screenInfo,
      builder: (context, screen) {
        final numbers = NumberFormat.decimalPatternDigits(
          locale: s.localeName,
          decimalDigits: 0,
        )..turnOffGrouping();
        final ratio = NumberFormat('0.0##', s.localeName);
        String size(Pixels size) =>
            '${numbers.format(size.width)} × ${numbers.format(size.height)}';
        return [
          DetailHeadline(
            icon: Icons.smartphone_rounded,
            title: size(screen.panel),
            subtitle: s.screenPixels,
          ),
          DetailCard([
            (s.screenResolution, size(screen.panel)),
            (
              s.screenDrawn,
              screen.drawn == screen.panel ? null : size(screen.drawn),
            ),
            (s.screenRatio, ratio.format(screen.ratio)),
            (s.screenLogical, size(screen.logical)),
            (
              s.screenRefresh,
              switch (screen.refresh) {
                final refresh? => s.screenHertz(refresh.round()),
                null => null,
              },
            ),
            (
              s.screenDensity,
              switch (screen.dpi) {
                final dpi? => s.screenDpi(dpi),
                null => null,
              },
            ),
          ]),
          AppText(s.screenRules, role: TextRole.hint),
        ];
      },
    );
  }
}
