import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../core/design/design.dart';
import '../core/services/file_selection.dart';
import '../features/audio/presentation/convert_audio_cubit.dart';
import '../features/audio/presentation/convert_audio_screen.dart';
import '../features/audio/presentation/merge_audio_cubit.dart';
import '../features/audio/presentation/merge_audio_screen.dart';
import '../features/audio/presentation/trim_cubit.dart';
import '../features/audio/presentation/trim_screen.dart';
import '../features/device/presentation/battery_screen.dart';
import '../features/device/presentation/compass_screen.dart';
import '../features/device/presentation/detail_cubit.dart';
import '../features/device/presentation/device_info_screen.dart';
import '../features/device/presentation/live_cubit.dart';
import '../features/device/presentation/screen_info_screen.dart';
import '../features/device/presentation/sensors_screen.dart';
import '../features/device/presentation/storage_screen.dart';
import '../features/downloads/domain/download.dart';
import '../features/downloads/presentation/download_cubit.dart';
import '../features/downloads/presentation/download_screen.dart';
import '../features/files/presentation/files_cubit.dart';
import '../features/files/presentation/files_screen.dart';
import '../features/home/domain/catalog.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/home/presentation/tools_screen.dart';
import '../features/image_compression/presentation/compression_cubit.dart';
import '../features/image_compression/presentation/compression_screen.dart';
import '../features/image_convert/presentation/convert_cubit.dart';
import '../features/image_convert/presentation/convert_screen.dart';
import '../features/image_crop/presentation/crop_cubit.dart';
import '../features/image_rotate/presentation/rotate_cubit.dart';
import '../features/image_watermark/presentation/watermark_cubit.dart';
import '../features/image_background/presentation/background_cubit.dart';
import '../features/image_crop/presentation/crop_screen.dart';
import '../features/image_rotate/presentation/rotate_screen.dart';
import '../features/image_watermark/presentation/watermark_screen.dart';
import '../features/image_background/presentation/background_screen.dart';
import '../features/image_metadata/presentation/metadata_cubit.dart';
import '../features/image_metadata/presentation/metadata_screen.dart';
import '../features/image_resize/presentation/resize_cubit.dart';
import '../features/image_resize/presentation/resize_screen.dart';
import '../features/network/presentation/dns_cubit.dart';
import '../features/network/presentation/monitor_cubit.dart';
import '../features/network/presentation/monitor_screen.dart';
import '../features/network/presentation/dns_screen.dart';
import '../features/network/presentation/network_info_cubit.dart';
import '../features/network/presentation/network_info_screen.dart';
import '../features/network/presentation/speed_cubit.dart';
import '../features/network/presentation/speed_screen.dart';
import '../features/pdf/presentation/compress_pdf_cubit.dart';
import '../features/pdf/presentation/compress_pdf_screen.dart';
import '../features/pdf/presentation/extract_pdf_cubit.dart';
import '../features/pdf/presentation/extract_pdf_screen.dart';
import '../features/pdf/presentation/protect_pdf_cubit.dart';
import '../features/pdf/presentation/protect_pdf_screen.dart';
import '../features/pdf/presentation/unlock_pdf_cubit.dart';
import '../features/pdf/presentation/unlock_pdf_screen.dart';
import '../features/pdf/presentation/reorder_pdf_cubit.dart';
import '../features/pdf/presentation/reorder_pdf_screen.dart';
import '../features/pdf/presentation/merge_pdf_cubit.dart';
import '../features/pdf/presentation/merge_pdf_screen.dart';
import '../features/pdf/presentation/pdf_to_images_cubit.dart';
import '../features/pdf/presentation/pdf_to_images_screen.dart';
import '../features/pdf/presentation/images_to_pdf_cubit.dart';
import '../features/pdf/presentation/images_to_pdf_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/showcase/presentation/gallery_screen.dart';
import '../l10n/l10n.dart';
import '../features/text/presentation/counter_cubit.dart';
import '../features/text/presentation/counter_screen.dart';
import '../features/text/presentation/image_text_cubit.dart';
import '../features/text/presentation/image_text_screen.dart';
import '../features/text/presentation/lines_cubit.dart';
import '../features/text/presentation/lines_screen.dart';
import '../features/text/presentation/sort_cubit.dart';
import '../features/text/presentation/sort_screen.dart';
import '../features/text/presentation/speech_cubit.dart';
import '../features/text/presentation/speech_screen.dart';
import '../features/text/domain/transcript.dart';
import '../features/text/presentation/transcript_cubit.dart';
import '../features/text/presentation/transcript_screen.dart';
import '../features/videos/domain/video.dart';
import '../features/videos/presentation/details_cubit.dart';
import '../features/videos/presentation/details_screen.dart';
import '../features/videos/presentation/merge_cubit.dart';
import '../features/videos/presentation/merge_screen.dart';
import '../features/videos/presentation/video_cubit.dart';
import '../features/videos/presentation/video_screen.dart';
import '../features/utilities/presentation/password_cubit.dart';
import '../features/utilities/presentation/password_screen.dart';
import '../features/utilities/presentation/color_cubit.dart';
import '../features/utilities/presentation/color_screen.dart';
import '../features/utilities/presentation/dates_cubit.dart';
import '../features/utilities/presentation/dates_screen.dart';
import '../features/utilities/presentation/age_cubit.dart';
import '../features/utilities/presentation/age_screen.dart';
import '../features/utilities/presentation/base64_cubit.dart';
import '../features/utilities/presentation/base64_screen.dart';
import '../features/utilities/data/json_files.dart';
import '../features/utilities/presentation/json_cubit.dart';
import '../features/utilities/presentation/json_screen.dart';
import '../features/utilities/presentation/url_cubit.dart';
import '../features/utilities/presentation/url_screen.dart';
import '../features/utilities/presentation/uuid_cubit.dart';
import '../features/utilities/presentation/uuid_screen.dart';
import '../features/workflows/domain/workflow.dart';
import '../features/workflows/presentation/workflow_editor_cubit.dart';
import '../features/workflows/presentation/workflow_editor_screen.dart';
import '../features/workflows/presentation/workflow_run_cubit.dart';
import '../features/workflows/presentation/workflow_run_screen.dart';
import '../features/workflows/presentation/workflows_cubit.dart';
import '../features/workflows/presentation/workflows_screen.dart';
import 'shell.dart';

