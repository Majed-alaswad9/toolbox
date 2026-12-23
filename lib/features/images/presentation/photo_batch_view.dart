import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../domain/photo.dart';
import 'photo_batch_cubit.dart';
import 'photo_tool_view.dart';

typedef PhotoBatch = PhotoBatchCubit<Object?>;
typedef PhotoBatchStatus = PhotoBatchState<Object?>;

/// The page shared by tools that process several photos with one set of
/// options. Each tool supplies its options and describes each photo.
class PhotoBatchView extends StatelessWidget {
  const PhotoBatchView({
    super.key,
    required this.cubit,
    required this.title,
    required this.help,
    required this.action,
    required this.actionIcon,
    required this.options,
    required this.outcome,
    required this.skipped,
    this.describe,
    this.sharePack,
    this.intro,
  });
  final PhotoBatch cubit;
  final String title;

  /// Shown above the photos until the batch is done.
  final Widget? intro;

  /// Explains the tool before any photo is chosen.
  final String help;
  final String Function(int count) action;
  final IconData actionIcon;

  /// Null hides the options card.
  final Widget Function(bool enabled)? options;

  /// A fact about a chosen photo before the batch runs.
  final String? Function(Photo source)? describe;

  /// The result for one saved copy.
  final String Function(Photo source, SavedPhoto copy) outcome;

  /// The button that shares the file in [PhotoBatchState.pack].
  final String? sharePack;

  /// Why the tool had nothing to do for a photo.
  final String Function(Photo source) skipped;

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: title,
    // Progress has its own selector further down.
    body: BlocBuilder<PhotoBatch, PhotoBatchStatus>(
      bloc: cubit,
      buildWhen: (before, after) =>
          before.phase != after.phase ||
          before.items != after.items ||
          before.current != after.current ||
          before.settings != after.settings ||
          before.notice != after.notice ||
          before.failure != after.failure,
      builder: (context, state) {
        if (state.phase == BatchPhase.loading) return const AppLoading();
        final picking = state.phase == BatchPhase.picking;
        final tiles = [
          for (final (index, item) in state.items.indexed)
            _Tile(
              key: ValueKey(item.source.path),
              item: item,
              index: index,
              status: _status(context, state, index, item),
              onRemove: state.phase == BatchPhase.ready
                  ? () => cubit.remove(item)
                  : null,
              onShare: switch (item.copy) {
                final copy? when state.pack == null => (origin) => cubit.share([
                  copy,
                ], origin),
                _ => null,
              },
            ),
        ];
        return _Page(
          // A new scroll position keeps the summary on screen.
          key: ValueKey(state.phase == BatchPhase.done),
          action: state.processing
              ? _Progress(cubit: cubit)
              : state.items.isNotEmpty && state.phase != BatchPhase.done
              ? _Run(
                  cubit: cubit,
                  label: action(state.items.length),
                  icon: actionIcon,
                )
              : null,
          children: [
            if (state.phase == BatchPhase.done)
              _Summary(cubit: cubit, state: state, sharePack: sharePack)
            else
              ?intro,
            if (state.items.isEmpty && state.phase != BatchPhase.done)
              AppCard(
                child: AppEmptyView(
                  icon: Icons.photo_library_outlined,
                  message: help,
                  action: picking
                      ? const AppLoading()
                      : _PickButtons(cubit: cubit, adding: false),
                ),
              ),
            if (state.notice case final notice?)
              _Notice(notice, anyFormat: cubit.anyFormat),
            if (state.items.isNotEmpty) ...[
              AppText(
                context.l10n.batchCount(state.items.length, batchLimit),
                role: TextRole.title,
              ),
              ...tiles,
            ],
            if (state.phase == BatchPhase.ready || picking) ...[
              if (state.items.isNotEmpty)
                picking
                    ? const AppLoading()
                    : state.canAdd
                    ? _PickButtons(cubit: cubit, adding: true)
                    : AppText(
                        context.l10n.batchFull(batchLimit),
                        role: TextRole.hint,
                      ),
              if (state.items.isNotEmpty && options != null)
                AppCard(child: options!(state.phase == BatchPhase.ready)),
              if (state.items.isNotEmpty)
                AppTextButton(
                  context.l10n.clearAll,
                  onPressed: picking ? null : cubit.clear,
                ),
            ],
            if (state.phase == BatchPhase.idle && state.recent.isNotEmpty)
              RecentCopies(
                state.recent,
                onShare: (copy, origin) => cubit.share([copy], origin),
              ),
          ],
        );
      },
    ),
  );

  ({String text, _Tone tone})? _status(
    BuildContext context,
    PhotoBatchStatus state,
    int index,
    BatchItem item,
  ) {
    final strings = context.l10n;
    if (item.copy case final copy?) {
      return (text: outcome(item.source, copy), tone: _Tone.success);
    }
    if (item.failure case final failure?) {
      final message = cubit.anyFormat && failure == PhotoFailure.unsupported
          ? strings.convertUnsupported
          : photoFailureMessage(strings, failure);
      return (text: message, tone: _Tone.error);
    }
    if (item.skipped) return (text: skipped(item.source), tone: _Tone.hint);
    return switch (state.phase) {
      BatchPhase.running || BatchPhase.cancelling =>
        index == state.current
            ? (text: strings.batchProcessing, tone: _Tone.label)
            : index < (state.current ?? 0)
            ? null
            : (text: strings.batchWaiting, tone: _Tone.hint),
      BatchPhase.done => (text: strings.batchNotProcessed, tone: _Tone.hint),
      _ => switch (describe?.call(item.source)) {
        final text? => (text: text, tone: _Tone.hint),
        null => null,
      },
    };
  }
}

