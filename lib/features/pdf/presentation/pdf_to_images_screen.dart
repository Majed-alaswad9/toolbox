import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart';
import '../domain/pdf_pages.dart';
import 'pdf_to_images_cubit.dart';

class PdfToImagesScreen extends StatelessWidget {
  const PdfToImagesScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.pdfToImages,
    body: BlocBuilder<PdfToImagesCubit, PdfToImagesState>(
      buildWhen: (a, b) =>
          a.file != b.file ||
          a.finished != b.finished ||
          (a.phase == PdfPagesPhase.loading) !=
              (b.phase == PdfPagesPhase.loading),
      builder: (context, state) {
        if (state.phase == PdfPagesPhase.loading) return const AppLoading();
        final file = state.file;
        if (file == null) {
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
        const gap = SizedBox(height: AppSpacing.lg);
        return AppPinnedAction(
          action: state.finished ? null : const _Action(),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                sliver: SliverList.list(
                  children: const [_Result(), _File(), gap, _Selection()],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: AppSpacing.pageCell,
                    mainAxisSpacing: AppSpacing.sm,
                    crossAxisSpacing: AppSpacing.sm,
                    childAspectRatio: 3 / 4,
                  ),
                  itemCount: file.pages.length,
                  itemBuilder: (context, page) =>
                      _PageCell(page, key: ValueKey(page)),
                ),
              ),
              SliverPadding(
                padding: AppSpacing.gutter,
                sliver: SliverList.list(
                  children: const [_Options(), gap, _Recent()],
                ),
              ),
            ],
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
    final opening = context.select(
      (PdfToImagesCubit c) => c.state.phase == PdfPagesPhase.opening,
    );
    return AppCard(
      child: AppEmptyView(
        message: s.pdfToImagesHelp,
        icon: Icons.collections_outlined,
        action: opening
            ? const AppLoading()
            : AppButton(
                s.pdfChoose,
                icon: Icons.file_open_outlined,
                onPressed: context.read<PdfToImagesCubit>().pick,
              ),
      ),
    );
  }
}

class _File extends StatelessWidget {
  const _File();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final (file, phase) = context.select(
      (PdfToImagesCubit c) => (c.state.file, c.state.phase),
    );
    if (file == null) return const SizedBox.shrink();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          AppFilePreview(
            name: file.name,
            bytes: file.bytes,
            detail: s.pdfSummary(file.pages.length),
            thumbnail: const AppGlyph(Icons.picture_as_pdf_outlined),
          ),
          if (phase == PdfPagesPhase.opening)
            const AppLoading()
          else
            AppTextButton(
              s.pdfChooseAnother,
              onPressed: phase == PdfPagesPhase.idle
                  ? context.read<PdfToImagesCubit>().pick
                  : null,
            ),
        ],
      ),
    );
  }
}

class _Selection extends StatelessWidget {
  const _Selection();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<PdfToImagesCubit>();
    final (count, total, busy, limited) = context.select(
      (PdfToImagesCubit c) => (
        c.state.selected.length,
        c.state.file?.pages.length ?? 0,
        c.state.busy,
        c.state.limited,
      ),
    );
    final all = count == total || count == pdfPageLimit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xs,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: AppText(
                  s.pdfSelected(count, total),
                  role: TextRole.title,
                  heading: false,
                ),
              ),
            ),
            AppTextButton(
              all ? s.pdfSelectNone : s.pdfSelectAll,
              onPressed: busy
                  ? null
                  : all
                  ? cubit.selectNone
                  : cubit.selectAll,
            ),
          ],
        ),
        if (total > pdfPageLimit)
          limited
              ? AppErrorView(message: s.pdfPageLimit(pdfPageLimit))
              : AppText(s.pdfPageLimit(pdfPageLimit), role: TextRole.hint),
      ],
    );
  }
}

class _PageCell extends StatelessWidget {
  const _PageCell(this.page, {super.key});
  final int page;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final colors = context.colors;
    final cubit = context.read<PdfToImagesCubit>();
    final (selected, image, failed, busy) = context.select(
      (PdfToImagesCubit c) => (
        c.state.selected.contains(page),
        c.state.thumbnails.images[page],
        c.state.thumbnails.failed.contains(page),
        c.state.busy,
      ),
    );
    // Only cells that are built ask, so long PDFs draw what is on screen.
    if (image == null && !failed) cubit.requestThumbnail(page);
    final Widget preview = image != null
        ? Image.memory(
            image,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            excludeFromSemantics: true,
          )
        : failed
        ? Tooltip(
            message: s.pdfPageFallback,
            child: Icon(
              Icons.description_outlined,
              color: colors.onSurfaceVariant,
            ),
          )
        : const SizedBox.shrink();
    return Semantics(
      selected: selected,
      button: true,
      label: s.pdfPage(page + 1),
      excludeSemantics: true,
      onTap: busy ? null : () => cubit.toggle(page),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.xs),
        onTap: busy ? null : () => cubit.toggle(page),
        child: Column(
          spacing: AppSpacing.xs,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: AppRadius.control,
                    child: ColoredBox(
                      color: colors.surfaceContainerHighest,
                      child: Opacity(
                        opacity: selected ? 1 : 0.45,
                        child: Center(child: preview),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    top: AppSpacing.xs,
                    end: AppSpacing.xs,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surface,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: AppSpacing.iconSmall,
                        color: selected
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            AppText(
              '${page + 1}',
              role: selected ? TextRole.label : TextRole.hint,
            ),
          ],
        ),
      ),
    );
  }
}

