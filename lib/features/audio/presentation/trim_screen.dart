import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../core/services/errors.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../../videos/presentation/time_text.dart';
import '../domain/audio_trim.dart';
import 'sound_views.dart';
import 'trim_cubit.dart';
import 'waveform_editor.dart';

class TrimScreen extends StatelessWidget {
  const TrimScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.audioTrim,
    body: ListView(
      padding: AppSpacing.gutter,
      children: const [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.lg,
          children: [_Source(), _Part(), _Format(), _Action(), _Messages()],
        ),
        SizedBox(height: AppSpacing.lg),
        _Recent(),
      ],
    ),
  );
}

class _Source extends StatelessWidget {
  const _Source();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<TrimCubit>();
    final (phase, source) = context.select(
      (TrimCubit c) => (c.state.phase, c.state.trim?.source),
    );
    final idle = phase == TrimPhase.idle;
    if (source == null) {
      return switch (phase) {
        TrimPhase.loading || TrimPhase.picking => const AppLoading(),
        // The progress below has the page to itself.
        TrimPhase.reading || TrimPhase.cancelling => const SizedBox.shrink(),
        _ => AppEmptyView(
          message: s.audioTrimHelp,
          icon: Icons.graphic_eq_rounded,
          action: AppButton(
            s.audioPick,
            icon: Icons.add_rounded,
            onPressed: cubit.pick,
          ),
        ),
      };
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppFileCard(
          preview: AppFilePreview(
            name: source.file.name,
            bytes: source.file.bytes,
            detail: clock(source.duration),
            thumbnail: const AppGlyph(Icons.audio_file_outlined),
          ),
          onRemove: idle ? cubit.clear : null,
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppTextButton(
            s.audioPickAnother,
            onPressed: idle ? cubit.pick : null,
          ),
        ),
      ],
    );
  }
}

class _Part extends StatelessWidget {
  const _Part();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<TrimCubit>();
    final (trim, busy, playing) = context.select(
      (TrimCubit c) => (c.state.trim, c.state.busy, c.state.playing),
    );
    if (trim == null) return const SizedBox.shrink();
    final select = busy ? null : cubit.select;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          AppText(s.audioPart, role: TextRole.title),
          BlocSelector<TrimCubit, TrimState, Duration?>(
            selector: (state) => state.playhead,
            builder: (_, playhead) => WaveformEditor(
              // A new file starts zoomed out.
              key: ObjectKey(trim.source),
              trim: trim,
              playhead: playhead,
              onChanged: select,
            ),
          ),
          _Edge(
            s.audioStart,
            time: trim.start,
            earlier: s.audioStartEarlier,
            later: s.audioStartLater,
            move: (time) => trim.startingAt(time),
            trim: trim,
            onChanged: select,
          ),
          _Edge(
            s.audioEnd,
            time: trim.end,
            earlier: s.audioEndEarlier,
            later: s.audioEndLater,
            move: (time) => trim.endingAt(time),
            trim: trim,
            onChanged: select,
          ),
          Semantics(
            liveRegion: true,
            child: AppText(
              s.audioLength(clock(trim.length)),
              role: TextRole.label,
            ),
          ),
          if (trim.whole) AppText(s.audioWhole, role: TextRole.hint),
          OutlinedButton.icon(
            onPressed: busy ? null : (playing ? cubit.stop : cubit.play),
            icon: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded),
            label: Text(playing ? s.audioStop : s.audioPlay),
          ),
        ],
      ),
    );
  }
}

/// One end of the part, moved a tenth of a second at a time.
class _Edge extends StatelessWidget {
  const _Edge(
    this.label, {
    required this.time,
    required this.earlier,
    required this.later,
    required this.move,
    required this.trim,
    required this.onChanged,
  });
  final String label;
  final Duration time;
  final String earlier;
  final String later;
  final AudioTrim Function(Duration time) move;
  final AudioTrim trim;
  final ValueChanged<AudioTrim>? onChanged;

