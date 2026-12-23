import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../core/services/errors.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../../videos/presentation/time_text.dart';
import '../domain/audio_convert.dart';
import '../domain/audio_merge.dart';
import '../domain/audio_trim.dart';
import 'merge_audio_cubit.dart';
import 'sound_views.dart';

class MergeAudioScreen extends StatelessWidget {
  const MergeAudioScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.audioMerge,
    body: BlocBuilder<MergeAudioCubit, MergeAudioState>(
      buildWhen: (a, b) =>
          a.job.sources != b.job.sources ||
          a.busy != b.busy ||
          a.copy != b.copy ||
          a.phase == MergeAudioPhase.loading,
      builder: (context, state) {
        final sources = state.job.sources;
        if (state.phase == MergeAudioPhase.loading) return const AppLoading();
        if (sources.isEmpty) return const _Empty();
        final cubit = context.read<MergeAudioCubit>();
        return AppPinnedAction(
          action: state.copy == null ? const _Action() : null,
          child: ReorderableListView.builder(
            padding: AppSpacing.gutter,
            buildDefaultDragHandles: false,
            header: const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [_Result(), _Header()],
            ),
            footer: const _Footer(),
            itemCount: sources.length,
            onReorderItem: cubit.move,
            itemBuilder: (context, index) => _Source(
              sources[index],
              index,
              key: ValueKey(sources[index].file.path),
              busy: state.busy,
            ),
          ),
        );
      },
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<MergeAudioCubit>();
    final (picking, recent) = context.select(
      (MergeAudioCubit c) =>
          (c.state.phase == MergeAudioPhase.picking, c.state.recent),
    );
    return ListView(
      padding: AppSpacing.gutter,
      children: [
        AppEmptyView(
          icon: Icons.queue_music_rounded,
          message: s.audioMergeHelp(audioMergeLimit),
          action: picking
              ? const AppLoading()
              : AppButton(
                  s.audioPickMany,
                  icon: Icons.add_rounded,
                  onPressed: cubit.pick,
                ),
        ),
        const _Messages(),
        const SizedBox(height: AppSpacing.lg),
        if (!picking) RecentSounds(recent, onShare: cubit.share),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final (count, duration) = context.select(
      (MergeAudioCubit c) => (c.state.job.sources.length, c.state.job.duration),
    );
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          AppText(
            s.audioMergeSummary(count, clock(duration)),
            role: TextRole.title,
          ),
          AppText(s.audioMergeOrder, role: TextRole.hint),
        ],
      ),
    );
  }
}

class _Source extends StatelessWidget {
  const _Source(this.source, this.index, {super.key, required this.busy});
  final ConvertSource source;
  final int index;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final card = AppCard(
      child: Row(
        spacing: AppSpacing.xs,
        children: [
          Expanded(
            child: AppFilePreview(
              name: source.file.name,
              bytes: source.file.bytes,
              detail: clock(source.track.duration),
              thumbnail: Semantics(
                label: s.audioPosition(index + 1),
                child: const AppGlyph(Icons.audio_file_outlined),
              ),
            ),
          ),
          AppIconButton(
            Icons.close_rounded,
            tooltip: s.audioRemove,
            onPressed: busy
                ? null
                : () => context.read<MergeAudioCubit>().remove(source),
          ),
          if (!busy)
            ReorderableDragStartListener(
              index: index,
              child: ExcludeSemantics(
                child: SizedBox.square(
                  dimension: kMinInteractiveDimension,
                  child: Icon(
                    Icons.drag_handle_rounded,
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.sm),
      child: busy
          ? card
          : ReorderableDelayedDragStartListener(index: index, child: card),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.lg,
    children: [_Add(), _Options(), _Clear()],
  );
}

class _Add extends StatelessWidget {
  const _Add();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<MergeAudioCubit>();
    final (phase, canAdd) = context.select(
      (MergeAudioCubit c) => (c.state.phase, c.state.canAdd),
    );
    if (phase == MergeAudioPhase.picking) return const AppLoading();
    if (phase == MergeAudioPhase.idle && !canAdd) {
      return AppText(s.audioMergeFull(audioMergeLimit), role: TextRole.hint);
    }
    return OutlinedButton.icon(
      onPressed: canAdd ? cubit.pick : null,
      icon: const Icon(Icons.add_rounded),
      label: Text(s.audioAddMore),
    );
  }
}

class _Options extends StatelessWidget {
  const _Options();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<MergeAudioCubit>();
    final (job, busy) = context.select(
      (MergeAudioCubit c) => (c.state.job, c.state.busy),
    );
    void select(AudioMerge job) => cubit.select(job);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          FormatChips(
            job.format,
            onChanged: busy
                ? null
                : (format) => select(job.copyWith(format: format)),
          ),
          if (job.format != ClipFormat.wav)
            QualityChips(
              job.quality,
              format: job.format,
              onChanged: busy
                  ? null
                  : (quality) => select(job.copyWith(quality: quality)),
            ),
          AppText(s.audioGap, role: TextRole.title),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final gap in AudioMerge.gaps)
                ChoiceChip(
                  label: Text(
                    gap == Duration.zero
                        ? s.audioGapNone
                        : s.audioGapSeconds(gap.inMilliseconds / 1000),
                  ),
                  selected: gap == job.gap,
                  onSelected: busy
                      ? null
                      : (_) => select(job.copyWith(gap: gap)),
                ),
            ],
          ),
          AppSwitch(
            label: s.audioLevel,
            value: job.level,
            onChanged: busy
                ? null
                : (level) => select(job.copyWith(level: level)),
          ),
          AppText(s.audioLevelInfo, role: TextRole.hint),
          AppText(s.audioMergeInfo, role: TextRole.hint),
        ],
      ),
    );
  }
}

