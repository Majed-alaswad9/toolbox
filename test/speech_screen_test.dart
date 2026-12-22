import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/features/audio/domain/audio_trim.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/text/domain/speech.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

void main() {
  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      final look = '${language.name} / ${appearance.name}';
      final s = lookupAppLocalizations(Locale(language.name));

      Future<void> open(
        WidgetTester tester,
        TestSpeeches speeches, [
        TestAudio? audio,
      ]) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await launch(
          tester,
          speeches: speeches,
          audio: audio,
          initial: Preferences(language: language, appearance: appearance),
        );
        await tapVisible(tester, find.text(s.categoryText));
        await tapVisible(tester, find.text(s.speech));
      }

      testWidgets('listens, pauses, saves and shares in $look', (tester) async {
        final speeches = TestSpeeches(), audio = TestAudio();
        await open(tester, speeches, audio);
        final listen = find.widgetWithText(FilledButton, s.speechCreate);
        expect(tester.widget<FilledButton>(listen).onPressed, isNull);
        final field = find.widgetWithText(TextField, s.speechText);
        await tester.enterText(field, 'مرحبا بكم');
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(field).textDirection,
          TextDirection.rtl,
        );
        expect(find.text(s.speechAutomaticInfo('Arabic')), findsOneWidget);
        await tapVisible(tester, find.text(s.speechPitchHigh));
        await tester.ensureVisible(listen);
        await tester.tap(listen);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 150));
        expect(speeches.requests.single.voice, majed);
        expect(speeches.requests.single.pitch, SpeechPitch.high);
        expect(audio.played, hasLength(1));
        final pause = find.byTooltip(s.speechPause);
        await tester.ensureVisible(pause);
        await tester.tap(pause);
        await tester.pumpAndSettle();
        expect(find.byTooltip(s.speechPlay), findsOneWidget);
        await tapVisible(tester, find.text('WAV'));
        final saved = Completer<AudioFile>();
        speeches.saving = (_) => saved.future;
        final save = find.text(s.speechSave);
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pump();
        // The player stays where it is while the copy is written.
        expect(find.text(s.speechSaving), findsOneWidget);
        expect(find.byTooltip(s.speechPlay), findsOneWidget);
        saved.complete((
          name: 'toolix-1.wav',
          path: '/documents/toolix-1/toolix-1.wav',
          bytes: 160000,
        ));
        await tester.pumpAndSettle();
        expect(find.text(s.savedInApp), findsOneWidget);
        await tapVisible(
          tester,
          find.widgetWithText(FilledButton, s.audioShare),
        );
        expect(speeches.shared.single.name, 'toolix-1.wav');
        expect(find.text(s.audioRecent), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('shows progress, cancelling and errors in $look', (
        tester,
      ) async {
        final speeches = TestSpeeches(), gate = Completer<AudioSource>();
        speeches.work = (call) {
          call.progress(.4);
          return gate.future;
        };
        await open(tester, speeches);
        await tester.enterText(find.byType(TextField).first, 'Hello');
        await tester.pumpAndSettle();
        await tapVisible(tester, find.text(s.speechCreate));
        expect(find.text(s.speechCreating), findsOneWidget);
        await tester.tap(find.text(s.cancel));
        await tester.pump();
        expect(find.text(s.cancellingPhoto), findsOneWidget);
        gate.completeError(AppFailureProbe());
        await tester.pumpAndSettle();
        expect(find.text(s.cancelledPhoto), findsOneWidget);
        speeches.work = (_) async => throw SpeechFailure.unreadable;
        await tapVisible(tester, find.text(s.speechCreate));
        expect(find.text(s.speechUnreadable), findsOneWidget);
        // The system lists the voice, but its data is damaged.
        speeches.work = (_) async => throw SpeechFailure.speak;
        await tapVisible(tester, find.text(s.speechCreate));
        expect(find.text(s.speechFailedAndroid), findsOneWidget);
        await tapVisible(tester, find.text(s.speechSettings));
        expect(speeches.settings, 1);
        expect(tester.takeException(), isNull);
      });

      testWidgets('leads to the system voices in $look', (tester) async {
        final speeches = TestSpeeches()
          ..installed = (() async => const [samantha])
          ..settingsOpen = false;
        await open(tester, speeches);
        await tester.enterText(find.byType(TextField).first, 'مرحبا');
        await tester.pumpAndSettle();
        expect(find.text(s.speechMissing), findsOneWidget);
        expect(find.text(s.speechMissingAndroid), findsOneWidget);
        await tapVisible(tester, find.text(s.speechSettings));
        expect(speeches.settings, 1);
        expect(find.text(s.speechNoSettings), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a chosen language brings its voices and a warning', (
    tester,
  ) async {
    final s = lookupAppLocalizations(const Locale('en'));
    final speeches = TestSpeeches();
    await launch(
      tester,
      speeches: speeches,
      initial: const Preferences(language: AppLanguage.en),
    );
    await tapVisible(tester, find.text(s.categoryText));
    await tapVisible(tester, find.text(s.speech));
    await tester.enterText(find.byType(TextField).first, 'مرحبا Hello');
    await tester.pumpAndSettle();
    // A single voice needs no menu.
    expect(find.text(s.speechVoice), findsNothing);
    await tapVisible(tester, find.byType(DropdownMenu<String>).first);
    await tester.tap(find.text('English (United States)').last);
    await tester.pumpAndSettle();
    expect(find.text(s.speechMismatch), findsOneWidget);
    expect(find.text('Samantha'), findsWidgets);
    await tapVisible(tester, find.byType(DropdownMenu<String>).last);
    await tester.tap(find.text(s.speechVoiceNumber(2)).last);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text(s.clear));
    expect(find.text(s.speechMismatch), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'Hello');
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text(s.speechCreate));
    expect(speeches.requests.single.voice, coded);
  });
}

/// Any late error of a cancelled job.
final class AppFailureProbe implements Exception {}
