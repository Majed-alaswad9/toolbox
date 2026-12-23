import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../domain/workflow.dart';

/// What is typed and chosen so far. A step that is off keeps its value, so
/// turning it on again brings the value back.
final class WorkflowDraft extends Equatable {
  const WorkflowDraft({
    required this.id,
    required this.name,
    required this.steps,
    required this.edge,
    required this.format,
    required this.kilobytes,
    this.saving = false,
    this.failure,
  });

  factory WorkflowDraft.of(Workflow workflow) => WorkflowDraft(
    id: workflow.id,
    name: workflow.name,
    steps: {...workflow.steps},
    edge: '${workflow.edge ?? 1080}',
    format: workflow.format ?? PhotoFormat.webp,
    kilobytes: '${workflow.kilobytes ?? 200}',
  );

  final String id;
  final String name;
  final Set<WorkflowStep> steps;
  final String edge;
  final PhotoFormat format;
  final String kilobytes;
  final bool saving;
  final WorkflowFailure? failure;

  static int? _within(String text, ({int least, int most}) range) =>
      switch (int.tryParse(text)) {
        final value? when value >= range.least && value <= range.most => value,
        _ => null,
      };

  int? get edgeValue => _within(edge, workflowEdges);
  int? get kilobytesValue => _within(kilobytes, workflowKilobytes);
  bool get named => workflowName(name).isNotEmpty;

  /// Null while something is missing or out of range.
  Workflow? get workflow {
    final resizes = steps.contains(WorkflowStep.resize);
    final compresses = steps.contains(WorkflowStep.compress);
    if (!named ||
        steps.isEmpty ||
        resizes && edgeValue == null ||
        compresses && kilobytesValue == null) {
      return null;
    }
    return Workflow(
      id: id,
      name: workflowName(name),
      edge: resizes ? edgeValue : null,
      removeMetadata: steps.contains(WorkflowStep.metadata),
      format: steps.contains(WorkflowStep.convert) ? format : null,
      kilobytes: compresses ? kilobytesValue : null,
      zip: steps.contains(WorkflowStep.zip),
    );
  }

  WorkflowDraft copyWith({
    String? name,
    Set<WorkflowStep>? steps,
    String? edge,
    PhotoFormat? format,
    String? kilobytes,
    bool saving = false,
    WorkflowFailure? failure,
  }) => WorkflowDraft(
    id: id,
    name: name ?? this.name,
    steps: steps ?? this.steps,
    edge: edge ?? this.edge,
    format: format ?? this.format,
    kilobytes: kilobytes ?? this.kilobytes,
    saving: saving,
    failure: failure,
  );

  @override
  List<Object?> get props => [
    id,
    name,
    steps,
    edge,
    format,
    kilobytes,
    saving,
    failure,
  ];
}

@injectable
class WorkflowEditorCubit extends Cubit<WorkflowDraft> {
  WorkflowEditorCubit(this._repository, @factoryParam Workflow workflow)
    : super(WorkflowDraft.of(workflow));
  final WorkflowRepository _repository;

  void _edit(WorkflowDraft draft) {
    if (!state.saving) emit(draft);
  }

  void rename(String name) => _edit(state.copyWith(name: name));
  void setEdge(String text) => _edit(state.copyWith(edge: text));
  void setFormat(PhotoFormat format) => _edit(state.copyWith(format: format));
  void setKilobytes(String text) => _edit(state.copyWith(kilobytes: text));

  void toggle(WorkflowStep step, {required bool on}) => _edit(
    state.copyWith(
      steps: on ? {...state.steps, step} : ({...state.steps}..remove(step)),
    ),
  );

  /// True once the workflow is stored.
  Future<bool> save() async {
    final workflow = state.workflow;
    if (workflow == null || state.saving) return false;
    emit(state.copyWith(saving: true));
    try {
      await _repository.save(workflow);
      return !isClosed;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            failure: error == WorkflowFailure.full
                ? WorkflowFailure.full
                : WorkflowFailure.storage,
          ),
        );
      }
      return false;
    }
  }
}
