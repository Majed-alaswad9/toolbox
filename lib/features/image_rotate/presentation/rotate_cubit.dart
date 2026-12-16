import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../../images/presentation/photo_tool_cubit.dart';
import '../domain/rotation.dart';

@injectable
class RotateCubit extends PhotoToolCubit<PhotoRotation> {
  RotateCubit(PhotoRepository repository)
    : super(repository, rotateOperation, const PhotoRotation());

  @override
  PhotoRotation settingsFor(Photo source) => const PhotoRotation();

  void turn() => update(
    (_) => PhotoRotation(
      (state.settings.quarterTurns + 1) % 4,
      state.settings.tenths,
    ),
  );

  void adjust(int tenths) => update(
    (_) => PhotoRotation(state.settings.quarterTurns, tenths.clamp(-450, 450)),
  );

  void reset() => update(settingsFor);

  @override
  PhotoJob? jobFor(Photo source, PhotoRotation settings) =>
      settings.unchanged ? null : rotationJob(source, settings);
}
