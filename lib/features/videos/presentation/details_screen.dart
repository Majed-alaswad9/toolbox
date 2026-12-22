import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../core/services/errors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../domain/details.dart';
import '../domain/video.dart';
import 'details_cubit.dart';
import 'time_text.dart';

class DetailsScreen extends StatelessWidget {
  const DetailsScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.videoDetails,
    body: BlocBuilder<VideoDetailsCubit, DetailsState>(
      builder: (context, state) {
        final s = context.l10n;
        final cubit = context.read<VideoDetailsCubit>();
        final details = state.details;
        final pickers = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppButton(
              details == null ? s.videoPick : s.detailsAnother,
              onPressed: state.reading ? null : cubit.pick,
              icon: Icons.add_rounded,
            ),
            AppTextButton(
              s.chooseImageFile,
              onPressed: state.reading
                  ? null
                  : () => cubit.pick(fromFiles: true),
            ),
          ],
        );
        return ListView(
          padding: AppSpacing.gutter,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.lg,
              children: [
                if (state.reading)
                  const AppLoading()
                else if (details != null) ...[
                  _Details(details),
                  pickers,
                ] else
                  AppEmptyView(
                    message: s.videoDetailsHelp,
                    icon: Icons.info_outline_rounded,
                    action: pickers,
                  ),
                if (state.failure case final error?)
                  AppErrorView(
                    message: switch (error) {
                      AppFailure.busy => s.photoBusy,
                      AppFailure.storageFull => s.storageFull,
                      AppFailure.unsupported => s.unsupported,
                      VideoFailure.readerMissing => s.videoReaderMissing,
                      _ => s.fileFailed,
                    },
                  ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

class _Details extends StatelessWidget {
  const _Details(this.details);
  final VideoDetails details;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final size = details.size;
    final sound = details.sound;
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.lg,
        children: [
          AppCard(
            child: AppFilePreview(
              name: details.file.name,
              bytes: details.file.bytes,
              detail: details.container?.label,
              thumbnail: const AppGlyph(Icons.video_file_outlined),
            ),
          ),
          _Section(s.detailsPicture, [
            _Row(s.detailsDuration, clock(details.duration)),
            _Row(
              s.detailsResolution,
              [
                s.dimensions(size.width, size.height),
                ?details.resolutionName,
              ].join(' · '),
            ),
            _Row(s.detailsFrameRate, switch (details.frameRate) {
              final rate? => s.detailsFps(_round(rate)),
              null => s.detailsNotReported,
            }),
            _Row(
              s.detailsCodec,
              [details.codecName, if (details.hdr) 'HDR'].join(' · '),
              latin: true,
            ),
            _Row(s.detailsBitrate, switch (details.bitrate) {
              final rate? => _bitrate(s, rate),
              null => s.detailsNotReported,
            }),
          ]),
          _Section(s.detailsSound, [
            if (sound == null)
              AppText(s.detailsNoSound, role: TextRole.hint)
            else ...[
              _Row(s.detailsCodec, details.soundName!, latin: true),
              _Row(s.detailsSampleRate, s.detailsKhz(sound.sampleRate / 1000)),
              _Row(s.detailsChannels, s.detailsChannelCount(sound.channels)),
            ],
          ]),
          AppText(s.detailsLocal, role: TextRole.hint),
        ],
      ),
    );
  }

  /// Two decimals at most, so 29.97 stays exact and 30.000 reads as 30.
  static double _round(double rate) => (rate * 100).round() / 100;

  static String _bitrate(AppLocalizations s, int bits) => bits >= 1000000
      ? s.detailsMbps(bits / 1000000)
      : s.detailsKbps((bits / 1000).round());
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.rows);
  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        AppText(title, role: TextRole.title),
        ...rows,
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.latin = false});
  final String label;
  final String value;

  /// Codec names keep their left-to-right order in Arabic.
  final bool latin;

  @override
  Widget build(BuildContext context) {
    // Visual end of the row, also for left-to-right codec names in Arabic.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final text = AppText(
      value,
      role: TextRole.label,
      align: rtl ? TextAlign.left : TextAlign.right,
    );
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.md,
        children: [
          Expanded(child: AppText(label, role: TextRole.hint)),
          Flexible(
            child: latin
                ? Directionality(textDirection: TextDirection.ltr, child: text)
                : text,
          ),
        ],
      ),
    );
  }
}
