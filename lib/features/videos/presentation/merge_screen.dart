import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../core/services/errors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../domain/merge.dart';
import '../domain/video.dart';
import 'merge_cubit.dart';
import 'time_text.dart';

class MergeScreen extends StatelessWidget {
  const MergeScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.videoMerge,
    body: BlocBuilder<VideoMergeCubit, MergeState>(
      buildWhen: (a, b) =>
          a.clips != b.clips ||
          a.busy != b.busy ||
          a.copy != b.copy ||
          a.phase == MergePhase.picking ||
          b.phase == MergePhase.picking,
      builder: (context, state) {
        final clips = state.clips;
        if (clips.isEmpty && state.phase != MergePhase.picking) {
          return ListView(
            padding: AppSpacing.gutter,
            children: const [_Empty(), _Messages()],
          );
        }
        final cubit = context.read<VideoMergeCubit>();
        return AppPinnedAction(
          action: clips.isEmpty || state.copy != null ? null : const _Action(),
          child: ReorderableListView.builder(
            padding: AppSpacing.gutter,
            buildDefaultDragHandles: false,
            header: const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [_Result(), _Header()],
            ),
            footer: const _Footer(),
            itemCount: clips.length,
            onReorderItem: cubit.move,
            itemBuilder: (context, index) => _Clip(
              clips[index],
              index,
              key: ValueKey(clips[index].file.path),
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
    final cubit = context.read<VideoMergeCubit>();
    return AppEmptyView(
      message: s.videoMergeHelp,
      icon: Icons.video_library_outlined,
      action: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppButton(s.videoPick, onPressed: cubit.add, icon: Icons.add_rounded),
          AppTextButton(
            s.chooseImageFile,
            onPressed: () => cubit.add(fromFiles: true),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final job = context.select((VideoMergeCubit c) => c.state.job);
    if (job.clips.isEmpty) return const AppLoading();
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          AppText(
            s.mergeSummary(job.clips.length, clock(job.duration)),
            role: TextRole.title,
          ),
          AppText(s.mergeOrder, role: TextRole.hint),
        ],
      ),
    );
  }
}

class _Clip extends StatelessWidget {
  const _Clip(this.clip, this.index, {super.key, required this.busy});
  final MergeClip clip;
  final int index;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final size = clip.size;
    final card = AppCard(
      child: Row(
        spacing: AppSpacing.xs,
        children: [
          Expanded(
            child: AppFilePreview(
              name: clip.file.name,
              bytes: clip.file.bytes,
              detail: [
                s.dimensions(size.width, size.height),
                clock(clip.duration),
              ].join(' · '),
              thumbnail: Semantics(
                label: s.videoPosition(index + 1),
                child: AppGlyph(
                  clip.audio
                      ? Icons.movie_outlined
                      : Icons.videocam_off_outlined,
                ),
              ),
            ),
          ),
          AppIconButton(
            Icons.close_rounded,
            tooltip: s.removeVideo,
            onPressed: busy
                ? null
                : () => context.read<VideoMergeCubit>().remove(clip),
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

/// The saved video, at the top of the page.
class _Result extends StatelessWidget {
  const _Result();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<VideoMergeCubit>();
    final state = context.watch<VideoMergeCubit>().state;
    final copy = state.copy;
    if (copy == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          ProcessingResultView(
            title: s.savedInApp,
            action: Builder(
              builder: (context) => AppButton(
                s.shareCopy,
                icon: Icons.share_outlined,
                onPressed: state.busy
                    ? null
                    : () {
                        final box = context.findRenderObject()! as RenderBox;
                        cubit.share(box.localToGlobal(Offset.zero) & box.size);
                      },
              ),
            ),
            child: AppFilePreview(
              name: copy.name,
              bytes: copy.bytes,
              detail: _detail(s, state.job),
              thumbnail: const AppGlyph(Icons.movie_outlined),
            ),
          ),
          if (state.failure != null) const _Messages(),
        ],
      ),
    );
  }

  static String _detail(AppLocalizations s, VideoMerge job) => [
    s.dimensions(job.frame.width, job.frame.height),
    clock(job.duration),
  ].join(' · ');
}

/// The main button, or the progress it started, below the last messages.
class _Action extends StatelessWidget {
  const _Action();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<VideoMergeCubit>();
    final state = context.watch<VideoMergeCubit>().state;
    if (state.phase
        case MergePhase.merging ||
            MergePhase.cancelling ||
            MergePhase.committing) {
      return ProcessingProgress(
        label: switch (state.phase) {
          MergePhase.cancelling => s.cancellingPhoto,
          MergePhase.committing => s.savingPhoto,
          _ when (state.progress ?? 0) >= 90 => s.savingPhoto,
          _ => s.merging,
        },
        value: state.progress == null ? null : state.progress! / 100,
        onCancel: state.phase == MergePhase.merging ? cubit.cancel : null,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        if (state.failure != null || state.failed > 0 || state.limited)
          const _Messages(),
        AppButton(
          s.mergeAction,
          onPressed: state.job.ready && !state.busy ? cubit.merge : null,
          icon: Icons.merge_rounded,
        ),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<VideoMergeCubit>();
    final state = context.watch<VideoMergeCubit>().state;
    if (state.phase == MergePhase.picking) return const AppLoading();
    if (state.busy || state.copy != null) return const SizedBox.shrink();
    final job = state.job;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: [
        if (state.canAdd)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            children: [
              AppTextButton(s.mergeAdd, onPressed: cubit.add),
              AppTextButton(
                s.chooseImageFile,
                onPressed: () => cubit.add(fromFiles: true),
              ),
            ],
          ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.sm,
            children: [
              AppText(
                s.mergeFrame(s.dimensions(job.frame.width, job.frame.height)),
              ),
              if (job.audio && job.clips.any((clip) => !clip.audio))
                AppText(s.mergeSilent, role: TextRole.hint),
              if (!job.ready) AppText(s.mergeNeedMore, role: TextRole.hint),
            ],
          ),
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
    final state = context.watch<VideoMergeCubit>().state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        if (state.failed > 0) AppText(s.batchNotAdded(state.failed)),
        if (state.limited) AppText(s.mergeLimited(mergeLimit)),
        if (state.failure case final error?)
          if (error == AppFailure.cancelled)
            AppText(s.cancelledPhoto)
          else
            AppErrorView(
              message: switch (error) {
                AppFailure.busy => s.photoBusy,
                AppFailure.storageFull => s.storageFull,
                AppFailure.unsupported => s.unsupported,
                VideoFailure.share => s.photoShareFailed,
                VideoFailure.readerMissing => s.videoReaderMissing,
                VideoFailure.merge || VideoFailure.encoding => s.mergeFailed,
                _ => s.fileFailed,
              },
            ),
      ],
    );
  }
}
