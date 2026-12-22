import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../core/services/errors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../audio/domain/audio_trim.dart';
import '../../audio/presentation/sound_views.dart';
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../../videos/presentation/time_text.dart';
import '../domain/image_text.dart' show readsRightToLeft;
import '../domain/speech.dart';
import 'speech_cubit.dart';

class SpeechScreen extends StatelessWidget {
  const SpeechScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.speech,
    body: BlocSelector<SpeechCubit, SpeechState, bool>(
      selector: (state) => state.phase == SpeechPhase.loading,
      builder: (context, loading) => loading
          ? const AppLoading()
          : SingleChildScrollView(
              padding: AppSpacing.gutter,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.lg,
                children: [
                  _TextInput(),
                  _VoiceCard(),
                  _Messages(),
                  _Action(),
                  _Recent(),
                  _Privacy(),
                ],
              ),
            ),
    ),
  );
}

class _TextInput extends StatefulWidget {
  const _TextInput();

  @override
  State<_TextInput> createState() => _TextInputState();
}

/// Owns the field. The cubit follows what it shows.
class _TextInputState extends State<_TextInput> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<SpeechCubit>();
    final (busy, rightToLeft, tooLong) = context.select(
      (SpeechCubit c) =>
          (c.state.busy, readsRightToLeft(c.state.text), c.state.tooLong),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xs,
      children: [
        AppTextField(
          label: s.speechText,
          controller: _text,
          onChanged: cubit.edit,
          enabled: !busy,
          keyboardType: TextInputType.multiline,
          textDirection: switch (rightToLeft) {
            true => TextDirection.rtl,
            false => TextDirection.ltr,
            null => null,
          },
          error: tooLong ? s.speechTooLong(SpeechRequest.limit) : null,
          minLines: 5,
          maxLines: 12,
        ),
        BlocSelector<SpeechCubit, SpeechState, int>(
          selector: (state) => state.text.length,
          builder: (_, count) => Row(
            children: [
              Expanded(
                child: AppText(
                  s.speechCount(count, SpeechRequest.limit),
                  role: TextRole.hint,
                ),
              ),
              AppTextButton(
                s.clear,
                onPressed: busy || count == 0
                    ? null
                    : () {
                        _text.clear();
                        cubit.edit('');
                      },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VoiceCard extends StatelessWidget {
  const _VoiceCard();

  /// Stands for following the text in the language menu.
  static const _automatic = '';

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<SpeechCubit>();
    final (voices, picked, voice, busy, skips, speed, pitch) = context.select(
      (SpeechCubit c) => (
        c.state.voices,
        c.state.picked,
        c.state.voice,
        c.state.busy,
        c.state.skipsArabic,
        c.state.speed,
        c.state.pitch,
      ),
    );
    final languages = {
      for (final voice in voices) voice.language: voice.languageName,
    };
    final sorted = languages.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    final matching = [
      for (final other in voices)
        if (other.language == voice?.language) other,
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          if (voices.isNotEmpty)
            AppDropdown<String>(
              label: s.speechLanguage,
              options: {
                _automatic: s.speechAutomatic,
                for (final MapEntry(:key, :value) in sorted) key: value,
              },
              value: picked?.language ?? _automatic,
              onChanged: busy
                  ? null
                  : (language) => cubit.selectVoice(
                      language == _automatic ? null : _first(voices, language),
                    ),
            ),
          if (voice == null)
            const _MissingVoice()
          else ...[
            if (picked == null)
              AppText(
                s.speechAutomaticInfo(voice.languageName),
                role: TextRole.hint,
              ),
            if (matching.length > 1)
              AppDropdown<String>(
                // The menu keeps the names it was built with.
                key: ValueKey(voice.language),
                label: s.speechVoice,
                options: {
                  for (final (index, other) in matching.indexed)
                    other.id: other.name ?? s.speechVoiceNumber(index + 1),
                },
                value: voice.id,
                onChanged: busy
                    ? null
                    : (id) => cubit.selectVoice(
                        matching.firstWhere((other) => other.id == id),
                      ),
              ),
            if (skips)
              Semantics(
                liveRegion: true,
                child: AppText(
                  s.speechMismatch,
                  role: TextRole.label,
                  color: context.colors.error,
                ),
              ),
          ],
          _Chips(
            s.speechSpeed,
            options: {
              for (final speed in SpeechRequest.speeds)
                speed: s.speechSpeedValue(
                  NumberFormat.decimalPattern(s.localeName).format(speed),
                ),
            },
            value: speed,
            onChanged: busy ? null : cubit.selectSpeed,
          ),
          _Chips(
            s.speechPitch,
            options: {
              SpeechPitch.low: s.speechPitchLow,
              SpeechPitch.normal: s.speechPitchNormal,
              SpeechPitch.high: s.speechPitchHigh,
            },
            value: pitch,
            onChanged: busy ? null : cubit.selectPitch,
          ),
        ],
      ),
    );
  }

  /// The best voice of a language, as when following the text.
  static Voice _first(List<Voice> voices, String language) => voices
      .where((voice) => voice.language == language)
      .reduce((best, voice) => voice.quality > best.quality ? voice : best);
}

class _Chips<T extends Object> extends StatelessWidget {
  const _Chips(
    this.label, {
    required this.options,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final Map<T, String> options;
  final T value;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.sm,
    children: [
      AppText(label, role: TextRole.label),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: [
          for (final MapEntry(:key, value: text) in options.entries)
            ChoiceChip(
              label: Text(text),
              selected: key == value,
              onSelected: onChanged == null ? null : (_) => onChanged!(key),
            ),
        ],
      ),
    ],
  );
}

class _MissingVoice extends StatelessWidget {
  const _MissingVoice();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<SpeechCubit>();
    final settings = cubit.hasVoiceSettings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        AppText(s.speechMissing, role: TextRole.label),
        AppText(
          settings ? s.speechMissingAndroid : s.speechMissingIos,
          role: TextRole.hint,
        ),
        if (settings)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppTextButton(
              s.speechSettings,
              onPressed: () => _openSettings(context),
            ),
          ),
      ],
    );
  }
}

