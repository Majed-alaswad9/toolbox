import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/domain/photo.dart';

import 'package:go_router/go_router.dart';

import '../../home/domain/catalog.dart';
import '../../images/presentation/photo_batch_view.dart';
import '../../images/presentation/photo_tool_view.dart';
import '../domain/conversion.dart';
import 'convert_cubit.dart';

class ConvertScreen extends StatelessWidget {
  const ConvertScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<ConvertCubit>();
    return PhotoToolView(
      cubit: cubit,
      title: strings.imageConvert,
      action: strings.convertAction,
      actionIcon: Icons.swap_horiz_rounded,
      working: strings.convertingPhoto,
      onBatch: () => context.push(Tool.convert.batchPath),
      options: (enabled) => _FormatOptions(enabled: enabled),
      outcome: (source, copy) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          PhotoComparison(
            before: strings.formatName(source.format),
            after: strings.formatName(cubit.state.settings),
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

class _FormatOptions extends StatelessWidget {
  const _FormatOptions({required this.enabled});
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<ConvertCubit>();
    final (source, target) = context.select(
      (ConvertCubit cubit) => (cubit.state.source, cubit.state.settings),
    );
    if (source == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        AppText(
          strings.inputFormat(strings.formatName(source.format)),
          role: TextRole.hint,
        ),
        AppText(strings.chooseFormat, role: TextRole.label),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final format in conversionTargets(source))
              ChoiceChip(
                label: Text(strings.formatName(format)),
                selected: format == target,
                onSelected: enabled ? (_) => cubit.selectFormat(format) : null,
              ),
          ],
        ),
        if (!source.canWriteHeic && source.format != PhotoFormat.heif)
          AppText(strings.heicUnavailable, role: TextRole.hint),
        AppText(_dimensions(strings, source, target), role: TextRole.label),
        if (source.frames > 1)
          AppText(_frames(strings, source, target), role: TextRole.label),
        AppText(
          '${strings.formatInfo(target)} ${strings.convertMetadataInfo}',
          role: TextRole.hint,
        ),
      ],
    );
  }

  static String _dimensions(
    AppLocalizations strings,
    Photo source,
    PhotoFormat target,
  ) {
    final size = conversionSize(source, target);
    final text = strings.photoSize(size);
    if (source.format == PhotoFormat.svg) {
      return strings.drawingDimensions(text);
    }
    return size == source.size
        ? strings.keptDimensions(text)
        : strings.limitedDimensions(text);
  }

  /// Says what happens to the other frames or pages before anything is saved.
  static String _frames(
    AppLocalizations strings,
    Photo source,
    PhotoFormat target,
  ) {
    if (!source.animated) return strings.pagesLost(source.frames);
    return keepsAnimation(source, target)
        ? strings.animationKept(source.frames)
        : strings.animationLost(source.frames);
  }
}

/// Converts several photos to one format at once.
class ConvertBatchScreen extends StatelessWidget {
  const ConvertBatchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<ConvertBatchCubit>();
    return PhotoBatchView(
      cubit: cubit,
      title: strings.imageConvert,
      help: strings.convertBatchHelp,
      action: strings.convertBatchAction,
      actionIcon: Icons.swap_horiz_rounded,
      options: (enabled) => _BatchFormats(enabled: enabled),
      describe: (source) => strings.formatName(source.format),
      outcome: (source, copy) => [
        strings.formatName(cubit.state.settings),
        strings.fileSize(copy.bytes),
      ].join(' · '),
      skipped: (source) => source.format == cubit.state.settings
          ? strings.alreadyFormat(strings.formatName(source.format))
          : strings.heicUnavailable,
    );
  }
}

class _BatchFormats extends StatelessWidget {
  const _BatchFormats({required this.enabled});
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<ConvertBatchCubit>();
    final target = context.select(
      (ConvertBatchCubit cubit) => cubit.state.settings,
    );
    final heic = cubit.canWriteHeic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        AppText(strings.chooseFormat, role: TextRole.label),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final format in PhotoFormat.values)
              if (format != PhotoFormat.heif || heic)
                ChoiceChip(
                  label: Text(strings.formatName(format)),
                  selected: format == target,
                  onSelected: enabled
                      ? (_) => cubit.selectFormat(format)
                      : null,
                ),
          ],
        ),
        if (!heic) AppText(strings.heicUnavailable, role: TextRole.hint),
        AppText(
          '${strings.formatInfo(target)} ${strings.convertBatchInfo}',
          role: TextRole.hint,
        ),
      ],
    );
  }
}

extension on AppLocalizations {
  String formatName(PhotoFormat format) => switch (format) {
    PhotoFormat.jpeg => jpegFormat,
    PhotoFormat.png => pngFormat,
    PhotoFormat.heif => heifFormat,
    PhotoFormat.gif => gifFormat,
    PhotoFormat.webp => webpFormat,
    PhotoFormat.avif => avifFormat,
    PhotoFormat.svg => svgFormat,
    PhotoFormat.bmp => bmpFormat,
    PhotoFormat.tiff => tiffFormat,
  };

  String formatInfo(PhotoFormat format) => switch (format) {
    PhotoFormat.jpeg => convertJpegInfo(percentValue(conversionQuality)),
    PhotoFormat.png => convertPngInfo,
    PhotoFormat.heif => convertHeicInfo(percentValue(conversionQuality)),
    PhotoFormat.gif => convertGifInfo,
    PhotoFormat.webp => convertWebpInfo,
    PhotoFormat.avif => convertAvifInfo,
    PhotoFormat.svg => convertSvgInfo,
    PhotoFormat.bmp => convertBmpInfo,
    PhotoFormat.tiff => convertTiffInfo,
  };
}
