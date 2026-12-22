import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../domain/video.dart';
import 'video_cubit.dart';

class AudioOptions extends StatelessWidget {
  const AudioOptions(this.job, {super.key});
  final VideoAudio job;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<VideoCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.md,
            children: [
              AppText(s.audioFormat, role: TextRole.title),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final format in job.formats)
                    ChoiceChip(
                      label: Text(
                        format.label,
                        textDirection: TextDirection.ltr,
                      ),
                      selected: job.format == format,
                      onSelected: (_) => cubit.select(job.choose(format)),
                    ),
                ],
              ),
              Semantics(
                liveRegion: true,
                child: AppText(switch (job.format) {
                  AudioFormat.m4a when job.track.aac => s.audioCopyInfo,
                  AudioFormat.m4a => s.audioEncodeInfo,
                  AudioFormat.wav => s.audioWavInfo(s.fileSize(job.wavBytes)),
                }, role: TextRole.label),
              ),
              AppText(s.audioInfo, role: TextRole.hint),
            ],
          ),
        ),
        AppButton(
          s.audioAction,
          icon: Icons.audio_file_outlined,
          onPressed: cubit.process,
        ),
      ],
    );
  }
}
