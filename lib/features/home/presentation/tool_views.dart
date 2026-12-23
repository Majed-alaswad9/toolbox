import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../domain/catalog.dart';

extension ToolText on AppLocalizations {
  /// The long name, used in lists and on the tool's own page.
  String toolTitle(Tool tool) => switch (tool) {
    Tool.videoCompress => videoCompression,
    Tool.videoResize => videoResize,
    Tool.videoConvert => videoConvert,
    Tool.videoGif => videoGif,
    Tool.videoAudio => videoAudio,
    Tool.videoMerge => videoMerge,
    Tool.videoDetails => videoDetails,
    Tool.audioTrim => audioTrim,
    Tool.audioConvert => audioConvert,
    Tool.audioMerge => audioMerge,
    Tool.speedTest => speedTest,
    Tool.networkInfo => networkInfo,
    Tool.dnsLookup => dnsLookup,
    Tool.connectionMonitor => connectionMonitor,
    Tool.imagesToPdf => imagesToPdf,
    Tool.pdfToImages => pdfToImages,
    Tool.mergePdf => mergePdf,
    Tool.compressPdf => compressPdf,
    Tool.reorderPdf => reorderPdf,
    Tool.extractPdf => extractPdf,
    Tool.protectPdf => protectPdf,
    Tool.unlockPdf => unlockPdf,
    Tool.imageText => imageText,
    Tool.speech => speech,
    Tool.transcript => transcript,
    Tool.wordCounter => wordCounter,
    Tool.uniqueLines => linesTool,
    Tool.sortLines => sortTool,
    Tool.fileDownload => fileDownloader,
    Tool.videoDownload => videoDownloader,
    Tool.password => passwordTool,
    Tool.color => colorTool,
    Tool.dates => dateTool,
    Tool.age => ageTool,
    Tool.uuid => uuidTool,
    Tool.base64 => base64Tool,
    Tool.url => urlTool,
    Tool.json => jsonTool,
    Tool.deviceInfo => deviceInfo,
    Tool.battery => batteryInfo,
    Tool.storage => storageInfo,
    Tool.screen => screenInfo,
    Tool.sensors => sensorInfo,
    Tool.compass => compass,
    Tool.crop => imageCrop,
    Tool.rotate => imageRotate,
    Tool.watermark => imageWatermark,
    Tool.background => imageBackground,
    Tool.compress => imageCompression,
    Tool.resize => imageResize,
    Tool.convert => imageConvert,
    Tool.metadata => imageMetadata,
    Tool.workflow => workflowTool,
  };

  /// The short name, used in grids.
  String toolName(Tool tool) => switch (tool) {
    Tool.videoCompress => videoCompression,
    Tool.videoResize => videoResize,
    Tool.videoConvert => videoConvert,
    Tool.videoGif => videoGif,
    Tool.videoAudio => videoAudio,
    Tool.videoMerge => videoMerge,
    Tool.videoDetails => videoDetails,
    Tool.audioTrim => audioTrim,
    Tool.audioConvert => audioConvert,
    Tool.audioMerge => audioMerge,
    Tool.speedTest => toolSpeed,
    Tool.networkInfo => toolNetwork,
    Tool.dnsLookup => toolDns,
    Tool.connectionMonitor => toolMonitor,
    Tool.imagesToPdf => toolImagesToPdf,
    Tool.pdfToImages => toolPdfToImages,
    Tool.mergePdf => toolMergePdf,
    Tool.compressPdf => toolCompressPdf,
    Tool.reorderPdf => toolReorderPdf,
    Tool.extractPdf => toolExtractPdf,
    Tool.protectPdf => toolProtectPdf,
    Tool.unlockPdf => toolUnlockPdf,
    Tool.imageText => imageText,
    Tool.speech => speech,
    Tool.transcript => transcript,
    Tool.wordCounter => wordCounter,
    Tool.uniqueLines => toolLines,
    Tool.sortLines => sortTool,
    Tool.fileDownload => toolFileDownloader,
    Tool.videoDownload => toolVideoDownloader,
    Tool.password => toolPassword,
    Tool.color => colorTool,
    Tool.dates => dateTool,
    Tool.age => ageTool,
    Tool.uuid => uuidTool,
    Tool.base64 => base64Tool,
    Tool.url => urlTool,
    Tool.json => jsonTool,
    Tool.deviceInfo => toolDevice,
    Tool.battery => toolBattery,
    Tool.storage => toolStorage,
    Tool.screen => toolScreen,
    Tool.sensors => toolSensors,
    Tool.compass => compass,
    Tool.crop => toolCrop,
    Tool.rotate => toolRotate,
    Tool.watermark => toolWatermark,
    Tool.background => toolBackground,
    Tool.compress => toolCompress,
    Tool.resize => toolResize,
    Tool.convert => toolConvert,
    Tool.metadata => toolMetadata,
    Tool.workflow => workflowTool,
  };

