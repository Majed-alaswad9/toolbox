import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart';
import '../domain/workflow.dart';
import 'workflow_editor_cubit.dart';
import 'workflow_views.dart';

/// Names a workflow and turns its steps on and off.
class WorkflowEditorScreen extends StatelessWidget {
  const WorkflowEditorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final saved = context.read<WorkflowEditorCubit>().state.id.isNotEmpty;
    return AppScaffold(
      title: saved ? strings.workflowEdit : strings.workflowNew,
      body: AppPinnedAction(
        action: const _Save(),
        child: SingleChildScrollView(
          padding: AppSpacing.gutter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              const _Name(),
              AppText(strings.workflowSteps, role: TextRole.title),
              AppText(strings.workflowOnce, role: TextRole.hint),
              _Step(
                WorkflowStep.resize,
                label: strings.stepResize,
                info: strings.stepResizeInfo,
                options: const _NumberOptions(WorkflowStep.resize),
              ),
              _Step(
                WorkflowStep.metadata,
                label: strings.stepMetadata,
                info: strings.stepMetadataInfo,
              ),
              _Step(
                WorkflowStep.convert,
                label: strings.stepConvert,
                options: const _Formats(),
              ),
              _Step(
                WorkflowStep.compress,
                label: strings.stepCompress,
                info: strings.stepCompressInfo,
                options: const _NumberOptions(WorkflowStep.compress),
              ),
              _Step(
                WorkflowStep.zip,
                label: strings.stepZip,
                info: strings.stepZipInfo,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Name extends StatefulWidget {
  const _Name();

  @override
  State<_Name> createState() => _NameState();
}

class _NameState extends State<_Name> {
  late final _controller = TextEditingController(
    text: context.read<WorkflowEditorCubit>().state.name,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppTextField(
    label: context.l10n.workflowName,
    controller: _controller,
    action: TextInputAction.done,
    onChanged: context.read<WorkflowEditorCubit>().rename,
  );
}

/// One step with its switch. Its options appear while it is on.
class _Step extends StatelessWidget {
  const _Step(this.step, {required this.label, this.info, this.options});
  final WorkflowStep step;
  final String label;
  final String? info;
  final Widget? options;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<WorkflowEditorCubit>();
    final on = context.select(
      (WorkflowEditorCubit cubit) => cubit.state.steps.contains(step),
    );
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          Row(
            spacing: AppSpacing.md,
            children: [
              Icon(step.icon, color: context.colors.primary),
              Expanded(
                child: AppSwitch(
                  label: label,
                  value: on,
                  onChanged: (on) => cubit.toggle(step, on: on),
                ),
              ),
            ],
          ),
          if (on) ...[
            ?options,
            if (info case final info?) AppText(info, role: TextRole.hint),
            const SizedBox(height: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

/// A number with common values to pick from, for the longest side or the
/// file size.
class _NumberOptions extends StatefulWidget {
  const _NumberOptions(this.step);
  final WorkflowStep step;

  @override
  State<_NumberOptions> createState() => _NumberOptionsState();
}

class _NumberOptionsState extends State<_NumberOptions> {
  late final _controller = TextEditingController(
    text: _text(context.read<WorkflowEditorCubit>().state),
  );

  bool get _edge => widget.step == WorkflowStep.resize;
  String _text(WorkflowDraft draft) => _edge ? draft.edge : draft.kilobytes;

  void _enter(String text) {
    final cubit = context.read<WorkflowEditorCubit>();
    _edge ? cubit.setEdge(text) : cubit.setKilobytes(text);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final range = _edge ? workflowEdges : workflowKilobytes;
    final (text, valid) = context.select(
      (WorkflowEditorCubit cubit) => (
        _text(cubit.state),
        (_edge ? cubit.state.edgeValue : cubit.state.kilobytesValue) != null,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        AppNumberField(
          label: _edge ? strings.stepResizeField : strings.stepCompressField,
          controller: _controller,
          onChanged: _enter,
          error: valid ? null : strings.workflowRange(range.least, range.most),
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final value
                in _edge ? workflowEdgePresets : workflowKilobytePresets)
              ChoiceChip(
                selected: text == '$value',
                showCheckmark: false,
                label: Text(
                  _edge ? strings.pixels(value) : strings.stepKilobytes(value),
                ),
                onSelected: (_) {
                  _controller.text = '$value';
                  _enter('$value');
                },
              ),
          ],
        ),
      ],
    );
  }
}

class _Formats extends StatelessWidget {
  const _Formats();

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<WorkflowEditorCubit>();
    final selected = context.select(
      (WorkflowEditorCubit cubit) => cubit.state.format,
    );
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        for (final format in workflowFormats)
          ChoiceChip(
            selected: format == selected,
            showCheckmark: false,
            label: Text(strings.formatName(format)),
            onSelected: (_) => cubit.setFormat(format),
          ),
      ],
    );
  }
}

class _Save extends StatelessWidget {
  const _Save();

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<WorkflowEditorCubit, WorkflowDraft>(
        builder: (context, draft) {
          final strings = context.l10n;
          final cubit = context.read<WorkflowEditorCubit>();
          final missing = !draft.named
              ? strings.workflowNeedsName
              : draft.steps.isEmpty
              ? strings.workflowNeedsStep
              : null;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              if (draft.failure case final failure?)
                AppErrorView(message: strings.workflowFailure(failure)),
              if (missing != null) AppText(missing, role: TextRole.hint),
              AppButton(
                strings.workflowSave,
                icon: Icons.check_rounded,
                onPressed: draft.workflow == null || draft.saving
                    ? null
                    : () async {
                        if (await cubit.save() && context.mounted) {
                          context.pop(true);
                        }
                      },
              ),
            ],
          );
        },
      );
}
