import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../core/services/errors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../../videos/presentation/time_text.dart';
import '../domain/audio_convert.dart';
import '../domain/audio_trim.dart';
import 'convert_audio_cubit.dart';
import 'sound_views.dart';

class ConvertAudioScreen extends StatelessWidget {
  const ConvertAudioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ConvertAudioCubit>();
    return AppScaffold(
      title: context.l10n.audioConvert,
      // Progress has its own selector further down.
      body: BlocBuilder<ConvertAudioCubit, ConvertAudioState>(
        buildWhen: (before, after) =>
            before.copyWith(progress: () => null) !=
            after.copyWith(progress: () => null),
        builder: (context, state) {
          final s = context.l10n;
          final ConvertAudioState(:phase, :items, :notice) = state;
          if (phase == ConvertPhase.loading) return const AppLoading();
          final ready = phase == ConvertPhase.ready;
          final picking = phase == ConvertPhase.picking;
          return AppPinnedAction(
            action: state.processing
                ? const _Progress()
                : items.isNotEmpty && phase != ConvertPhase.done
                ? AppButton(
                    s.audioConvertAction,
                    icon: Icons.sync_rounded,
                    onPressed: state.canRun ? cubit.run : null,
                  )
                : null,
            child: SingleChildScrollView(
              // A new scroll position keeps the summary on screen.
              key: ValueKey(phase == ConvertPhase.done),
              padding: AppSpacing.gutter,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.md,
                children: [
                  if (phase == ConvertPhase.done)
                    _Summary(state)
                  else if (items.isEmpty)
                    AppEmptyView(
                      icon: Icons.library_music_outlined,
                      message: s.audioConvertHelp(convertLimit),
                      action: picking
                          ? const AppLoading()
                          : AppButton(
                              s.audioPickMany,
                              icon: Icons.add_rounded,
                              onPressed: cubit.pick,
                            ),
                    ),
                  if (notice != null)
                    SoundNoticeView(notice, limit: convertLimit),
                  if (items.isNotEmpty) ...[
                    AppText(
                      s.audioCount(items.length, convertLimit),
                      role: TextRole.title,
                    ),
                    for (final (index, item) in items.indexed)
                      _Tile(
                        key: ValueKey(item.source.file.path),
                        item: item,
                        status: _status(s, state, index, item),
                        onRemove: ready ? () => cubit.remove(item) : null,
                      ),
                    if (picking) const AppLoading(),
                    if (ready && state.canAdd)
                      OutlinedButton.icon(
                        onPressed: cubit.pick,
                        icon: const Icon(Icons.add_rounded),
                        label: Text(s.audioAddMore),
                      )
                    else if (ready)
                      AppText(s.audioFull(convertLimit), role: TextRole.hint),
                    if (ready || picking) ...[
                      _Options(state, enabled: ready),
                      AppTextButton(
                        s.clearAll,
                        onPressed: ready ? cubit.clear : null,
                      ),
                    ],
                  ],
                  if (ready && items.isEmpty)
                    RecentSounds(
                      state.recent,
                      onShare: (copy, origin) => cubit.share([copy], origin),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static ({String text, _Tone tone}) _status(
    AppLocalizations s,
    ConvertAudioState state,
    int index,
    ConvertItem item,
  ) {
    final ConvertAudioState(:phase, :conversion, :current) = state;
    if (item.copy case final copy?) {
      return (
        text: '${_label(conversion.format)} · ${s.fileSize(copy.bytes)}',
        tone: _Tone.success,
      );
    }
    if (item.failure case final failure?) {
      return (text: audioFailureText(s, failure), tone: _Tone.error);
    }
    final already = s.alreadyFormat(_label(conversion.format));
    if (item.skipped) return (text: already, tone: _Tone.hint);
    switch (phase) {
      case ConvertPhase.running || ConvertPhase.cancelling:
        return index == current
            ? (text: s.audioConvertingThis, tone: _Tone.label)
            : (text: s.batchWaiting, tone: _Tone.hint);
      case ConvertPhase.done:
        return (text: s.audioNotConverted, tone: _Tone.hint);
      case _:
        final source = item.source;
        if (conversion.satisfiedBy(source)) {
          return (text: already, tone: _Tone.hint);
        }
        if (conversion.problem(source) case final problem?) {
          return (text: audioFailureText(s, problem), tone: _Tone.error);
        }
        return switch (conversion.bytes(source)) {
          final bytes? => (
            text: s.audioConvertSize(
              _label(conversion.format),
              s.fileSize(bytes),
            ),
            tone: _Tone.label,
          ),
          // Only surround sound in M4A leaves the size to the system.
          null => (text: s.audioConvertSurround, tone: _Tone.hint),
        };
    }
  }

  /// Keeps the name in one piece inside Arabic text.
  static String _label(ClipFormat format) => '\u2066${format.label}\u2069';
}

enum _Tone { hint, label, success, error }

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.item,
    required this.status,
    required this.onRemove,
  });
  final ConvertItem item;
  final ({String text, _Tone tone}) status;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ConvertAudioCubit>();
    final ConvertItem(:source, :copy) = item;
    final (:text, :tone) = status;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.xs,
              children: [
                AppFilePreview(
                  name: source.file.name,
                  bytes: source.file.bytes,
                  detail: clock(source.track.duration),
                  thumbnail: const AppGlyph(Icons.audio_file_outlined),
                ),
                Semantics(
                  liveRegion: tone == _Tone.error,
                  child: AppText(
                    text,
                    role: tone == _Tone.hint ? TextRole.hint : TextRole.label,
                    color: switch (tone) {
                      _Tone.success => context.palette.success,
                      _Tone.error => context.colors.error,
                      _ => null,
                    },
                  ),
                ),
              ],
            ),
          ),
          if (onRemove != null)
            AppIconButton(
              Icons.close_rounded,
              tooltip: s.audioRemove,
              onPressed: onRemove,
            )
          else if (copy != null)
            Builder(
              builder: (context) => AppIconButton(
                Icons.ios_share_rounded,
                tooltip: s.audioShare,
                onPressed: () =>
                    shareFrom(context, (origin) => cubit.share([copy], origin)),
              ),
            ),
        ],
      ),
    );
  }
}

