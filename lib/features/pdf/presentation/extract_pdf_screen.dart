import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../domain/pdf_extract.dart';
import '../domain/pdf_reorder.dart';
import 'extract_pdf_cubit.dart';
import 'images_to_pdf_cubit.dart' show PdfPhase;

class ExtractPdfScreen extends StatelessWidget {
  const ExtractPdfScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.extractPdf,
    body: BlocBuilder<ExtractPdfCubit, ExtractPdfState>(
      buildWhen: (a, b) =>
          (a.file == null) != (b.file == null) ||
          (a.copy == null) != (b.copy == null) ||
          (a.phase == PdfPhase.loading) != (b.phase == PdfPhase.loading),
      builder: (context, state) {
        if (state.phase == PdfPhase.loading) return const AppLoading();
        if (state.file == null) {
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
          action: state.copy == null ? const _Action() : null,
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
              const SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                sliver: _Grid(),
              ),
              SliverPadding(
                padding: AppSpacing.gutter,
                sliver: SliverList.list(children: const [_Recent()]),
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
    final picking = context.select(
      (ExtractPdfCubit c) => c.state.phase == PdfPhase.picking,
    );
    return AppCard(
      child: AppEmptyView(
        message: s.extractPdfHelp,
        icon: Icons.content_cut_rounded,
        action: picking
            ? const AppLoading()
            : AppButton(
                s.pdfChoose,
                icon: Icons.file_open_outlined,
                onPressed: context.read<ExtractPdfCubit>().pick,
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
      (ExtractPdfCubit c) => (c.state.file, c.state.phase),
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
          if (file.signed)
            AppText(s.pdfReorderSigned, color: context.colors.error),
          if (phase == PdfPhase.picking)
            const AppLoading()
          else
            AppTextButton(
              s.pdfChooseAnother,
              onPressed: phase == PdfPhase.idle
                  ? context.read<ExtractPdfCubit>().pick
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
    final cubit = context.read<ExtractPdfCubit>();
    final (count, total, canEdit) = context.select(
      (ExtractPdfCubit c) =>
          (c.state.selected.length, c.state.total, c.state.canEdit),
    );
    final all = count == total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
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
              onPressed: !canEdit
                  ? null
                  : all
                  ? cubit.selectNone
                  : cubit.selectAll,
            ),
          ],
        ),
        AppText(s.pdfExtractTip, role: TextRole.hint),
        const _Ranges(),
      ],
    );
  }
}

/// The page ranges field. It owns its controller and follows the
/// selection when pages are tapped.
class _Ranges extends StatefulWidget {
  const _Ranges();

