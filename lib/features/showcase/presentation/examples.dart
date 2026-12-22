import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';

/// The gallery owns each interactive sample independently.
class _Sample<T> extends StatefulWidget {
  const _Sample(this.initial, this.builder);
  final T initial;
  final Widget Function(T value, ValueChanged<T> update) builder;
  @override
  State<_Sample<T>> createState() => _SampleState<T>();
}

class _SampleState<T> extends State<_Sample<T>> {
  late final _current = ValueNotifier<T>(widget.initial);
  @override
  void dispose() {
    _current.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _current,
    builder: (_, value, _) =>
        widget.builder(value, (next) => _current.value = next),
  );
}

class ColorExample extends StatelessWidget {
  const ColorExample({super.key});
  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            for (final (label, color) in [
              (strings.primary, context.colors.primary),
              (strings.accent, context.palette.accent),
              (strings.success, context.palette.success),
              (strings.error, context.colors.error),
            ])
              Column(
                spacing: AppSpacing.xs,
                children: [
                  Container(
                    width: AppSpacing.iconTile,
                    height: AppSpacing.iconTile,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: AppRadius.control,
                    ),
                  ),
                  AppText(label, role: TextRole.label),
                ],
              ),
          ],
        ),
        AppText(strings.titleSample, role: TextRole.headline),
        AppText(strings.bodySample, role: TextRole.hint),
      ],
    );
  }
}

class ActionExample extends StatelessWidget {
  const ActionExample({super.key});
  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AppButton(
          strings.dialog,
          onPressed: () => AppDialog.show<void>(
            context,
            title: strings.dialog,
            content: AppText(strings.message),
          ),
        ),
        _Sample(
          false,
          (value, update) => AppIconButton(
            value ? Icons.favorite : Icons.favorite_border,
            tooltip: strings.favorite,
            selected: value,
            onPressed: () => update(!value),
          ),
        ),
        AppTextButton(
          strings.sheet,
          onPressed: () => AppBottomSheet.show<void>(
            context,
            (context) => Column(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.md,
              children: [
                AppText(strings.message),
                AppButton(
                  strings.dismiss,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
        AppTextButton(
          strings.snackbar,
          onPressed: () => AppSnackbar.show(context, strings.message),
        ),
      ],
    );
  }
}

class FormExample extends StatelessWidget {
  const FormExample({super.key});
  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return Column(
      spacing: AppSpacing.md,
      children: [
        AppTextField(label: strings.name),
        _Sample(
          false,
          (value, update) => AppCheckbox(
            label: strings.checked,
            value: value,
            onChanged: update,
          ),
        ),
        _Sample(
          true,
          (value, update) => AppSwitch(
            label: strings.enabled,
            value: value,
            onChanged: update,
          ),
        ),
      ],
    );
  }
}

enum _View { empty, loading, error }

class StateExample extends StatelessWidget {
  const StateExample({super.key});
  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return _Sample(
      _View.empty,
      (value, update) => Column(
        spacing: AppSpacing.lg,
        children: [
          AppDropdown(
            label: strings.chooseState,
            options: {
              _View.empty: strings.emptyLabel,
              _View.loading: strings.busy,
              _View.error: strings.error,
            },
            value: value,
            onChanged: update,
          ),
          switch (value) {
            _View.empty => AppEmptyView(message: strings.empty),
            _View.loading => const AppLoading(),
            _View.error => AppErrorView(message: strings.problem),
          },
        ],
      ),
    );
  }
}

class ProgressExample extends StatelessWidget {
  const ProgressExample({super.key});
  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return Column(
      spacing: AppSpacing.md,
      children: [
        AppText(strings.sampleOnly, role: TextRole.hint),
        _Sample(
          0.6,
          (value, update) => Column(
            children: [
              ProcessingProgress(label: strings.progress, value: value),
              AppSlider(
                label: strings.level,
                value: value,
                divisions: 100,
                onChanged: update,
              ),
              ProcessingResultView(
                title: strings.result,
                action: AppTextButton(
                  strings.reset,
                  onPressed: () => update(0.6),
                ),
                child: AppText(strings.message, role: TextRole.hint),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ComparisonExample extends StatelessWidget {
  const ComparisonExample({super.key});
  @override
  Widget build(BuildContext context) => BeforeAfterPreview(
    before: _Landscape(
      sky: context.colors.surfaceContainerHighest,
      land: context.colors.onSurfaceVariant,
    ),
    after: _Landscape(
      sky: context.colors.primaryContainer,
      land: context.colors.primary,
    ),
  );
}

class _Landscape extends StatelessWidget {
  const _Landscape({required this.sky, required this.land});
  final Color sky;
  final Color land;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ColoredBox(
      color: sky,
      child: FittedBox(
        fit: BoxFit.contain,
        child: Icon(Icons.landscape_rounded, color: land),
      ),
    ),
  );
}
