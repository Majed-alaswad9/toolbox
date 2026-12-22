import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../images/domain/photo.dart';
import '../../images/presentation/photo_tool_view.dart';
import '../domain/rotation.dart';
import 'rotate_cubit.dart';
import 'rotation_editor.dart';

class RotateScreen extends StatelessWidget {
  const RotateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<RotateCubit>();
    return PhotoToolView(
      cubit: cubit,
      title: strings.imageRotate,
      action: strings.rotateAction,
      actionIcon: Icons.rotate_right_rounded,
      working: strings.rotatingPhoto,
      editor: (source, enabled) =>
          RotationEditor(source: source, enabled: enabled),
      options: (_) => const _RotationOptions(),
      outcome: (source, copy) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          PhotoComparison(
            before: strings.photoSize(source.size),
            after: strings.photoSize(
              rotationJob(source, cubit.state.settings).size,
            ),
          ),
          PhotoComparison(
            before: strings.fileSize(source.bytes),
            after: strings.fileSize(copy.bytes),
          ),
        ],
      ),
    );
  }
}

class _RotationOptions extends StatelessWidget {
  const _RotationOptions();

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final (source, turns) = context.select(
      (RotateCubit c) => (c.state.source, c.state.settings.quarterTurns),
    );
    if (source == null) return const SizedBox.shrink();
    final size = PhotoRotation(turns).apply(source.size.within(photoEdgeLimit));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        AppText(
          source.size.longest > photoEdgeLimit
              ? strings.limitedDimensions(strings.photoSize(size))
              : '${strings.newSize} · ${strings.photoSize(size)}',
          role: TextRole.label,
        ),
        AppText(strings.rotateHelp, role: TextRole.hint),
        AppText(strings.rotateInfo, role: TextRole.hint),
      ],
    );
  }
}
