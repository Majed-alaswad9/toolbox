import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../l10n/generated/app_localizations.dart';
import 'controls.dart';
import 'feedback.dart';
import 'layout.dart';
import 'tokens.dart';

class AppFilePicker extends StatelessWidget {
  const AppFilePicker({super.key, required this.onPick, this.busy = false});
  final VoidCallback onPick;
  final bool busy;
  @override
  Widget build(BuildContext context) => busy
      ? const AppLoading()
      : AppButton(
          context.l10n.chooseFile,
          icon: Icons.folder_open_rounded,
          onPressed: onPick,
        );
}

extension FileSizes on AppLocalizations {
  /// Decimal units, matching how Android and iOS report file sizes.
  String fileSize(int count) => switch (count) {
    < 1000 => bytes(count),
    < 999950 => kilobytes(count / 1000),
    < 999950000 => megabytes(count / 1000000),
    _ => gigabytes(count / 1000000000),
  };
}

class AppFilePreview extends StatelessWidget {
  const AppFilePreview({
    super.key,
    required this.name,
    required this.bytes,
    this.thumbnail,
    this.detail,
  });
  final String name;
  final int bytes;
  final Widget? thumbnail;

  /// One more fact after the file size, such as image dimensions.
  final String? detail;
  @override
  Widget build(BuildContext context) => Row(
    spacing: AppSpacing.md,
    children: [
      thumbnail ?? const AppGlyph(Icons.insert_drive_file_outlined),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(name, role: TextRole.label, maxLines: 2),
            AppText(
              [context.l10n.fileSize(bytes), ?detail].join(' · '),
              role: TextRole.hint,
            ),
          ],
        ),
      ),
    ],
  );
}

/// A saved picture at its own proportions, no taller than
/// [AppSpacing.preview]. Animated GIF and WebP files play.
class AppPicturePreview extends StatelessWidget {
  const AppPicturePreview({
    super.key,
    required this.file,
    required this.aspectRatio,
  });
  final File file;
  final double aspectRatio;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: AppSpacing.preview),
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: ClipRRect(
          borderRadius: AppRadius.control,
          child: Image.file(
            file,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            errorBuilder: (context, _, _) =>
                ColoredBox(color: context.colors.surfaceContainerHighest),
          ),
        ),
      ),
    ),
  );
}

class AppFileCard extends StatelessWidget {
  const AppFileCard({
    super.key,
    required this.preview,
    this.onRemove,
    this.onTap,
  });
  final AppFilePreview preview;
  final VoidCallback? onRemove;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    child: Row(
      children: [
        Expanded(child: preview),
        if (onRemove != null)
          AppIconButton(
            Icons.close_rounded,
            tooltip: context.l10n.remove,
            onPressed: onRemove,
          ),
      ],
    ),
  );
}

class BeforeAfterPreview extends StatefulWidget {
  const BeforeAfterPreview({
    super.key,
    required this.before,
    required this.after,
    this.aspectRatio = 1.8,
  });
  final Widget before;
  final Widget after;
  final double aspectRatio;

  @override
  State<BeforeAfterPreview> createState() => _BeforeAfterPreviewState();
}

class _BeforeAfterPreviewState extends State<BeforeAfterPreview> {
  final _fraction = ValueNotifier<double>(0.5);

  @override
  void dispose() {
    _fraction.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ClipRRect(
        borderRadius: AppRadius.control,
        child: AspectRatio(
          aspectRatio: widget.aspectRatio,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(child: widget.after),
              ValueListenableBuilder(
                valueListenable: _fraction,
                child: RepaintBoundary(child: widget.before),
                builder: (context, fraction, child) => Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRect(
                      clipper: _RevealClipper(
                        fraction,
                        Directionality.of(context),
                      ),
                      child: child,
                    ),
                    Align(
                      alignment: AlignmentDirectional(fraction * 2 - 1, 0),
                      child: VerticalDivider(
                        width: 2,
                        thickness: 2,
                        color: context.colors.surface,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ValueListenableBuilder(
        valueListenable: _fraction,
        builder: (context, value, _) => AppSlider(
          label: context.l10n.reveal,
          value: value,
          onChanged: (value) => _fraction.value = value,
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: AppText(context.l10n.before, role: TextRole.label)),
          Flexible(
            child: AppText(
              context.l10n.after,
              role: TextRole.label,
              align: TextAlign.end,
            ),
          ),
        ],
      ),
    ],
  );
}

class _RevealClipper extends CustomClipper<Rect> {
  const _RevealClipper(this.fraction, this.direction);
  final double fraction;
  final TextDirection direction;
  @override
  Rect getClip(Size size) => Rect.fromLTWH(
    direction == TextDirection.ltr ? 0 : size.width * (1 - fraction),
    0,
    size.width * fraction,
    size.height,
  );
  @override
  bool shouldReclip(_RevealClipper oldClipper) =>
      fraction != oldClipper.fraction || direction != oldClipper.direction;
}