class _Options extends StatelessWidget {
  const _Options();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<PdfToImagesCubit>();
    final (options, busy, file, first) = context.select(
      (PdfToImagesCubit c) => (
        c.state.options,
        c.state.busy,
        c.state.file,
        c.state.selected.isEmpty ? null : c.state.pages.first,
      ),
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          AppDropdown<PdfImageFormat>(
            label: s.pdfImageFormat,
            value: options.format,
            options: {
              PdfImageFormat.jpeg: s.pdfJpegOption,
              PdfImageFormat.png: s.pdfPngOption,
            },
            onChanged: busy ? null : cubit.setFormat,
          ),
          AppDropdown<PdfResolution>(
            label: s.pdfResolution,
            value: options.resolution,
            options: {
              PdfResolution.screen: s.pdfResScreen,
              PdfResolution.standard: s.pdfResStandard,
              PdfResolution.high: s.pdfResHigh,
            },
            onChanged: busy ? null : cubit.setResolution,
          ),
          if (file != null && first != null)
            AppText(
              s.pdfPixelHint(
                first + 1,
                s.photoSize(options.pixels(file.pages[first])),
              ),
              role: TextRole.hint,
            ),
        ],
      ),
    );
  }
}

/// The saved images, at the top of the page.
class _Result extends StatelessWidget {
  const _Result();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<PdfToImagesCubit>();
    final (finished, saved, requested, failed) = context.select(
      (PdfToImagesCubit c) => (
        c.state.finished,
        c.state.saved,
        c.state.requested,
        c.state.failure != null,
      ),
    );
    if (!finished) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          AppCard(
            child: ProcessingResultView(
              title: saved.length == requested
                  ? s.pdfImagesSaved(saved.length)
                  : s.pdfImagesPartial(saved.length, requested),
              action: Builder(
                builder: (context) => AppButton(
                  saved.length == 1 ? s.shareCopy : s.shareAll,
                  icon: Icons.ios_share_rounded,
                  onPressed: () => shareFrom(
                    context,
                    (origin) => cubit.share(saved, origin),
                  ),
                ),
              ),
              child: SizedBox(
                height: AppSpacing.iconTile,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: saved.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, index) => ClipRRect(
                    borderRadius: AppRadius.control,
                    child: SizedBox.square(
                      dimension: AppSpacing.iconTile,
                      child: PhotoImage(
                        savedImage(saved[index], thumbnailEdge),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (failed) const _Messages(),
        ],
      ),
    );
  }
}

/// The main button, or the progress it started, below the last failure.
class _Action extends StatelessWidget {
  const _Action();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<PdfToImagesCubit>();
    final (phase, progress, requested, saved, count, failed) = context.select(
      (PdfToImagesCubit c) => (
        c.state.phase,
        c.state.progress,
        c.state.requested,
        c.state.saved.length,
        c.state.selected.length,
        c.state.failure != null,
      ),
    );
    if (phase case PdfPagesPhase.running || PdfPagesPhase.cancelling) {
      return ProcessingProgress(
        label: phase == PdfPagesPhase.cancelling
            ? s.cancellingPhoto
            : s.pdfRendering((saved + 1).clamp(1, requested), requested),
        value: progress,
        onCancel: phase == PdfPagesPhase.running ? cubit.cancel : null,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        if (failed) const _Messages(),
        AppButton(
          s.pdfSaveImages(count),
          icon: Icons.collections_outlined,
          onPressed: phase == PdfPagesPhase.idle && count > 0
              ? cubit.run
              : null,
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
    final (failure, page, saved) = context.select(
      (PdfToImagesCubit c) =>
          (c.state.failure, c.state.failedPage, c.state.saved.length),
    );
    if (failure == null) return const SizedBox.shrink();
    final Widget message = switch (failure) {
      PdfPagesFailure.cancelled => AppText(
        saved == 0 ? s.cancelledPhoto : s.pdfCancelled,
        role: TextRole.hint,
      ),
      PdfPagesFailure.history => AppText(
        s.photoHistoryFailed,
        role: TextRole.hint,
      ),
      _ => AppErrorView(
        message: page == null && failure == PdfPagesFailure.render
            ? s.photoProcessFailed
            : [
                if (page != null) s.pdfRenderFailed(page + 1),
                ?_reason(s, failure),
              ].join(' '),
      ),
    };
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.md),
      child: Semantics(liveRegion: true, child: message),
    );
  }

  /// Null when the page alone says enough.
  static String? _reason(AppLocalizations s, PdfPagesFailure failure) =>
      switch (failure) {
        PdfPagesFailure.locked => s.pdfLocked,
        PdfPagesFailure.unsupported => s.pdfUnsupported,
        PdfPagesFailure.empty => s.pdfEmpty,
        PdfPagesFailure.read => s.fileFailed,
        PdfPagesFailure.tooLarge => s.pdfTooLarge,
        PdfPagesFailure.storageFull => s.storageFull,
        PdfPagesFailure.busy => s.photoBusy,
        PdfPagesFailure.render => null,
        PdfPagesFailure.cancelled => s.cancelledPhoto,
        PdfPagesFailure.history => s.photoHistoryFailed,
      };
}

class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) {
    final recent = context.select((PdfToImagesCubit c) => c.state.recent);
    if (recent.isEmpty) return const SizedBox.shrink();
    final cubit = context.read<PdfToImagesCubit>();
    return RecentCopies(
      recent,
      onShare: (copy, origin) => cubit.share([copy], origin),
    );
  }
}
