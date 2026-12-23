import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../domain/pdf_reorder.dart';
import 'images_to_pdf_cubit.dart' show PdfPhase;
import 'reorder_pdf_cubit.dart';

class ReorderPdfScreen extends StatelessWidget {
  const ReorderPdfScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.reorderPdf,
    body: BlocBuilder<ReorderPdfCubit, ReorderPdfState>(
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
                  children: const [_Result(), _File(), gap, _Toolbar()],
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
      (ReorderPdfCubit c) => c.state.phase == PdfPhase.picking,
    );
    return AppCard(
      child: AppEmptyView(
        message: s.reorderPdfHelp,
        icon: Icons.low_priority_rounded,
        action: picking
            ? const AppLoading()
            : AppButton(
                s.pdfChoose,
                icon: Icons.file_open_outlined,
                onPressed: context.read<ReorderPdfCubit>().pick,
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
      (ReorderPdfCubit c) => (c.state.file, c.state.phase),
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
                  ? context.read<ReorderPdfCubit>().pick
                  : null,
            ),
        ],
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ReorderPdfCubit>();
    final (count, total, canEdit, changed) = context.select(
      (ReorderPdfCubit c) => (
        c.state.pages.length,
        c.state.file?.pages.length ?? 0,
        c.state.canEdit,
        c.state.changed,
      ),
    );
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
                  count == total
                      ? s.pdfSummary(count)
                      : s.pdfReorderKept(count, total),
                  role: TextRole.title,
                  heading: false,
                ),
              ),
            ),
            AppTextButton(
              s.pdfReverse,
              onPressed: canEdit && count > 1 ? cubit.reverse : null,
            ),
            AppTextButton(
              s.pdfReset,
              onPressed: canEdit && changed ? cubit.reset : null,
            ),
          ],
        ),
        AppText(s.pdfReorderTip, role: TextRole.hint),
      ],
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid();

  @override
  Widget build(BuildContext context) {
    final pages = context.select((ReorderPdfCubit c) => c.state.pages);
    return SliverGrid.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: AppSpacing.pageCell,
        mainAxisSpacing: AppSpacing.sm,
        crossAxisSpacing: AppSpacing.sm,
        childAspectRatio: 3 / 4,
      ),
      itemCount: pages.length,
      itemBuilder: (context, index) => _PageTile(
        index: index,
        edit: pages[index],
        count: pages.length,
        // The tile follows its page when the order changes.
        key: ValueKey(pages[index].page),
      ),
    );
  }
}

enum _PageAction { turnLeft, turnRight, first, earlier, later, last, delete }

class _PageTile extends StatefulWidget {
  const _PageTile({
    required this.index,
    required this.edit,
    required this.count,
    super.key,
  });
  final int index;
  final PdfPageEdit edit;
  final int count;

  @override
  State<_PageTile> createState() => _PageTileState();
}

