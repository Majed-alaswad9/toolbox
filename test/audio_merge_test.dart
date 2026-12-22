import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/features/audio/domain/audio_convert.dart';
import 'package:toolix/features/audio/domain/audio_merge.dart';
import 'package:toolix/features/audio/domain/audio_trim.dart';
import 'package:toolix/features/audio/presentation/merge_audio_cubit.dart';
import 'package:toolix/features/audio/presentation/sound_notice.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

const _origin = (x: 0.0, y: 0.0, width: 1.0, height: 1.0);

void main() {
  group('job', () {
    test('the result fits the best file', () {
      AudioMerge of(List<(int rate, int channels)> tracks) => AudioMerge(
        sources: [
          for (final (rate, channels) in tracks)
            testSong('$rate', sampleRate: rate, channels: channels),
        ],
      );
      final mono = of([(8000, 1), (16000, 1)]);
      expect((mono.sampleRate, mono.channels), (16000, 1));
      final mixed = of([(44100, 1), (48000, 2)]);
      expect((mixed.sampleRate, mixed.channels), (48000, 2));
      // Neither AAC nor MP3 has every rate.
      expect(of([(96000, 2), (8000, 1)]).sampleRate, 48000);
      expect(of([(37800, 2)]).sampleRate, 44100);
    });

    test('the length and size include the silence', () {
      final job = AudioMerge(
        sources: [testSong('a'), testSong('b'), testSong('c')],
        gap: const Duration(seconds: 2),
      );
      expect(job.duration, const Duration(seconds: 184));
      expect(job.bytes, 184 * 192000 ~/ 8);
      expect(job.copyWith(format: ClipFormat.wav).bytes, 44 + 184 * 44100 * 4);
      expect(job.copyWith(format: ClipFormat.m4a).kbps, 160);
      expect(
        const AudioMerge(gap: Duration(seconds: 1)).duration,
        Duration.zero,
      );
    });

    test('needs two files and a length that the working file can hold', () {
      expect(AudioMerge(sources: [testSong('a')]).ready, isFalse);
      expect(AudioMerge(sources: [testSong('a'), testSong('b')]).ready, isTrue);
      final long = AudioMerge(
        sources: [
          testSong('a', duration: const Duration(hours: 4)),
          testSong('b', duration: const Duration(hours: 4)),
        ],
      );
      expect(long.problem, AudioFailure.mergeTooLong);
      expect(long.ready, isFalse);
    });
  });

  group('cubit', () {
    late TestMerger files;
    late MergeAudioCubit cubit;
    setUp(() async {
      files = TestMerger();
      cubit = MergeAudioCubit(files);
      await cubit.initialize();
    });
    tearDown(() => cubit.close());
    List<String> names() => [
      for (final source in cubit.state.job.sources) source.file.name,
    ];

    test('files are added, moved and removed', () async {
      await cubit.pick();
      files.next = () async => (
        sources: [testSong('c')],
        failed: 1,
        failure: AudioFailure.surround,
        limited: true,
      );
      await cubit.pick();
      expect(files.picks.last, (limit: 18, kept: files.picks.last.kept));
      expect(files.picks.last.kept, {'/picked/a.flac', '/picked/b.mp3'});
      expect(
        cubit.state.notice,
        const SoundNotice(
          failure: AudioFailure.surround,
          failed: 1,
          limited: true,
        ),
      );
      cubit.move(0, 2);
      expect(names(), ['b.mp3', 'c', 'a.flac']);
      cubit.move(2, 0);
      expect(names(), ['a.flac', 'b.mp3', 'c']);
      cubit
        ..move(1, 1)
        ..move(9, 0);
      expect(names(), ['a.flac', 'b.mp3', 'c']);
      cubit.remove(cubit.state.job.sources[1]);
      expect(names(), ['a.flac', 'c']);
      expect(files.discarded, ['b.mp3']);
      cubit.clear();
      expect(files.discarded, ['b.mp3', 'a.flac', 'c']);
    });

    test('the list stops at the limit', () async {
      files.next = () async => (
        sources: [for (var i = 0; i < 20; i++) testSong('$i')],
        failed: 0,
        failure: null,
        limited: false,
      );
      await cubit.pick();
      expect(cubit.state.canAdd, isFalse);
      await cubit.pick();
      expect(files.picks, hasLength(1));
    });

    test('a copy belongs to the exact list and options', () async {
      await cubit.merge();
      expect(files.calls, isEmpty);
      await cubit.pick();
      cubit.select(
        cubit.state.job.copyWith(level: true, gap: AudioMerge.gaps.last),
      );
      final job = cubit.state.job;
      await cubit.merge();
      expect(files.calls.single.job, job);
      expect(cubit.state.copy, testClip);
      expect(cubit.state.recent, [testClip]);
      // The same work is not done twice.
      expect(cubit.state.canMerge, isFalse);
      expect(await cubit.share(testClip, _origin), isTrue);
      expect(files.shared, [testClip]);
      cubit.move(0, 1);
      expect(cubit.state.copy, isNull);
      expect(cubit.state.canMerge, isTrue);
      await cubit.merge();
      cubit.select(cubit.state.job.copyWith(format: ClipFormat.wav));
      expect(cubit.state.copy, isNull);
      // An empty pick changes nothing.
      await cubit.merge();
      files.next = () async => (
        sources: <ConvertSource>[],
        failed: 0,
        failure: null,
        limited: false,
      );
      await cubit.pick();
      expect(cubit.state.copy, testClip);
    });

    test('failures keep the list', () async {
      await cubit.pick();
      for (final (thrown, shown) in <(Object, Exception)>[
        (const MergeFileFailure('a.flac'), const MergeFileFailure('a.flac')),
        (AppFailure.storageFull, AppFailure.storageFull),
        (StateError('?'), AudioFailure.merge),
      ]) {
        files.work = (_) async => throw thrown;
        await cubit.merge();
        expect(cubit.state.failure, shown);
        expect(cubit.state.phase, MergeAudioPhase.idle);
        expect(names(), hasLength(2));
      }
      files.next = () async => throw AppFailure.unreadable;
      await cubit.pick();
      expect(cubit.state.notice?.failure, AppFailure.unreadable);
      expect(names(), hasLength(2));
    });

    test('cancelling works until the copy is being saved', () async {
      await cubit.pick();
      files.work = (call) async {
        call.progress(.5);
        expect(cubit.state.progress, .5);
        cubit.cancel();
        expect(call.cancelled(), isTrue);
        throw AppFailure.cancelled;
      };
      await cubit.merge();
      expect(cubit.state.failure, AppFailure.cancelled);
      files.work = (call) async {
        call.committing();
        cubit.cancel();
        expect(call.cancelled(), isFalse);
        return testClip;
      };
      await cubit.merge();
      expect(cubit.state.copy, testClip);
    });

    test('leaving releases the files after the work stops', () async {
      await cubit.pick();
      final gate = Completer<void>();
      files.work = (call) async {
        await gate.future;
        expect(call.cancelled(), isTrue);
        throw AppFailure.cancelled;
      };
      final run = cubit.merge();
      await cubit.close();
      expect(files.discarded, isEmpty);
      gate.complete();
      await run;
      expect(files.discarded, ['a.flac', 'b.mp3']);
    });

    test('files that arrive after leaving are released', () async {
      final gate = Completer<ConvertSelection>();
      files.next = () => gate.future;
      final pick = cubit.pick();
      await cubit.close();
      gate.complete((
        sources: [testSong('late')],
        failed: 0,
        failure: null,
        limited: false,
      ));
      await pick;
      expect(files.discarded, ['late']);
    });

    test('a history that cannot be read is reported', () async {
      files.history = () async => throw StateError('?');
      final other = MergeAudioCubit(files);
      addTearDown(other.close);
      await other.initialize();
      expect(other.state.notice?.failure, AudioFailure.history);
      expect(other.state.canAdd, isTrue);
    });
  });

  group('page', () {
    Future<void> openTool(WidgetTester tester, AppLocalizations s) async {
      await tapVisible(tester, find.text(s.categoryAudio));
      await tapVisible(tester, find.text(s.audioMerge).last);
    }

    for (final (language, appearance) in [
      (AppLanguage.en, Appearance.light),
      (AppLanguage.ar, Appearance.dark),
    ]) {
      for (final size in const [Size(320, 640), Size(1024, 768)]) {
        testWidgets('merges files in ${language.name} at $size', (
          tester,
        ) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          tester.platformDispatcher.textScaleFactorTestValue = 1.5;
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          final s = lookupAppLocalizations(Locale(language.name));
          const old = (name: 'toolix-0.mp3', path: '/documents/0', bytes: 9);
          final files = TestMerger()..history = (() async => [old]);
          files.next = () async => (
            sources: [testSong('a.flac')],
            failed: 1,
            failure: AudioFailure.surround,
            limited: false,
          );
          await launch(
            tester,
            initial: Preferences(language: language, appearance: appearance),
            merger: files,
          );
          await openTool(tester, s);
          expect(find.text(s.audioMergeHelp(audioMergeLimit)), findsOneWidget);
          final page = find.byType(Scrollable).last;
          await tester.scrollUntilVisible(
            find.text(old.name),
            100,
            scrollable: page,
          );
          await tester.scrollUntilVisible(
            find.text(s.audioPickMany),
            -100,
            scrollable: page,
          );
          await tapVisible(tester, find.text(s.audioPickMany));
          await tester.scrollUntilVisible(
            find.textContaining(s.audioMergeSurround),
            100,
            scrollable: find.byType(Scrollable).last,
          );
          expect(find.text(s.audioMergeNeedMore), findsOneWidget);

          files.next = () async => (
            sources: [testSong('b.mp3')],
            failed: 0,
            failure: null,
            limited: false,
          );
          await tapVisible(tester, find.text(s.audioAddMore));
          expect(find.text(s.audioMergeSize(s.fileSize(2880000))), findsOne);
          await tapVisible(tester, find.text(s.audioGapSeconds(.5)));
          await tapVisible(tester, find.text(s.audioQualitySmall));
          await tapVisible(tester, find.byType(AppSwitch));
          await tapVisible(tester, find.text(s.audioMergeAction));
          final job = files.calls.single.job;
          expect(job.gap, const Duration(milliseconds: 500));
          expect(job.quality, AudioQuality.small);
          expect(job.level, isTrue);
          expect(find.text(s.savedInApp), findsOneWidget);
          await tapVisible(tester, find.text(s.audioShare));
          expect(files.shared, [testClip]);
          await tapVisible(tester, find.text(s.audioMergeNew));
          expect(find.text(s.audioPickMany), findsOneWidget);
          expect(files.discarded, ['a.flac', 'b.mp3']);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('dragging a handle changes the order', (tester) async {
      final s = lookupAppLocalizations(const Locale('en'));
      final files = TestMerger();
      await launch(tester, merger: files);
      await openTool(tester, s);
      await tapVisible(tester, find.text(s.audioPickMany));
      expect(
        tester.getTopLeft(find.text('a.flac')).dy,
        lessThan(tester.getTopLeft(find.text('b.mp3')).dy),
      );
      final drag = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.drag_handle_rounded).first),
      );
      await tester.pump(const Duration(milliseconds: 100));
      for (var i = 0; i < 10; i++) {
        await drag.moveBy(const Offset(0, 15));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('a.flac')).dy,
        greaterThan(tester.getTopLeft(find.text('b.mp3')).dy),
      );
      await tapVisible(tester, find.byTooltip(s.audioRemove).first);
      expect(files.discarded, ['b.mp3']);
    });

    testWidgets('progress, cancelling and a bad file are shown', (
      tester,
    ) async {
      final s = lookupAppLocalizations(const Locale('en'));
      final files = TestMerger();
      final gate = Completer<AudioFile>();
      files.work = (call) {
        call.progress(.5);
        return gate.future;
      };
      await launch(tester, merger: files);
      await openTool(tester, s);
      await tapVisible(tester, find.text(s.audioPickMany));
      await tester.ensureVisible(find.text(s.audioMergeAction));
      await tester.pumpAndSettle();
      await tester.tap(find.text(s.audioMergeAction));
      await tester.pump();
      expect(find.text(s.audioMerging), findsOneWidget);
      expect(find.byIcon(Icons.drag_handle_rounded), findsNothing);
      await tester.ensureVisible(find.text(s.cancel));
      await tester.tap(find.text(s.cancel));
      await tester.pump();
      expect(find.text(s.cancellingPhoto), findsOneWidget);
      gate.completeError(AppFailure.cancelled);
      await tester.pumpAndSettle();
      expect(find.text(s.cancelledPhoto), findsOneWidget);

      files.work = (_) async => throw const MergeFileFailure('b.mp3');
      await tapVisible(tester, find.text(s.audioMergeAction));
      expect(find.text(s.audioMergeFileFailed('b.mp3')), findsOneWidget);
    });
  });
}