enum _Tone { hint, label, success, error }

class _Page extends StatelessWidget {
  const _Page({super.key, required this.children, this.action});
  final List<Widget> children;
  final Widget? action;

  @override
  Widget build(BuildContext context) => AppPinnedAction(
    action: action,
    child: SingleChildScrollView(
      padding: AppSpacing.gutter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: children,
      ),
    ),
  );
}

class _PickButtons extends StatelessWidget {
  const _PickButtons({required this.cubit, required this.adding});
  final PhotoBatch cubit;

  /// Photos are already chosen, so the buttons add to them.
  final bool adding;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final library = adding ? strings.addPhotos : strings.choosePhotos;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: adding
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.center,
      children: [
        if (adding)
          OutlinedButton.icon(
            onPressed: cubit.pick,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: Text(library),
          )
        else
          AppButton(
            library,
            icon: Icons.photo_library_outlined,
            onPressed: cubit.pick,
          ),
        if (cubit.anyFormat)
          AppTextButton(
            adding ? strings.addImageFiles : strings.chooseImageFile,
            onPressed: () => cubit.pick(fromFiles: true),
          ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.item,
    required this.index,
    required this.status,
    required this.onRemove,
    required this.onShare,
  });
  final BatchItem item;
  final int index;
  final ({String text, _Tone tone})? status;
  final VoidCallback? onRemove;
  final Future<bool> Function(ShareOrigin origin)? onShare;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final source = item.source;
    final status = this.status;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          ClipRRect(
            borderRadius: AppRadius.control,
            child: SizedBox.square(
              dimension: AppSpacing.iconTile,
              child: ColoredBox(
                color: context.colors.surfaceContainerHighest,
                child: PhotoImage(
                  ResizeImage(
                    MemoryImage(source.preview),
                    width: thumbnailEdge,
                    height: thumbnailEdge,
                    policy: ResizeImagePolicy.fit,
                  ),
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  source.name ?? strings.numberedPhoto(index + 1),
                  role: TextRole.label,
                  maxLines: 1,
                ),
                AppText(
                  '${strings.fileSize(source.bytes)} · '
                  '${strings.photoSize(source.size)}',
                  role: TextRole.hint,
                ),
                if (status != null)
                  Semantics(
                    liveRegion: status.tone == _Tone.error,
                    child: AppText(
                      status.text,
                      role: status.tone == _Tone.label
                          ? TextRole.label
                          : TextRole.hint,
                      color: switch (status.tone) {
                        _Tone.success => context.palette.success,
                        _Tone.error => context.colors.error,
                        _ => null,
                      },
                    ),
                  ),
              ],
            ),
          ),
          if (onRemove != null)
            AppIconButton(
              Icons.close_rounded,
              tooltip: strings.removePhoto,
              onPressed: onRemove,
            )
          else if (onShare case final share?)
            Builder(
              builder: (context) => AppIconButton(
                Icons.ios_share_rounded,
                tooltip: strings.shareCopy,
                onPressed: () => shareFrom(context, share),
              ),
            ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.notice, {required this.anyFormat});
  final BatchNotice notice;
  final bool anyFormat;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final failure = notice.failure;
    final reason = failure == null
        ? null
        : anyFormat && failure == PhotoFailure.unsupported
        ? strings.convertUnsupported
        : photoFailureMessage(strings, failure);
    final message = [
      if (notice.failed > 0) strings.batchNotAdded(notice.failed),
      ?reason,
      if (notice.limited) strings.batchLimited(batchLimit),
    ].join(' ');
    return failure == null || failure == PhotoFailure.history
        ? AppText(message, role: TextRole.hint)
        : AppErrorView(message: message);
  }
}

