import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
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
