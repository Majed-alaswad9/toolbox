import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import 'layout.dart';
import 'tokens.dart';

class AppButton extends StatelessWidget {
  const AppButton(this.label, {super.key, required this.onPressed, this.icon});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onPressed,
    icon: icon == null ? null : Icon(icon),
    label: Text(label),
  );
}

class AppTextButton extends StatelessWidget {
  const AppTextButton(this.label, {super.key, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) =>
      TextButton(onPressed: onPressed, child: Text(label));
}

class AppIconButton extends StatelessWidget {
  const AppIconButton(
    this.icon, {
    super.key,
    required this.tooltip,
    required this.onPressed,
    this.selected,
  });
  final IconData icon;
  final String tooltip;
  final bool? selected;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    onPressed: onPressed,
    tooltip: tooltip,
    isSelected: selected,
    icon: Icon(icon),
  );
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.error,
    this.leading,
    this.trailing,
    this.action,
    this.onSubmitted,
    this.keyboardType,
    this.autocorrect = true,
    this.textDirection,
    this.enabled = true,
    this.obscure = false,
    this.minLines,
    this.maxLines = 1,
  });
  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final String? error;
  final Widget? leading;
  final Widget? trailing;
  final TextInputAction? action;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;

  /// Off for codes and names. Keyboards then keep straight quotes and dashes.
  final bool autocorrect;

  /// For text that reads left to right in any language, such as addresses.
  final TextDirection? textDirection;
  final bool enabled;

  /// Hides the text, for passwords. Suggestions and correction stay off.
  final bool obscure;

  /// Null [maxLines] grows with the text.
  final int? minLines;
  final int? maxLines;
  // A container keeps neighbouring text out of the field's label.
  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, child: _field());

  Widget _field() => TextField(
    controller: controller,
    focusNode: focusNode,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    enabled: enabled,
    obscureText: obscure,
    minLines: minLines,
    maxLines: maxLines,
    textInputAction: action,
    keyboardType: keyboardType,
    autocorrect: autocorrect && !obscure,
    enableSuggestions: autocorrect && !obscure,
    smartQuotesType: autocorrect ? null : SmartQuotesType.disabled,
    smartDashesType: autocorrect ? null : SmartDashesType.disabled,
    textDirection: textDirection,
    decoration: InputDecoration(
      labelText: label,
      errorText: error,
      errorMaxLines: 3,
      prefixIcon: leading,
      suffixIcon: trailing,
    ),
  );
}

/// Accepts whole numbers typed with Latin, Arabic or Persian digits.
class AppNumberField extends StatelessWidget {
  const AppNumberField({
    super.key,
    required this.label,
    required this.controller,
    required this.onChanged,
    this.error,
    this.enabled = true,
    this.maxDigits = 5,
  });
  final String label;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? error;
  final bool enabled;
  final int maxDigits;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    // Typing replaces the number. In right-to-left layouts a tap beside it
    // would otherwise put the cursor before the first digit.
    onFocusChange: (focused) {
      if (!focused) return;
      controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: controller.text.length,
      );
    },
    child: TextField(
      controller: controller,
      onChanged: onChanged,
      enabled: enabled,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      inputFormatters: [
        TextInputFormatter.withFunction((_, next) => _latinDigits(next)),
        LengthLimitingTextInputFormatter(maxDigits),
      ],
      // The iOS number pad has no key that closes it.
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      decoration: InputDecoration(
        labelText: label,
        errorText: error,
        errorMaxLines: 3,
      ),
    ),
  );

  static TextEditingValue _latinDigits(TextEditingValue value) {
    String convert(String text) => String.fromCharCodes([
      for (final code in text.codeUnits)
        if (code >= 0x30 && code <= 0x39)
          code
        else if (code >= 0x660 && code <= 0x669)
          code - 0x660 + 0x30
        else if (code >= 0x6f0 && code <= 0x6f9)
          code - 0x6f0 + 0x30,
    ]);
    final end = value.selection.end;
    final text = convert(value.text);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: end < 0
            ? text.length
            : convert(value.text.substring(0, end)).length,
      ),
    );
  }
}

class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    required this.label,
  });
  final TextEditingController controller;
  final String label;
  @override
  Widget build(BuildContext context) => AppTextField(
    label: label,
    controller: controller,
    leading: const Icon(Icons.search_rounded),
    action: TextInputAction.search,
    trailing: ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) => value.text.isEmpty
          ? const SizedBox.shrink()
          : IconButton(
              tooltip: context.l10n.clear,
              onPressed: controller.clear,
              icon: const Icon(Icons.close_rounded),
            ),
    ),
  );
}

class AppDropdown<T extends Object> extends StatelessWidget {
  const AppDropdown({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final Map<T, String> options;
  final T value;
  final ValueChanged<T>? onChanged;
  @override
  Widget build(BuildContext context) => DropdownMenu<T>(
    key: ValueKey(Localizations.localeOf(context)),
    expandedInsets: EdgeInsets.zero,
    label: Text(label),
    initialSelection: value,
    enabled: onChanged != null,
    selectOnly: true,
    onSelected: (next) {
      if (next != null) onChanged?.call(next);
    },
    dropdownMenuEntries: [
      for (final option in options.entries)
        DropdownMenuEntry(value: option.key, label: option.value),
    ],
  );
}

class AppSlider extends StatelessWidget {
  const AppSlider({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.semanticFormatterCallback,
  });
  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final SemanticFormatterCallback? semanticFormatterCallback;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Slider(
      value: value,
      min: min,
      max: max,
      onChanged: onChanged,
      onChangeEnd: onChangeEnd,
      divisions: divisions,
      semanticFormatterCallback: semanticFormatterCallback,
    ),
  );
}

class AppCheckbox extends StatelessWidget {
  const AppCheckbox({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    title: AppText(label),
    value: value,
    onChanged: onChanged == null ? null : (next) => onChanged!(next!),
  );
}

class AppSwitch extends StatelessWidget {
  const AppSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: AppText(label),
    value: value,
    onChanged: onChanged,
  );
}

abstract final class AppBottomSheet {
  static Future<T?> show<T>(BuildContext context, WidgetBuilder builder) =>
      showModalBottomSheet<T>(
        context: context,
        // Above the tabs and their messages, like a dialog.
        useRootNavigator: true,
        showDragHandle: true,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: SingleChildScrollView(
            padding: AppSpacing.gutter.add(
              EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            ),
            child: builder(context),
          ),
        ),
      );
}

abstract final class AppDialog {
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required Widget content,
    List<Widget>? actions,
  }) => showDialog<T>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: content,
      actions:
          actions ??
          [
            AppTextButton(
              context.l10n.dismiss,
              onPressed: () => Navigator.pop(context),
            ),
          ],
    ),
  );
}

abstract final class AppSnackbar {
  static void show(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: AppDurations.message,
          showCloseIcon: true,
        ),
      );
  }
}
