import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../domain/password.dart';
import 'password_cubit.dart';
import 'utility_views.dart';

class PasswordScreen extends StatelessWidget {
  const PasswordScreen({super.key});

  @override
  Widget build(BuildContext context) => UtilityPage(
    title: context.l10n.passwordTool,
    notes: [context.l10n.pwPrivacy],
    children: const [_Password(), _Options()],
  );
}

extension on AppLocalizations {
  String strengthName(PasswordStrength strength) => switch (strength) {
    PasswordStrength.weak => pwWeak,
    PasswordStrength.fair => pwFair,
    PasswordStrength.strong => pwStrong,
    PasswordStrength.excellent => pwExcellent,
  };

  String setName(CharacterSet set) => switch (set) {
    CharacterSet.upper => pwUpper,
    CharacterSet.lower => pwLower,
    CharacterSet.digits => pwDigits,
    CharacterSet.symbols => pwSymbols,
  };
}

class _Password extends StatelessWidget {
  const _Password();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<PasswordCubit>();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          AppText(s.pwYours, role: TextRole.hint),
          BlocSelector<PasswordCubit, PasswordState, String>(
            selector: (state) => state.password,
            builder: (_, password) => Directionality(
              textDirection: TextDirection.ltr,
              child: AppText(password, role: TextRole.code),
            ),
          ),
          const _Strength(),
          AppButton(
            s.pwCopy,
            icon: Icons.copy_rounded,
            onPressed: () async {
              final copied = await cubit.copy();
              if (!context.mounted) return;
              AppSnackbar.show(context, copied ? s.pwCopied : s.pwCopyFailed);
            },
          ),
          AppTextButton(s.pwNew, onPressed: cubit.renew),
        ],
      ),
    );
  }
}

class _Strength extends StatelessWidget {
  const _Strength();

  @override
  Widget build(BuildContext context) =>
      BlocSelector<PasswordCubit, PasswordState, PasswordOptions>(
        selector: (state) => state.options,
        builder: (context, options) {
          final s = context.l10n;
          final strength = options.strength;
          final good = strength.index >= PasswordStrength.strong.index;
          final name = s.strengthName(strength);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.xs,
            children: [
              // The text below says the same.
              ExcludeSemantics(
                child: AppProgressIndicator(
                  value: (strength.index + 1) / PasswordStrength.values.length,
                  label: name,
                ),
              ),
              AppText(
                s.pwStrength(name, options.bits.floor()),
                role: TextRole.label,
                color: good
                    ? context.palette.success
                    : strength == PasswordStrength.weak
                    ? context.colors.error
                    : null,
              ),
              if (!good) AppText(s.pwLonger, role: TextRole.hint),
            ],
          );
        },
      );
}

class _Options extends StatelessWidget {
  const _Options();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<PasswordCubit>();
    return AppCard(
      child: BlocSelector<PasswordCubit, PasswordState, PasswordOptions>(
        selector: (state) => state.options,
        builder: (context, options) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText(s.pwLength(options.length), role: TextRole.label),
            AppSlider(
              label: s.pwLengthLabel,
              value: options.length.toDouble(),
              min: PasswordOptions.minLength.toDouble(),
              max: PasswordOptions.maxLength.toDouble(),
              divisions: PasswordOptions.maxLength - PasswordOptions.minLength,
              semanticFormatterCallback: (value) => '${value.round()}',
              onChanged: (value) => cubit.setLength(value.round()),
            ),
            for (final set in CharacterSet.values)
              AppSwitch(
                label: s.setName(set),
                value: options.sets.contains(set),
                // The last one can't be turned off.
                onChanged: options.sets.length == 1 && options.sets.first == set
                    ? null
                    : (used) => cubit.setSet(set, used),
              ),
            AppSwitch(
              label: s.pwLookalikes,
              value: options.avoidLookalikes,
              onChanged: cubit.avoidLookalikes,
            ),
          ],
        ),
      ),
    );
  }
}
