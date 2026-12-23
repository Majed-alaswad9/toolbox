import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';

import 'package:go_router/go_router.dart';

import '../../home/domain/catalog.dart';
import '../../images/presentation/photo_batch_view.dart';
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
      onBatch: () => context.push(Tool.compress.batchPath),
      options: (enabled) => _Options(
        quality: (CompressionCubit cubit) => cubit.state.settings,
        onChanged: enabled ? context.read<CompressionCubit>().setQuality : null,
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
            heading: false,
            color: context.palette.success,
          ),
        ],
      ),
    );
  }
}

/// Compresses several photos at once with one quality.
class CompressionBatchScreen extends StatelessWidget {
  const CompressionBatchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<CompressionBatchCubit>();
    return PhotoBatchView(
      cubit: cubit,
      title: strings.imageCompression,
      help: strings.batchPhotoHelp,
      action: strings.compressBatchAction,
      actionIcon: Icons.compress_rounded,
      options: (enabled) => _Options(
        quality: (CompressionBatchCubit cubit) => cubit.state.settings,
        onChanged: enabled ? cubit.setQuality : null,
      ),
      outcome: (source, copy) => strings.sizeChange(
        strings.fileSize(source.bytes),
        strings.fileSize(copy.bytes),
      ),
      skipped: (_) => strings.photoNotSmaller,
    );
  }
}

class _Options<C extends StateStreamable<Object?>> extends StatelessWidget {
  const _Options({required this.quality, required this.onChanged});
  final int Function(C cubit) quality;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.sm,
    children: [
      _Quality(quality: context.select(quality), onChanged: onChanged),
      AppText(context.l10n.jpegInfo, role: TextRole.hint),
    ],
  );
}

class _Quality extends StatelessWidget {
  const _Quality({required this.quality, required this.onChanged});
  final int quality;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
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
          onChanged: onChanged,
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
