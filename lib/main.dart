import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

import 'app/toolix.dart';
import 'features/audio/presentation/convert_audio_cubit.dart';
import 'features/audio/presentation/merge_audio_cubit.dart';
import 'features/audio/presentation/trim_cubit.dart';
import 'features/videos/presentation/details_cubit.dart';
import 'features/videos/presentation/merge_cubit.dart';
import 'features/videos/presentation/video_cubit.dart';
import 'core/design/design.dart';
import 'core/di/dependencies.dart';
import 'core/services/errors.dart';
import 'core/services/file_selection.dart';
import 'features/downloads/domain/download.dart';
import 'features/downloads/presentation/download_cubit.dart';
import 'features/files/presentation/files_cubit.dart';
import 'features/image_compression/presentation/compression_cubit.dart';
import 'features/image_convert/presentation/convert_cubit.dart';
import 'features/image_crop/presentation/crop_cubit.dart';
import 'features/image_rotate/presentation/rotate_cubit.dart';
import 'features/image_watermark/presentation/watermark_cubit.dart';
import 'features/image_background/presentation/background_cubit.dart';
import 'features/image_metadata/presentation/metadata_cubit.dart';
import 'features/image_resize/presentation/resize_cubit.dart';
import 'features/network/presentation/dns_cubit.dart';
import 'features/network/presentation/monitor_cubit.dart';
import 'features/network/presentation/network_info_cubit.dart';
import 'features/network/presentation/speed_cubit.dart';
import 'features/pdf/presentation/compress_pdf_cubit.dart';
import 'features/pdf/presentation/extract_pdf_cubit.dart';
import 'features/pdf/presentation/protect_pdf_cubit.dart';
import 'features/pdf/presentation/unlock_pdf_cubit.dart';
import 'features/pdf/presentation/merge_pdf_cubit.dart';
import 'features/pdf/presentation/pdf_to_images_cubit.dart';
import 'features/pdf/presentation/reorder_pdf_cubit.dart';
import 'features/pdf/presentation/images_to_pdf_cubit.dart';
import 'features/device/presentation/detail_cubit.dart';
import 'features/device/presentation/live_cubit.dart';
import 'features/settings/presentation/settings_cubit.dart';
import 'features/text/presentation/counter_cubit.dart';
import 'features/text/presentation/image_text_cubit.dart';
import 'features/text/presentation/lines_cubit.dart';
import 'features/text/presentation/sort_cubit.dart';
import 'features/text/presentation/speech_cubit.dart';
import 'features/text/presentation/transcript_cubit.dart';
import 'features/utilities/presentation/password_cubit.dart';
import 'features/utilities/presentation/color_cubit.dart';
import 'features/utilities/presentation/dates_cubit.dart';
import 'features/utilities/presentation/age_cubit.dart';
import 'features/utilities/presentation/base64_cubit.dart';
import 'features/utilities/presentation/json_cubit.dart';
import 'features/utilities/presentation/url_cubit.dart';
import 'features/utilities/presentation/uuid_cubit.dart';
import 'features/workflows/presentation/workflow_editor_cubit.dart';
import 'features/workflows/presentation/workflow_run_cubit.dart';
import 'features/workflows/presentation/workflows_cubit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installErrorHandlers();
  AppTypography.registerLicense();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'U²-Net (Xuebin Qin et al.)',
    ], await rootBundle.loadString('assets/models/U2NET_LICENSE.txt'));
    yield LicenseEntryWithLineBreaks(const [
      'PP-OCRv5 (PaddlePaddle Authors)',
    ], await rootBundle.loadString('assets/models/PADDLEOCR_LICENSE.txt'));
    yield LicenseEntryWithLineBreaks(const [
      'Moonshine (Moonshine AI)',
    ], await rootBundle.loadString('assets/models/MOONSHINE_LICENSE.txt'));
    for (final file in ['ORT_LICENSE', 'ORT_NOTICES']) {
      yield LicenseEntryWithLineBreaks(const [
        'ONNX Runtime',
      ], await rootBundle.loadString('assets/models/$file.txt'));
    }
  });
  final services = configureDependencies();
  final settings = services<SettingsCubit>();
  await settings.restore();
  runApp(
    ToolixApp(
      settings: settings,
      tools: (
        video: () => services<VideoCubit>(),
        merge: () => services<VideoMergeCubit>(),
        details: () => services<VideoDetailsCubit>(),
        audioTrim: () => services<TrimCubit>(),
        audioConvert: () => services<ConvertAudioCubit>(),
        audioMerge: () => services<MergeAudioCubit>(),
        compression: () => services<CompressionCubit>(),
        convert: () => services<ConvertCubit>(),
        crop: () => services<CropCubit>(),
        rotate: () => services<RotateCubit>(),
        watermark: () => services<WatermarkCubit>(),
        background: () => services<BackgroundCubit>(),
        resize: () => services<ResizeCubit>(),
        metadata: () => services<MetadataCubit>(),
        compressionBatch: () => services<CompressionBatchCubit>(),
        resizeBatch: () => services<ResizeBatchCubit>(),
        convertBatch: () => services<ConvertBatchCubit>(),
        workflows: () => services<WorkflowsCubit>(),
        workflowEditor: (workflow) =>
            services<WorkflowEditorCubit>(param1: workflow),
        workflowRun: (workflow) => services<WorkflowRunCubit>(param1: workflow),
        speed: () => services<SpeedTestCubit>(),
        network: () => services<NetworkInfoCubit>(),
        dns: () => services<DnsCubit>(),
        monitor: () => services<MonitorCubit>(),
        pdf: () => services<ImagesToPdfCubit>(),
        pdfPages: () => services<PdfToImagesCubit>(),
        pdfMerge: () => services<MergePdfCubit>(),
        pdfCompress: () => services<CompressPdfCubit>(),
        pdfReorder: () => services<ReorderPdfCubit>(),
        pdfExtract: () => services<ExtractPdfCubit>(),
        pdfProtect: () => services<ProtectPdfCubit>(),
        pdfUnlock: () => services<UnlockPdfCubit>(),
        imageText: () => services<ImageTextCubit>(),
        speech: () => services<SpeechCubit>(),
        transcript: () => services<TranscriptCubit>(),
        counter: () => services<CounterCubit>(),
        lines: () => services<LinesCubit>(),
        sort: () => services<SortCubit>(),
        download: (kind) => services<DownloadCubit>(param1: kind),
        password: () => services<PasswordCubit>(),
        color: () => services<ColorCubit>(),
        dates: () => services<DatesCubit>(),
        age: () => services<AgeCubit>(),
        uuid: () => services<UuidCubit>(),
        base64: () => services<Base64Cubit>(),
        url: () => services<UrlCubit>(),
        json: () => services<JsonCubit>(),
        deviceInfo: () => services<DeviceInfoCubit>(),
        battery: () => services<BatteryCubit>(),
        storage: () => services<StorageCubit>(),
        screen: () => services<ScreenCubit>(),
        accelerometer: () => services<AccelerometerCubit>(),
        gyroscope: () => services<GyroscopeCubit>(),
        compass: () => services<CompassCubit>(),
        files: () => services<FilesCubit>(),
      ),
      downloads: services<Downloads>(),
      receiveJson: true,
      galleryFiles: kDebugMode ? services<FileSelection>() : null,
      onDispose: () => services.reset(),
    ),
  );
}
