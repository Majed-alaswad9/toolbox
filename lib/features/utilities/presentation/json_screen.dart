import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../domain/json_text.dart';
import 'code_page.dart';
import 'json_cubit.dart';
import 'utility_views.dart';

class JsonScreen extends StatelessWidget {
  const JsonScreen({super.key});

  @override
  Widget build(BuildContext context) => UtilityPage(
    title: context.l10n.jsonTool,
    notes: [context.l10n.jsonRules, context.l10n.base64Local],
    children: const [_Input(), _Output()],
  );
}

String _faultText(AppLocalizations s, JsonFault fault) => switch (fault) {
  JsonFault.early => s.jsonEarly,
  JsonFault.trailingComma => s.jsonTrailingComma,
  JsonFault.missingComma => s.jsonMissingComma,
  JsonFault.missingColon => s.jsonMissingColon,
  JsonFault.quotes => s.jsonQuotes,
  JsonFault.text => s.jsonOpenText,
  JsonFault.escape => s.jsonEscape,
  JsonFault.number => s.jsonNumber,
  JsonFault.comment => s.jsonComment,
  JsonFault.bracket => s.jsonBracket,
  JsonFault.extra => s.jsonExtra,
  JsonFault.deep => s.jsonDeep(jsonDepth),
  JsonFault.sign => s.jsonSign,
};

class _Input extends StatefulWidget {
  const _Input();

  @override
  State<_Input> createState() => _InputState();
}

/// Owns only the field's controller and focus.
class _InputState extends State<_Input> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Selects the sign at the problem, so it can be seen.
  void _show(JsonProblem problem) {
    final rest = _text.text.substring(problem.offset).characters;
    final end = problem.offset + (rest.isEmpty ? 0 : rest.first.length);
    _focus.requestFocus();
    _text.selection = TextSelection(
      baseOffset: problem.offset,
      extentOffset: end,
    );
    // A field that has the focus already does not follow its selection.
    _focus.context?.findAncestorStateOfType<EditableTextState>()?.bringIntoView(
      TextPosition(offset: problem.offset),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<JsonCubit>();
    return AppCard(
      child: BlocBuilder<JsonCubit, JsonState>(
        buildWhen: (a, b) =>
            a.style != b.style || a.problem != b.problem || a.place != b.place,
        builder: (context, state) {
          final problem = state.problem;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              PasteField(
                label: 'JSON',
                controller: _text,
                focusNode: _focus,
                onChanged: cubit.edit,
                autocorrect: false,
                textDirection: TextDirection.ltr,
                error: problem == null
                    ? null
                    : s.jsonProblem(
                        state.place.line,
                        state.place.column,
                        _faultText(s, problem.fault),
                      ),
              ),
              if (problem != null)
                AppButton(
                  s.jsonShow,
                  icon: Icons.my_location_rounded,
                  onPressed: () => _show(problem),
                ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final style in JsonStyle.values)
                    ChoiceChip(
                      label: Text(switch (style) {
                        JsonStyle.two => s.jsonTwo,
                        JsonStyle.four => s.jsonFour,
                        JsonStyle.minified => s.jsonMinify,
                      }),
                      selected: style == state.style,
                      onSelected: (_) => cubit.setStyle(style),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Output extends StatelessWidget {
  const _Output();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return BlocBuilder<JsonCubit, JsonState>(
      buildWhen: (a, b) => a.output != b.output || a.before != b.before,
      builder: (context, state) => CodeResult(
        title: s.jsonValid,
        detail: s.jsonSizes(s.fileSize(state.before), s.fileSize(state.after)),
        text: state.output,
        code: true,
        // Broken lines would hide the levels.
        wrap: state.style == JsonStyle.minified,
      ),
    );
  }
}
