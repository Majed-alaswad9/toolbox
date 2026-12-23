import 'dart:io';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../home/domain/catalog.dart';
import '../../home/presentation/tool_views.dart';
import '../domain/saved_file.dart';

/// The tool that saved a file, from its name in history.
Tool? toolOf(String operation) => switch (operation) {
  'image.compress' => Tool.compress,
  'image.resize' => Tool.resize,
  'image.convert' => Tool.convert,
  'image.crop' => Tool.crop,
  'image.rotate' => Tool.rotate,
  'image.watermark' => Tool.watermark,
  'image.background' => Tool.background,
  'image.metadata' => Tool.metadata,
  'image.workflow' || 'image.pack' => Tool.workflow,
  'video.compress' => Tool.videoCompress,
  'video.resize' => Tool.videoResize,
  'video.convert' => Tool.videoConvert,
  'video.gif' => Tool.videoGif,
  'video.audio' => Tool.videoAudio,
  'video.merge' => Tool.videoMerge,
  'audio.trim' => Tool.audioTrim,
  'audio.convert' => Tool.audioConvert,
  'audio.merge' => Tool.audioMerge,
  'pdf.images' => Tool.imagesToPdf,
  'pdf.pages' => Tool.pdfToImages,
  'pdf.merge' => Tool.mergePdf,
  'pdf.compress' => Tool.compressPdf,
  'pdf.reorder' => Tool.reorderPdf,
  'pdf.extract' => Tool.extractPdf,
  'pdf.protect' => Tool.protectPdf,
  'pdf.unlock' => Tool.unlockPdf,
  'text.image' => Tool.imageText,
  'text.speech' => Tool.speech,
  'text.transcript' => Tool.transcript,
  'download.file' => Tool.fileDownload,
  'download.video' => Tool.videoDownload,
  _ => null,
};

extension FileTexts on AppLocalizations {
  String fileKind(FileKind kind) => switch (kind) {
    FileKind.image => categoryImages,
    FileKind.video => categoryVideo,
    FileKind.audio => categoryAudio,
    FileKind.pdf => categoryPdf,
    FileKind.text => categoryText,
    FileKind.other => filesOther,
  };

  /// The tool and the time of a file, in the user's time zone.
  String fileOrigin(SavedFile file) {
    // Western digits, like every other figure in the app.
    final date = DateFormat.yMMMd(localeName).add_jm()..useNativeDigits = false;
    final tool = toolOf(file.operation);
    // Isolated, so "PDF" in an Arabic title does not pull the day beside it.
    return [
      if (tool != null) '\u2068${toolTitle(tool)}\u2069',
      '\u2068${date.format(file.created.toLocal())}\u2069',
    ].join(' · ');
  }
}

/// A saved picture, or the sign of the file's kind.
class FileThumbnail extends StatelessWidget {
  const FileThumbnail(this.file, {super.key});
  final SavedFile file;

  @override
  Widget build(BuildContext context) {
    final kind = kindOf(file.name);
    final glyph = AppGlyph(switch (kind) {
      FileKind.image => Icons.image_outlined,
      FileKind.video => Icons.video_file_outlined,
      FileKind.audio => Icons.audio_file_outlined,
      FileKind.pdf => Icons.picture_as_pdf_outlined,
      FileKind.text => Icons.description_outlined,
      FileKind.other => Icons.insert_drive_file_outlined,
    });
    if (kind != FileKind.image) return glyph;
    final size = AppSpacing.iconTile * MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: AppRadius.control,
      child: Image.file(
        File(file.preview ?? file.path),
        width: AppSpacing.iconTile,
        height: AppSpacing.iconTile,
        // Large photos are decoded at the size they are shown.
        cacheWidth: size.round(),
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => glyph,
      ),
    );
  }
}
