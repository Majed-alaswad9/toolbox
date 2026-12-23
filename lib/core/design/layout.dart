import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

// Material's AppBar already exposes the full themed PreferredSizeWidget API.
export 'package:flutter/material.dart' show AppBar;

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
  });
  final String title;
  final Widget body;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title), actions: actions),
    body: SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSpacing.contentWidth),
          child: body,
        ),
      ),
    ),
  );
}

/// Keeps a page's main action in reach below its scrolling [child].
class AppPinnedAction extends StatefulWidget {
  const AppPinnedAction({super.key, required this.child, this.action});
  final Widget child;

  /// The button with its hints, progress and failures, which would otherwise
  /// appear out of sight. Once it is gone the page returns to its top, where
  /// results are shown.
  final Widget? action;

  @override
  State<AppPinnedAction> createState() => _AppPinnedActionState();
}

class _AppPinnedActionState extends State<AppPinnedAction> {
  @override
  void didUpdateWidget(AppPinnedAction old) {
    super.didUpdateWidget(old);
    if (old.action == null || widget.action != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final scroll = PrimaryScrollController.maybeOf(context);
      if (scroll != null && scroll.hasClients) scroll.jumpTo(0);
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: widget.child),
        if (widget.action case final action?)
          ConstrainedBox(
            // Large text or an open keyboard must not hide the page.
            constraints: BoxConstraints(maxHeight: box.maxHeight / 2),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: context.colors.outlineVariant),
                ),
              ),
              child: SingleChildScrollView(
                primary: false,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: action,
              ),
            ),
          ),
      ],
    ),
  );
}

enum TextRole { display, headline, title, body, hint, label, code }

class AppText extends StatelessWidget {
  const AppText(
    this.text, {
    super.key,
    this.role = TextRole.body,
    this.color,
    this.maxLines,
    this.align,
    this.heading,
  });
  final String text;
  final TextRole role;
  final Color? color;
  final int? maxLines;
  final TextAlign? align;

  /// Read out as a heading, so screen readers can jump between sections.
  /// Titles are headings unless this is false, as for values and links.
  final bool? heading;
  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final style = switch (role) {
      TextRole.display => type.displayMedium,
      TextRole.headline => type.headlineMedium,
      TextRole.title => type.titleMedium,
      TextRole.body || TextRole.hint => type.bodyMedium,
      TextRole.label => type.labelLarge,
      TextRole.code => type.titleMedium?.copyWith(
        fontFamily: AppTypography.codeFamily,
        height: 1.5,
      ),
    };
    final content = Text(
      text,
      style: style?.copyWith(
        color:
            color ??
            (role == TextRole.hint ? context.colors.onSurfaceVariant : null),
      ),
      textAlign: align,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
    return heading ?? role == TextRole.title
        // A container keeps neighbouring text out of the heading.
        ? Semantics(container: true, header: true, child: content)
        : content;
  }
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = AppSpacing.gutter,
  });
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    // Outlined by the card theme, flat in both modes.
    return Card(
      clipBehavior: onTap == null ? Clip.none : Clip.antiAlias,
      child: onTap == null
          ? content
          : Semantics(
              button: true,
              child: InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                child: content,
              ),
            ),
    );
  }
}

class AppGlyph extends StatelessWidget {
  const AppGlyph(this.icon, {super.key});
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    width: AppSpacing.iconTile,
    height: AppSpacing.iconTile,
    decoration: BoxDecoration(
      color: context.colors.primaryContainer,
      borderRadius: AppRadius.control,
    ),
    child: Icon(icon, color: context.colors.onPrimaryContainer),
  );
}
