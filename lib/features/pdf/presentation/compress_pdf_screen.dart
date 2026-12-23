import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../domain/pdf_compress.dart';
import 'compress_pdf_cubit.dart';
import 'images_to_pdf_cubit.dart' show PdfPhase;

class CompressPdfScreen extends StatelessWidget {
  const CompressPdfScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.compressPdf,
    body: BlocBuilder<CompressPdfCubit, CompressPdfState>(
      buildWhen: (a, b) =>
          (a.file == null) != (b.file == null) ||
          (a.copy == null) != (b.copy == null) ||
          (a.phase == PdfPhase.loading) != (b.phase == PdfPhase.loading),
      builder: (context, state) {
        if (state.phase == PdfPhase.loading) return const AppLoading();
        return AppPinnedAction(
          action: state.file == null || state.copy != null
              ? null
              : const _Action(),
          child: ListView(
            padding: AppSpacing.gutter,
            children: [
              const _Result(),
              for (final section
                  in state.file == null
                      ? const [_Empty(), _Messages(), _Recent()]
                      : const [_File(), _Inside(), _Levels(), _Recent()])
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: AppSpacing.lg,
                  ),
                  child: section,
                ),
            ],
          ),
        );
      },
    ),
  );
}

final _percents = <String, NumberFormat>{};
String _percent(AppLocalizations s, double value) => _percents
    .putIfAbsent(s.localeName, () => NumberFormat.percentPattern(s.localeName))
    .format(value);

String _levelName(AppLocalizations s, PdfCompressLevel level) =>
    switch (level) {
      PdfCompressLevel.lossless => s.pdfLevelLossless,
      PdfCompressLevel.balanced => s.pdfLevelBalanced,
      PdfCompressLevel.strong => s.pdfLevelStrong,
    };

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final picking = context.select(
      (CompressPdfCubit c) => c.state.phase == PdfPhase.picking,
    );
    return AppCard(
      child: AppEmptyView(
        message: s.compressPdfHelp,
        icon: Icons.compress_rounded,
        action: picking
            ? const AppLoading()
            : AppButton(
                s.pdfChoose,
                icon: Icons.file_open_outlined,
                onPressed: context.read<CompressPdfCubit>().pick,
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
      (CompressPdfCubit c) => (c.state.file, c.state.phase),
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
            detail: s.pdfSummary(file.content.pages),
            thumbnail: const AppGlyph(Icons.picture_as_pdf_outlined),
          ),
          if (phase == PdfPhase.picking)
            const AppLoading()
          else
            AppTextButton(
              s.pdfChooseAnother,
              onPressed: phase == PdfPhase.idle
                  ? context.read<CompressPdfCubit>().pick
                  : null,
            ),
        ],
      ),
    );
  }
}

/// What the file is made of, which explains the recommended level.
class _Inside extends StatelessWidget {
  const _Inside();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final content = context.select(
      (CompressPdfCubit c) => c.state.file?.content,
    );
    if (content == null) return const SizedBox.shrink();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          AppText(s.pdfInside, role: TextRole.title),
          _Part(s.pdfPartImages, content.imageBytes, content),
          _Part(s.pdfPartFonts, content.fontBytes, content),
          _Part(s.pdfPartOther, content.otherBytes, content),
          AppText(
            [
              s.pdfImageCount(content.images),
              if (content.sharpImages > 0)
                s.pdfSharpImages(
                  content.sharpImages,
                  PdfCompressLevel.balanced.dpi!,
                ),
            ].join(' · '),
            role: TextRole.hint,
          ),
          if (content.signed) AppText(s.pdfSigned, color: context.colors.error),
        ],
      ),
    );
  }
}

class _Part extends StatelessWidget {
  const _Part(this.label, this.bytes, this.content);
  final String label;
  final int bytes;
  final PdfContent content;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final share = content.share(bytes).clamp(0.0, 1.0);
    final value = '${_percent(s, share)} · ${s.fileSize(bytes)}';
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(child: AppText(label, role: TextRole.label)),
              AppText(value, role: TextRole.hint),
            ],
          ),
          ExcludeSemantics(
            child: AppProgressIndicator(label: label, value: share),
          ),
        ],
      ),
    );
  }
}

