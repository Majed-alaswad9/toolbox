import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart';
import '../domain/workflow.dart';

extension WorkflowTexts on AppLocalizations {
  /// What a step does with the values of [workflow].
  String workflowStep(Workflow workflow, WorkflowStep step) => switch (step) {
    WorkflowStep.resize => stepResizeTo(pixels(workflow.edge!)),
    WorkflowStep.metadata => stepMetadata,
    WorkflowStep.convert => stepConvertTo(formatName(workflow.format!)),
    WorkflowStep.compress => stepCompressTo(stepKilobytes(workflow.kilobytes!)),
    WorkflowStep.zip => stepZip,
  };

  String workflowFailure(WorkflowFailure failure) => switch (failure) {
    WorkflowFailure.invalid => workflowInvalid,
    WorkflowFailure.newer => workflowNewer,
    WorkflowFailure.full => workflowFull(workflowLimit),
    WorkflowFailure.read => workflowReadFailed,
    WorkflowFailure.storage => workflowSaveFailed,
  };
}

extension WorkflowStepIcons on WorkflowStep {
  IconData get icon => switch (this) {
    WorkflowStep.resize => Icons.open_in_full_rounded,
    WorkflowStep.metadata => Icons.location_off_outlined,
    WorkflowStep.convert => Icons.sync_rounded,
    WorkflowStep.compress => Icons.compress_rounded,
    WorkflowStep.zip => Icons.folder_zip_outlined,
  };
}

/// The steps of a workflow, one per line.
class WorkflowStepList extends StatelessWidget {
  const WorkflowStepList(this.workflow, {super.key});
  final Workflow workflow;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.xs,
    children: [
      for (final step in workflow.steps)
        Row(
          spacing: AppSpacing.sm,
          children: [
            Icon(
              step.icon,
              size: AppSpacing.iconSmall,
              color: context.colors.onSurfaceVariant,
            ),
            Expanded(
              child: AppText(
                context.l10n.workflowStep(workflow, step),
                role: TextRole.hint,
              ),
            ),
          ],
        ),
    ],
  );
}