/// Holds the edge scroller while the page is dragged, and keeps the tile
/// alive when the drag scrolls it out of view, so the drag can finish.
class _PageTileState extends State<_PageTile>
    with AutomaticKeepAliveClientMixin {
  EdgeDraggingAutoScroller? _scroller;
  bool _dragging = false;

  @override
  bool get wantKeepAlive => _dragging;

  void _started() {
    _scroller = EdgeDraggingAutoScroller(
      Scrollable.of(context),
      velocityScalar: _autoScrollSpeed,
    );
    _dragging = true;
    updateKeepAlive();
  }

  void _ended() {
    _scroller?.stopAutoScroll();
    _scroller = null;
    if (!mounted) return;
    _dragging = false;
    updateKeepAlive();
  }

  @override
  void dispose() {
    _scroller?.stopAutoScroll();
    super.dispose();
  }

  Future<void> _menu(BuildContext context) async {
    final s = context.l10n;
    final cubit = context.read<ReorderPdfCubit>();
    final index = widget.index, count = widget.count;
    final action = await AppBottomSheet.show<_PageAction>(
      context,
      (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppText(s.pdfPage(index + 1), role: TextRole.title),
          const SizedBox(height: AppSpacing.sm),
          for (final (action, icon, label, enabled)
              in <(_PageAction, IconData, String, bool)>[
                (
                  _PageAction.turnLeft,
                  Icons.rotate_left_rounded,
                  s.pdfTurnLeft,
                  true,
                ),
                (
                  _PageAction.turnRight,
                  Icons.rotate_right_rounded,
                  s.pdfTurnRight,
                  true,
                ),
                (
                  _PageAction.first,
                  Icons.first_page_rounded,
                  s.pdfMoveFirst,
                  index > 0,
                ),
                (
                  _PageAction.earlier,
                  Icons.chevron_left_rounded,
                  s.pdfMoveEarlier,
                  index > 0,
                ),
                (
                  _PageAction.later,
                  Icons.chevron_right_rounded,
                  s.pdfMoveLater,
                  index < count - 1,
                ),
                (
                  _PageAction.last,
                  Icons.last_page_rounded,
                  s.pdfMoveLast,
                  index < count - 1,
                ),
                (
                  _PageAction.delete,
                  Icons.delete_outline_rounded,
                  count > 1 ? s.pdfDeletePage : s.pdfLastPage,
                  count > 1,
                ),
              ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: enabled,
              leading: Icon(icon),
              title: Text(label),
              onTap: () => Navigator.pop(context, action),
            ),
        ],
      ),
    );
    if (action == null || cubit.isClosed) return;
    _apply(cubit, action);
  }

  void _apply(ReorderPdfCubit cubit, _PageAction action) {
    final index = widget.index;
    switch (action) {
      case _PageAction.turnLeft:
        cubit.rotate(index, -1);
      case _PageAction.turnRight:
        cubit.rotate(index, 1);
      case _PageAction.first:
        cubit.move(index, 0);
      case _PageAction.earlier:
        cubit.move(index, index - 1);
      case _PageAction.later:
        cubit.move(index, index + 1);
      case _PageAction.last:
        cubit.move(index, widget.count - 1);
      case _PageAction.delete:
        cubit.remove(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = context.l10n;
    final cubit = context.read<ReorderPdfCubit>();
    final index = widget.index, edit = widget.edit, count = widget.count;
    final (image, failed, canEdit) = context.select(
      (ReorderPdfCubit c) => (
        c.state.thumbnails.images[edit.page],
        c.state.thumbnails.failed.contains(edit.page),
        c.state.canEdit,
      ),
    );
    // Only tiles that are built ask, so long PDFs draw what is on screen.
    if (image == null && !failed) cubit.requestThumbnail(edit.page);
    final face = _PageFace(
      position: index + 1,
      edit: edit,
      image: image,
      failed: failed,
    );
    final label = [
      s.pdfPage(index + 1),
      if (edit.page != index) s.pdfPageWas(edit.page + 1),
      if (edit.turns != 0) s.pdfPageTurned(edit.turns * 90),
    ].join(', ');
    void Function()? action(_PageAction action, bool enabled) =>
        canEdit && enabled ? () => _apply(cubit, action) : null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final target = DragTarget<int>(
          onWillAcceptWithDetails: (details) => details.data != index,
          onAcceptWithDetails: (details) => cubit.move(details.data, index),
          builder: (context, candidates, _) => AppCard(
            padding: const EdgeInsets.all(AppSpacing.xs),
            onTap: canEdit ? () => _menu(context) : null,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: AppRadius.control,
                border: candidates.isEmpty
                    ? null
                    : Border.all(color: context.colors.primary, width: 2),
              ),
              child: face,
            ),
          ),
        );
        return Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          onTap: canEdit ? () => _menu(context) : null,
          customSemanticsActions: {
            for (final (name, callback) in [
              (s.pdfMoveEarlier, action(_PageAction.earlier, index > 0)),
              (s.pdfMoveLater, action(_PageAction.later, index < count - 1)),
              (s.pdfTurnRight, action(_PageAction.turnRight, true)),
              (s.pdfDeletePage, action(_PageAction.delete, count > 1)),
            ])
              CustomSemanticsAction(label: name): ?callback,
          },
          child: !canEdit
              ? target
              : LongPressDraggable<int>(
                  data: index,
                  onDragStarted: _started,
                  onDragUpdate: (details) =>
                      _scroller?.startAutoScrollIfNecessary(
                        Rect.fromCenter(
                          center: details.globalPosition,
                          width: constraints.maxWidth,
                          height: constraints.maxHeight,
                        ),
                      ),
                  onDragEnd: (_) => _ended(),
                  onDraggableCanceled: (_, _) => _ended(),
                  onDragCompleted: _ended,
                  feedback: _Lifted(size: constraints.biggest, child: face),
                  childWhenDragging: Opacity(opacity: .3, child: target),
                  child: target,
                ),
        );
      },
    );
  }
}