class _Levels extends StatelessWidget {
  const _Levels();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<CompressPdfCubit>();
    final (level, recommended, idle) = context.select(
      (CompressPdfCubit c) => (
        c.state.level,
        c.state.file?.content.recommended,
        c.state.phase == PdfPhase.idle,
      ),
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          AppText(s.pdfLevel, role: TextRole.title),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final option in PdfCompressLevel.values)
                ChoiceChip(
                  label: Text(_levelName(s, option)),
                  selected: option == level,
                  onSelected: idle ? (_) => cubit.select(option) : null,
                ),
            ],
          ),
          AppText(switch (level) {
            PdfCompressLevel.lossless => s.pdfLosslessInfo,
            PdfCompressLevel.balanced => s.pdfBalancedInfo(level.dpi!),
            PdfCompressLevel.strong => s.pdfStrongInfo(level.dpi!),
          }, role: TextRole.hint),
          if (recommended != null)
            AppText(
              s.pdfRecommended(_levelName(s, recommended)),
              role: TextRole.label,
            ),
        ],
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
    final cubit = context.read<CompressPdfCubit>();
    final (copy, original) = context.select(
      (CompressPdfCubit c) => (c.state.copy, c.state.file?.bytes),
    );
    if (copy == null) return const SizedBox.shrink();
    final (:pdf, :pages) = copy;
    final failed = context.select(
      (CompressPdfCubit c) => c.state.failure != null,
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
                  AppTextButton(s.pdfCompressNew, onPressed: cubit.clear),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.sm,
                children: [
                  AppFilePreview(
                    name: pdf.name,
                    bytes: pdf.bytes,
                    detail: s.pdfSummary(pages),
                    thumbnail: const AppGlyph(Icons.picture_as_pdf_outlined),
                  ),
                  if (original != null && original > 0)
                    AppText(
                      s.pdfCompressSaved(
                        _percent(s, 1 - pdf.bytes / original),
                        s.fileSize(original),
                      ),
                      color: context.palette.success,
                    ),
                ],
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
    final cubit = context.read<CompressPdfCubit>();
    final (phase, progress, canCompress, failed) = context.select(
      (CompressPdfCubit c) => (
        c.state.phase,
        c.state.progress,
        c.state.canCompress,
        c.state.failure != null,
      ),
    );
    if (phase
        case PdfPhase.creating || PdfPhase.cancelling || PdfPhase.committing) {
      return ProcessingProgress(
        label: switch (phase) {
          PdfPhase.cancelling => s.cancellingPhoto,
          PdfPhase.committing => s.savingPhoto,
          _ => s.pdfCompressing,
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
          s.pdfCompress,
          icon: Icons.compress_rounded,
          onPressed: canCompress ? cubit.compress : null,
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
    final (failure, level) = context.select(
      (CompressPdfCubit c) => (c.state.failure, c.state.level),
    );
    return Semantics(
      liveRegion: true,
      child: switch (failure) {
        null => const SizedBox.shrink(),
        PdfCompressFailure.cancelled => AppText(
          s.cancelledPhoto,
          role: TextRole.hint,
        ),
        PdfCompressFailure.history => AppText(
          s.photoHistoryFailed,
          role: TextRole.hint,
        ),
        PdfCompressFailure.notSmaller => AppText(
          [
            s.pdfCompressNotSmaller,
            if (level != PdfCompressLevel.strong) s.pdfTryStronger,
          ].join(' '),
          role: TextRole.hint,
        ),
        final failure => AppErrorView(message: _reason(s, failure)),
      },
    );
  }

  static String _reason(AppLocalizations s, PdfCompressFailure failure) =>
      switch (failure) {
        PdfCompressFailure.locked => s.pdfCompressLocked,
        PdfCompressFailure.unsupported => s.pdfUnsupported,
        PdfCompressFailure.empty => s.pdfEmpty,
        PdfCompressFailure.tooBig => s.pdfCompressTooBig(
          s.fileSize(pdfCompressFileBytes),
        ),
        PdfCompressFailure.tooLarge => s.pdfCompressTooLarge,
        PdfCompressFailure.read => s.fileFailed,
        PdfCompressFailure.storageFull => s.storageFull,
        PdfCompressFailure.busy => s.photoBusy,
        PdfCompressFailure.cancelled => s.cancelledPhoto,
        PdfCompressFailure.notSmaller => s.pdfCompressNotSmaller,
        PdfCompressFailure.compress => s.pdfCompressFailed,
        PdfCompressFailure.history => s.photoHistoryFailed,
      };
}

class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<CompressPdfCubit>();
    final recent = context.select((CompressPdfCubit c) => c.state.recent);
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
