import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/domain/photo.dart';
import '../../images/presentation/photo_batch_view.dart';
import '../../images/presentation/photo_tool_view.dart';
import '../domain/workflow.dart';
import 'workflow_run_cubit.dart';
import 'workflow_views.dart';

/// Chooses photos and runs all steps of one workflow on them.
class WorkflowRunScreen extends StatelessWidget {
  const WorkflowRunScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<WorkflowRunCubit>();
    final workflow = cubit.state.settings;
    return PhotoBatchView(
      cubit: cubit,
      title: workflow.name,
      help: strings.workflowRunHelp,
      intro: AppCard(child: WorkflowStepList(workflow)),
      action: (_) => strings.workflowRun,
      actionIcon: Icons.play_arrow_rounded,
      options: null,
      describe: (source) => _plan(strings, source, workflow),
      outcome: (source, copy) {
        final item = cubit.state.items.firstWhere((item) => item.copy == copy);
        return [
          strings.formatName(copy.format),
          if (item.size case final size?) strings.photoSize(size),
          strings.fileSize(copy.bytes),
        ].join(' · ');
      },
      skipped: (_) => strings.workflowNoChange,
      sharePack: strings.workflowShareZip,
    );
  }

  /// What the workflow makes of one photo, before it runs.
  static String _plan(
    AppLocalizations strings,
    Photo source,
    Workflow workflow,
  ) {
    final job = workflowJob(source, workflow);
    if (job == null) return strings.workflowNoChange;
    if (job.stripMetadata) return strings.workflowCleaned;
    final fits =
        workflow.maxBytes == null || source.bytes <= workflow.maxBytes!;
    if (fits && job.format == source.format && job.size == source.size) {
      return strings.workflowKept;
    }
    return [
      [strings.formatName(job.format), strings.photoSize(job.size)].join(' · '),
      if (source.frames > 1 && !source.animated)
        strings.pagesLost(source.frames)
      else if (source.animated && !job.format.supportsAnimation)
        strings.animationLost(source.frames),
    ].join('\n');
  }
}
