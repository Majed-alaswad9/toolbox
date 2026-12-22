import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/features/audio/domain/audio_trim.dart';
import 'package:toolix/features/audio/presentation/trim_cubit.dart';
import 'package:toolix/features/audio/presentation/waveform_editor.dart';
import 'package:toolix/features/home/domain/catalog.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

const _ms = Duration(milliseconds: 1);

void main() {
  group('part', () {
    test('starts as the whole file in the format that keeps quality', () {
      for (final (container, aac, format, formats) in [
        (SoundContainer.mp3, false, ClipFormat.mp3, ClipFormat.values),
        (
          SoundContainer.wav,
          false,
          ClipFormat.wav,
          [ClipFormat.m4a, ClipFormat.wav],
        ),
        (
          SoundContainer.adts,
          true,
          ClipFormat.m4a,
          [ClipFormat.m4a, ClipFormat.wav],
        ),
        (
          SoundContainer.other,
          false,
          ClipFormat.m4a,
          [ClipFormat.m4a, ClipFormat.wav],
        ),
      ]) {
        final trim = AudioTrim.whole(testSound(container: container, aac: aac));
        expect(trim.whole, isTrue);
        expect(trim.format, format);
        expect(trim.formats, formats);
        expect(trim.choose(ClipFormat.m4a).copies, aac);
      }
      expect(
        () =>
            AudioTrim.whole(testSound(container: SoundContainer.wav))
                .choose(ClipFormat.mp3),
        throwsA(AudioFailure.trim),
      );
    });

    test('moves in tenths and keeps half a second', () {
      final whole = AudioTrim.whole(testSound(duration: _ms * 12340));
      expect(whole.startingAt(_ms * 1249).start, _ms * 1200);
      expect(whole.startingAt(_ms * 1251).start, _ms * 1300);
      expect(whole.startingAt(-_ms * 900).start, Duration.zero);
      expect(whole.startingAt(_ms * 99999).start, _ms * 11800);
      final trim = whole.startingAt(_ms * 5000);
      expect(trim.endingAt(Duration.zero).end, _ms * 5500);
      expect(trim.endingAt(_ms * 7777).length, _ms * 2800);
      // The end can be exactly the end of the file, and comes back from it.
      expect(trim.endingAt(_ms * 12300).end, _ms * 12340);
      final back = trim.endingAt(trim.end - AudioTrim.step);
      expect(back.end, _ms * 12200);
      expect(back.endingAt(back.end + AudioTrim.step).end, _ms * 12340);
    });

    test('files under half a second are refused', () {
      expect(
        () => AudioTrim.whole(testSound(duration: _ms * 400)),
        throwsA(AudioFailure.tooShort),
      );
    });

    test('WAV is offered only while the part fits in one', () {
      // Seven hours of CD sound pass 4 GB.
      final whole = AudioTrim.whole(
        testSound(
          duration: const Duration(hours: 7),
          container: SoundContainer.wav,
        ),
      );
      expect(whole.formats, [ClipFormat.m4a]);
      expect(whole.format, ClipFormat.m4a);
      final short = whole
          .endingAt(const Duration(minutes: 1))
          .choose(ClipFormat.wav);
      expect(short.wavBytes, 44 + 60 * 44100 * 4);
      expect(short.endingAt(const Duration(hours: 7)).format, ClipFormat.m4a);
    });

    test('waveform bars follow the view and the loudest moment', () {
      final wave = Waveform(
        Uint8List.fromList([
          ...List.filled(20, 10),
          ...List.filled(20, 50),
          ...List.filled(20, 100),
        ]),
      );
      expect(wave.bars(Duration.zero, _ms * 3000, 3), [.1, .5, 1]);
      expect(wave.bars(_ms * 1000, _ms * 2000, 2), [.5, .5]);
      // More bars than readings still draws each one.
      expect(wave.bars(_ms * 2000, _ms * 2100, 40), everyElement(1));
      expect(Waveform(Uint8List(20)).bars(Duration.zero, _ms * 1000, 4), [
        0,
        0,
        0,
        0,
      ]);
    });
  });

  group('cubit', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late TestAudio audio;
    late TrimCubit cubit;
    setUp(() async {
      audio = TestAudio();
      cubit = TrimCubit(audio);
      await cubit.initialize();
    });
    tearDown(() => cubit.close());

    void choose() => cubit.select(
      cubit.state.trim!.endingAt(_ms * 9000).startingAt(_ms * 3000),
    );

    test('saves a chosen part and starts again', () async {
      await cubit.pick();
      expect(cubit.state.trim!.whole, isTrue);
      expect(cubit.state.canSave, isFalse);
      await cubit.save();
      expect(audio.trims, isEmpty);
      choose();
      final phases = <TrimPhase>[];
      final progress = <double?>[];
      final log = cubit.stream.listen((state) {
        phases.add(state.phase);
        progress.add(state.progress);
      });
      audio.work = (call) async {
        call.progress(.5);
        call.committing();
        return testClip;
      };
      await cubit.save();
      await pumpEventQueue();
      await log.cancel();
      expect(audio.trims.single.start, _ms * 3000);
      expect(phases.toSet(), {
        TrimPhase.saving,
        TrimPhase.committing,
        TrimPhase.idle,
      });
      expect(progress, contains(.5));
      expect(cubit.state.copy, testClip);
      expect(cubit.state.recent, [testClip]);
      expect(cubit.state.canSave, isFalse);
      // Changing anything outdates the copy, which stays in the list.
      cubit.select(cubit.state.trim!.choose(ClipFormat.wav));
      expect(cubit.state.copy, isNull);
      expect(cubit.state.canSave, isTrue);
      cubit.clear();
      expect(cubit.state.trim, isNull);
      expect(cubit.state.recent, [testClip]);
      expect(audio.discarded, [audio.source.file]);
    });

    test('a cancelled or failed pick keeps the open file', () async {
      await cubit.pick();
      choose();
      final open = cubit.state.trim;
      audio.next = () async => null;
      await cubit.pick();
      expect((cubit.state.trim, cubit.state.failure), (open, null));

      final other = testSound(name: 'other.ogg');
      audio.next = () async => other.file;
      audio.reading = (_) async => throw AppFailure.unsupported;
      await cubit.pick();
      expect(
        (cubit.state.trim, cubit.state.failure),
        (open, AppFailure.unsupported),
      );
      expect(audio.discarded, [other.file]);

      // A file that is too short counts as refused too.
      audio.reading = (_) async => testSound(duration: _ms * 300);
      await cubit.pick();
      expect(cubit.state.failure, AudioFailure.tooShort);
      expect(cubit.state.trim, open);

      audio.reading = (_) async => other;
      await cubit.pick();
      expect(cubit.state.trim!.source, other);
      expect(audio.discarded.last, open!.source.file);
    });

    test('reading can be cancelled without an error', () async {
      final gate = Completer<void>();
      audio.reading = (call) async {
        call.progress(.3);
        await gate.future;
        expect(call.cancelled(), isTrue);
        throw AppFailure.cancelled;
      };
      final pick = cubit.pick();
      await pumpEventQueue();
      expect(
        (cubit.state.phase, cubit.state.progress),
        (TrimPhase.reading, .3),
      );
      cubit.cancel();
      expect(cubit.state.phase, TrimPhase.cancelling);
      gate.complete();
      await pick;
      expect(cubit.state, const TrimState(phase: TrimPhase.idle));
      expect(audio.discarded, [audio.source.file]);
    });

    test('saving can be cancelled or fail, and be tried again', () async {
      await cubit.pick();
      choose();
      audio.work = (call) async {
        cubit.cancel();
        expect(call.cancelled(), isTrue);
        throw AppFailure.cancelled;
      };
      await cubit.save();
      expect(cubit.state.failure, AppFailure.cancelled);
      for (final (error, failure) in <(Object, Exception)>[
        (AppFailure.storageFull, AppFailure.storageFull),
        (AudioFailure.trim, AudioFailure.trim),
        (StateError('odd'), AudioFailure.trim),
      ]) {
        audio.work = (call) async {
          expect(call.cancelled(), isFalse);
          throw error;
        };
        await cubit.save();
        expect(cubit.state.failure, failure);
        expect(cubit.state.canSave, isTrue);
      }
      expect(audio.discarded, isEmpty);
    });

    test('closing waits for the export before releasing the file', () async {
      await cubit.pick();
      choose();
      final gate = Completer<void>();
      audio.work = (call) async {
        await gate.future;
        expect(call.cancelled(), isTrue);
        throw AppFailure.cancelled;
      };
      final save = cubit.save();
      await cubit.close();
      expect(audio.discarded, isEmpty);
      gate.complete();
      await save;
      expect(audio.discarded, [audio.source.file]);
    });

    test('closing releases a file that is open or still being read', () async {
      await cubit.pick();
      final gate = Completer<AudioSource>();
      final other = testSound(name: 'other.mp3');
      audio
        ..next = (() async => other.file)
        ..reading = ((_) => gate.future);
      final pick = cubit.pick();
      await pumpEventQueue();
      await cubit.close();
      gate.complete(other);
      await pick;
      expect(audio.discarded, [audio.source.file, other.file]);
    });

    testWidgets('listening follows the sound until it ends', (tester) async {
      await cubit.pick();
      choose();
      audio.time = _ms * 3100;
      await cubit.play();
      expect(audio.played.single.start, _ms * 3000);
      expect(cubit.state.playhead, _ms * 3000);
      await tester.pump(const Duration(milliseconds: 100));
      expect(cubit.state.playhead, _ms * 3100);
      audio.time = null;
      await tester.pump(const Duration(milliseconds: 100));
      expect(cubit.state.playing, isFalse);

      // Moving an end stops it. Changing only the format does not.
      audio.time = _ms * 3100;
      await cubit.play();
      cubit.select(cubit.state.trim!.choose(ClipFormat.wav));
      expect(cubit.state.playing, isTrue);
      cubit.select(cubit.state.trim!.startingAt(_ms * 4000));
      expect(cubit.state.playing, isFalse);
      expect(audio.stops, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(cubit.state.playing, isFalse);

      // So does leaving the app.
      await cubit.play();
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      expect(cubit.state.playing, isFalse);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      await cubit.play();
      await cubit.save();
      expect(cubit.state.playing, isFalse);
      expect(audio.stops, 3);
    });

    test('a stop while the sound is starting still silences it', () async {
      await cubit.pick();
      final gate = Completer<void>();
      audio.playing = () => gate.future;
      final play = cubit.play();
      cubit.stop();
      expect(audio.stops, 1);
      gate.complete();
      await play;
      expect(audio.stops, 2);
      expect(cubit.state.playing, isFalse);

      audio.playing = () async => throw AudioFailure.playback;
      await cubit.play();
      expect(cubit.state.failure, AudioFailure.playback);
      expect(cubit.state.playing, isFalse);
    });

    test('history that cannot be read does not block the tool', () async {
      audio.history = () async => throw StateError('closed');
      final other = TrimCubit(audio);
      addTearDown(other.close);
      await other.initialize();
      expect(other.state.failure, AudioFailure.history);
      expect(other.state.busy, isFalse);
    });
  });

  group('page', () {
    Future<void> openTool(WidgetTester tester, AppLocalizations s) async {
      await tapVisible(tester, find.text(s.categoryAudio));
      await tapVisible(tester, find.text(s.audioTrim).last);
    }

    AudioTrim shown(WidgetTester tester) =>
        tester.widget<WaveformEditor>(find.byType(WaveformEditor)).trim;

    test('listed once it works', () {
      expect(ToolCategory.audio.tools, [
        Tool.audioTrim,
        Tool.audioConvert,
        Tool.audioMerge,
      ]);
    });

    for (final language in [AppLanguage.en, AppLanguage.ar]) {
      for (final appearance in [Appearance.light, Appearance.dark]) {
        testWidgets('choose, listen and save in '
            '${language.name} ${appearance.name}', (tester) async {
          final s = lookupAppLocalizations(Locale(language.name));
          final audio = TestAudio()
            ..time = _ms * 200
            ..history = () async => [
              (name: 'toolix-0.wav', path: '/documents/0.wav', bytes: 9000),
            ];
          await launch(
            tester,
            initial: Preferences(language: language, appearance: appearance),
            audio: audio,
          );
          await openTool(tester, s);
          expect(find.text(s.audioTrimHelp), findsOneWidget);
          expect(find.text('toolix-0.wav'), findsOneWidget);
          await tapVisible(tester, find.text(s.audioPick));
          expect(find.text('song.mp3'), findsOneWidget);
          expect(find.text(s.audioWhole), findsOneWidget);
          expect(find.text(s.audioTrimMp3Info), findsOneWidget);
          final save = find.widgetWithText(FilledButton, s.audioTrimAction);
          expect(tester.widget<FilledButton>(save).enabled, isFalse);

          // Time runs left to right in Arabic too, so the end is on the right.
          final wave = tester.getRect(
            find
                .byType(CustomPaint)
                .hitTestable()
                .at(
                  tester
                      .widgetList<CustomPaint>(
                        find.byType(CustomPaint).hitTestable(),
                      )
                      .toList()
                      .indexWhere(
                        (paint) =>
                            paint.painter.runtimeType.toString() ==
                            '_WavePainter',
                      ),
                ),
          );
          await tester.dragFrom(
            Offset(wave.right - 4, wave.center.dy),
            Offset(-wave.width / 2, 0),
          );
          await tester.pumpAndSettle();
          expect(shown(tester).end.inSeconds, closeTo(30, 2));
          expect(shown(tester).start, Duration.zero);
          await tapVisible(tester, find.byTooltip(s.audioStartLater));
          await tapVisible(tester, find.byTooltip(s.audioStartLater));
          await tapVisible(tester, find.byTooltip(s.audioStartEarlier));
          expect(shown(tester).start, _ms * 100);
          final end = shown(tester).end;
          await tapVisible(tester, find.byTooltip(s.audioEndEarlier));
          expect(shown(tester).end, end - _ms * 100);
          expect(find.text(s.audioWhole), findsNothing);

          await tester.ensureVisible(find.text(s.audioPlay));
          await tester.tap(find.text(s.audioPlay));
          await tester.pump();
          expect(audio.played, [shown(tester)]);
          await tester.ensureVisible(find.text(s.audioStop));
          await tester.tap(find.text(s.audioStop));
          await tester.pump();
          expect(find.text(s.audioPlay), findsOneWidget);

          await tapVisible(tester, find.text('WAV'));
          expect(
            find.text(s.audioWavInfo(s.fileSize(shown(tester).wavBytes))),
            findsOneWidget,
          );
          await tapVisible(tester, save);
          expect(audio.trims.single.format, ClipFormat.wav);
          expect(find.text(s.savedInApp), findsOneWidget);
          await tapVisible(tester, find.text(s.audioShare));
          expect(audio.shared, [testClip]);
          await tapVisible(tester, find.text(s.audioTrimNew));
          expect(find.text(s.audioPick), findsOneWidget);
          expect(find.text(testClip.name), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('zooming keeps the moved end in sight', (tester) async {
      final s = lookupAppLocalizations(const Locale('en'));
      final audio = TestAudio()
        ..source = testSound(duration: const Duration(hours: 1));
      await launch(tester, audio: audio);
      await openTool(tester, s);
      await tapVisible(tester, find.text(s.audioPick));
      await tapVisible(tester, find.byTooltip(s.audioEndEarlier));
      for (var i = 0; i < 5; i++) {
        await tapVisible(tester, find.byTooltip(s.audioZoomIn));
      }
      // Ten seconds are left, up to the end of the file.
      expect(find.text('59:50.0'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.ancestor(
                of: find.byIcon(Icons.zoom_in_rounded),
                matching: find.byType(IconButton),
              ),
            )
            .onPressed,
        isNull,
      );
      // Away from a handle, a drag moves the view and not the part.
      final before = shown(tester);
      await tester.ensureVisible(find.byType(WaveformEditor));
      await tester.pumpAndSettle();
      final wave = tester.getRect(find.byType(WaveformEditor));
      await tester.dragFrom(
        wave.topLeft + const Offset(60, 40),
        const Offset(200, 0),
      );
      await tester.pumpAndSettle();
      expect(shown(tester), before);
      expect(find.text('59:50.0'), findsNothing);
      for (var i = 0; i < 5; i++) {
        await tapVisible(tester, find.byTooltip(s.audioZoomOut));
      }
      expect(find.text('1:00:00.0'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('refusals and progress are explained', (tester) async {
      final s = lookupAppLocalizations(const Locale('ar'));
      final audio = TestAudio();
      await launch(
        tester,
        initial: const Preferences(language: AppLanguage.ar),
        audio: audio,
      );
      await openTool(tester, s);
      for (final (failure, text) in <(Exception, String)>[
        (AppFailure.unsupported, s.audioUnsupported),
        (AudioFailure.noSound, s.audioNoSound),
        (AudioFailure.tooShort, s.audioTooShort),
        (AppFailure.unreadable, s.fileFailed),
      ]) {
        audio.reading = (_) async => throw failure;
        await tapVisible(tester, find.text(s.audioPick));
        expect(find.byType(AppErrorView), findsOneWidget);
        expect(find.text(text), findsOneWidget);
      }
      final gate = Completer<AudioSource>();
      audio.reading = (call) {
        call.progress(.4);
        return gate.future;
      };
      await tester.tap(find.text(s.audioPick));
      await tester.pump();
      await tester.pump();
      expect(find.text(s.audioReading), findsOneWidget);
      expect(find.byType(AppErrorView), findsNothing);
      await tester.tap(find.text(s.cancel));
      await tester.pump();
      expect(find.text(s.cancellingPhoto), findsOneWidget);
      gate.completeError(AppFailure.cancelled);
      await tester.pumpAndSettle();
      expect(find.text(s.audioPick), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