  @override
  State<_Ranges> createState() => _RangesState();
}

class _RangesState extends State<_Ranges> {
  late final TextEditingController _controller = TextEditingController(
    text: context.read<ExtractPdfCubit>().state.ranges,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ExtractPdfCubit>();
    final (error, total, canEdit) = context.select(
      (ExtractPdfCubit c) =>
          (c.state.rangeError, c.state.total, c.state.canEdit),
    );
    return BlocListener<ExtractPdfCubit, ExtractPdfState>(
      listenWhen: (a, b) => a.ranges != b.ranges,
      listener: (context, state) {
        // Typed text is already there; only taps and buttons rewrite it.
        if (state.ranges == _controller.text) return;
        _controller.value = TextEditingValue(
          text: state.ranges,
          selection: TextSelection.collapsed(offset: state.ranges.length),
        );
      },
      child: AppTextField(
        label: s.pdfExtractRanges,
        controller: _controller,
        onChanged: cubit.typeRanges,
        enabled: canEdit,
        autocorrect: false,
        action: TextInputAction.done,
        // Page numbers and ranges read left to right in any language.
        textDirection: TextDirection.ltr,
        error: switch (error) {
          null => null,
          PageRangeError.invalid => s.pdfExtractInvalid,
          PageRangeError.outOfRange => s.pdfExtractOutOfRange(total),
        },
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid();

  @override
  Widget build(BuildContext context) {
    final total = context.select((ExtractPdfCubit c) => c.state.total);
    return SliverGrid.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: AppSpacing.pageCell,
        mainAxisSpacing: AppSpacing.sm,
        crossAxisSpacing: AppSpacing.sm,
        childAspectRatio: 3 / 4,
      ),
      itemCount: total,
      itemBuilder: (context, page) => _PageCell(page, key: ValueKey(page)),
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
    final cubit = context.read<ExtractPdfCubit>();
    final (selected, image, failed, canEdit) = context.select(
      (ExtractPdfCubit c) => (
        c.state.selected.contains(page),
        c.state.thumbnails.images[page],
        c.state.thumbnails.failed.contains(page),
        c.state.canEdit,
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
    void Function()? onTap = canEdit ? () => cubit.toggle(page) : null;
    return Semantics(
      selected: selected,
      button: true,
      label: s.pdfPage(page + 1),
      excludeSemantics: true,
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.xs),
        onTap: onTap,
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

/// The saved file, at the top of the page.
class _Result extends StatelessWidget {
  const _Result();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ExtractPdfCubit>();
    final copy = context.select((ExtractPdfCubit c) => c.state.copy);
    if (copy == null) return const SizedBox.shrink();
    final (:pdf, :pages) = copy;
    final failed = context.select(
      (ExtractPdfCubit c) => c.state.failure != null,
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
                  AppTextButton(s.pdfExtractNew, onPressed: cubit.clear),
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

/// The main button, or the progress it started, below the last failure.
class _Action extends StatelessWidget {
  const _Action();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ExtractPdfCubit>();
    final (phase, progress, canSave, failed, count, everyPage) = context.select(
      (ExtractPdfCubit c) => (
        c.state.phase,
        c.state.progress,
        c.state.canSave,
        c.state.failure != null,
        c.state.selected.length,
        c.state.everyPage,
      ),
    );
    if (phase
        case PdfPhase.creating || PdfPhase.cancelling || PdfPhase.committing) {
      return ProcessingProgress(
        label: switch (phase) {
          PdfPhase.cancelling => s.cancellingPhoto,
          PdfPhase.committing => s.savingPhoto,
          _ => s.pdfReorderSaving,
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
          s.pdfExtractSave,
          icon: Icons.save_alt_rounded,
          onPressed: canSave ? cubit.save : null,
        ),
        if (count == 0)
          AppText(s.pdfExtractNone, role: TextRole.hint)
        else if (everyPage)
          AppText(s.pdfExtractEvery, role: TextRole.hint),
      ],
    );
  }
}

class _Messages extends StatelessWidget {
  const _Messages();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final failure = context.select((ExtractPdfCubit c) => c.state.failure);
    if (failure == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.md),
      child: Semantics(
        liveRegion: true,
        child: switch (failure) {
          PdfReorderFailure.cancelled => AppText(
            s.cancelledPhoto,
            role: TextRole.hint,
          ),
          PdfReorderFailure.history => AppText(
            s.photoHistoryFailed,
            role: TextRole.hint,
          ),
          final failure => AppErrorView(message: _reason(s, failure)),
        },
      ),
    );
  }

  static String _reason(AppLocalizations s, PdfReorderFailure failure) =>
      switch (failure) {
        PdfReorderFailure.locked => s.pdfExtractLocked,
        PdfReorderFailure.unsupported => s.pdfUnsupported,
        PdfReorderFailure.empty => s.pdfEmpty,
        PdfReorderFailure.tooBig => s.pdfExtractTooBig(
          s.fileSize(pdfReorderFileBytes),
        ),
        PdfReorderFailure.tooManyPages => s.pdfExtractTooMany(
          pdfReorderPageLimit,
        ),
        PdfReorderFailure.tooLarge => s.pdfReorderTooLarge,
        PdfReorderFailure.read => s.fileFailed,
        PdfReorderFailure.storageFull => s.storageFull,
        PdfReorderFailure.busy => s.photoBusy,
        PdfReorderFailure.cancelled => s.cancelledPhoto,
        PdfReorderFailure.save => s.pdfReorderFailed,
        PdfReorderFailure.history => s.photoHistoryFailed,
      };
}

class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ExtractPdfCubit>();
    final recent = context.select((ExtractPdfCubit c) => c.state.recent);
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