/// Creates one Cubit per visit to a tool.
typedef ToolFactories = ({
  VideoCubit Function() video,
  VideoMergeCubit Function() merge,
  VideoDetailsCubit Function() details,
  TrimCubit Function() audioTrim,
  ConvertAudioCubit Function() audioConvert,
  MergeAudioCubit Function() audioMerge,
  CompressionCubit Function() compression,
  ConvertCubit Function() convert,
  RotateCubit Function() rotate,
  WatermarkCubit Function() watermark,
  BackgroundCubit Function() background,
  CropCubit Function() crop,
  ResizeCubit Function() resize,
  MetadataCubit Function() metadata,
  CompressionBatchCubit Function() compressionBatch,
  ResizeBatchCubit Function() resizeBatch,
  ConvertBatchCubit Function() convertBatch,
  WorkflowsCubit Function() workflows,
  WorkflowEditorCubit Function(Workflow workflow) workflowEditor,
  WorkflowRunCubit Function(Workflow workflow) workflowRun,
  SpeedTestCubit Function() speed,
  NetworkInfoCubit Function() network,
  DnsCubit Function() dns,
  MonitorCubit Function() monitor,
  ImagesToPdfCubit Function() pdf,
  PdfToImagesCubit Function() pdfPages,
  MergePdfCubit Function() pdfMerge,
  CompressPdfCubit Function() pdfCompress,
  ReorderPdfCubit Function() pdfReorder,
  ExtractPdfCubit Function() pdfExtract,
  ProtectPdfCubit Function() pdfProtect,
  UnlockPdfCubit Function() pdfUnlock,
  ImageTextCubit Function() imageText,
  SpeechCubit Function() speech,
  TranscriptCubit Function() transcript,
  CounterCubit Function() counter,
  LinesCubit Function() lines,
  SortCubit Function() sort,
  DownloadCubit Function(DownloadKind kind) download,
  PasswordCubit Function() password,
  ColorCubit Function() color,
  DatesCubit Function() dates,
  AgeCubit Function() age,
  UuidCubit Function() uuid,
  Base64Cubit Function() base64,
  UrlCubit Function() url,
  JsonCubit Function() json,
  DeviceInfoCubit Function() deviceInfo,
  BatteryCubit Function() battery,
  StorageCubit Function() storage,
  ScreenCubit Function() screen,
  AccelerometerCubit Function() accelerometer,
  GyroscopeCubit Function() gyroscope,
  CompassCubit Function() compass,
  FilesCubit Function() files,
});

