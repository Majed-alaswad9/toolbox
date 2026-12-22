import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../domain/video.dart';
import 'time_text.dart';
import 'video_cubit.dart';

String _seconds(Duration time) =>
    (time.inMilliseconds / 1000).toStringAsFixed(1);

class GifOptions extends StatelessWidget {
  const GifOptions(this.job, {super.key});
  final VideoGif job;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<VideoCubit>();
    final target = job.target;
    final room = job.duration - job.length;
    final span = job.longest - job.shortest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.sm,
            children: [
              AppText(s.gifClip, role: TextRole.title),
              Semantics(
                liveRegion: true,
                child: AppText(
                  s.gifRange(clock(job.start), clock(job.end)),
                  role: TextRole.label,
                ),
              ),
              AppText(s.gifStart(clock(job.start)), role: TextRole.hint),
              AppSlider(
                label: s.gifStart(clock(job.start)),
                value: job.start.inMilliseconds.toDouble(),
                max: room > Duration.zero ? room.inMilliseconds.toDouble() : 1,
                semanticFormatterCallback: (value) =>
                    clock(Duration(milliseconds: value.round())),
                onChanged: room > Duration.zero
                    ? (value) => cubit.select(
                        job.at(Duration(milliseconds: value.round())),
                      )
                    : null,
              ),
              AppText(s.gifLength(_seconds(job.length)), role: TextRole.hint),
              AppSlider(
                label: s.gifLength(_seconds(job.length)),
                value: job.length.inMilliseconds.toDouble(),
                min: job.shortest.inMilliseconds.toDouble(),
                max: span > Duration.zero
                    ? job.longest.inMilliseconds.toDouble()
                    : job.shortest.inMilliseconds + 1,
                divisions: span > VideoGif.step
                    ? span.inMilliseconds ~/ VideoGif.step.inMilliseconds
                    : null,
                semanticFormatterCallback: (value) => s.gifLength(
                  _seconds(Duration(milliseconds: value.round())),
                ),
                onChanged: span > Duration.zero
                    ? (value) => cubit.select(
                        job.lasting(Duration(milliseconds: value.round())),
                      )
                    : null,
              ),
            ],
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.md,
            children: [
              AppText(s.gifRate, role: TextRole.title),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final rate in VideoGif.rates)
                    ChoiceChip(
                      label: Text(s.gifRateValue(rate)),
                      selected: job.rate == rate,
                      showCheckmark: false,
                      onSelected: (_) => cubit.select(job.withRate(rate)),
                    ),
                ],
              ),
              AppText(s.gifSize, role: TextRole.title),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final edge in job.edges)
                    ChoiceChip(
                      label: Text(s.pixels(edge)),
                      selected: job.edge == edge,
                      showCheckmark: false,
                      onSelected: (_) => cubit.select(job.withEdge(edge)),
                    ),
                ],
              ),
              Semantics(
                liveRegion: true,
                child: AppText(
                  [
                    s.resizeTo(s.dimensions(target.width, target.height)),
                    s.gifFrames(job.frames),
                  ].join(' · '),
                  role: TextRole.label,
                ),
              ),
              AppText(s.gifInfo, role: TextRole.hint),
            ],
          ),
        ),
        AppButton(
          s.gifAction,
          icon: Icons.gif_box_outlined,
          onPressed: cubit.process,
        ),
      ],
    );
  }
}
