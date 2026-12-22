import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../images/domain/photo.dart';
import '../../images/domain/watermark.dart';
import '../../images/presentation/photo_tool_view.dart';
import '../../images/watermark_layout.dart';
import 'watermark_cubit.dart';

class WatermarkScreen extends StatelessWidget {
  const WatermarkScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return PhotoToolView(
      cubit: context.read<WatermarkCubit>(),
      title: strings.imageWatermark,
      action: strings.watermarkAction,
      actionIcon: Icons.branding_watermark_outlined,
      working: strings.watermarkWorking,
      editor: (source, enabled) => Column(
        spacing: AppSpacing.md,
        children: [
          _Preview(source),
          if (enabled) ...[const _Content(), const _Adjustments()],
        ],
      ),
      options: (_) => const _OutputInfo(),
      outcome: (source, copy) => PhotoComparison(
        before: strings.fileSize(source.bytes),
        after: strings.fileSize(copy.bytes),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview(this.source);
  final Photo source;

  @override
  Widget build(BuildContext context) {
    final size = source.size.within(photoEdgeLimit);
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: Center(
        child: AspectRatio(
          aspectRatio: size.width / size.height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: context.colors.surfaceContainerHighest,
                child: Image.memory(
                  source.preview,
                  fit: BoxFit.fill,
                  semanticLabel: context.l10n.photoPreview,
                ),
              ),
              const _Overlay(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Overlay extends StatelessWidget {
  const _Overlay();

  @override
  Widget build(BuildContext context) {
    final mark = context.select((WatermarkCubit c) => c.state.settings);
    if (!mark.ready) return const SizedBox.shrink();
    final alignment = Alignment(
      mark.position.x * 2 - 1,
      mark.position.y * 2 - 1,
    );
    final fraction = mark.size / 100;
    return FractionallySizedBox(
      widthFactor: 1 - 2 * markInset,
      heightFactor: 1 - 2 * markInset,
      child: FractionallySizedBox(
        alignment: alignment,
        widthFactor: fraction,
        heightFactor: fraction,
        child: Opacity(
          opacity: mark.opacity / 100,
          child: FittedBox(
            alignment: alignment,
            child: mark.useLogo
                ? Image.memory(mark.logo!.bytes)
                : Padding(
                    padding: const EdgeInsets.all(markPadding),
                    child: RichText(
                      text: markSpan(mark),
                      textDirection: markDirection(mark.text),
                      maxLines: 1,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content();

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<WatermarkCubit>();
    final (logo, picked, dark) = context.select((WatermarkCubit c) {
      final mark = c.state.settings;
      return (mark.useLogo, mark.logo != null, mark.dark);
    });
    return Column(
      spacing: AppSpacing.sm,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            ChoiceChip(
              label: Text(strings.markText),
              selected: !logo,
              onSelected: (_) => cubit.mode(false),
            ),
            ChoiceChip(
              label: Text(strings.markLogo),
              selected: logo,
              onSelected: (_) => cubit.mode(true),
            ),
          ],
        ),
        if (logo)
          AppTextButton(
            picked ? strings.logoChange : strings.logoPick,
            onPressed: cubit.pickLogo,
          )
        else ...[
          TextFormField(
            key: ObjectKey(cubit.state.source),
            initialValue: cubit.state.settings.text,
            decoration: InputDecoration(labelText: strings.markInput),
            maxLength: 80,
            textInputAction: TextInputAction.done,
            onChanged: cubit.text,
          ),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              ChoiceChip(
                label: Text(strings.markWhite),
                selected: !dark,
                onSelected: (_) => cubit.color(false),
              ),
              ChoiceChip(
                label: Text(strings.markBlack),
                selected: dark,
                onSelected: (_) => cubit.color(true),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Adjustments extends StatelessWidget {
  const _Adjustments();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const sliders = Column(
        children: [_Amount(size: true), _Amount(size: false)],
      );
      if (constraints.maxWidth < AppSpacing.iconTile * 6 ||
          MediaQuery.textScalerOf(context).scale(1) > 1.4) {
        return const Column(children: [sliders, _Position()]);
      }
      return const Row(
        children: [
          Expanded(child: sliders),
          _Position(),
        ],
      );
    },
  );
}

class _Amount extends StatelessWidget {
  const _Amount({required this.size});
  final bool size;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<WatermarkCubit>();
    final value = context.select(
      (WatermarkCubit c) =>
          size ? c.state.settings.size : c.state.settings.opacity,
    );
    final label = size ? strings.markSize : strings.markOpacity;
    final range = size ? 80 : 90;
    int percent(double fraction) => 10 + (fraction * range).round();
    return Column(
      children: [
        AppText(
          '$label · ${strings.percentValue(value)}',
          role: TextRole.label,
        ),
        AppSlider(
          label: label,
          value: (value - 10) / range,
          divisions: range,
          semanticFormatterCallback: (v) => strings.percentValue(percent(v)),
          onChanged: (v) =>
              size ? cubit.size(percent(v)) : cubit.opacity(percent(v)),
        ),
      ],
    );
  }
}

class _Position extends StatelessWidget {
  const _Position();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final selected = context.select(
      (WatermarkCubit c) => c.state.settings.position,
    );
    final cubit = context.read<WatermarkCubit>();
    final labels = [
      s.markTopLeft,
      s.markTop,
      s.markTopRight,
      s.markLeft,
      s.markCenter,
      s.markRight,
      s.markBottomLeft,
      s.markBottom,
      s.markBottomRight,
    ];
    return Column(
      children: [
        AppText(s.markPosition, role: TextRole.label),
        for (var row = 0; row < 3; row++)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            textDirection: TextDirection.ltr,
            children: [
              for (final position in MarkPosition.values.skip(row * 3).take(3))
                AppIconButton(
                  selected == position
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  tooltip: labels[position.index],
                  selected: selected == position,
                  onPressed: () => cubit.position(position),
                ),
            ],
          ),
      ],
    );
  }
}

class _OutputInfo extends StatelessWidget {
  const _OutputInfo();

  @override
  Widget build(BuildContext context) {
    final source = context.select((WatermarkCubit c) => c.state.source);
    final strings = context.l10n;
    if (source == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        if (source.size.longest > photoEdgeLimit)
          AppText(
            strings.limitedDimensions(
              strings.photoSize(source.size.within(photoEdgeLimit)),
            ),
            role: TextRole.hint,
          ),
        AppText(strings.markHelp, role: TextRole.hint),
      ],
    );
  }
}
