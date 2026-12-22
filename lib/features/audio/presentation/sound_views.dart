import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../core/services/errors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../../videos/domain/video.dart' show VideoFailure;
import '../domain/audio_convert.dart';
import '../domain/audio_merge.dart';
import '../domain/audio_trim.dart';
import 'sound_notice.dart';

String audioFailureText(AppLocalizations s, Exception failure) =>
    switch (failure) {
      AppFailure.busy => s.photoBusy,
      AppFailure.storageFull => s.storageFull,
      AppFailure.unsupported => s.audioUnsupported,
      AudioFailure.noSound => s.audioNoSound,
      AudioFailure.tooShort => s.audioTooShort,
      AudioFailure.trim => s.audioTrimFailed,
      AudioFailure.playback => s.audioPlayFailed,
      AudioFailure.history => s.photoHistoryFailed,
      AudioFailure.convert => s.audioConvertFailed,
      AudioFailure.tooLarge => s.audioConvertTooLarge,
      AudioFailure.channels => s.audioConvertChannels,
      AudioFailure.merge => s.audioMergeFailed,
      AudioFailure.mergeTooLong => s.audioMergeTooLong,
      AudioFailure.surround => s.audioMergeSurround,
      MergeFileFailure(:final name) => s.audioMergeFileFailed(name),
      VideoFailure.readerMissing => s.audioReaderMissing,
      _ => s.fileFailed,
    };

/// The output formats, in one row that wraps.
class FormatChips extends StatelessWidget {
  const FormatChips(this.format, {super.key, required this.onChanged});
  final ClipFormat format;
  final ValueChanged<ClipFormat>? onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.md,
    children: [
      AppText(context.l10n.audioFormat, role: TextRole.title),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: [
          for (final option in ClipFormat.values)
            ChoiceChip(
              label: Text(option.label, textDirection: TextDirection.ltr),
              selected: option == format,
              onSelected: onChanged == null ? null : (_) => onChanged!(option),
            ),
        ],
      ),
    ],
  );
}

/// The quality levels and the bitrate of the chosen one.
class QualityChips extends StatelessWidget {
  const QualityChips(
    this.quality, {
    super.key,
    required this.format,
    required this.onChanged,
  });
  final AudioQuality quality;
  final ClipFormat format;
  final ValueChanged<AudioQuality>? onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        AppText(s.audioQuality, role: TextRole.title),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final option in AudioQuality.values)
              ChoiceChip(
                label: Text(switch (option) {
                  AudioQuality.small => s.audioQualitySmall,
                  AudioQuality.balanced => s.audioQualityBalanced,
                  AudioQuality.high => s.audioQualityHigh,
                }),
                selected: option == quality,
                onSelected: onChanged == null
                    ? null
                    : (_) => onChanged!(option),
              ),
          ],
        ),
        AppText(
          s.audioQualityInfo(
            format == ClipFormat.mp3 ? quality.mp3 : quality.aac,
          ),
          role: TextRole.hint,
        ),
      ],
    );
  }
}

/// Reports the files that a pick left out.
class SoundNoticeView extends StatelessWidget {
  const SoundNoticeView(this.notice, {super.key, required this.limit});
  final SoundNotice notice;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final SoundNotice(:failure, :failed, :limited) = notice;
    final message = [
      if (failed > 0) s.batchNotAdded(failed),
      if (failure != null) audioFailureText(s, failure),
      if (limited) s.audioLimited(limit),
    ].join(' ');
    return failure == null || failure == AudioFailure.history
        ? AppText(message, role: TextRole.hint)
        : AppErrorView(message: message);
  }
}

/// Sound files that a tool saved earlier.
class RecentSounds extends StatelessWidget {
  const RecentSounds(this.copies, {super.key, required this.onShare});
  final List<AudioFile> copies;
  final Future<bool> Function(AudioFile copy, ShareOrigin origin) onShare;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    if (copies.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        AppText(s.audioRecent, role: TextRole.title),
        for (final copy in copies)
          AppCard(
            key: ValueKey(copy.path),
            child: Row(
              children: [
                Expanded(
                  child: AppFilePreview(
                    name: copy.name,
                    bytes: copy.bytes,
                    thumbnail: const AppGlyph(Icons.audio_file_outlined),
                  ),
                ),
                Builder(
                  builder: (context) => AppIconButton(
                    Icons.ios_share_rounded,
                    tooltip: s.audioShare,
                    onPressed: () =>
                        shareFrom(context, (origin) => onShare(copy, origin)),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
