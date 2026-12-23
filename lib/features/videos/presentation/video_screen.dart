import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../core/services/errors.dart';
import '../../../l10n/l10n.dart';
import '../domain/video.dart';
import 'audio_options.dart';
import 'gif_options.dart';
import 'resize_options.dart';
import 'time_text.dart';
import 'video_cubit.dart';

class VideoScreen extends StatelessWidget {
  const VideoScreen(this.tool, {super.key});
  final VideoTool tool;
  @override
  Widget build(BuildContext context) => AppScaffold(
    title: switch (tool) {
      VideoTool.resize => context.l10n.videoResize,
      VideoTool.compress => context.l10n.videoCompression,
      VideoTool.convert => context.l10n.videoConvert,
      VideoTool.gif => context.l10n.videoGif,
      VideoTool.audio => context.l10n.videoAudio,
    },
    body: BlocBuilder<VideoCubit, VideoState>(
      buildWhen: (a, b) =>
          a.phase != b.phase ||
          a.source != b.source ||
          a.failure != b.failure ||
          a.copy != b.copy,
      builder: (context, state) {
        final s = context.l10n;
        final cubit = context.read<VideoCubit>();
        final job = state.job;
        String dimensions(VideoSize size) =>
            s.dimensions(size.width, size.height);
        final pinned = state.source != null && state.copy == null;
        return AppPinnedAction(
          action: pinned ? _Action(tool, state) : null,
          child: ListView(
            padding: AppSpacing.gutter,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.lg,
                children: [
                  if (state.source case final source?) ...[
                    AppFileCard(
                      preview: AppFilePreview(
                        name: source.name,
                        bytes: source.bytes,
                        detail: switch (job) {
                          VideoResize() => dimensions(job.source),
                          VideoConversion() => [
                            ?job.input?.label,
                            dimensions(job.size),
                          ].join(' · '),
                          VideoGif() => [
                            dimensions(job.source),
                            clock(job.duration),
                          ].join(' · '),
                          VideoAudio() => clock(job.track.duration),
                          VideoQuality() => null,
                        },
                        thumbnail: const AppGlyph(Icons.video_file_outlined),
                      ),
                      onRemove: state.busy ? null : cubit.remove,
                    ),
                    if (state.copy case final copy?)
                      _Result(
                        copy,
                        busy: state.busy,
                        icon: job is VideoAudio
                            ? Icons.audio_file_outlined
                            : Icons.movie_outlined,
                        picture: job is VideoGif
                            ? job.target.width / job.target.height
                            : null,
                        switch (job) {
                          VideoResize() => dimensions(job.target),
                          VideoConversion() => [
                            job.output.label,
                            dimensions(job.size),
                          ].join(' · '),
                          VideoGif() => [
                            'GIF',
                            dimensions(job.target),
                          ].join(' · '),
                          VideoAudio() => [
                            job.format.label,
                            clock(job.track.duration),
                          ].join(' · '),
                          VideoQuality() => s.savedBytes(
                            s.fileSize(source.bytes - copy.bytes),
                          ),
                        },
                      )
                    else if (!state.busy)
                      BlocSelector<VideoCubit, VideoState, VideoJob>(
                        selector: (state) => state.job,
                        builder: (_, selection) => switch (selection) {
                          VideoResize() => ResizeOptions(selection),
                          VideoConversion() => _ConversionOptions(selection),
                          VideoGif() => GifOptions(selection),
                          VideoAudio() => AudioOptions(selection),
                          VideoQuality() => _Options(selection),
                        },
                      ),
                  ] else if (state.busy)
                    const AppLoading()
                  else
                    AppEmptyView(
                      message: switch (tool) {
                        VideoTool.compress => s.videoHelp,
                        VideoTool.resize => s.videoResizeHelp,
                        VideoTool.convert => s.videoConvertHelp,
                        VideoTool.gif => s.videoGifHelp,
                        VideoTool.audio => s.videoAudioHelp,
                      },
                      icon: Icons.video_library_outlined,
                      action: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppButton(
                            s.videoPick,
                            onPressed: () => cubit.pick(tool: tool),
                            icon: Icons.add_rounded,
                          ),
                          if (tool == VideoTool.convert ||
                              tool == VideoTool.audio)
                            AppTextButton(
                              s.chooseImageFile,
                              onPressed: () =>
                                  cubit.pick(tool: tool, fromFiles: true),
                            ),
                        ],
                      ),
                    ),
                  if (state.failure case final error? when !pinned)
                    _Failure(tool, error),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _Failure extends StatelessWidget {
  const _Failure(this.tool, this.error);
  final VideoTool tool;
  final Exception error;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return error == AppFailure.cancelled
        ? AppText(s.cancelledPhoto)
        : AppErrorView(
            message: switch (error) {
              AppFailure.busy => s.photoBusy,
              AppFailure.storageFull => s.storageFull,
              AppFailure.unsupported => s.unsupported,
              VideoFailure.noReduction => s.videoNotSmaller,
              VideoFailure.share => s.photoShareFailed,
              VideoFailure.encoding => switch (tool) {
                VideoTool.resize => s.videoResizeFailed,
                VideoTool.compress => s.videoFailed,
                VideoTool.convert => s.videoConvertError,
                VideoTool.gif => s.gifFailed,
                VideoTool.audio => s.audioFailed,
              },
              VideoFailure.gif => s.gifFailed,
              VideoFailure.audio => s.audioFailed,
              VideoFailure.noAudio => s.videoNoAudio,
              VideoFailure.convert => s.videoConvertError,
              VideoFailure.noFormats => s.videoNoFormats,
              VideoFailure.resize => s.videoResizeFailed,
              VideoFailure.readerMissing => s.videoReaderMissing,
              _ => s.fileFailed,
            },
          );
  }
}

/// The main button, or the progress it started, below the last failure.
class _Action extends StatelessWidget {
  const _Action(this.tool, this.state);
  final VideoTool tool;
  final VideoState state;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.md,
    children: [
      if (state.failure case final error?) _Failure(tool, error),
      if (state.busy) const _Progress() else const _Run(),
    ],
  );
}

class _Run extends StatelessWidget {
  const _Run();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final job = context.select((VideoCubit cubit) => cubit.state.job);
    final (label, icon) = switch (job) {
      VideoResize() => (s.resizeAction, Icons.aspect_ratio_rounded),
      VideoQuality() => (s.compressAction, Icons.compress_rounded),
      VideoConversion() => (s.convertAction, Icons.sync_rounded),
      VideoGif() => (s.gifAction, Icons.gif_box_outlined),
      VideoAudio() => (s.audioAction, Icons.audio_file_outlined),
    };
    return AppButton(
      label,
      icon: icon,
      onPressed: job is VideoResize && job.unchanged
          ? null
          : context.read<VideoCubit>().process,
    );
  }
}

class _Options extends StatelessWidget {
  const _Options(this.quality);
  final VideoQuality quality;
  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<VideoCubit>();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.md,
        children: [
          AppText(s.videoQuality, role: TextRole.title),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final option in VideoQuality.values)
                ChoiceChip(
                  label: Text(switch (option) {
                    VideoQuality.small => s.smaller,
                    VideoQuality.balanced => s.videoBalanced,
                    VideoQuality.clear => s.clearer,
                  }),
                  selected: option == quality,
                  onSelected: (_) => cubit.select(option),
                ),
            ],
          ),
          AppText(s.videoInfo, role: TextRole.hint),
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress();
  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final state = context.watch<VideoCubit>().state;
    return ProcessingProgress(
      label: switch (state.phase) {
        VideoPhase.cancelling => s.cancellingPhoto,
        VideoPhase.committing => s.savingPhoto,
        _ when (state.progress ?? 0) >= 90 => s.savingPhoto,
        _ => switch (state.job) {
          VideoResize() => s.videoResizing,
          VideoQuality() => s.videoEncoding,
          VideoConversion() => s.videoConverting,
          VideoGif() => (state.progress ?? 0) < 50 ? s.gifReading : s.gifMaking,
          VideoAudio() => s.audioExtracting,
        },
      },
      value: state.progress == null ? null : state.progress! / 100,
      onCancel: state.phase == VideoPhase.encoding
          ? context.read<VideoCubit>().cancel
          : null,
    );
  }
}

