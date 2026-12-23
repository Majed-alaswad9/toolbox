import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/domain/photo.dart';
import '../../images/presentation/photo_batch_cubit.dart';
import '../../images/presentation/photo_tool_view.dart';
import '../domain/pdf.dart';
import 'images_to_pdf_cubit.dart';

class ImagesToPdfScreen extends StatelessWidget {
  const ImagesToPdfScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.imagesToPdf,
    body: BlocBuilder<ImagesToPdfCubit, ImagesToPdfState>(
      buildWhen: (a, b) =>
          a.photos != b.photos ||
          a.busy != b.busy ||
          a.copy != b.copy ||
          (a.phase == PdfPhase.loading) != (b.phase == PdfPhase.loading),
      builder: (context, state) {
        if (state.phase == PdfPhase.loading) return const AppLoading();
        final photos = state.photos;
        if (photos.isEmpty) {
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
        final cubit = context.read<ImagesToPdfCubit>();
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
            itemCount: photos.length,
            onReorderItem: cubit.move,
            itemBuilder: (context, index) => _PageTile(
              photos[index],
              index,
              key: ValueKey(photos[index].path),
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
    final cubit = context.read<ImagesToPdfCubit>();
    final picking = context.select(
      (ImagesToPdfCubit c) => c.state.phase == PdfPhase.picking,
    );
    return AppCard(
      child: AppEmptyView(
        message: s.imagesToPdfHelp(batchLimit),
        icon: Icons.picture_as_pdf_outlined,
        action: picking
            ? const AppLoading()
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppButton(
                    s.choosePhotos,
                    onPressed: cubit.add,
                    icon: Icons.photo_library_outlined,
                  ),
                  AppTextButton(
                    s.chooseImageFile,
                    onPressed: () => cubit.add(fromFiles: true),
                  ),
                ],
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
    final count = context.select((ImagesToPdfCubit c) => c.state.photos.length);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          AppText(s.pdfSummary(count), role: TextRole.title),
          AppText(s.pdfOrder, role: TextRole.hint),
        ],
      ),
    );
  }
}

class _PageTile extends StatelessWidget {
  const _PageTile(this.photo, this.index, {super.key, required this.busy});
  final Photo photo;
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
          ClipRRect(
            borderRadius: AppRadius.control,
            child: SizedBox.square(
              dimension: AppSpacing.iconTile,
              child: ColoredBox(
                color: context.colors.surfaceContainerHighest,
                child: PhotoImage(
                  ResizeImage(
                    MemoryImage(photo.preview),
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
                AppText(s.pdfPage(index + 1), role: TextRole.label),
                AppText(
                  [
                    ?photo.name,
                    s.fileSize(photo.bytes),
                    s.photoSize(photo.size),
                  ].join(' · '),
                  role: TextRole.hint,
                  maxLines: 2,
                ),
              ],
            ),
          ),
          AppIconButton(
            Icons.close_rounded,
            tooltip: s.removePhoto,
            onPressed: busy
                ? null
                : () => context.read<ImagesToPdfCubit>().remove(photo),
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
    final cubit = context.read<ImagesToPdfCubit>();
    final (phase, canAdd) = context.select(
      (ImagesToPdfCubit c) => (c.state.phase, c.state.canAdd),
    );
    if (phase == PdfPhase.picking) return const AppLoading();
    if (phase != PdfPhase.idle) return const SizedBox.shrink();
    if (!canAdd) {
      return AppText(s.batchFull(batchLimit), role: TextRole.hint);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: cubit.add,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: Text(s.addPhotos),
        ),
        AppTextButton(
          s.addImageFiles,
          onPressed: () => cubit.add(fromFiles: true),
        ),
      ],
    );
  }
}

class _Options extends StatelessWidget {
  const _Options();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ImagesToPdfCubit>();
    final (options, busy) = context.select(
      (ImagesToPdfCubit c) => (c.state.options, c.state.busy),
    );
    final paper = options.pageSize.paper != null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          AppDropdown<PdfPageSize>(
            label: s.pdfPageSize,
            value: options.pageSize,
            options: {
              PdfPageSize.a4: s.pdfA4,
              PdfPageSize.letter: s.pdfLetter,
              PdfPageSize.fit: s.pdfFit,
            },
            onChanged: busy ? null : cubit.setPageSize,
          ),
          if (paper)
            AppSwitch(
              label: s.pdfMargin,
              value: options.margin,
              onChanged: busy ? null : cubit.setMargin,
            ),
          AppText(paper ? s.pdfPaperHint : s.pdfFitHint, role: TextRole.hint),
          AppDropdown<PdfQuality>(
            label: s.pdfQuality,
            value: options.quality,
            options: {
              PdfQuality.high: s.pdfQualityHigh,
              PdfQuality.balanced: s.pdfQualityBalanced,
              PdfQuality.small: s.pdfQualitySmall,
            },
            onChanged: busy ? null : cubit.setQuality,
          ),
        ],
      ),
    );
  }
}