  @override
  Widget build(BuildContext context) {
    VoidCallback? to(Duration time) {
      final next = move(time);
      return onChanged == null || next == trim ? null : () => onChanged!(next);
    }

    return Row(
      children: [
        Expanded(child: AppText(label, role: TextRole.label)),
        // Earlier is on the left, as on the waveform.
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              AppIconButton(
                Icons.remove_rounded,
                tooltip: earlier,
                onPressed: to(time - AudioTrim.step),
              ),
              AppText(clock(time), role: TextRole.label),
              AppIconButton(
                Icons.add_rounded,
                tooltip: later,
                onPressed: to(time + AudioTrim.step),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Format extends StatelessWidget {
  const _Format();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<TrimCubit>();
    final (trim, busy) = context.select(
      (TrimCubit c) => (c.state.trim, c.state.busy),
    );
    if (trim == null) return const SizedBox.shrink();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.md,
        children: [
          AppText(s.audioFormat, role: TextRole.title),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final format in trim.formats)
                ChoiceChip(
                  label: Text(format.label, textDirection: TextDirection.ltr),
                  selected: trim.format == format,
                  onSelected: busy
                      ? null
                      : (_) => cubit.select(trim.choose(format)),
                ),
            ],
          ),
          Semantics(
            liveRegion: true,
            child: AppText(switch (trim.format) {
              ClipFormat.mp3 => s.audioTrimMp3Info,
              ClipFormat.m4a when trim.copies => s.audioCopyInfo,
              ClipFormat.m4a => s.audioEncodeInfo,
              ClipFormat.wav => s.audioWavInfo(s.fileSize(trim.wavBytes)),
            }, role: TextRole.label),
          ),
          AppText(s.audioTrimInfo, role: TextRole.hint),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<TrimCubit>();
    final (phase, progress, copy, canSave, trim) = context.select(
      (TrimCubit c) => (
        c.state.phase,
        c.state.progress,
        c.state.copy,
        c.state.canSave,
        c.state.trim,
      ),
    );
    if (phase
        case TrimPhase.reading ||
            TrimPhase.saving ||
            TrimPhase.cancelling ||
            TrimPhase.committing) {
      return ProcessingProgress(
        label: switch (phase) {
          TrimPhase.reading => s.audioReading,
          TrimPhase.cancelling => s.cancellingPhoto,
          TrimPhase.committing => s.savingPhoto,
          _ => s.audioTrimming,
        },
        value: progress,
        onCancel: phase == TrimPhase.reading || phase == TrimPhase.saving
            ? cubit.cancel
            : null,
      );
    }
    if (trim == null) return const SizedBox.shrink();
    if (copy != null) {
      return AppCard(
        child: ProcessingResultView(
          title: s.savedInApp,
          action: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              Builder(
                builder: (context) => AppButton(
                  s.audioShare,
                  icon: Icons.ios_share_rounded,
                  onPressed: () =>
                      shareFrom(context, (origin) => cubit.share(copy, origin)),
                ),
              ),
              AppTextButton(s.audioTrimNew, onPressed: cubit.clear),
            ],
          ),
          child: AppFilePreview(
            name: copy.name,
            bytes: copy.bytes,
            detail: clock(trim.length),
            thumbnail: const AppGlyph(Icons.audio_file_outlined),
          ),
        ),
      );
    }
    return AppButton(
      s.audioTrimAction,
      icon: Icons.content_cut_rounded,
      onPressed: canSave ? cubit.save : null,
    );
  }
}

class _Messages extends StatelessWidget {
  const _Messages();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final failure = context.select((TrimCubit c) => c.state.failure);
    return Semantics(
      liveRegion: true,
      child: switch (failure) {
        null => const SizedBox.shrink(),
        AppFailure.cancelled => AppText(s.cancelledPhoto, role: TextRole.hint),
        AudioFailure.history => AppText(
          s.photoHistoryFailed,
          role: TextRole.hint,
        ),
        final failure => AppErrorView(message: audioFailureText(s, failure)),
      },
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) => RecentSounds(
    context.select((TrimCubit c) => c.state.recent),
    onShare: context.read<TrimCubit>().share,
  );
}