/// Speed of the scroll while a page is held near an edge, like
/// ReorderableListView's.
const _autoScrollSpeed = 50.0;

/// The page under the finger while it is dragged. Built from plain values,
/// because the drag overlay sits above the screen's providers.
class _Lifted extends StatelessWidget {
  const _Lifted({required this.size, required this.child});
  final Size size;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
    size: size,
    child: Material(
      elevation: 6,
      borderRadius: AppRadius.card,
      color: context.colors.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: child,
      ),
    ),
  );
}

class _PageFace extends StatelessWidget {
  const _PageFace({
    required this.position,
    required this.edit,
    required this.image,
    required this.failed,
  });
  final int position;
  final PdfPageEdit edit;
  final Uint8List? image;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final colors = context.colors;
    final image = this.image;
    final Widget preview = image != null
        ? RotatedBox(
            quarterTurns: edit.turns,
            child: Image.memory(
              image,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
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
    final moved = edit.page + 1 != position;
    return Column(
      spacing: AppSpacing.xs,
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: AppRadius.control,
            child: ColoredBox(
              color: colors.surfaceContainerHighest,
              child: Center(child: preview),
            ),
          ),
        ),
        AppText(
          moved ? s.pdfPageMoved(position, edit.page + 1) : '$position',
          role: moved ? TextRole.label : TextRole.hint,
          maxLines: 1,
        ),
      ],
    );
  }
}

/// The saved file, at the top of the page.
class _Result extends StatelessWidget {
  const _Result();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ReorderPdfCubit>();
    final copy = context.select((ReorderPdfCubit c) => c.state.copy);
    if (copy == null) return const SizedBox.shrink();
    final (:pdf, :pages) = copy;
    final failed = context.select(
      (ReorderPdfCubit c) => c.state.failure != null,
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
                  AppTextButton(s.pdfReorderNew, onPressed: cubit.clear),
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
    final cubit = context.read<ReorderPdfCubit>();
    final (phase, progress, canSave, failed, changed) = context.select(
      (ReorderPdfCubit c) => (
        c.state.phase,
        c.state.progress,
        c.state.canSave,
        c.state.failure != null,
        c.state.changed,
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
          s.pdfReorderSave,
          icon: Icons.save_alt_rounded,
          onPressed: canSave ? cubit.save : null,
        ),
        if (!changed) AppText(s.pdfReorderUnchanged, role: TextRole.hint),
      ],
    );
  }
}

class _Messages extends StatelessWidget {
  const _Messages();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final failure = context.select((ReorderPdfCubit c) => c.state.failure);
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
        PdfReorderFailure.locked => s.pdfReorderLocked,
        PdfReorderFailure.unsupported => s.pdfUnsupported,
        PdfReorderFailure.empty => s.pdfEmpty,
        PdfReorderFailure.tooBig => s.pdfReorderTooBig(
          s.fileSize(pdfReorderFileBytes),
        ),
        PdfReorderFailure.tooManyPages => s.pdfReorderTooMany(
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
    final cubit = context.read<ReorderPdfCubit>();
    final recent = context.select((ReorderPdfCubit c) => c.state.recent);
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
