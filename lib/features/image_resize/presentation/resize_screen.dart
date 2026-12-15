import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_cubit.dart';
import '../../images/presentation/photo_tool_view.dart';
import '../domain/resize.dart';
import 'resize_cubit.dart';

class ResizeScreen extends StatelessWidget {
  const ResizeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<ResizeCubit>();
    return PhotoToolView(
      cubit: cubit,
      title: strings.imageResize,
      action: strings.resizeAction,
      actionIcon: Icons.photo_size_select_large_rounded,
      working: strings.resizingPhoto,
      options: (enabled) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          AppText(strings.newSize, role: TextRole.label),
          _Presets(enabled: enabled),
          _SizeFields(enabled: enabled),
          AppText(strings.resizeInfo, role: TextRole.hint),
        ],
      ),
      outcome: (source, copy) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          PhotoComparison(
            before: strings.photoSize(source.size),
            after: strings.photoSize(cubit.state.settings.size!),
          ),
          PhotoComparison(
            before: strings.fileSize(source.bytes),
            after: strings.fileSize(copy.bytes),
          ),
        ],
      ),
    );
  }
}

class _Presets extends StatelessWidget {
  const _Presets({required this.enabled});
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ResizeCubit>();
    final (source, target) = context.select(
      (ResizeCubit cubit) => (cubit.state.source, cubit.state.settings.size),
    );
    if (source == null) return const SizedBox.shrink();
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        for (final percent in resizePresets)
          if (presetSize(source.size, percent) case final size?)
            ChoiceChip(
              selected: size == target,
              showCheckmark: false,
              label: Text(context.l10n.percentValue(percent)),
              onSelected: enabled ? (_) => cubit.choosePreset(percent) : null,
            ),
      ],
    );
  }
}

class _SizeFields extends StatefulWidget {
  const _SizeFields({required this.enabled});
  final bool enabled;

  @override
  State<_SizeFields> createState() => _SizeFieldsState();
}

class _SizeFieldsState extends State<_SizeFields> {
  final _width = TextEditingController();
  final _height = TextEditingController();

  @override
  void initState() {
    super.initState();
    _show(context.read<ResizeCubit>().state.settings);
  }

  @override
  void dispose() {
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  /// Leaves the field being edited alone and derives the other one.
  void _show(ResizeTarget target) {
    void write(SizeField field, TextEditingController controller, int? value) {
      if (target.invalid == field) return;
      if (value != null && int.tryParse(controller.text) == value) return;
      controller.text = value?.toString() ?? '';
    }

    write(SizeField.width, _width, target.size?.width);
    write(SizeField.height, _height, target.size?.height);
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<ResizeCubit>();
    return BlocConsumer<ResizeCubit, PhotoToolState<ResizeTarget>>(
      listenWhen: (before, after) => before.settings != after.settings,
      listener: (context, state) => _show(state.settings),
      buildWhen: (before, after) =>
          before.settings.invalid != after.settings.invalid ||
          before.source != after.source,
      builder: (context, state) {
        final source = state.source;
        if (source == null) return const SizedBox.shrink();
        final limit = largestCopy(source.size);
        Widget field(
          SizeField field,
          String label,
          TextEditingController controller,
          int most,
        ) => Expanded(
          child: AppNumberField(
            label: label,
            controller: controller,
            enabled: widget.enabled,
            onChanged: (text) => cubit.enter(field, text),
            error: state.settings.invalid == field
                ? strings.sizeRange(most)
                : null,
          ),
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.md,
          children: [
            field(SizeField.width, strings.widthPx, _width, limit.width),
            field(SizeField.height, strings.heightPx, _height, limit.height),
          ],
        );
      },
    );
  }
}
