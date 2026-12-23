import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../core/services/errors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../videos/presentation/time_text.dart' show clock, wholeClock;
import '../domain/image_text.dart' show readsRightToLeft;
import '../domain/transcript.dart';
import 'text_views.dart';
import 'transcript_cubit.dart';

String transcriptFailureText(
  AppLocalizations s,
  Exception failure,
) => switch (failure) {
  AppFailure.busy => s.photoBusy,
  AppFailure.storageFull => s.storageFull,
  AppFailure.unsupported || TranscriptFailure.surround => s.audioUnsupported,
  AppFailure.cancelled => s.transcriptCancelled,
  TranscriptFailure.noSound => s.audioNoSound,
  TranscriptFailure.noSpeech => s.transcriptNoSpeech,
  TranscriptFailure.tooLong => s.transcriptTooLong(transcriptLimit.inMinutes),
  TranscriptFailure.denied => s.transcriptDenied,
  TranscriptFailure.blocked => s.transcriptBlocked,
  TranscriptFailure.record => s.transcriptRecordFailed,
  TranscriptFailure.tooShort => s.transcriptTooShort,
  TranscriptFailure.save => s.fileFailed,
  TranscriptFailure.history => s.photoHistoryFailed,
  _ => s.transcriptFailed,
};

String _languageName(AppLocalizations s, SpokenLanguage language) =>
    switch (language) {
      SpokenLanguage.arabic => s.transcriptArabic,
      SpokenLanguage.english => s.transcriptEnglish,
    };

class TranscriptScreen extends StatelessWidget {
  const TranscriptScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.transcript,
    // The recording, progress and saved files have their own selectors.
    body: BlocBuilder<TranscriptCubit, TranscriptState>(
      buildWhen: (a, b) =>
          a.phase != b.phase || a.sound != b.sound || a.failure != b.failure,
      builder: (context, state) => switch (state.phase) {
        TranscriptPhase.loading => const AppLoading(),
        TranscriptPhase.recording => const _Page(
          key: ValueKey(TranscriptPhase.recording),
          children: [_Recording()],
        ),
        TranscriptPhase.done => _Page(
          // A new scroll position keeps the result's title on screen, and
          // another language brings its own text to correct.
          key: ValueKey((TranscriptPhase.done, state.language)),
          children: [_Result(sound: state.sound!, text: state.text)],
        ),
        _ => _Page(
          children: [
            if (state.listening) ...[
              _Sound(state.sound!),
              const _Progress(),
            ] else ...[
              const _Languages(),
              if (state.sound case final sound?)
                AppCard(child: _Sound(sound))
              else
                _Choose(waiting: state.phase == TranscriptPhase.waiting),
              if (state.failure case final failure?) _Failure(failure),
              if (state.sound != null) const _Retry() else const _Recent(),
            ],
          ],
        ),
      },
    ),
  );
}

class _Page extends StatelessWidget {
  const _Page({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: AppSpacing.gutter,
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: children,
    ),
  );
}

class _Languages extends StatelessWidget {
  const _Languages();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<TranscriptCubit>();
    final (language, still) = context.select(
      (TranscriptCubit cubit) => (cubit.state.language, cubit.state.still),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        AppText(s.transcriptLanguage, role: TextRole.title),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final option in SpokenLanguage.values)
              ChoiceChip(
                label: Text(_languageName(s, option)),
                selected: option == language,
                onSelected: still ? (_) => cubit.selectLanguage(option) : null,
              ),
          ],
        ),
      ],
    );
  }
}

class _Choose extends StatelessWidget {
  const _Choose({required this.waiting});
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<TranscriptCubit>();
    return AppCard(
      child: AppEmptyView(
        icon: Icons.mic_none_rounded,
        message: s.transcriptHelp,
        action: waiting
            ? const AppLoading()
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppButton(
                    s.transcriptRecord,
                    icon: Icons.mic_rounded,
                    onPressed: cubit.record,
                  ),
                  AppTextButton(s.transcriptChoose, onPressed: cubit.pick),
                ],
              ),
      ),
    );
  }
}

