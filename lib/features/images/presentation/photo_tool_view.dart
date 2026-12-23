import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../domain/photo.dart';
import 'photo_tool_cubit.dart';

typedef PhotoTool = PhotoToolCubit<Object?>;
typedef PhotoToolStatus = PhotoToolState<Object?>;

/// The page shared by single-photo tools. Each tool supplies its options and
/// describes its outcome.
class PhotoToolView extends StatelessWidget {
  const PhotoToolView({
    super.key,
    required this.cubit,
    required this.title,
    required this.action,
    required this.actionIcon,
    required this.working,
    required this.options,
    required this.outcome,
    this.editor,
    this.onBatch,
    this.transparentResult = false,
  });
  final bool transparentResult;
  final PhotoTool cubit;
  final String title;
  final String action;
  final IconData actionIcon;

  /// Progress text while the photo is being processed.
  final String working;
  final Widget Function(bool enabled) options;
  final Widget Function(Photo source, SavedPhoto copy) outcome;

  /// Replaces the selected photo's preview, for tools that work on it
  /// directly. [enabled] is false while the photo is processed.
  final Widget Function(Photo source, bool enabled)? editor;

  /// Opens the same tool for several photos.
  final VoidCallback? onBatch;

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: title,
    // Options and progress have their own selectors further down.
    body: BlocBuilder<PhotoTool, PhotoToolStatus>(
      bloc: cubit,
      buildWhen: (before, after) =>
          before.phase != after.phase ||
          before.source != after.source ||
          before.failure != after.failure,
      builder: (context, state) => switch (state.phase) {
        PhotoPhase.loading => const AppLoading(),
        PhotoPhase.done => _Page(
          // A new scroll position keeps the result title on screen.
          key: const ValueKey(PhotoPhase.done),
          children: [
            _Result(
              transparentResult: transparentResult,
              cubit: cubit,
              source: state.source!,
              copy: state.recent.first,
              outcome: outcome(state.source!, state.recent.first),
            ),
          ],
        ),
        _ when state.source == null => _Page(
          children: [
            _ChoosePhoto(
              anyFormat: cubit.anyFormat,
              onBatch: onBatch,
              onPick: state.phase == PhotoPhase.picking ? null : cubit.pick,
            ),
            if (state.failure case final failure?)
              PhotoFailureView(failure, anyFormat: cubit.anyFormat),
            if (state.recent.isNotEmpty)
              RecentCopies(state.recent, onShare: cubit.share),
          ],
        ),
        _ => _Page(
          action: _Action(
            cubit: cubit,
            label: action,
            icon: actionIcon,
            working: working,
            failure: state.failure,
            processing: state.processing,
          ),
          children: [
            _SelectedPhoto(
              source: state.source!,
              onRemove: state.phase == PhotoPhase.ready ? cubit.clear : null,
              editor: editor?.call(
                state.source!,
                state.phase == PhotoPhase.ready,
              ),
            ),
            if (!state.processing) ...[
              AppCard(child: options(state.phase == PhotoPhase.ready)),
              _ChangePhoto(
                cubit: cubit,
                busy: state.phase == PhotoPhase.picking,
              ),
            ],
          ],
        ),
      },
    ),
  );
}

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
        spacing: AppSpacing.lg,
        children: children,
      ),
    ),
  );
}

class _ChoosePhoto extends StatelessWidget {
  const _ChoosePhoto({
    required this.onPick,
    required this.anyFormat,
    required this.onBatch,
  });
  final bool anyFormat;
  final VoidCallback? onBatch;

  /// Null while the picker is open.
  final Future<void> Function({bool fromFiles})? onPick;

  @override
  Widget build(BuildContext context) => AppCard(
    child: AppEmptyView(
      icon: Icons.add_photo_alternate_outlined,
      message: anyFormat ? context.l10n.convertHelp : context.l10n.photoHelp,
      action: onPick == null
          ? const AppLoading()
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppButton(
                  context.l10n.choosePhoto,
                  icon: Icons.photo_library_outlined,
                  onPressed: onPick,
                ),
                if (anyFormat)
                  AppTextButton(
                    context.l10n.chooseImageFile,
                    onPressed: () => onPick!(fromFiles: true),
                  ),
                if (onBatch != null)
                  AppTextButton(context.l10n.severalPhotos, onPressed: onBatch),
              ],
            ),
    ),
  );
}

class _SelectedPhoto extends StatelessWidget {
  const _SelectedPhoto({
    required this.source,
    required this.onRemove,
    this.editor,
  });
  final Photo source;
  final VoidCallback? onRemove;
  final Widget? editor;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.md,
    children: [
      editor ?? _PhotoPreview(source: source),
      AppFileCard(
        preview: AppFilePreview(
          name: source.name ?? context.l10n.selectedPhoto,
          bytes: source.bytes,
          detail: context.l10n.photoSize(source.size),
          thumbnail: const AppGlyph(Icons.image_outlined),
        ),
        onRemove: onRemove,
      ),
    ],
  );
}

