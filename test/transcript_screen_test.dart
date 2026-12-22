import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/text/domain/transcript.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'utility_screens_test.dart' show watchClipboard;
import 'widget_test.dart' show launch, tapVisible;

void main() {
  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      final look = '${language.name} / ${appearance.name}';
      final s = lookupAppLocalizations(Locale(language.name));
      final arabic = language == AppLanguage.ar;

      Future<void> open(
        WidgetTester tester,
        TestTranscripts transcripts, [
        TestRecorder? recorder,
      ]) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await launch(
          tester,
          transcripts: transcripts,
          recorder: recorder,
          initial: Preferences(language: language, appearance: appearance),
        );
        await tapVisible(tester, find.text(s.categoryText));
        await tapVisible(tester, find.text(s.transcript));
      }

      testWidgets('writes down a file, corrects, copies and saves in $look', (
        tester,
      ) async {
        final copied = watchClipboard(tester), transcripts = TestTranscripts();
        await open(tester, transcripts);
        expect(find.text(s.transcriptHelp), findsOneWidget);
        await tapVisible(tester, find.text(s.transcriptChoose));
        // The language follows the app until another one is chosen.
        expect(
          transcripts.heard.single.$2,
          arabic ? SpokenLanguage.arabic : SpokenLanguage.english,
        );
        expect(find.text('note.m4a'), findsOneWidget);
        expect(find.text(s.transcriptCheck), findsOneWidget);
        final field = find.byType(TextField);
        expect(
          tester.widget<TextField>(field).textDirection,
          arabic ? TextDirection.rtl : TextDirection.ltr,
        );
        await tester.enterText(field, 'corrected');
        await tester.pumpAndSettle();
        await tapVisible(tester, find.text(s.imageTextCopy));
        expect(copied, ['corrected']);
        await tapVisible(tester, find.text(s.imageTextShare));
        expect(transcripts.sharedTexts, ['corrected']);
        await tapVisible(tester, find.text(s.imageTextSave));
        expect(transcripts.saved, ['corrected']);
        final other = arabic ? s.transcriptEnglish : s.transcriptArabic;
        await tapVisible(tester, find.text(s.transcriptRetry(other)));
        expect(transcripts.heard, hasLength(2));
        expect(
          tester.widget<TextField>(field).controller!.text,
          arabic ? 'Hello there' : 'مرحبا بكم',
        );
        await tapVisible(tester, find.text(s.transcriptAnother));
        expect(find.text('toolix-1.txt'), findsOneWidget);
        await tapVisible(tester, find.byTooltip(s.shareCopy));
        expect(transcripts.shared.single.name, 'toolix-1.txt');
        expect(tester.takeException(), isNull);
      });

      testWidgets('records and shows progress in $look', (tester) async {
        final transcripts = TestTranscripts(), recorder = TestRecorder();
        final gate = Completer<String>();
        transcripts.work = (call) {
          call
            ..progress(.4)
            ..heard('مرحبا');
          return gate.future;
        };
        await open(tester, transcripts, recorder);
        await tapVisible(tester, find.text(s.transcriptEnglish));
        await tapVisible(tester, find.text(s.transcriptRecord));
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pump();
        expect(find.text(s.transcriptRecording), findsOneWidget);
        expect(find.text('0:03'), findsOneWidget);
        expect(find.text(s.transcriptLanguage), findsNothing);
        await tapVisible(tester, find.text(s.transcriptFinish));
        expect(transcripts.heard.single.$2, SpokenLanguage.english);
        expect(find.text(s.transcriptYourRecording), findsOneWidget);
        expect(find.text(s.transcriptListening), findsOneWidget);
        expect(find.text('مرحبا'), findsOneWidget);
        await tapVisible(tester, find.text(s.cancel));
        expect(find.text(s.cancellingPhoto), findsOneWidget);
        gate.complete('late');
        await tester.pumpAndSettle();
        expect(find.text(s.transcriptCancelled), findsOneWidget);
        transcripts.work = (_) async => throw TranscriptFailure.noSpeech;
        await tapVisible(tester, find.text(s.transcriptStart));
        expect(find.text(s.transcriptNoSpeech), findsOneWidget);
        await tapVisible(tester, find.text(s.transcriptAnother));
        await tapVisible(tester, find.text(s.transcriptRecord));
        await tapVisible(tester, find.text(s.cancel));
        expect(recorder.cancels, 1);
        expect(find.text(s.transcriptHelp), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('explains the microphone in $look', (tester) async {
        final recorder = TestRecorder()
          ..starting = (() async => throw TranscriptFailure.blocked);
        await open(tester, TestTranscripts(), recorder);
        await tapVisible(tester, find.text(s.transcriptRecord));
        expect(find.text(s.transcriptBlocked), findsOneWidget);
        await tapVisible(tester, find.text(s.netOpenSettings));
        expect(recorder.settings, 1);
        recorder.starting = () async => throw TranscriptFailure.denied;
        await tapVisible(tester, find.text(s.transcriptRecord));
        expect(find.text(s.transcriptDenied), findsOneWidget);
        expect(find.byType(AppErrorView), findsOneWidget);
        expect(find.text(s.netOpenSettings), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