class _Options extends StatelessWidget {
  const _Options(this.state, {required this.enabled});
  final ConvertAudioState state;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ConvertAudioCubit>();
    final AudioConversion(:format, :quality, :keepAac) = state.conversion;
    final conversion = state.conversion;
    final sources = [for (final item in state.items) item.source];
    final aac =
        format == ClipFormat.m4a && sources.any((source) => source.track.aac);
    // Every file is copied as it is, so there is no quality to choose.
    final encodes =
        format != ClipFormat.wav && !sources.every(conversion.copies);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          FormatChips(
            format,
            onChanged: enabled
                ? (format) => cubit.select(conversion.copyWith(format: format))
                : null,
          ),
          AppText(switch (format) {
            ClipFormat.mp3 => s.audioConvertMp3Info,
            ClipFormat.m4a => s.audioConvertM4aInfo,
            ClipFormat.wav => s.audioConvertWavInfo,
          }, role: TextRole.hint),
          if (aac)
            AppSwitch(
              label: s.audioKeepAac,
              value: keepAac,
              onChanged: enabled
                  ? (keep) => cubit.select(conversion.copyWith(keepAac: keep))
                  : null,
            ),
          if (encodes)
            QualityChips(
              quality,
              format: format,
              onChanged: enabled
                  ? (quality) =>
                        cubit.select(conversion.copyWith(quality: quality))
                  : null,
            ),
          AppText(s.audioConvertInfo, role: TextRole.hint),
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
    final cubit = context.read<ConvertAudioCubit>();
    final (running, current, total, overall) = context.select(
      (ConvertAudioCubit c) => (
        c.state.phase == ConvertPhase.running,
        c.state.current ?? 0,
        c.state.items.length,
        c.state.overall,
      ),
    );
    return ProcessingProgress(
      label: running
          ? s.audioConverting(current + 1, total)
          : s.cancellingPhoto,
      value: overall,
      onCancel: running ? cubit.cancel : null,
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.state);
  final ConvertAudioState state;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ConvertAudioCubit>();
    final copies = state.copies;
    final again = AppTextButton(s.audioConvertNew, onPressed: cubit.clear);
    final problem = switch (state.failure) {
      null => null,
      AppFailure.cancelled => AppText(
        copies.isEmpty ? s.cancelledPhoto : s.audioConvertStopped,
        role: TextRole.hint,
      ),
      final failure => AppErrorView(message: audioFailureText(s, failure)),
    };
    return AppCard(
      child: copies.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                problem ?? AppText(s.batchNoneSaved, role: TextRole.title),
                again,
              ],
            )
          : ProcessingResultView(
              title: s.batchSaved(copies.length, state.items.length),
              action: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.sm,
                children: [
                  Builder(
                    builder: (context) => AppButton(
                      copies.length == 1 ? s.audioShare : s.shareAll,
                      icon: Icons.ios_share_rounded,
                      onPressed: () => shareFrom(
                        context,
                        (origin) => cubit.share(copies, origin),
                      ),
                    ),
                  ),
                  again,
                ],
              ),
              child: problem ?? AppText(s.savedInApp, role: TextRole.hint),
            ),
    );
  }
}
