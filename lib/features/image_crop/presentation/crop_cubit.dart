import 'dart:ui' show Offset, Rect;

import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../../images/presentation/photo_tool_cubit.dart';
import '../domain/crop.dart';

@injectable
class CropCubit extends PhotoToolCubit<CropSettings> {
  CropCubit(PhotoRepository repository)
    : super(
        repository,
        cropOperation,
        const CropSettings(CropAspect.free, Rect.zero),
      );

  /// A new photo starts fully framed in the shape chosen last.
  @override
  CropSettings settingsFor(Photo source) =>
      cropFor(source.size, state.settings.aspect);

  /// Choosing a shape again frames as much of the photo as it allows.
  /// Choosing free keeps the current frame.
  void selectAspect(CropAspect aspect) => update(
    (source) => aspect == CropAspect.free
        ? CropSettings(aspect, state.settings.frame)
        : cropFor(source.size, aspect),
  );

  /// [delta] is in source pixels, measured from where the drag began.
  void drag(CropHandle handle, Rect start, Offset delta) => update(
    (source) => CropSettings(
      state.settings.aspect,
      dragFrame(
        start,
        handle,
        delta,
        photo: source.size,
        ratio: state.settings.aspect.ratioFor(source.size),
      ),
    ),
  );

  void reset() =>
      update((source) => cropFor(source.size, state.settings.aspect));

  @override
  PhotoJob? jobFor(Photo source, CropSettings settings) =>
      settings.frame.isEmpty ? null : cropJob(source, settings);
}
