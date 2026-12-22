import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart';
import '../domain/crop.dart';
import 'crop_cubit.dart';
import 'crop_editor.dart';

class CropScreen extends StatelessWidget {
  const CropScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<CropCubit>();
    return PhotoToolView(
      cubit: cubit,
      title: strings.imageCrop,
      action: strings.cropAction,
      actionIcon: Icons.crop_rounded,
      working: strings.croppingPhoto,
      editor: (source, enabled) => CropEditor(source: source, enabled: enabled),
      options: (enabled) => _CropOptions(enabled: enabled),
      outcome: (source, copy) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          PhotoComparison(
            before: strings.photoSize(source.size),
            after: strings.photoSize(
              cropJob(source, cubit.state.settings).size,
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

class _CropOptions extends StatelessWidget {
  const _CropOptions({required this.enabled});
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<CropCubit>();
    final (source, settings) = context.select(
      (CropCubit cubit) => (cubit.state.source, cubit.state.settings),
    );
    if (source == null) return const SizedBox.shrink();
    final job = cropJob(source, settings);
    final region = job.crop!;
    final fitted = cropFor(source.size, settings.aspect);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        AppText(strings.cropShape, role: TextRole.label),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final aspect in CropAspect.values)
              ChoiceChip(
                label: Text(strings.aspectName(aspect)),
                selected: aspect == settings.aspect,
                onSelected: enabled ? (_) => cubit.selectAspect(aspect) : null,
              ),
          ],
        ),
        // Wraps, so the button moves below the size with large text.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppText(
              strings.cropSize(strings.photoSize(region.size)),
              role: TextRole.label,
            ),
            AppTextButton(
              strings.resetCrop,
              onPressed: enabled && settings != fitted ? cubit.reset : null,
            ),
          ],
        ),
        if (job.size != region.size)
          AppText(
            strings.limitedDimensions(strings.photoSize(job.size)),
            role: TextRole.hint,
          ),
        AppText(strings.cropInfo, role: TextRole.hint),
      ],
    );
  }
}

extension on AppLocalizations {
  String aspectName(CropAspect aspect) => switch (aspect) {
    CropAspect.free => aspectFree,
    CropAspect.original => aspectOriginal,
    // Isolated as left-to-right, or Arabic text would reverse the ratio.
    _ => '\u2066${aspect.across}:${aspect.down}\u2069',
  };
}