  String toolHint(Tool tool) => switch (tool) {
    Tool.videoCompress => videoHint,
    Tool.videoResize => videoResizeHint,
    Tool.videoConvert => videoConvertHint,
    Tool.videoGif => videoGifHint,
    Tool.videoAudio => videoAudioHint,
    Tool.videoMerge => videoMergeHint,
    Tool.videoDetails => videoDetailsHint,
    Tool.audioTrim => audioTrimHint,
    Tool.audioConvert => audioConvertHint,
    Tool.audioMerge => audioMergeHint,
    Tool.speedTest => speedHint,
    Tool.networkInfo => networkHint,
    Tool.dnsLookup => dnsHint,
    Tool.connectionMonitor => monitorHint,
    Tool.imagesToPdf => imagesToPdfHint,
    Tool.pdfToImages => pdfToImagesHint,
    Tool.mergePdf => mergePdfHint,
    Tool.compressPdf => compressPdfHint,
    Tool.reorderPdf => reorderPdfHint,
    Tool.extractPdf => extractPdfHint,
    Tool.protectPdf => protectPdfHint,
    Tool.unlockPdf => unlockPdfHint,
    Tool.imageText => imageTextHint,
    Tool.speech => speechHint,
    Tool.transcript => transcriptHint,
    Tool.wordCounter => wordCounterHint,
    Tool.uniqueLines => linesHint,
    Tool.sortLines => sortHint,
    Tool.fileDownload => fileDownloaderHint,
    Tool.videoDownload => videoDownloaderHint,
    Tool.password => passwordHint,
    Tool.color => colorHint,
    Tool.dates => dateHint,
    Tool.age => ageHint,
    Tool.uuid => uuidHint,
    Tool.base64 => base64Hint,
    Tool.url => urlHint,
    Tool.json => jsonHint,
    Tool.deviceInfo => deviceHint,
    Tool.battery => batteryHint,
    Tool.storage => storageHint,
    Tool.screen => screenHint,
    Tool.sensors => sensorHint,
    Tool.compass => compassHint,
    Tool.crop => cropHint,
    Tool.rotate => rotateHint,
    Tool.watermark => watermarkHint,
    Tool.background => backgroundHint,
    Tool.compress => compressionHint,
    Tool.resize => resizeHint,
    Tool.convert => convertShortHint,
    Tool.metadata => metadataHint,
    Tool.workflow => workflowHint,
  };

  String categoryName(ToolCategory category) => switch (category) {
    ToolCategory.video => categoryVideo,
    ToolCategory.images => categoryImages,
    ToolCategory.audio => categoryAudio,
    ToolCategory.network => categoryNetwork,
    ToolCategory.pdf => categoryPdf,
    ToolCategory.text => categoryText,
    ToolCategory.downloads => categoryDownloads,
    ToolCategory.utilities => categoryUtilities,
    ToolCategory.device => categoryDevice,
  };

