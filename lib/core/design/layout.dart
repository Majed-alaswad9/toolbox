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

enum TextRole { display, headline, title, body, hint, label, code }

class AppText extends StatelessWidget {
  const AppText(
    this.text, {
    super.key,
    this.role = TextRole.body,
    this.color,
    this.maxLines,
    this.align,
  });
  final String text;
  final TextRole role;
  final Color? color;
  final int? maxLines;
  final TextAlign? align;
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
    return Text(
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
          : InkWell(onTap: onTap, onLongPress: onLongPress, child: content),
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
