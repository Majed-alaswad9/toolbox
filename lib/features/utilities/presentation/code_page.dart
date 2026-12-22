import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../text/domain/image_text.dart' show readsRightToLeft;
import 'code_cubit.dart';
import 'utility_views.dart';

/// The page of a tool that encodes and decodes text.
class CodePage<C extends CodeCubit<F>, F extends Exception>
    extends StatelessWidget {
  const CodePage({
    super.key,
    required this.title,
    required this.notes,
    required this.codeLabel,
    required this.option,
    required this.failure,
  });
  final String title;
  final List<String> notes;

  /// Names the encoded text.
  final String codeLabel;

  /// The option of a mode, if it has one.
  final String? Function(CodeMode mode) option;
  final String Function(F failure) failure;

  @override
  Widget build(BuildContext context) => UtilityPage(
    title: title,
    notes: notes,
    children: [
      _Input<C, F>(this),
      BlocBuilder<C, CodeState<F>>(
        buildWhen: (a, b) => a.mode != b.mode || a.output != b.output,
        builder: (context, state) {
          final s = context.l10n;
          final code = state.mode == CodeMode.encode;
          return CodeResult(
            title: code ? codeLabel : s.base64Decoded,
            text: state.output,
            code: code,
            action: AppTextButton(
              code ? s.base64ThenDecode : s.base64ThenEncode,
              onPressed: context.read<C>().swap,
            ),
          );
        },
      ),
    ],
  );
}

/// Arabic text from the right, and codes from the left in any language.
TextDirection? _direction(String text, {required bool code}) => code
    ? TextDirection.ltr
    : switch (readsRightToLeft(text)) {
        true => TextDirection.rtl,
        false => TextDirection.ltr,
        null => null,
      };

class _Input<C extends CodeCubit<F>, F extends Exception>
    extends StatefulWidget {
  const _Input(this.page);
  final CodePage<C, F> page;

  @override
  State<_Input<C, F>> createState() => _InputState<C, F>();
}

/// Owns only the field's controller. The state holds the same text.
class _InputState<C extends CodeCubit<F>, F extends Exception>
    extends State<_Input<C, F>> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<C>();
    return AppCard(
      // Swapping changes the text without the keyboard.
      child: BlocConsumer<C, CodeState<F>>(
        listenWhen: (_, state) => state.input != _text.text,
        listener: (_, state) => _text.text = state.input,
        buildWhen: (a, b) =>
            a.mode != b.mode ||
            a.options != b.options ||
            a.failure != b.failure ||
            readsRightToLeft(a.input) != readsRightToLeft(b.input),
        builder: (context, state) {
          final decoding = state.mode == CodeMode.decode;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final mode in CodeMode.values)
                    ChoiceChip(
                      label: Text(switch (mode) {
                        CodeMode.encode => s.base64Encode,
                        CodeMode.decode => s.base64Decode,
                      }),
                      selected: mode == state.mode,
                      onSelected: (_) => cubit.setMode(mode),
                    ),
                ],
              ),
              PasteField(
                label: decoding ? widget.page.codeLabel : s.countText,
                controller: _text,
                onChanged: cubit.edit,
                autocorrect: !decoding,
                textDirection: _direction(state.input, code: decoding),
                error: switch (state.failure) {
                  final failure? => widget.page.failure(failure),
                  null => null,
                },
              ),
              if (widget.page.option(state.mode) case final option?)
                AppSwitch(
                  label: option,
                  value: state.option,
                  onChanged: cubit.setOption,
                ),
            ],
          );
        },
      ),
    );
  }
}

/// A result to copy. Nothing while [text] is empty.
class CodeResult extends StatelessWidget {
  const CodeResult({
    super.key,
    required this.title,
    required this.text,
    required this.code,
    this.detail,
    this.wrap = true,
    this.action,
  });
  final String title;
  final String text;

  /// Set in the code font, from left to right.
  final bool code;
  final String? detail;

  /// Whether long lines break. Otherwise they scroll sideways.
  final bool wrap;
  final Widget? action;

  /// A longer result is laid out only this far. Copying takes all of it.
  static const _shown = 2000;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    final s = context.l10n;
    final long = text.length > _shown;
    final direction = _direction(text, code: code);
    Widget result = AppText(
      // Whole characters, so an emoji is never cut in half.
      long ? '${text.characters.take(_shown)}…' : text,
      role: code ? TextRole.code : TextRole.body,
    );
    if (!wrap) {
      result = SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: result,
      );
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          AppText(title, role: TextRole.title),
          if (detail case final detail?) AppText(detail, role: TextRole.hint),
          direction == null
              ? result
              : Directionality(textDirection: direction, child: result),
          if (long) AppText(s.base64Long, role: TextRole.hint),
          AppButton(
            s.base64Copy,
            icon: Icons.copy_rounded,
            onPressed: () => copyText(context, text, s.base64Copied),
          ),
          ?action,
        ],
      ),
    );
  }
}
