import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart' show ShareOrigin;
import '../domain/workflow.dart';

enum WorkflowsPhase { loading, ready, failed }

final class WorkflowsState extends Equatable {
  const WorkflowsState(
    this.phase, {
    this.workflows = const [],
    this.opening = false,
    this.failure,
  });
  final WorkflowsPhase phase;
  final List<Workflow> workflows;

  /// A shared file is being chosen or read.
  final bool opening;

  /// Why the last action had no effect.
  final WorkflowFailure? failure;

  @override
  List<Object?> get props => [phase, workflows, opening, failure];
}

/// The list of saved workflows.
@injectable
class WorkflowsCubit extends Cubit<WorkflowsState> {
  WorkflowsCubit(this._repository)
    : super(const WorkflowsState(WorkflowsPhase.loading));
  final WorkflowRepository _repository;
  bool _sharing = false;

  Future<void> load() async {
    if (state.phase == WorkflowsPhase.failed) {
      emit(const WorkflowsState(WorkflowsPhase.loading));
    }
    try {
      final workflows = await _repository.all();
      if (isClosed) return;
      emit(WorkflowsState(WorkflowsPhase.ready, workflows: workflows));
    } catch (_) {
      if (!isClosed) emit(const WorkflowsState(WorkflowsPhase.failed));
    }
  }

  /// A shared workflow to look over before saving it. Null when none was
  /// read; the state then says why, unless the user cancelled.
  Future<Workflow?> open() async {
    if (state.opening || state.phase != WorkflowsPhase.ready) return null;
    _show(opening: true);
    try {
      final workflow = await _repository.open();
      if (isClosed) return null;
      _show();
      return workflow;
    } catch (error) {
      _show(failure: error is WorkflowFailure ? error : WorkflowFailure.read);
      return null;
    }
  }

  Future<void> remove(Workflow workflow) async {
    try {
      await _repository.remove(workflow);
      await load();
    } catch (_) {
      _show(failure: WorkflowFailure.storage);
    }
  }

  /// False only when the file could not be handed to the platform.
  Future<bool> share(Workflow workflow, ShareOrigin origin) async {
    if (_sharing) return true; // The sheet from the first tap is opening.
    _sharing = true;
    try {
      await _repository.share(workflow, origin);
      return true;
    } catch (_) {
      return false;
    } finally {
      _sharing = false;
    }
  }

  void _show({bool opening = false, WorkflowFailure? failure}) {
    if (isClosed) return;
    emit(
      WorkflowsState(
        state.phase,
        workflows: state.workflows,
        opening: opening,
        failure: failure,
      ),
    );
  }
}