Future<void> _openSettings(BuildContext context) async {
  final s = context.l10n;
  if (!await context.read<SpeechCubit>().openVoiceSettings() &&
      context.mounted) {
    AppSnackbar.show(context, s.speechNoSettings);
  }
}

String _failureText(AppLocalizations s, Exception failure) => switch (failure) {
  SpeechFailure.voices => s.speechVoicesFailed,
  SpeechFailure.unreadable => s.speechUnreadable,
  SpeechFailure.speak => s.speechFailed,
  AudioFailure.convert => s.audioConvertFailed,
  _ => audioFailureText(s, failure),
};

class _Messages extends StatelessWidget {
  const _Messages();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final failure = context.select((SpeechCubit c) => c.state.failure);
    if (failure == null) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: switch (failure) {
        AppFailure.cancelled => AppText(s.cancelledPhoto, role: TextRole.hint),
        AudioFailure.history => AppText(
          s.photoHistoryFailed,
          role: TextRole.hint,
        ),
        // An engine can list a voice whose data is damaged or half removed.
        SpeechFailure.speak when context.read<SpeechCubit>().hasVoiceSettings =>
          AppErrorView(
            message: s.speechFailedAndroid,
            actionLabel: s.speechSettings,
            onRetry: () => _openSettings(context),
          ),
        _ => AppErrorView(
          message: _failureText(s, failure),
          onRetry: failure == SpeechFailure.voices
              ? context.read<SpeechCubit>().retryVoices
              : null,
        ),
      },
    );
  }
}

class _Action extends StatelessWidget {
  const _Action();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<SpeechCubit>();
    final (busy, ready, canCreate) = context.select(
      (SpeechCubit c) =>
          (c.state.busy, c.state.speech != null, c.state.canCreate),
    );
    if (ready) return const _Result();
    if (busy) return const _Progress();
    return AppButton(
      s.speechCreate,
      icon: Icons.play_arrow_rounded,
      onPressed: canCreate
          ? () {
              // The keyboard would cover the player.
              FocusScope.of(context).unfocus();
              cubit.create();
            }
          : null,
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final (phase, progress) = context.select(
      (SpeechCubit c) => (c.state.phase, c.state.progress),
    );
    return ProcessingProgress(
      label: switch (phase) {
        SpeechPhase.cancelling => s.cancellingPhoto,
        SpeechPhase.saving => s.speechSaving,
        _ => s.speechCreating,
      },
      value: progress,
      onCancel: phase == SpeechPhase.cancelling
          ? null
          : context.read<SpeechCubit>().cancel,
    );
  }
}

/// Stays in place while saving, so the page does not jump.
class _Result extends StatelessWidget {
  const _Result();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<SpeechCubit>();
    final (busy, speech, format, copy) = context.select(
      (SpeechCubit c) =>
          (c.state.busy, c.state.speech, c.state.format, c.state.copy),
    );
    if (speech == null) return const SizedBox.shrink();
    return AppCard(
      child: ProcessingResultView(
        title: copy == null ? s.speechReady : s.savedInApp,
        action: busy
            ? const _Progress()
            : copy == null
            ? AppButton(
                s.speechSave,
                icon: Icons.save_alt_rounded,
                onPressed: cubit.save,
              )
            : Builder(
                builder: (context) => AppButton(
                  s.audioShare,
                  icon: Icons.ios_share_rounded,
                  onPressed: () =>
                      shareFrom(context, (origin) => cubit.share(copy, origin)),
                ),
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            _Player(speech.duration, enabled: !busy),
            FormatChips(format, onChanged: busy ? null : cubit.selectFormat),
          ],
        ),
      ),
    );
  }
}

class _Player extends StatelessWidget {
  const _Player(this.duration, {required this.enabled});
  final Duration duration;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<SpeechCubit>();
    return BlocSelector<SpeechCubit, SpeechState, (bool, Duration)>(
      selector: (state) => (state.playing, state.position),
      builder: (context, player) {
        final (playing, position) = player;
        final total = duration.inMilliseconds.toDouble();
        String time(double value) =>
            clock(Duration(milliseconds: value.round()));
        // Sound runs from left to right in every language here.
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              Row(
                children: [
                  AppIconButton(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    tooltip: playing ? s.speechPause : s.speechPlay,
                    onPressed: !enabled
                        ? null
                        : playing
                        ? cubit.pause
                        : cubit.play,
                  ),
                  Expanded(
                    child: AppSlider(
                      label: s.speechPosition,
                      value: position.inMilliseconds.toDouble().clamp(0, total),
                      max: total,
                      semanticFormatterCallback: time,
                      onChanged: enabled
                          ? (value) => cubit.seek(
                              Duration(milliseconds: value.round()),
                            )
                          : null,
                      onChangeEnd: (_) => cubit.settle(),
                    ),
                  ),
                ],
              ),
              AppText(
                '${clock(position)} / ${clock(duration)}',
                role: TextRole.hint,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) => RecentSounds(
    context.select((SpeechCubit c) => c.state.recent),
    onShare: context.read<SpeechCubit>().share,
  );
}

class _Privacy extends StatelessWidget {
  const _Privacy();

  @override
  Widget build(BuildContext context) =>
      AppText(context.l10n.speechPrivacy, role: TextRole.hint);
}
