import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart';
import '../domain/background.dart';
import 'background_cubit.dart';

class BackgroundScreen extends StatelessWidget {
  const BackgroundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<BackgroundCubit>();
    return PhotoToolView(
      cubit: cubit,
      title: strings.imageBackground,
      action: strings.backgroundAction,
      actionIcon: Icons.auto_fix_high_rounded,
      working: strings.backgroundWorking,
      transparentResult: true,
      options: (_) {
        final size = backgroundJob(cubit.state.source!).size;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            AppText(
              strings.backgroundOutput(strings.photoSize(size)),
              role: TextRole.label,
            ),
            AppText(strings.backgroundHelp, role: TextRole.hint),
          ],
        );
      },
      outcome: (source, copy) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          AppText(strings.backgroundResult, role: TextRole.hint),
          PhotoComparison(
            before: strings.fileSize(source.bytes),
            after: strings.fileSize(copy.bytes),
          ),
        ],
      ),
    );
  }
}
