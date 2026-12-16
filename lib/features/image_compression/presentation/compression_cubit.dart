import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../../images/presentation/photo_batch_cubit.dart';
import '../../images/presentation/photo_tool_cubit.dart';
import '../domain/compression.dart';

/// The settings value is the JPEG quality.
@injectable
class CompressionCubit extends PhotoToolCubit<int> {
  CompressionCubit(PhotoRepository repository)
    : super(repository, compressionOperation, 80);

  static const _lowest = 10, _highest = 100;
  static const _span = _highest - _lowest;

  /// Five-point steps between the lowest and highest JPEG quality.
  static const qualitySteps = _span ~/ 5;
  static int qualityFromSlider(double fraction) =>
      (_lowest + fraction.clamp(0, 1) * _span).round();
  static double sliderFromQuality(int quality) => (quality - _lowest) / _span;

  void setQuality(double fraction) =>
      update((_) => qualityFromSlider(fraction));

  @override
  PhotoJob jobFor(Photo source, int settings) =>
      compressionJob(source, settings);
}

/// Compresses several photos at the same quality.
@injectable
class CompressionBatchCubit extends PhotoBatchCubit<int> {
  CompressionBatchCubit(PhotoRepository repository)
    : super(repository, compressionOperation, 80);

  void setQuality(double fraction) =>
      update((_) => CompressionCubit.qualityFromSlider(fraction));

  @override
  PhotoJob jobFor(Photo source, int settings) =>
      compressionJob(source, settings);
}