  List<String> toolWords(Tool tool) => [
    toolTitle(tool),
    toolName(tool),
    toolHint(tool),
    categoryName(tool.category),
    if (Tool.batched.contains(tool)) batchWords,
    if (tool == Tool.videoConvert) 'video converter mp4 mov m4v webm 3gp',
    if (tool == Tool.videoResize) 'video resizer',
    if (tool == Tool.videoGif) 'gif animation animated video to gif maker',
    if (tool == Tool.videoAudio) 'audio sound music extract m4a wav',
    if (tool == Tool.videoMerge) 'merge join combine stitch concatenate clips',
    if (tool == Tool.videoDetails)
      'metadata info properties codec fps resolution bitrate duration hdr',
    if (tool == Tool.audioTrim) audioTrimWords,
    if (tool == Tool.audioConvert) audioConvertWords,
    if (tool == Tool.audioMerge) audioMergeWords,
    if (tool == Tool.metadata) metadataWords,
    if (tool == Tool.workflow) workflowWords,
    if (tool == Tool.speedTest) speedWords,
    if (tool == Tool.networkInfo) networkWords,
    if (tool == Tool.dnsLookup) dnsWords,
    if (tool == Tool.connectionMonitor) monitorWords,
    if (tool == Tool.imagesToPdf) pdfWords,
    if (tool == Tool.pdfToImages) pdfToImagesWords,
    if (tool == Tool.mergePdf) mergePdfWords,
    if (tool == Tool.compressPdf) compressPdfWords,
    if (tool == Tool.reorderPdf) reorderPdfWords,
    if (tool == Tool.extractPdf) extractPdfWords,
    if (tool == Tool.protectPdf) protectPdfWords,
    if (tool == Tool.unlockPdf) unlockPdfWords,
    if (tool == Tool.imageText) imageTextWords,
    if (tool == Tool.speech) speechWords,
    if (tool == Tool.transcript) transcriptWords,
    if (tool == Tool.wordCounter) wordCounterWords,
    if (tool == Tool.uniqueLines) linesWords,
    if (tool == Tool.sortLines) sortWords,
    if (tool == Tool.fileDownload) fileDownloaderWords,
    if (tool == Tool.videoDownload) videoDownloaderWords,
    if (tool == Tool.password) passwordWords,
    if (tool == Tool.color) colorWords,
    if (tool == Tool.dates) dateWords,
    if (tool == Tool.age) ageWords,
    if (tool == Tool.uuid) uuidWords,
    if (tool == Tool.base64) base64Words,
    if (tool == Tool.url) urlWords,
    if (tool == Tool.json) jsonWords,
    if (tool == Tool.deviceInfo) deviceWords,
    if (tool == Tool.battery) batteryWords,
    if (tool == Tool.storage) storageWords,
    if (tool == Tool.screen) screenWords,
    if (tool == Tool.sensors) sensorWords,
    if (tool == Tool.compass) compassWords,
  ];
}

extension ToolIcons on Tool {
  IconData get icon => switch (this) {
    Tool.videoCompress => Icons.video_file_outlined,
    Tool.videoResize => Icons.aspect_ratio_rounded,
    Tool.videoConvert => Icons.video_settings_outlined,
    Tool.videoGif => Icons.gif_box_outlined,
    Tool.videoAudio => Icons.audio_file_outlined,
    Tool.videoMerge => Icons.video_collection_outlined,
    Tool.videoDetails => Icons.info_outline_rounded,
    Tool.audioTrim => Icons.content_cut_rounded,
    Tool.audioConvert => Icons.library_music_outlined,
    Tool.audioMerge => Icons.queue_music_rounded,
    Tool.speedTest => Icons.speed_rounded,
    Tool.networkInfo => Icons.lan_outlined,
    Tool.dnsLookup => Icons.dns_outlined,
    Tool.connectionMonitor => Icons.monitor_heart_outlined,
    Tool.imagesToPdf => Icons.picture_as_pdf_outlined,
    Tool.pdfToImages => Icons.collections_outlined,
    Tool.mergePdf => Icons.merge_type_rounded,
    Tool.compressPdf => Icons.compress_rounded,
    Tool.reorderPdf => Icons.low_priority_rounded,
    Tool.extractPdf => Icons.content_cut_rounded,
    Tool.protectPdf => Icons.lock_outline_rounded,
    Tool.unlockPdf => Icons.lock_open_rounded,
    Tool.imageText => Icons.document_scanner_outlined,
    Tool.speech => Icons.record_voice_over_outlined,
    Tool.transcript => Icons.mic_none_rounded,
    Tool.wordCounter => Icons.format_list_numbered_rounded,
    Tool.uniqueLines => Icons.playlist_remove_rounded,
    Tool.sortLines => Icons.sort_by_alpha_rounded,
    Tool.fileDownload => Icons.file_download_outlined,
    Tool.videoDownload => Icons.video_file_outlined,
    Tool.password => Icons.password_rounded,
    Tool.color => Icons.colorize_rounded,
    Tool.dates => Icons.date_range_outlined,
    Tool.age => Icons.cake_outlined,
    Tool.uuid => Icons.fingerprint_rounded,
    Tool.base64 => Icons.code_rounded,
    Tool.url => Icons.percent_rounded,
    Tool.json => Icons.data_object_rounded,
    Tool.deviceInfo => Icons.perm_device_information_rounded,
    Tool.battery => Icons.battery_charging_full_rounded,
    Tool.storage => Icons.storage_rounded,
    Tool.screen => Icons.screenshot_rounded,
    Tool.sensors => Icons.sensors_rounded,
    Tool.compass => Icons.explore_outlined,
    Tool.crop => Icons.crop_rounded,
    Tool.rotate => Icons.rotate_right_rounded,
    Tool.watermark => Icons.branding_watermark_outlined,
    Tool.background => Icons.auto_fix_high_rounded,
    Tool.compress => Icons.compress_rounded,
    Tool.resize => Icons.open_in_full_rounded,
    Tool.convert => Icons.sync_rounded,
    Tool.metadata => Icons.location_off_outlined,
    Tool.workflow => Icons.account_tree_outlined,
  };
}

