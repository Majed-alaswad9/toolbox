import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../domain/video.dart';
import 'video_cubit.dart';

class ResizeOptions extends StatelessWidget {
  const ResizeOptions(this.job, {super.key});
  final VideoResize job;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final target = job.target;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.md,
        children: [
          AppText(s.videoResolution, role: TextRole.title),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final resolution in VideoResolution.values)
                _ResolutionChip(
                  VideoResize(job.source, resolution),
                  selected: job.resolution == resolution,
                ),
            ],
          ),
          Semantics(
            liveRegion: true,
            child: AppText(
              s.resizeTo(s.dimensions(target.width, target.height)),
              role: TextRole.label,
            ),
          ),
          AppText(
            job.enlarges ? s.videoUpscale : s.videoResizeInfo,
            role: TextRole.hint,
          ),
        ],
      ),
    );
  }
}

class _ResolutionChip extends StatelessWidget {
  const _ResolutionChip(this.option, {required this.selected});
  final VideoResize option;
  final bool selected;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(option.resolution.label, textDirection: TextDirection.ltr),
    selected: selected,
    showCheckmark: false,
    onSelected: option.unchanged
        ? null
        : (_) => context.read<VideoCubit>().select(option),
  );
}
