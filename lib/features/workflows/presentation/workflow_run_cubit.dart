import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../../images/presentation/photo_batch_cubit.dart';
import '../domain/workflow.dart';

/// Runs one workflow on a batch of photos.
@injectable
class WorkflowRunCubit extends PhotoBatchCubit<Workflow> {
  WorkflowRunCubit(
    PhotoRepository photos,
    this._runner,
    @factoryParam Workflow workflow,
  ) : super(photos, workflowOperation, workflow, anyFormat: true);
  final WorkflowRunner _runner;

  /// Holds the images of the current run until they are in the ZIP.
  String? _folder;

  @override
  PhotoJob? jobFor(Photo source, Workflow settings) =>
      workflowJob(source, settings);

  @override
  bool packs(Workflow settings) => settings.zip;

  @override
  Future<WorkflowCopy> process(
    Photo source,
    PhotoJob job,
    Workflow settings, {
    required bool Function() cancelled,
    required void Function(double fraction) saving,
  }) async => _runner.process(
    source,
    job,
    maxBytes: settings.maxBytes,
    folder: settings.zip ? _folder ??= await _runner.openFolder() : null,
    cancelled: cancelled,
    saving: saving,
  );

  @override
  Future<SavedPhoto> pack(
    List<SavedPhoto> copies, {
    required bool Function() cancelled,
    required void Function(double fraction) saving,
  }) => _runner.pack(copies, cancelled: cancelled, saving: saving);

  @override
  Future<void> run() async {
    // A second tap must not close the folder of the first run.
    if (!canRun) return;
    try {
      await super.run();
    } finally {
      final folder = _folder;
      _folder = null;
      if (folder != null) await _runner.closeFolder(folder);
    }
  }

  @override
  Future<void> deliver(List<SavedPhoto> files, ShareOrigin origin) =>
      files.length == 1 && files.single == state.pack
      ? _runner.sharePack(files.single, origin)
      : super.deliver(files, origin);
}
