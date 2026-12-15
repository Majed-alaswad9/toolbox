import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart';
import 'compression_cubit.dart';

class CompressionScreen extends StatelessWidget {
  const CompressionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return PhotoToolView(
      cubit: context.read<CompressionCubit>(),
      title: strings.imageCompression,
      action: strings.compressAction,
      actionIcon: Icons.compress_rounded,
      working: strings.encodingPhoto,
      options: (enabled) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          _Quality(enabled: enabled),
          AppText(strings.jpegInfo, role: TextRole.hint),
        ],
      ),
      outcome: (source, copy) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          PhotoComparison(
            before: strings.fileSize(source.bytes),
            after: strings.fileSize(copy.bytes),
          ),
          AppText(
            strings.savedBytes(strings.fileSize(source.bytes - copy.bytes)),
            role: TextRole.title,
            color: context.palette.success,
          ),
        ],
      ),
    );
  }
}

class _Quality extends StatelessWidget {
  const _Quality({required this.enabled});
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<CompressionCubit>();
    final quality = context.select(
      (CompressionCubit cubit) => cubit.state.settings,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: AppText(strings.quality, role: TextRole.label)),
            AppText(strings.percentValue(quality), role: TextRole.label),
          ],
        ),
        AppSlider(
          label: strings.quality,
          value: CompressionCubit.sliderFromQuality(quality),
          divisions: CompressionCubit.qualitySteps,
          semanticFormatterCallback: (value) =>
              strings.percentValue(CompressionCubit.qualityFromSlider(value)),
          onChanged: enabled ? cubit.setQuality : null,
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpacing.lg,
          children: [
            AppText(strings.smaller, role: TextRole.hint),
            AppText(strings.clearer, role: TextRole.hint),
          ],
        ),
      ],
    );
  }
}
