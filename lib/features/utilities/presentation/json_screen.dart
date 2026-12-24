import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../domain/json_text.dart';
import '../data/json_files.dart';
import 'code_page.dart';
import 'json_cubit.dart';
import 'utility_views.dart';

class JsonScreen extends StatelessWidget {
  const JsonScreen({super.key});

  @override
  Widget build(BuildContext context) => UtilityPage(
    title: context.l10n.jsonTool,
    notes: [context.l10n.jsonRules, context.l10n.base64Local],
    children: const [_FileInput(), _Input(), _Output()],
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
  late final TextEditingController _text;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    final state = context.read<JsonCubit>().state;
    _text = TextEditingController(
      text: state.fileName == null ? state.input : '',
    );
  }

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
      child: BlocConsumer<JsonCubit, JsonState>(
        listenWhen: (_, state) =>
            (state.fileName == null ? state.input : '') != _text.text,
        listener: (_, state) =>
            _text.text = state.fileName == null ? state.input : '',
        buildWhen: (a, b) =>
            a.style != b.style ||
            a.problem != b.problem ||
            a.place != b.place ||
            a.fileName != b.fileName,
        builder: (context, state) {
          final problem = state.problem;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              if (state.fileName == null)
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
              if (state.fileName != null && problem != null)
                AppText(
                  s.jsonProblem(
                    state.place.line,
                    state.place.column,
                    _faultText(s, problem.fault),
                  ),
                  role: TextRole.body,
                ),
              if (problem != null && state.fileName == null)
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
      buildWhen: (a, b) =>
          a.output != b.output || a.before != b.before || a.style != b.style,
      builder: (context, state) => CodeResult(
        title: s.jsonValid,
        detail: s.jsonSizes(s.fileSize(state.before), s.fileSize(state.after)),
        text: state.output,
        code: true,
        // Broken lines would hide the levels.
        wrap: state.style == JsonStyle.minified,
        action: AppTextButton(
          s.jsonViewFormatted,
          onPressed: () => _viewDocument(context, state.output, s.jsonValid),
        ),
      ),
    );
  }
}

class _FileInput extends StatelessWidget {
  const _FileInput();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return BlocBuilder<JsonCubit, JsonState>(
      builder: (context, state) => AppCard(
        child: Column(
          spacing: AppSpacing.sm,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppButton(
              s.jsonChooseFile,
              icon: Icons.folder_open_rounded,
              onPressed: state.picking
                  ? null
                  : () => context.read<JsonCubit>().pick(),
            ),
            if (state.picking) const LinearProgressIndicator(),
            if (state.fileName case final name?) ...[
              AppText(name, role: TextRole.label),
              AppTextButton(
                s.clear,
                onPressed: () => context.read<JsonCubit>().edit(''),
              ),
            ],
            if (state.fileFailure case final failure?)
              AppText(switch (failure) {
                JsonFileFailure.tooLarge => s.jsonFileTooLarge,
                JsonFileFailure.unreadable => s.jsonFileUnreadable,
                JsonFileFailure.unsupported => s.jsonFileUnsupported,
                JsonFileFailure.empty => s.jsonFileEmpty,
              }, role: TextRole.body),
            if (state.outputTooLarge)
              AppText(s.jsonOutputTooLarge, role: TextRole.body),
            if (state.input.isNotEmpty)
              AppTextButton(
                s.jsonViewOriginal,
                onPressed: () =>
                    _viewDocument(context, state.input, s.jsonViewOriginal),
              ),
          ],
        ),
      ),
    );
  }
}

/// Read the whole document, including lines beyond the formatter's preview.
/// Bounded rows avoid laying out thousands of lines at once. Very long lines
/// wrap within a page; no character is removed.
void _viewDocument(BuildContext context, String text, String title) {
  showDialog<void>(
    context: context,
    builder: (_) => Dialog.fullscreen(child: _JsonDocument(text, title)),
  );
}

class _JsonDocument extends StatelessWidget {
  const _JsonDocument(this.text, this.title);
  final String text;
  final String title;

  @override
  Widget build(BuildContext context) {
    final lines = _displayRows(text);
    return AppScaffold(
      title: title,
      actions: [
        IconButton(
          tooltip: context.l10n.base64Copy,
          icon: const Icon(Icons.copy_rounded),
          onPressed: () => copyText(context, text, context.l10n.base64Copied),
        ),
        IconButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ],
      body: Directionality(
        textDirection: TextDirection.ltr,
        child: SelectionArea(
          child: ListView.builder(
            padding: AppSpacing.gutter,
            itemCount: lines.length,
            itemBuilder: (_, index) => AppText(
              lines[index].isEmpty ? ' ' : lines[index],
              role: TextRole.code,
            ),
          ),
        ),
      ),
    );
  }
}

// Wrap very long lines at a bounded number of UTF-16 code units for lazy
// layout, without splitting surrogate pairs or discarding characters.
List<String> _displayRows(String text) {
  final rows = <String>[];
  for (final line in text.split('\n')) {
    if (line.isEmpty) {
      rows.add('');
      continue;
    }
    var start = 0;
    while (start < line.length) {
      var end = start + 2048;
      if (end > line.length) end = line.length;
      if (end < line.length) {
        final last = line.codeUnitAt(end - 1);
        if (last >= 0xd800 && last <= 0xdbff) end--;
      }
      rows.add(line.substring(start, end));
      start = end;
    }
  }
  return rows;
}