class _Recording extends StatelessWidget {
  const _Recording();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<TranscriptCubit>();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          AppText(
            s.transcriptRecording,
            role: TextRole.title,
            align: TextAlign.center,
          ),
          BlocSelector<TranscriptCubit, TranscriptState, int>(
            selector: (state) => state.time.inSeconds,
            builder: (context, seconds) => AppText(
              wholeClock(Duration(seconds: seconds)),
              role: TextRole.title,
              heading: false,
              align: TextAlign.center,
            ),
          ),
          BlocSelector<TranscriptCubit, TranscriptState, double>(
            selector: (state) => state.level,
            // Changes ten times a second, so it is not read out.
            builder: (context, level) => ExcludeSemantics(
              child: AppProgressIndicator(
                label: s.transcriptRecording,
                value: level,
              ),
            ),
          ),
          AppText(
            s.transcriptRecordingHint,
            role: TextRole.hint,
            align: TextAlign.center,
          ),
          AppButton(
            s.transcriptFinish,
            icon: Icons.stop_rounded,
            onPressed: cubit.finishRecording,
          ),
          AppTextButton(s.cancel, onPressed: cubit.cancelRecording),
        ],
      ),
    );
  }
}

class _Sound extends StatelessWidget {
  const _Sound(this.sound);
  final SpokenSound sound;

  @override
  Widget build(BuildContext context) => AppFilePreview(
    name: sound.recorded ? context.l10n.transcriptYourRecording : sound.name,
    bytes: sound.bytes,
    detail: clock(sound.duration),
    thumbnail: AppGlyph(
      sound.recorded ? Icons.mic_none_rounded : Icons.audio_file_outlined,
    ),
  );
}

class _Progress extends StatelessWidget {
  const _Progress();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<TranscriptCubit>();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          BlocSelector<
            TranscriptCubit,
            TranscriptState,
            (TranscriptPhase, double?)
          >(
            selector: (state) => (state.phase, state.progress),
            builder: (context, status) {
              final (phase, progress) = status;
              final cancelling = phase == TranscriptPhase.cancelling;
              return ProcessingProgress(
                label: cancelling ? s.cancellingPhoto : s.transcriptListening,
                value: progress,
                onCancel: cancelling ? null : cubit.cancel,
              );
            },
          ),
          BlocSelector<TranscriptCubit, TranscriptState, String>(
            selector: (state) => state.text,
            builder: (context, text) => text.isEmpty
                ? const SizedBox.shrink()
                : Directionality(
                    textDirection: (readsRightToLeft(text) ?? false)
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    child: AppText(text),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure(this.failure);
  final Exception failure;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final message = transcriptFailureText(s, failure);
    // Cancelling is the user's own choice, so it is not styled as an error.
    if (failure == AppFailure.cancelled) {
      return AppText(message, role: TextRole.hint);
    }
    final blocked = failure == TranscriptFailure.blocked;
    return AppErrorView(
      message: message,
      actionLabel: blocked ? s.netOpenSettings : null,
      onRetry: blocked ? context.read<TranscriptCubit>().openSettings : null,
    );
  }
}

/// After cancelling or a failure.
class _Retry extends StatelessWidget {
  const _Retry();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<TranscriptCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        AppButton(
          s.transcriptStart,
          icon: Icons.subject_rounded,
          onPressed: () => cubit.listen(),
        ),
        AppTextButton(s.transcriptAnother, onPressed: cubit.clear),
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.sound, required this.text});
  final SpokenSound sound;
  final String text;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<TranscriptCubit>();
    final other = SpokenLanguage.values.firstWhere(
      (language) => language != cubit.state.language,
    );
    return FoundText(
      text: text,
      source: _Sound(sound),
      hint: s.transcriptCheck,
      onSave: (text) async {
        final failure = await cubit.save(text);
        return failure == null
            ? s.savedInApp
            : transcriptFailureText(s, failure);
      },
      onShare: cubit.shareText,
      actions: [
        AppTextButton(
          s.transcriptRetry(_languageName(s, other)),
          onPressed: () => cubit.listen(other),
        ),
        AppTextButton(s.transcriptAnother, onPressed: cubit.clear),
      ],
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) => RecentTexts(
    context.select((TranscriptCubit cubit) => cubit.state.recent),
    onShare: context.read<TranscriptCubit>().share,
  );
}
