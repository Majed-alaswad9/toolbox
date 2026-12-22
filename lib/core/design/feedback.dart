import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../l10n/l10n.dart';
import 'controls.dart';
import 'layout.dart';
import 'tokens.dart';

class AppProgressIndicator extends StatelessWidget {
  const AppProgressIndicator({super.key, this.value, required this.label});
  final double? value;
  final String label;
  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: value,
    semanticsLabel: label,
    borderRadius: AppRadius.control,
    minHeight: AppSpacing.sm,
  );
}

class AppLoading extends StatelessWidget {
  const AppLoading({super.key, this.label});
  final String? label;
  @override
  Widget build(BuildContext context) => Center(
    child: CircularProgressIndicator(
      semanticsLabel: label ?? context.l10n.loading,
    ),
  );
}

class AppEmptyView extends StatelessWidget {
  const AppEmptyView({
    super.key,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.action,
  });
  final String message;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: AppSpacing.gutter,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.sm,
      children: [
        Icon(icon, color: context.colors.onSurfaceVariant),
        AppText(message, role: TextRole.hint, align: TextAlign.center),
        ?action,
      ],
    ),
  );
}

class AppErrorView extends StatelessWidget {
  const AppErrorView({
    super.key,
    required this.message,
    this.onRetry,
    this.actionLabel,
  });
  final String message;
  final VoidCallback? onRetry;
  final String? actionLabel;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.sm,
      children: [
        Icon(Icons.error_outline_rounded, color: context.colors.error),
        AppText(message, color: context.colors.error, align: TextAlign.center),
        if (onRetry != null)
          AppTextButton(actionLabel ?? context.l10n.retry, onPressed: onRetry),
      ],
    ),
  );
}

class ProcessingProgress extends StatelessWidget {
  const ProcessingProgress({
    super.key,
    required this.label,
    this.value,
    this.onCancel,
  });
  final String label;
  final double? value;
  final VoidCallback? onCancel;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.sm,
    children: [
      Row(
        children: [
          Expanded(child: AppText(label, role: TextRole.label)),
          if (value != null)
            AppText(_percent(context.l10n.localeName).format(value)),
        ],
      ),
      AppProgressIndicator(label: label, value: value),
      if (onCancel != null)
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: AppTextButton(context.l10n.cancel, onPressed: onCancel),
        ),
    ],
  );

  static final _formats = <String, NumberFormat>{};
  static NumberFormat _percent(String locale) =>
      _formats.putIfAbsent(locale, () => NumberFormat.percentPattern(locale));
}

class ProcessingResultView extends StatelessWidget {
  const ProcessingResultView({
    super.key,
    required this.title,
    required this.child,
    this.action,
  });
  final String title;
  final Widget child;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.md,
    children: [
      Row(
        spacing: AppSpacing.sm,
        children: [
          Icon(Icons.check_circle_rounded, color: context.palette.success),
          Expanded(child: AppText(title, role: TextRole.title)),
        ],
      ),
      child,
      ?action,
    ],
  );
}
