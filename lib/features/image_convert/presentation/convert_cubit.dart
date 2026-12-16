import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../../images/presentation/photo_batch_cubit.dart';
import '../../images/presentation/photo_tool_cubit.dart';
import '../domain/conversion.dart';

@injectable
class ConvertCubit extends PhotoToolCubit<PhotoFormat> {
  ConvertCubit(PhotoRepository repository)
    : super(repository, convertOperation, PhotoFormat.jpeg, anyFormat: true);

  @override
  PhotoFormat settingsFor(Photo source) =>
      suggestedTarget(source, state.settings);

  void selectFormat(PhotoFormat target) {
    if (target == state.settings) return;
    update(
      (source) =>
          conversionTargets(source).contains(target) ? target : state.settings,
    );
  }

  @override
  PhotoJob? jobFor(Photo source, PhotoFormat settings) =>
      conversionJob(source, settings);
}

/// Converts several photos to one format. Photos already in that format are
/// skipped.
@injectable
class ConvertBatchCubit extends PhotoBatchCubit<PhotoFormat> {
  ConvertBatchCubit(PhotoRepository repository)
    : super(repository, convertOperation, PhotoFormat.jpeg, anyFormat: true);

  /// Whether this device can write HEIC, as the first photo found out.
  bool get canWriteHeic =>
      state.items.firstOrNull?.source.canWriteHeic ?? false;

  void selectFormat(PhotoFormat target) {
    if (target == PhotoFormat.heif && !canWriteHeic) return;
    update((_) => target);
  }

  @override
  PhotoJob? jobFor(Photo source, PhotoFormat settings) =>
      conversionJob(source, settings);
}
