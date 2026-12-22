import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../domain/color_codes.dart';
import 'color_area.dart';
import 'color_cubit.dart';
import 'utility_views.dart';

class ColorScreen extends StatelessWidget {
  const ColorScreen({super.key});

  @override
  Widget build(BuildContext context) => UtilityPage(
    title: context.l10n.colorTool,
    notes: const [],
    children: const [_Picker(), _Code(), _Codes()],
  );
}

class _Picker extends StatelessWidget {
  const _Picker();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ColorCubit>();
    return AppCard(
      child: BlocSelector<ColorCubit, ColorState, HSVColor>(
        selector: (state) => state.hsv,
        builder: (context, hsv) {
          final hue = '${s.colorHueName}: ${hsv.hue.round()}°';
          final saturation =
              '${s.colorSaturationName}: ${(hsv.saturation * 100).round()}%';
          final brightness =
              '${s.colorBrightnessName}: ${(hsv.value * 100).round()}%';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _Swatch(),
              const SizedBox(height: AppSpacing.md),
              ColorArea(
                color: hsv,
                onChanged: (saturation, brightness) {
                  FocusManager.instance.primaryFocus?.unfocus();
                  cubit.adjust(saturation: saturation, brightness: brightness);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              AppText(hue, role: TextRole.label),
              AppSlider(
                label: s.colorHueName,
                value: hsv.hue,
                max: 360,
                semanticFormatterCallback: (value) => '${value.round()}°',
                onChanged: (value) => cubit.adjust(hue: value),
              ),
              AppText(saturation, role: TextRole.label),
              AppSlider(
                label: s.colorSaturationName,
                value: hsv.saturation,
                semanticFormatterCallback: _percent,
                onChanged: (value) => cubit.adjust(saturation: value),
              ),
              AppText(brightness, role: TextRole.label),
              AppSlider(
                label: s.colorBrightnessName,
                value: hsv.value,
                semanticFormatterCallback: _percent,
                onChanged: (value) => cubit.adjust(brightness: value),
              ),
            ],
          );
        },
      ),
    );
  }

  static String _percent(double value) => '${(value * 100).round()}%';
}

/// The color itself, with its code in black or white, whichever reads better.
class _Swatch extends StatelessWidget {
  const _Swatch();

  @override
  Widget build(BuildContext context) =>
      BlocSelector<ColorCubit, ColorState, Color>(
        selector: (state) => state.color,
        builder: (context, color) {
          const light = AppColors.paper, dark = AppColors.night;
          return Semantics(
            label: context.l10n.colorNow(color.hex),
            excludeSemantics: true,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: AppRadius.control,
                border: Border.all(color: context.colors.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: AppText(
                    color.hex,
                    role: TextRole.code,
                    align: TextAlign.center,
                    color: color.contrast(light) > color.contrast(dark)
                        ? light
                        : dark,
                  ),
                ),
              ),
            ),
          );
        },
      );
}

class _Code extends StatefulWidget {
  const _Code();

  @override
  State<_Code> createState() => _CodeState();
}

/// Owns only the field. It shows the color unless the user is typing in it.
class _CodeState extends State<_Code> {
  late final _text = TextEditingController(
    text: context.read<ColorCubit>().state.color.hex,
  );
  bool _typing = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ColorCubit>();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onFocusChange: (focused) => _typing = focused,
            child: BlocConsumer<ColorCubit, ColorState>(
              listenWhen: (a, b) => a.color != b.color && !_typing,
              listener: (_, state) => _text.text = state.color.hex,
              buildWhen: (a, b) => a.invalid != b.invalid,
              builder: (context, state) => AppTextField(
                label: s.colorField,
                controller: _text,
                error: state.invalid ? s.colorInvalid : null,
                leading: const Icon(Icons.tag_rounded),
                action: TextInputAction.done,
                autocorrect: false,
                textDirection: TextDirection.ltr,
                onChanged: cubit.typed,
                onSubmitted: cubit.submitted,
              ),
            ),
          ),
          AppText(s.colorFieldHelp, role: TextRole.hint),
        ],
      ),
    );
  }
}

class _Codes extends StatelessWidget {
  const _Codes();

  @override
  Widget build(BuildContext context) => AppCard(
    child: BlocSelector<ColorCubit, ColorState, Color>(
      selector: (state) => state.color,
      builder: (context, color) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          for (final (name, code) in [
            ('HEX', color.hex),
            ('RGB', color.rgb),
            ('HSL', color.hsl),
          ])
            CodeRow(code, name: name, label: name),
        ],
      ),
    ),
  );
}
