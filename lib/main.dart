import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'app/toolix.dart';
import 'core/design/design.dart';
import 'core/di/dependencies.dart';
import 'core/services/errors.dart';
import 'core/services/file_selection.dart';
import 'features/image_compression/presentation/compression_cubit.dart';
import 'features/image_convert/presentation/convert_cubit.dart';
import 'features/image_crop/presentation/crop_cubit.dart';
import 'features/image_rotate/presentation/rotate_cubit.dart';
import 'features/image_watermark/presentation/watermark_cubit.dart';
import 'features/image_resize/presentation/resize_cubit.dart';
import 'features/settings/presentation/settings_cubit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installErrorHandlers();
  AppTypography.registerLicense();
  final services = configureDependencies();
  final settings = services<SettingsCubit>();
  await settings.restore();
  runApp(
    ToolixApp(
      settings: settings,
      images: (
        compression: () => services<CompressionCubit>(),
        convert: () => services<ConvertCubit>(),
        crop: () => services<CropCubit>(),
        rotate: () => services<RotateCubit>(),
        watermark: () => services<WatermarkCubit>(),
        resize: () => services<ResizeCubit>(),
      ),
      galleryFiles: kDebugMode ? services<FileSelection>() : null,
      onDispose: () => services.reset(),
    ),
  );
}