class _Run extends StatelessWidget {
  const _Run({required this.cubit, required this.label, required this.icon});
  final PhotoBatch cubit;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) =>
      BlocSelector<PhotoBatch, PhotoBatchStatus, bool>(
        bloc: cubit,
        selector: (state) => state.phase == BatchPhase.ready && cubit.canRun,
        builder: (context, canRun) =>
            AppButton(label, icon: icon, onPressed: canRun ? cubit.run : null),
      );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.cubit});
  final PhotoBatch cubit;

  @override
  Widget build(BuildContext context) =>
      BlocSelector<PhotoBatch, PhotoBatchStatus, (BatchPhase, int, double)>(
        bloc: cubit,
        selector: (state) => (state.phase, state.current ?? 0, state.overall),
        builder: (context, status) {
          final (phase, current, overall) = status;
          final strings = context.l10n;
          return ProcessingProgress(
            label: phase == BatchPhase.cancelling
                ? strings.cancellingPhoto
                : strings.batchWorking(current + 1, cubit.state.items.length),
            value: overall,
            onCancel: phase == BatchPhase.running ? cubit.cancel : null,
          );
        },
      );
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.cubit,
    required this.state,
    required this.sharePack,
  });
  final PhotoBatch cubit;
  final PhotoBatchStatus state;
  final String? sharePack;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final copies = state.copies;
    final pack = state.pack;
    final shared = pack == null ? copies : [pack];
    final again = AppTextButton(strings.newBatch, onPressed: cubit.clear);
    return AppCard(
      child: copies.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                if (state.failure case final failure?)
                  PhotoFailureView(failure, anyFormat: cubit.anyFormat)
                else
                  AppText(strings.batchNoneSaved, role: TextRole.title),
                again,
              ],
            )
          : ProcessingResultView(
              title: pack == null
                  ? strings.batchSaved(copies.length, state.items.length)
                  : strings.batchPacked(copies.length, state.items.length),
              action: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.sm,
                children: [
                  Builder(
                    builder: (context) => AppButton(
                      pack != null && sharePack != null
                          ? sharePack!
                          : copies.length == 1
                          ? strings.shareCopy
                          : strings.shareAll,
                      icon: Icons.ios_share_rounded,
                      onPressed: () => shareFrom(
                        context,
                        (origin) => cubit.share(shared, origin),
                      ),
                    ),
                  ),
                  again,
                ],
              ),
              child: switch (state.failure) {
                final failure? => PhotoFailureView(
                  failure,
                  anyFormat: cubit.anyFormat,
                ),
                null => AppText(
                  [
                    if (pack != null) strings.fileSize(pack.bytes),
                    strings.savedInApp,
                  ].join(' · '),
                  role: TextRole.hint,
                ),
              },
            ),
    );
  }
}
