import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../../images/domain/watermark.dart';
import '../../images/presentation/photo_tool_cubit.dart';
import '../domain/watermark_job.dart';

@injectable
class WatermarkCubit extends PhotoToolCubit<Watermark> {
  WatermarkCubit(this._photos)
    : super(_photos, watermarkOperation, const Watermark());
  final PhotoRepository _photos;

  @override
  PhotoJob? jobFor(Photo source, Watermark settings) =>
      watermarkJob(source, settings);

  @override
  Watermark settingsFor(Photo source) => const Watermark();

  void text(String value) =>
      update((_) => state.settings.copyWith(text: value));
  void mode(bool logo) => update((_) => state.settings.copyWith(useLogo: logo));
  void color(bool dark) => update((_) => state.settings.copyWith(dark: dark));
  void position(MarkPosition value) =>
      update((_) => state.settings.copyWith(position: value));
  void size(int value) =>
      update((_) => state.settings.copyWith(size: value.clamp(10, 90)));
  void opacity(int value) =>
      update((_) => state.settings.copyWith(opacity: value.clamp(10, 100)));

  Future<void> pickLogo() async {
    if (isClosed ||
        state.phase != PhotoPhase.ready ||
        !state.settings.useLogo) {
      return;
    }
    final previous = state;
    emit(previous.transition(PhotoPhase.picking));
    try {
      final image = await _photos.pick();
      if (image == null) {
        if (!isClosed) emit(previous);
        return;
      }
      final logo = Logo(image.preview, image.size.width / image.size.height);
      if (image.path != previous.source!.path) await _photos.discard(image);
      if (isClosed) return;
      emit(
        PhotoToolState(
          PhotoPhase.ready,
          settings: previous.settings.copyWith(logo: logo),
          source: previous.source,
          recent: previous.recent,
        ),
      );
    } catch (error) {
      if (!isClosed) {
        emit(
          previous.transition(
            PhotoPhase.ready,
            failure: error is PhotoFailure ? error : PhotoFailure.read,
          ),
        );
      }
    }
  }
}