class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({required this.source});
  final Photo source;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: AppRadius.card,
    child: AspectRatio(
      aspectRatio: _previewRatio,
      child: ColoredBox(
        color: context.colors.surfaceContainerHighest,
        child: PhotoImage(MemoryImage(source.preview)),
      ),
    ),
  );
}

/// The main button, or the progress it started, below the last failure.
class _Action extends StatelessWidget {
  const _Action({
    required this.cubit,
    required this.label,
    required this.icon,
    required this.working,
    required this.failure,
    required this.processing,
  });
  final PhotoTool cubit;
  final String label;
  final IconData icon;
  final String working;
  final PhotoFailure? failure;
  final bool processing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.md,
    children: [
      if (failure case final failure?)
        PhotoFailureView(failure, anyFormat: cubit.anyFormat),
      if (processing)
        _Progress(cubit: cubit, working: working)
      else
        BlocSelector<PhotoTool, PhotoToolStatus, bool>(
          bloc: cubit,
          selector: (_) => cubit.canRun,
          builder: (context, enabled) => AppButton(
            label,
            icon: icon,
            onPressed: enabled ? cubit.run : null,
          ),
        ),
    ],
  );
}

class _ChangePhoto extends StatelessWidget {
  const _ChangePhoto({required this.cubit, required this.busy});
  final PhotoTool cubit;
  final bool busy;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.md,
    children: [
      AppTextButton(
        context.l10n.changePhoto,
        onPressed: busy ? null : cubit.pick,
      ),
      if (cubit.anyFormat)
        AppTextButton(
          context.l10n.chooseImageFile,
          onPressed: busy ? null : () => cubit.pick(fromFiles: true),
        ),
    ],
  );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.cubit, required this.working});
  final PhotoTool cubit;
  final String working;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return BlocSelector<PhotoTool, PhotoToolStatus, (PhotoPhase, double?)>(
      bloc: cubit,
      selector: (state) => (state.phase, state.progress),
      builder: (context, status) {
        final (phase, progress) = status;
        final cancellable =
            phase == PhotoPhase.encoding || phase == PhotoPhase.saving;
        return ProcessingProgress(
          label: switch (phase) {
            PhotoPhase.saving => strings.savingPhoto,
            PhotoPhase.committing => strings.finishingPhoto,
            PhotoPhase.cancelling => strings.cancellingPhoto,
            _ => working,
          },
          value: progress,
          onCancel: cancellable ? cubit.cancel : null,
        );
      },
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({
    required this.cubit,
    required this.source,
    required this.copy,
    required this.outcome,
    required this.transparentResult,
  });
  final bool transparentResult;
  final PhotoTool cubit;
  final Photo source;
  final SavedPhoto copy;
  final Widget outcome;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return AppCard(
      child: ProcessingResultView(
        title: strings.savedInApp,
        action: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            Builder(
              builder: (context) => AppButton(
                strings.shareCopy,
                icon: Icons.ios_share_rounded,
                onPressed: () =>
                    shareFrom(context, (origin) => cubit.share(copy, origin)),
              ),
            ),
            AppTextButton(strings.anotherPhoto, onPressed: cubit.clear),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            BeforeAfterPreview(
              aspectRatio: _previewRatio,
              before: ColoredBox(
                color: context.colors.surfaceContainerHighest,
                child: PhotoImage(MemoryImage(source.preview)),
              ),
              after: ColoredBox(
                color: context.colors.surfaceContainerHighest,
                child: transparentResult
                    ? Center(
                        child: AspectRatio(
                          aspectRatio: source.size.width / source.size.height,
                          child: ClipRect(
                            child: CustomPaint(
                              painter: _TransparencyGrid(
                                context.colors.surface,
                              ),
                              child: PhotoImage(savedImage(copy, _previewEdge)),
                            ),
                          ),
                        ),
                      )
                    : PhotoImage(savedImage(copy, _previewEdge)),
              ),
            ),
            outcome,
          ],
        ),
      ),
    );
  }
}