class _Clear extends StatelessWidget {
  const _Clear();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ImagesToPdfCubit>();
    final (phase, saved) = context.select(
      (ImagesToPdfCubit c) => (c.state.phase, c.state.copy != null),
    );
    final idle = phase == PdfPhase.idle;
    if (saved || !idle && phase != PdfPhase.picking) {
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
    final cubit = context.read<ImagesToPdfCubit>();
    final copy = context.select((ImagesToPdfCubit c) => c.state.copy);
    if (copy == null) return const SizedBox.shrink();
    final (:pdf, :pages) = copy;
    final failed = context.select(
      (ImagesToPdfCubit c) => c.state.failure != null || c.state.notice != null,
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
                      s.pdfShare,
                      icon: Icons.ios_share_rounded,
                      onPressed: () => shareFrom(
                        context,
                        (origin) => cubit.share(pdf, origin),
                      ),
                    ),
                  ),
                  AppTextButton(s.pdfNew, onPressed: cubit.clear),
                ],
              ),
              child: AppFilePreview(
                name: pdf.name,
                bytes: pdf.bytes,
                detail: s.pdfSummary(pages),
                thumbnail: const AppGlyph(Icons.picture_as_pdf_outlined),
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
    final cubit = context.read<ImagesToPdfCubit>();
    final (phase, progress, canCreate, failed) = context.select(
      (ImagesToPdfCubit c) => (
        c.state.phase,
        c.state.progress,
        c.state.canCreate,
        c.state.failure != null || c.state.notice != null,
      ),
    );
    if (phase
        case PdfPhase.creating || PdfPhase.cancelling || PdfPhase.committing) {
      return ProcessingProgress(
        label: switch (phase) {
          PdfPhase.cancelling => s.cancellingPhoto,
          PdfPhase.committing => s.savingPhoto,
          _ => s.pdfCreating,
        },
        value: progress,
        onCancel: phase == PdfPhase.creating ? cubit.cancel : null,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        if (failed) const _Messages(),
        AppButton(
          s.pdfCreate,
          icon: Icons.picture_as_pdf_outlined,
          onPressed: canCreate ? cubit.create : null,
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
      (ImagesToPdfCubit c) => (c.state.notice, c.state.failure),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        if (notice != null) _notice(s, notice),
        if (failure case final failure?)
          if (failure == PhotoFailure.cancelled)
            AppText(s.cancelledPhoto)
          else
            AppErrorView(
              message: switch (failure) {
                PdfPageFailure(:final page, :final reason) => [
                  s.pdfPageFailed(page + 1),
                  _reason(s, reason),
                ].join(' '),
                PhotoFailure.process => s.pdfFailed,
                final PhotoFailure reason => _reason(s, reason),
                _ => s.pdfFailed,
              },
            ),
      ],
    );
  }

  static Widget _notice(AppLocalizations s, BatchNotice notice) {
    final failure = notice.failure;
    final message = [
      if (notice.failed > 0) s.batchNotAdded(notice.failed),
      if (failure != null) _reason(s, failure),
      if (notice.limited) s.batchLimited(batchLimit),
    ].join(' ');
    return failure == null || failure == PhotoFailure.history
        ? AppText(message, role: TextRole.hint)
        : AppErrorView(message: message);
  }

  /// Every readable format is accepted, so name them when one is not.
  static String _reason(AppLocalizations s, PhotoFailure failure) =>
      failure == PhotoFailure.unsupported
      ? s.convertUnsupported
      : photoFailureMessage(s, failure);
}

class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ImagesToPdfCubit>();
    final recent = context.select((ImagesToPdfCubit c) => c.state.recent);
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
