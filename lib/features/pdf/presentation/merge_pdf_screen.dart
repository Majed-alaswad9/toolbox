import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart';
import '../domain/pdf_merge.dart';
import 'images_to_pdf_cubit.dart' show PdfPhase;
import 'merge_pdf_cubit.dart';

class MergePdfScreen extends StatelessWidget {
  const MergePdfScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.mergePdf,
    body: BlocBuilder<MergePdfCubit, MergePdfState>(
      buildWhen: (a, b) =>
          a.files != b.files ||
          a.busy != b.busy ||
          (a.phase == PdfPhase.loading) != (b.phase == PdfPhase.loading),
      builder: (context, state) {
        if (state.phase == PdfPhase.loading) return const AppLoading();
        final files = state.files;
        if (files.isEmpty) {
          return ListView(
            padding: AppSpacing.gutter,
            children: const [
              _Empty(),
              _Messages(),
              SizedBox(height: AppSpacing.lg),
              _Recent(),
            ],
          );
        }
        return ReorderableListView.builder(
          padding: AppSpacing.gutter,
          buildDefaultDragHandles: false,
          header: const _Header(),
          footer: const _Footer(),
          itemCount: files.length,
          onReorderItem: context.read<MergePdfCubit>().move,
          itemBuilder: (context, index) => _FileTile(
            files[index],
            index,
            key: ValueKey(files[index].path),
            busy: state.busy,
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
    final picking = context.select(
      (MergePdfCubit c) => c.state.phase == PdfPhase.picking,
    );
    return AppCard(
      child: AppEmptyView(
        message: s.mergePdfHelp(pdfMergeLimit),
        icon: Icons.merge_type_rounded,
        action: picking
            ? const AppLoading()
            : AppButton(
                s.pdfChooseFiles,
                icon: Icons.file_open_outlined,
                onPressed: context.read<MergePdfCubit>().add,
              ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final (files, pages) = context.select(
      (MergePdfCubit c) => (c.state.files.length, c.state.pages),
    );
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          AppText(
            '${s.pdfFiles(files)} · ${s.pdfSummary(pages)}',
            role: TextRole.title,
          ),
          AppText(s.pdfMergeOrder, role: TextRole.hint),
        ],
      ),
    );
  }
}

class _FileTile extends StatelessWidget {
  const _FileTile(this.file, this.index, {super.key, required this.busy});
  final PdfDocumentFile file;
  final int index;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final card = AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          Expanded(
            child: AppFilePreview(
              name: file.name,
              bytes: file.bytes,
              detail: s.pdfSummary(file.pages),
              thumbnail: const AppGlyph(Icons.picture_as_pdf_outlined),
            ),
          ),
          AppIconButton(
            Icons.close_rounded,
            tooltip: s.removePdf,
            onPressed: busy
                ? null
                : () => context.read<MergePdfCubit>().remove(file),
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
    children: [_Add(), _Action(), _Messages(), _Recent()],
  );
}

class _Add extends StatelessWidget {
  const _Add();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final (phase, canAdd) = context.select(
      (MergePdfCubit c) => (c.state.phase, c.state.canAdd),
    );
    if (phase == PdfPhase.picking) return const AppLoading();
    if (phase != PdfPhase.idle) return const SizedBox.shrink();
    if (!canAdd) {
      return AppText(s.pdfMergeFull(pdfMergeLimit), role: TextRole.hint);
    }
    return OutlinedButton.icon(
      onPressed: context.read<MergePdfCubit>().add,
      icon: const Icon(Icons.note_add_outlined),
      label: Text(s.pdfAddFiles),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<MergePdfCubit>();
    final (phase, progress, copy, canMerge, count) = context.select(
      (MergePdfCubit c) => (
        c.state.phase,
        c.state.progress,
        c.state.copy,
        c.state.canMerge,
        c.state.files.length,
      ),
    );
    if (phase
        case PdfPhase.creating || PdfPhase.cancelling || PdfPhase.committing) {
      return ProcessingProgress(
        label: switch (phase) {
          PdfPhase.cancelling => s.cancellingPhoto,
          PdfPhase.committing => s.savingPhoto,
          _ => s.pdfMerging,
        },
        value: progress,
        onCancel: phase == PdfPhase.creating ? cubit.cancel : null,
      );
    }
    if (copy case (:final pdf, :final pages)) {
      return AppCard(
        child: ProcessingResultView(
          title: s.savedInApp,
          action: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              Builder(
                builder: (context) => AppButton(
                  s.pdfShare,
                  icon: Icons.ios_share_rounded,
                  onPressed: () =>
                      shareFrom(context, (origin) => cubit.share(pdf, origin)),
                ),
              ),
              AppTextButton(s.pdfMergeNew, onPressed: cubit.clear),
            ],
          ),
          child: AppFilePreview(
            name: pdf.name,
            bytes: pdf.bytes,
            detail: s.pdfSummary(pages),
            thumbnail: const AppGlyph(Icons.picture_as_pdf_outlined),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        if (count < 2) AppText(s.pdfMergeNeedsTwo, role: TextRole.hint),
        AppButton(
          s.pdfMerge,
          icon: Icons.merge_type_rounded,
          onPressed: canMerge ? cubit.merge : null,
        ),
        AppTextButton(
          s.clearAll,
          onPressed: phase == PdfPhase.idle ? cubit.clear : null,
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
      (MergePdfCubit c) => (c.state.notice, c.state.failure),
    );
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          if (notice != null) _notice(s, notice),
          if (failure case final failure?)
            if (failure == PdfMergeFailure.cancelled)
              AppText(s.cancelledPhoto, role: TextRole.hint)
            else
              AppErrorView(
                message: switch (failure) {
                  PdfFileFailure(:final index, :final reason) => [
                    s.pdfMergeFileFailed(index + 1),
                    _reason(s, reason),
                  ].join(' '),
                  final PdfMergeFailure failure => _reason(s, failure),
                  _ => s.pdfMergeFailed,
                },
              ),
        ],
      ),
    );
  }

  static Widget _notice(AppLocalizations s, MergeNotice notice) {
    final failure = notice.failure;
    final message = [
      if (notice.failed > 0) s.batchNotAdded(notice.failed),
      if (failure != null) _reason(s, failure),
      if (notice.limited) s.pdfMergeLimited(pdfMergeLimit),
    ].join(' ');
    return failure == null || failure == PdfMergeFailure.history
        ? AppText(message, role: TextRole.hint)
        : AppErrorView(message: message);
  }

  static String _reason(AppLocalizations s, PdfMergeFailure failure) =>
      switch (failure) {
        PdfMergeFailure.locked => s.pdfMergeLocked,
        PdfMergeFailure.unsupported => s.pdfUnsupported,
        PdfMergeFailure.empty => s.pdfEmpty,
        PdfMergeFailure.tooBig => s.pdfMergeTooBig(
          s.fileSize(pdfMergeFileBytes),
        ),
        PdfMergeFailure.tooLarge => s.pdfMergeTooLarge,
        PdfMergeFailure.read => s.fileFailed,
        PdfMergeFailure.storageFull => s.storageFull,
        PdfMergeFailure.busy => s.photoBusy,
        PdfMergeFailure.cancelled => s.cancelledPhoto,
        PdfMergeFailure.merge => s.pdfMergeFailed,
        PdfMergeFailure.history => s.photoHistoryFailed,
      };
}

class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<MergePdfCubit>();
    final recent = context.select((MergePdfCubit c) => c.state.recent);
    if (recent.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        AppText(s.pdfRecent, role: TextRole.title),
        for (final pdf in recent)
          AppCard(
            key: ValueKey(pdf.path),
            child: Row(
              children: [
                Expanded(
                  child: AppFilePreview(
                    name: pdf.name,
                    bytes: pdf.bytes,
                    thumbnail: const AppGlyph(Icons.picture_as_pdf_outlined),
                  ),
                ),
                Builder(
                  builder: (context) => AppIconButton(
                    Icons.ios_share_rounded,
                    tooltip: s.pdfShare,
                    onPressed: () => shareFrom(
                      context,
                      (origin) => cubit.share(pdf, origin),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
