import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../images/domain/photo.dart' show PhotoFormat;
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../domain/workflow.dart';
import 'workflow_views.dart';
import 'workflows_cubit.dart';

const workflowEditorPath = '/images/workflow/edit';
const workflowRunPath = '/images/workflow/run';

/// Saved workflows, with ways to run, make, share and open them.
class WorkflowsScreen extends StatelessWidget {
  const WorkflowsScreen({super.key});

  static Future<void> _edit(BuildContext context, Workflow workflow) async {
    final cubit = context.read<WorkflowsCubit>();
    final saved = await context.push<bool>(workflowEditorPath, extra: workflow);
    if (saved == true && !cubit.isClosed) await cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<WorkflowsCubit>();
    return AppScaffold(
      title: strings.workflowTool,
      body: BlocBuilder<WorkflowsCubit, WorkflowsState>(
        builder: (context, state) => switch (state.phase) {
          WorkflowsPhase.loading => const AppLoading(),
          WorkflowsPhase.failed => Center(
            child: AppErrorView(
              message: strings.workflowLoadFailed,
              onRetry: cubit.load,
            ),
          ),
          WorkflowsPhase.ready => AppPinnedAction(
            action: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (state.failure case final failure?)
                  AppErrorView(message: strings.workflowFailure(failure)),
                AppButton(
                  strings.workflowNew,
                  icon: Icons.add_rounded,
                  onPressed: () => _edit(context, const Workflow(name: '')),
                ),
                if (state.opening)
                  const AppLoading()
                else
                  AppTextButton(
                    strings.workflowImport,
                    onPressed: () async {
                      final workflow = await cubit.open();
                      if (workflow != null && context.mounted) {
                        await _edit(context, workflow);
                      }
                    },
                  ),
              ],
            ),
            child: ListView.separated(
              padding: AppSpacing.gutter,
              itemCount: state.workflows.isEmpty ? 1 : state.workflows.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) => state.workflows.isEmpty
                  ? AppCard(
                      child: AppEmptyView(
                        icon: Icons.account_tree_outlined,
                        message: strings.workflowEmpty,
                        action: AppTextButton(
                          strings.workflowExample,
                          onPressed: () => _edit(
                            context,
                            Workflow(
                              name: strings.workflowExampleName,
                              edge: 1080,
                              removeMetadata: true,
                              format: PhotoFormat.webp,
                              kilobytes: 200,
                              zip: true,
                            ),
                          ),
                        ),
                      ),
                    )
                  : _WorkflowCard(state.workflows[index]),
            ),
          ),
        },
      ),
    );
  }
}

enum _Action { edit, share, delete }

class _WorkflowCard extends StatelessWidget {
  const _WorkflowCard(this.workflow);
  final Workflow workflow;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return AppCard(
      onTap: () => context.push(workflowRunPath, extra: workflow),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.sm,
              children: [
                AppText(workflow.name, role: TextRole.title, heading: false),
                WorkflowStepList(workflow),
              ],
            ),
          ),
          PopupMenuButton<_Action>(
            tooltip: strings.workflowMenu(workflow.name),
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (action) => switch (action) {
              _Action.edit => WorkflowsScreen._edit(context, workflow),
              _Action.share => shareFrom(
                context,
                (origin) =>
                    context.read<WorkflowsCubit>().share(workflow, origin),
              ),
              _Action.delete => _delete(context, workflow),
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _Action.edit,
                child: Text(strings.workflowEdit),
              ),
              PopupMenuItem(
                value: _Action.share,
                child: Text(strings.workflowShare),
              ),
              PopupMenuItem(
                value: _Action.delete,
                child: Text(strings.workflowDelete),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Asks first, because nothing brings a workflow back.
  static Future<void> _delete(BuildContext context, Workflow workflow) async {
    final strings = context.l10n;
    final cubit = context.read<WorkflowsCubit>();
    Widget answer(String label, {required bool sure}) => Builder(
      builder: (context) =>
          AppTextButton(label, onPressed: () => Navigator.pop(context, sure)),
    );
    final sure = await AppDialog.show<bool>(
      context,
      title: strings.workflowDeleteTitle(workflow.name),
      content: AppText(strings.workflowDeleteInfo),
      actions: [
        answer(strings.cancel, sure: false),
        answer(strings.workflowDelete, sure: true),
      ],
    );
    if (sure == true && !cubit.isClosed) await cubit.remove(workflow);
  }
}
