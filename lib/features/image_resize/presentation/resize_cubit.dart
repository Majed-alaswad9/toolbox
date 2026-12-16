import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../../images/presentation/photo_batch_cubit.dart';
import '../../images/presentation/photo_tool_cubit.dart';
import '../domain/resize.dart';

@injectable
class ResizeCubit extends PhotoToolCubit<ResizeTarget> {
  ResizeCubit(PhotoRepository repository)
    : super(
        repository,
        resizeOperation,
        const ResizeTarget.invalid(SizeField.width),
      );

  void enter(SizeField field, String text) =>
      update((source) => targetFrom(source.size, field, text));

  void choosePreset(int percent) => update(
    (source) => switch (presetSize(source.size, percent)) {
      final size? => ResizeTarget(size),
      null => state.settings,
    },
  );

  @override
  ResizeTarget settingsFor(Photo source) => defaultTarget(source.size);

  @override
  PhotoJob? jobFor(Photo source, ResizeTarget settings) =>
      switch (settings.size) {
        final size? => resizeJob(source, size),
        null => null,
      };
}

/// Resizes several photos by one rule.
@injectable
class ResizeBatchCubit extends PhotoBatchCubit<ResizeRule> {
  ResizeBatchCubit(PhotoRepository repository)
    : super(repository, resizeOperation, const ResizeRule.percent(50));

  void choose(ResizeRule rule) => update((_) => rule);

  @override
  PhotoJob? jobFor(Photo source, ResizeRule settings) =>
      switch (settings.sizeFor(source.size)) {
        final size? => resizeJob(source, size),
        null => null,
      };
}