class _Result extends StatelessWidget {
  const _Result(
    this.copy,
    this.detail, {
    required this.busy,
    required this.icon,
    this.picture,
  });
  final VideoFile copy;
  final String detail;
  final bool busy;
  final IconData icon;

  /// Aspect ratio of a saved picture to show, such as a GIF.
  final double? picture;
  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return ProcessingResultView(
      title: s.savedInApp,
      action: Builder(
        builder: (context) => AppButton(
          s.shareCopy,
          icon: Icons.share_outlined,
          onPressed: busy
              ? null
              : () {
                  final box = context.findRenderObject()! as RenderBox;
                  context.read<VideoCubit>().share(
                    box.localToGlobal(Offset.zero) & box.size,
                  );
                },
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          if (picture case final ratio?)
            AppPicturePreview(file: File(copy.path), aspectRatio: ratio),
          AppFilePreview(
            name: copy.name,
            bytes: copy.bytes,
            detail: detail,
            thumbnail: AppGlyph(icon),
          ),
        ],
      ),
    );
  }
}

class _ConversionOptions extends StatelessWidget {
  const _ConversionOptions(this.job);
  final VideoConversion job;
  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<VideoCubit>();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.md,
        children: [
          AppText(s.chooseFormat, role: TextRole.title),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final format in job.outputs)
                ChoiceChip(
                  label: Text(format.label, textDirection: TextDirection.ltr),
                  selected: job.output == format,
                  onSelected: (_) => cubit.select(job.choose(format)),
                ),
            ],
          ),
          AppText(s.videoConvertInfo, role: TextRole.hint),
        ],
      ),
    );
  }
}