class _Clear extends StatelessWidget {
  const _Clear();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MergeAudioCubit>();
    final (phase, saved) = context.select(
      (MergeAudioCubit c) => (c.state.phase, c.state.copy != null),
    );
    final idle = phase == MergeAudioPhase.idle;
    if (saved || !idle && phase != MergeAudioPhase.picking) {
      return const SizedBox.shrink();
    }
    return AppTextButton(
      context.l10n.clearAll,
      onPressed: idle ? cubit.clear : null,
    );
  }
}

/// The saved file, at the top of the page.
class _Result extends StatelessWidget {
  const _Result();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<MergeAudioCubit>();
    final (copy, job) = context.select(
      (MergeAudioCubit c) => (c.state.copy, c.state.job),
    );
    if (copy == null) return const SizedBox.shrink();
    final failed = context.select(
      (MergeAudioCubit c) => c.state.failure != null || c.state.notice != null,
    );
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          AppCard(
            child: ProcessingResultView(
              title: s.savedInApp,
              action: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.sm,
                children: [
                  Builder(
                    builder: (context) => AppButton(
                      s.audioShare,
                      icon: Icons.ios_share_rounded,
                      onPressed: () => shareFrom(
                        context,
                        (origin) => cubit.share(copy, origin),
                      ),
                    ),
                  ),
                  AppTextButton(s.audioMergeNew, onPressed: cubit.clear),
                ],
              ),
              child: AppFilePreview(
                name: copy.name,
                bytes: copy.bytes,
                detail: clock(job.duration),
                thumbnail: const AppGlyph(Icons.audio_file_outlined),
              ),
            ),
          ),
          if (failed) const _Messages(),
        ],
      ),
    );
  }
}

/// The main button, or the progress it started, below the last messages.
class _Action extends StatelessWidget {
  const _Action();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<MergeAudioCubit>();
    final (phase, progress, canMerge, job, failed) = context.select(
      (MergeAudioCubit c) => (
        c.state.phase,
        c.state.progress,
        c.state.canMerge,
        c.state.job,
        c.state.failure != null || c.state.notice != null,
      ),
    );
    if (phase
        case MergeAudioPhase.merging ||
            MergeAudioPhase.cancelling ||
            MergeAudioPhase.committing) {
      return ProcessingProgress(
        label: switch (phase) {
          MergeAudioPhase.cancelling => s.cancellingPhoto,
          MergeAudioPhase.committing => s.savingPhoto,
          _ => s.audioMerging,
        },
        value: progress,
        onCancel: phase == MergeAudioPhase.merging ? cubit.cancel : null,
      );
    }
    final problem = job.problem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        if (failed) const _Messages(),
        Semantics(
          liveRegion: true,
          child: problem != null
              ? AppErrorView(message: audioFailureText(s, problem))
              : AppText(
                  job.sources.length < 2
                      ? s.audioMergeNeedMore
                      : s.audioMergeSize(s.fileSize(job.bytes)),
                  role: TextRole.label,
                ),
        ),
        AppButton(
          s.audioMergeAction,
          icon: Icons.merge_rounded,
          onPressed: canMerge ? cubit.merge : null,
        ),
      ],
    );
  }
}

class _Messages extends StatelessWidget {
  const _Messages();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final (notice, failure) = context.select(
      (MergeAudioCubit c) => (c.state.notice, c.state.failure),
    );
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          if (notice != null) SoundNoticeView(notice, limit: audioMergeLimit),
          if (failure == AppFailure.cancelled)
            AppText(s.cancelledPhoto, role: TextRole.hint)
          else if (failure != null)
            AppErrorView(message: audioFailureText(s, failure)),
        ],
      ),
    );
  }
}