/// Tabs keep their own stacks. Tools and categories open above the tabs and
/// are pushed, so going back returns to wherever they were opened from.
GoRouter createRouter(FileSelection? galleryFiles, ToolFactories tools) {
  const gallery = '/gallery';
  final enabled = kDebugMode && galleryFiles != null;
  GoRoute tool(Tool tool, Widget Function() page) => GoRoute(
    path: tool.path,
    builder: (_, state) {
      if (tool == Tool.json && state.extra is SharedJson) {
        return BlocProvider(
          create: (_) => tools.json()..openShared(state.extra! as SharedJson),
          child: const JsonScreen(),
        );
      }
      return page();
    },
  );
  return GoRouter(
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/tools', builder: (_, _) => const ToolsScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/files',
                builder: (_, _) => BlocProvider(
                  create: (_) => tools.files()..initialize(),
                  child: const FilesScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, _) => SettingsScreen(
                  openGallery: enabled ? () => context.push(gallery) : null,
                ),
              ),
            ],
          ),
        ],
      ),
      for (final category in ToolCategory.values)
        GoRoute(
          path: category.path,
          builder: (_, _) => CategoryScreen(category),
        ),
      for (final entry in Tool.values)
        tool(entry, switch (entry) {
          Tool.videoConvert ||
          Tool.videoResize ||
          Tool.videoGif ||
          Tool.videoAudio ||
          Tool.videoCompress => () => BlocProvider(
            create: (_) => tools.video(),
            child: VideoScreen(switch (entry) {
              Tool.videoConvert => VideoTool.convert,
              Tool.videoResize => VideoTool.resize,
              Tool.videoGif => VideoTool.gif,
              Tool.videoAudio => VideoTool.audio,
              _ => VideoTool.compress,
            }),
          ),
          Tool.videoDetails => () => BlocProvider(
            create: (_) => tools.details(),
            child: const DetailsScreen(),
          ),
          Tool.audioTrim => () => BlocProvider(
            create: (_) => tools.audioTrim()..initialize(),
            child: const TrimScreen(),
          ),
          Tool.audioConvert => () => BlocProvider(
            create: (_) => tools.audioConvert()..initialize(),
            child: const ConvertAudioScreen(),
          ),
          Tool.audioMerge => () => BlocProvider(
            create: (_) => tools.audioMerge()..initialize(),
            child: const MergeAudioScreen(),
          ),
          Tool.speedTest => () => BlocProvider(
            create: (_) => tools.speed()..initialize(),
            child: const SpeedScreen(),
          ),
          Tool.networkInfo => () => BlocProvider(
            create: (_) => tools.network()..initialize(),
            child: const NetworkInfoScreen(),
          ),
          Tool.dnsLookup => () => BlocProvider(
            create: (_) => tools.dns()..initialize(),
            child: const DnsScreen(),
          ),
          Tool.connectionMonitor => () => BlocProvider(
            create: (_) => tools.monitor()..initialize(),
            child: const MonitorScreen(),
          ),
          Tool.imagesToPdf => () => BlocProvider(
            create: (_) => tools.pdf()..initialize(),
            child: const ImagesToPdfScreen(),
          ),
          Tool.pdfToImages => () => BlocProvider(
            create: (_) => tools.pdfPages()..initialize(),
            child: const PdfToImagesScreen(),
          ),
          Tool.mergePdf => () => BlocProvider(
            create: (_) => tools.pdfMerge()..initialize(),
            child: const MergePdfScreen(),
          ),
          Tool.compressPdf => () => BlocProvider(
            create: (_) => tools.pdfCompress()..initialize(),
            child: const CompressPdfScreen(),
          ),
          Tool.reorderPdf => () => BlocProvider(
            create: (_) => tools.pdfReorder()..initialize(),
            child: const ReorderPdfScreen(),
          ),
          Tool.extractPdf => () => BlocProvider(
            create: (_) => tools.pdfExtract()..initialize(),
            child: const ExtractPdfScreen(),
          ),
          Tool.protectPdf => () => BlocProvider(
            create: (_) => tools.pdfProtect()..initialize(),
            child: const ProtectPdfScreen(),
          ),
          Tool.unlockPdf => () => BlocProvider(
            create: (_) => tools.pdfUnlock()..initialize(),
            child: const UnlockPdfScreen(),
          ),
          Tool.imageText => () => BlocProvider(
            create: (_) => tools.imageText()..initialize(),
            child: const ImageTextScreen(),
          ),
          Tool.speech => () => Builder(
            builder: (context) {
              // Voices are listed with language names the user can read.
              final language = Localizations.localeOf(context).languageCode;
              return BlocProvider(
                create: (_) => tools.speech()..initialize(language),
                child: const SpeechScreen(),
              );
            },
          ),
          Tool.transcript => () => Builder(
            builder: (context) {
              // People mostly record the language they use the app in.
              final arabic =
                  Localizations.localeOf(context).languageCode == 'ar';
              return BlocProvider(
                create: (_) => tools.transcript()
                  ..initialize(
                    arabic ? SpokenLanguage.arabic : SpokenLanguage.english,
                  ),
                child: const TranscriptScreen(),
              );
            },
          ),
          Tool.wordCounter => () => BlocProvider(
            create: (_) => tools.counter(),
            child: const CounterScreen(),
          ),
          Tool.uniqueLines => () => BlocProvider(
            create: (_) => tools.lines(),
            child: const LinesScreen(),
          ),
          Tool.sortLines => () => BlocProvider(
            create: (_) => tools.sort(),
            child: const SortScreen(),
          ),
          Tool.fileDownload || Tool.videoDownload => () => BlocProvider(
            create: (_) => tools.download(
              entry == Tool.videoDownload
                  ? DownloadKind.video
                  : DownloadKind.file,
            )..initialize(),
            child: const DownloadScreen(),
          ),
          Tool.password => () => BlocProvider(
            create: (_) => tools.password(),
            child: const PasswordScreen(),
          ),
          Tool.color => () => BlocProvider(
            create: (_) => tools.color(),
            child: const ColorScreen(),
          ),
          Tool.dates => () => BlocProvider(
            create: (_) => tools.dates(),
            child: const DatesScreen(),
          ),
          Tool.age => () => BlocProvider(
            create: (_) => tools.age(),
            child: const AgeScreen(),
          ),
          Tool.url => () => BlocProvider(
            create: (_) => tools.url(),
            child: const UrlScreen(),
          ),
          Tool.json => () => BlocProvider(
            create: (_) => tools.json(),
            child: const JsonScreen(),
          ),
          Tool.deviceInfo => () => BlocProvider(
            create: (_) => tools.deviceInfo()..initialize(),
            child: const DeviceInfoScreen(),
          ),
          Tool.battery => () => BlocProvider(
            create: (_) => tools.battery()..initialize(),
            child: const BatteryScreen(),
          ),
          Tool.storage => () => BlocProvider(
            create: (_) => tools.storage()..initialize(),
            child: const StorageScreen(),
          ),
          Tool.screen => () => BlocProvider(
            create: (_) => tools.screen()..initialize(),
            child: const ScreenInfoScreen(),
          ),
          Tool.sensors => () => MultiBlocProvider(
            providers: [
              BlocProvider(create: (_) => tools.accelerometer()..initialize()),
              BlocProvider(create: (_) => tools.gyroscope()..initialize()),
            ],
            child: const SensorsScreen(),
          ),
          Tool.compass => () => BlocProvider(
            create: (_) => tools.compass()..initialize(),
            child: const CompassScreen(),
          ),
          Tool.base64 => () => BlocProvider(
            create: (_) => tools.base64(),
            child: const Base64Screen(),
          ),
          Tool.uuid => () => BlocProvider(
            create: (_) => tools.uuid(),
            child: const UuidScreen(),
          ),
          Tool.videoMerge => () => BlocProvider(
            create: (_) => tools.merge(),
            child: const MergeScreen(),
          ),
          Tool.rotate => () => BlocProvider(
            create: (_) => tools.rotate()..initialize(),
            child: const RotateScreen(),
          ),
          Tool.watermark => () => BlocProvider(
            create: (_) => tools.watermark()..initialize(),
            child: const WatermarkScreen(),
          ),
          Tool.background => () => BlocProvider(
            create: (_) => tools.background()..initialize(),
            child: const BackgroundScreen(),
          ),
          Tool.crop => () => BlocProvider(
            create: (_) => tools.crop()..initialize(),
            child: const CropScreen(),
          ),
          Tool.compress => () => BlocProvider(
            create: (_) => tools.compression()..initialize(),
            child: const CompressionScreen(),
          ),
          Tool.resize => () => BlocProvider(
            create: (_) => tools.resize()..initialize(),
            child: const ResizeScreen(),
          ),
          Tool.convert => () => BlocProvider(
            create: (_) => tools.convert()..initialize(),
            child: const ConvertScreen(),
          ),
          Tool.metadata => () => BlocProvider(
            create: (_) => tools.metadata()..initialize(),
            child: const MetadataScreen(),
          ),
          Tool.workflow => () => BlocProvider(
            create: (_) => tools.workflows()..load(),
            child: const WorkflowsScreen(),
          ),
        }),
      GoRoute(
        path: workflowEditorPath,
        redirect: _needsWorkflow,
        builder: (_, state) => BlocProvider(
          create: (_) => tools.workflowEditor(state.extra! as Workflow),
          child: const WorkflowEditorScreen(),
        ),
      ),
      GoRoute(
        path: workflowRunPath,
        redirect: _needsWorkflow,
        builder: (_, state) => BlocProvider(
          create: (_) =>
              tools.workflowRun(state.extra! as Workflow)..initialize(),
          child: const WorkflowRunScreen(),
        ),
      ),
      for (final entry in Tool.batched)
        GoRoute(
          path: entry.batchPath,
          builder: (_, _) => switch (entry) {
            Tool.compress => BlocProvider(
              create: (_) => tools.compressionBatch()..initialize(),
              child: const CompressionBatchScreen(),
            ),
            Tool.resize => BlocProvider(
              create: (_) => tools.resizeBatch()..initialize(),
              child: const ResizeBatchScreen(),
            ),
            Tool.convert => BlocProvider(
              create: (_) => tools.convertBatch()..initialize(),
              child: const ConvertBatchScreen(),
            ),
            _ => throw StateError('$entry has no batch page'),
          },
        ),
      if (enabled)
        GoRoute(
          path: gallery,
          builder: (_, _) => GalleryScreen(files: galleryFiles),
        ),
    ],
    errorBuilder: (context, _) => AppScaffold(
      title: context.l10n.appName,
      body: Center(
        child: AppErrorView(
          message: context.l10n.missing,
          actionLabel: context.l10n.home,
          onRetry: () => context.go('/'),
        ),
      ),
    ),
  );
}

/// These pages get their workflow from the list, never from a link.
String? _needsWorkflow(BuildContext _, GoRouterState state) =>
    state.extra is Workflow ? null : Tool.workflow.path;