class _TransparencyGrid extends CustomPainter {
  const _TransparencyGrid(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    const side = AppSpacing.md;
    final paint = Paint()..color = color;
    for (var row = 0; row * side < size.height; row++) {
      for (var x = (row % 2) * side; x < size.width; x += side * 2) {
        canvas.drawRect(Rect.fromLTWH(x, row * side, side, side), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_TransparencyGrid old) => color != old.color;
}

class RecentCopies extends StatelessWidget {
  const RecentCopies(this.recent, {super.key, required this.onShare});
  final List<SavedPhoto> recent;
  final Future<bool> Function(SavedPhoto copy, ShareOrigin origin) onShare;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        AppText(context.l10n.recentCopies, role: TextRole.title),
        for (final copy in recent)
          AppCard(
            key: ValueKey(copy.path),
            child: Row(
              children: [
                Expanded(
                  child: AppFilePreview(
                    name: copy.name,
                    bytes: copy.bytes,
                    thumbnail: ClipRRect(
                      borderRadius: AppRadius.control,
                      child: SizedBox.square(
                        dimension: AppSpacing.iconTile,
                        child: PhotoImage(
                          savedImage(copy, thumbnailEdge),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ),
                Builder(
                  builder: (context) => AppIconButton(
                    Icons.ios_share_rounded,
                    tooltip: context.l10n.shareCopy,
                    onPressed: () =>
                        shareFrom(context, (origin) => onShare(copy, origin)),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class PhotoFailureView extends StatelessWidget {
  const PhotoFailureView(this.failure, {super.key, required this.anyFormat});
  final PhotoFailure failure;
  final bool anyFormat;

  @override
  Widget build(BuildContext context) {
    final message = anyFormat && failure == PhotoFailure.unsupported
        ? context.l10n.convertUnsupported
        : photoFailureMessage(context.l10n, failure);
    // Cancelling is the user's own choice, so it is not styled as an error.
    return failure == PhotoFailure.cancelled
        ? Semantics(
            liveRegion: true,
            child: AppText(message, role: TextRole.hint),
          )
        : AppErrorView(message: message);
  }
}

String photoFailureMessage(AppLocalizations strings, PhotoFailure failure) =>
    switch (failure) {
      PhotoFailure.unsupported => strings.photoUnsupported,
      PhotoFailure.tooLarge => strings.photoTooLarge,
      PhotoFailure.storageFull => strings.storageFull,
      PhotoFailure.busy => strings.photoBusy,
      PhotoFailure.cancelled => strings.cancelledPhoto,
      PhotoFailure.noReduction => strings.photoNotSmaller,
      PhotoFailure.targetSize => strings.workflowTooSmall,
      PhotoFailure.read => strings.fileFailed,
      PhotoFailure.process => strings.photoProcessFailed,
      PhotoFailure.noSubject => strings.noSubject,
      PhotoFailure.noText => strings.ocrNoText,
      PhotoFailure.noCamera => strings.noCamera,
      PhotoFailure.history => strings.photoHistoryFailed,
    };

/// Two facts about the original and the copy, under the comparison.
class PhotoComparison extends StatelessWidget {
  const PhotoComparison({super.key, required this.before, required this.after});
  final String before;
  final String after;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: AppSpacing.lg,
    children: [
      AppText(before, role: TextRole.hint),
      AppText(after, role: TextRole.hint),
    ],
  );
}

extension PhotoSizes on AppLocalizations {
  /// Isolated as left-to-right, or Arabic text would show the height first.
  String photoSize(PixelSize size) =>
      '\u2066${dimensions(size.width, size.height)}\u2069';
}

extension PhotoFormatNames on AppLocalizations {
  String formatName(PhotoFormat format) => switch (format) {
    PhotoFormat.jpeg => jpegFormat,
    PhotoFormat.png => pngFormat,
    PhotoFormat.heif => heifFormat,
    PhotoFormat.gif => gifFormat,
    PhotoFormat.webp => webpFormat,
    PhotoFormat.avif => avifFormat,
    PhotoFormat.svg => svgFormat,
    PhotoFormat.bmp => bmpFormat,
    PhotoFormat.tiff => tiffFormat,
  };
}

class PhotoImage extends StatelessWidget {
  const PhotoImage(this.image, {super.key, this.fit = BoxFit.contain});
  final ImageProvider image;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => Image(
    image: image,
    fit: fit,
    gaplessPlayback: true,
    semanticLabel: context.l10n.photoPreview,
    errorBuilder: (context, _, _) => Center(
      child: Icon(
        Icons.broken_image_outlined,
        color: context.colors.onSurfaceVariant,
      ),
    ),
  );
}

const _previewRatio = 4 / 3;
const _previewEdge = 960;
const thumbnailEdge = 144;

/// Decode at display size. Saved copies can be 4,096 px wide.
ImageProvider savedImage(SavedPhoto copy, int edge) => ResizeImage(
  FileImage(File(copy.previewPath)),
  width: edge,
  height: edge,
  policy: ResizeImagePolicy.fit,
);

/// Anchors the share sheet to the widget at [context], as iPad requires.
Future<void> shareFrom(
  BuildContext context,
  Future<bool> Function(ShareOrigin origin) share,
) async {
  final box = context.findRenderObject()! as RenderBox;
  final origin = box.localToGlobal(Offset.zero);
  final shared = await share((
    x: origin.dx,
    y: origin.dy,
    width: box.size.width,
    height: box.size.height,
  ));
  if (!shared && context.mounted) {
    AppSnackbar.show(context, context.l10n.photoShareFailed);
  }
}