extension CategoryLooks on ToolCategory {
  IconData get icon => switch (this) {
    ToolCategory.video => Icons.video_library_outlined,
    ToolCategory.images => Icons.image_outlined,
    ToolCategory.audio => Icons.graphic_eq_rounded,
    ToolCategory.network => Icons.wifi_rounded,
    ToolCategory.pdf => Icons.picture_as_pdf_outlined,
    ToolCategory.text => Icons.text_fields_rounded,
    ToolCategory.downloads => Icons.download_rounded,
    ToolCategory.utilities => Icons.handyman_outlined,
    ToolCategory.device => Icons.smartphone_rounded,
  };

  Color get color => switch (this) {
    ToolCategory.video => AppCategoryColors.video,
    ToolCategory.images => AppCategoryColors.images,
    ToolCategory.audio => AppCategoryColors.audio,
    ToolCategory.network => AppCategoryColors.network,
    ToolCategory.pdf => AppCategoryColors.pdf,
    ToolCategory.text => AppCategoryColors.text,
    ToolCategory.downloads => AppCategoryColors.downloads,
    ToolCategory.utilities => AppCategoryColors.utilities,
    ToolCategory.device => AppCategoryColors.device,
  };
}

/// Lays out [children] in rows of [columns] tiles of equal width and height.
class TileGrid extends StatelessWidget {
  const TileGrid({
    super.key,
    required this.children,
    this.columns = 3,
    this.spacing = AppSpacing.sm,
  });
  final List<Widget> children;
  final int columns;
  final double spacing;

  @override
  Widget build(BuildContext context) => Column(
    spacing: spacing,
    children: [
      for (var start = 0; start < children.length; start += columns)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: spacing,
            children: [
              for (var i = start; i < start + columns; i++)
                Expanded(
                  child: i < children.length
                      ? children[i]
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
    ],
  );
}

class CategoryTile extends StatelessWidget {
  const CategoryTile(this.category, {super.key});
  final ToolCategory category;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.md,
    ),
    onTap: () => context.push(category.path),
    child: Column(
      spacing: AppSpacing.sm,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: category.color.withValues(alpha: .14),
            borderRadius: AppRadius.control,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm + 2),
            child: Icon(
              category.icon,
              color: category.color,
              size: AppSpacing.iconSmall,
            ),
          ),
        ),
        AppText(
          context.l10n.categoryName(category),
          role: TextRole.body,
          align: TextAlign.center,
        ),
      ],
    ),
  );
}

/// Every tool of one category, in a single outlined card.
class ToolGrid extends StatelessWidget {
  const ToolGrid(this.category, {super.key});
  final ToolCategory category;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(AppSpacing.sm),
    child: TileGrid(
      spacing: AppSpacing.xs,
      children: [
        for (final tool in category.tools)
          Semantics(
            button: true,
            child: InkWell(
              borderRadius: AppRadius.control,
              onTap: () => context.push(tool.path),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.md,
                ),
                child: Column(
                  spacing: AppSpacing.sm,
                  children: [
                    Icon(tool.icon, color: context.colors.primary),
                    AppText(
                      context.l10n.toolName(tool),
                      align: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// One tool as a row with its description, as in quick tools and search.
class ToolRow extends StatelessWidget {
  const ToolRow(this.tool, {super.key});
  final Tool tool;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: AppRadius.control,
        onTap: () => context.push(tool.path),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            spacing: AppSpacing.md,
            children: [
              SizedBox.square(
                dimension: AppSpacing.xxl,
                child: Icon(tool.icon, size: AppSpacing.iconSmall),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(strings.toolTitle(tool), role: TextRole.label),
                    AppText(strings.toolHint(tool), role: TextRole.hint),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: context.colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
