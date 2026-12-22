import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/features/audio/domain/audio_convert.dart';
import 'package:toolix/features/audio/domain/audio_trim.dart';
import 'package:toolix/features/audio/presentation/convert_audio_cubit.dart';
import 'package:toolix/features/audio/presentation/sound_notice.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, openSettings, tapVisible;

const _origin = (x: 0.0, y: 0.0, width: 1.0, height: 1.0);

void main() {
  group('conversion', () {
    AudioConversion to(
      ClipFormat format, {
      AudioQuality quality = AudioQuality.balanced,
      bool keepAac = true,
    }) => AudioConversion(format: format, quality: quality, keepAac: keepAac);

    test('files that are in the format already are skipped', () {
      final mp3 = testSong('a', container: SoundContainer.mp3);
      final wav = testSong('a', container: SoundContainer.wav);
      final m4a = testSong('a', container: SoundContainer.m4a, aac: true);
      final lossless = testSong('a', container: SoundContainer.m4a);
      final raw = testSong('a', container: SoundContainer.adts, aac: true);
      for (final (source, formats) in [
        (mp3, [ClipFormat.mp3]),
        (wav, [ClipFormat.wav]),
        (m4a, [ClipFormat.m4a]),
        (lossless, <ClipFormat>[]),
        (raw, <ClipFormat>[]),
      ]) {
        expect([
          for (final format in ClipFormat.values)
            if (to(format).satisfiedBy(source)) format,
        ], formats);
      }
      // Turning the copy off makes a smaller M4A possible.
      expect(to(ClipFormat.m4a, keepAac: false).satisfiedBy(m4a), isFalse);
      expect(to(ClipFormat.m4a).copies(raw), isTrue);
      expect(to(ClipFormat.wav).copies(raw), isFalse);
    });

    test('bitrates fit the channels and the sample rate', () {
      int? kbps(
        ClipFormat format,
        AudioQuality quality, {
        int rate = 44100,
        int channels = 2,
      }) => to(
        format,
        quality: quality,
      ).kbps(testSong('a', sampleRate: rate, channels: channels));
      expect(
        [
          for (final quality in AudioQuality.values)
            kbps(ClipFormat.mp3, quality),
        ],
        [128, 192, 320],
      );
      expect(
        [
          for (final quality in AudioQuality.values)
            kbps(ClipFormat.m4a, quality),
        ],
        [96, 160, 256],
      );
      expect(kbps(ClipFormat.mp3, AudioQuality.high, channels: 1), 160);
      expect(kbps(ClipFormat.m4a, AudioQuality.small, channels: 1), 48);
      expect(kbps(ClipFormat.mp3, AudioQuality.high, rate: 22050), 160);
      expect(kbps(ClipFormat.mp3, AudioQuality.high, rate: 8000), 64);
      expect(kbps(ClipFormat.m4a, AudioQuality.high, rate: 8000), 64);
      expect(kbps(ClipFormat.wav, AudioQuality.high), isNull);
      expect(kbps(ClipFormat.m4a, AudioQuality.high, channels: 6), isNull);
    });

    test('sizes are estimated only when they can be', () {
      final minute = testSong('a');
      expect(to(ClipFormat.mp3).bytes(minute), 1440000);
      expect(to(ClipFormat.m4a).bytes(minute), 1200000);
      expect(to(ClipFormat.wav).bytes(minute), 44 + 60 * 44100 * 4);
      final aac = testSong('a', aac: true);
      expect(to(ClipFormat.m4a).bytes(aac), aac.file.bytes);
      expect(to(ClipFormat.m4a).bytes(testSong('a', channels: 6)), isNull);
    });

    test('sound that the format cannot hold is refused', () {
      final long = testSong('a', duration: const Duration(hours: 7));
      expect(to(ClipFormat.wav).problem(long), AudioFailure.tooLarge);
      expect(to(ClipFormat.mp3).problem(long), AudioFailure.tooLarge);
      expect(to(ClipFormat.m4a).problem(long), isNull);
      final surround = testSong('a', channels: 6);
      expect(to(ClipFormat.mp3).problem(surround), AudioFailure.channels);
      expect(to(ClipFormat.wav).problem(surround), isNull);
    });
  });

  group('cubit', () {
    late TestConverter files;
    late ConvertAudioCubit cubit;
    setUp(() async {
      files = TestConverter();
      cubit = ConvertAudioCubit(files);
      await cubit.initialize();
    });
    tearDown(() => cubit.close());

    void offer(
      List<ConvertSource> sources, {
      int failed = 0,
      Exception? failure,
      bool limited = false,
    }) => files.next = () async =>
        (sources: sources, failed: failed, failure: failure, limited: limited);

    test('files add up to the limit and leave one by one', () async {
      expect(cubit.state.canRun, isFalse);
      await cubit.pick();
      offer(
        [for (var i = 0; i < 18; i++) testSong('$i')],
        failed: 1,
        failure: AudioFailure.noSound,
        limited: true,
      );
      await cubit.pick();
      expect(files.picks.last.limit, 18);
      expect(files.picks.last.kept, {'/picked/a.flac', '/picked/b.flac'});
      expect(cubit.state.items, hasLength(20));
      expect(
        cubit.state.notice,
        const SoundNotice(
          failure: AudioFailure.noSound,
          failed: 1,
          limited: true,
        ),
      );
      await cubit.pick();
      expect(files.picks, hasLength(2));
      cubit.remove(cubit.state.items.first);
      expect(files.discarded, ['a.flac']);
      expect((cubit.state.items.length, cubit.state.notice), (19, null));
      cubit.clear();
      expect(files.discarded, hasLength(20));
      expect(cubit.state.items, isEmpty);
    });

    test('a failed or empty pick keeps the list', () async {
      await cubit.pick();
      files.next = () async => throw AppFailure.unreadable;
      await cubit.pick();
      expect(cubit.state.items, hasLength(2));
      expect(cubit.state.notice?.failure, AppFailure.unreadable);
      offer([]);
      await cubit.pick();
      expect((cubit.state.items.length, cubit.state.notice), (2, null));
    });

    test('each file gets its own result', () async {
      offer([
        testSong('same', container: SoundContainer.mp3),
        testSong('good'),
        testSong('bad'),
        testSong('surround', channels: 6),
        testSong('last'),
      ]);
      await cubit.pick();
      final work = files.work;
      files.work = (call) => call.source.file.name == 'bad'
          ? throw AudioFailure.convert
          : work(call);
      await cubit.run();
      final items = cubit.state.items;
      expect(cubit.state.phase, ConvertPhase.done);
      expect(
        [for (final call in files.calls) call.source.file.name],
        ['good', 'bad', 'last'],
      );
      expect(items[0].skipped, isTrue);
      expect(items[1].copy?.name, 'toolix-good.mp3');
      expect(items[2].failure, AudioFailure.convert);
      expect(items[3].failure, AudioFailure.channels);
      expect(cubit.state.copies, hasLength(2));
      expect(cubit.state.overall, 1);
      expect(cubit.state.recent.first.name, 'toolix-last.mp3');
      expect(await cubit.share(cubit.state.copies, _origin), isTrue);
      expect(files.shared.single, hasLength(2));
      cubit.clear();
      expect(files.discarded, hasLength(5));
      expect(cubit.state.recent, hasLength(2));
    });

    test('nothing runs when there is nothing to do', () async {
      offer([testSong('a', container: SoundContainer.mp3)]);
      await cubit.pick();
      expect(cubit.state.canRun, isFalse);
      await cubit.run();
      expect(files.calls, isEmpty);
      cubit.select(const AudioConversion(format: ClipFormat.wav));
      expect(cubit.state.canRun, isTrue);
    });

    test('cancelling keeps finished copies and stops the rest', () async {
      offer([testSong('a'), testSong('b'), testSong('c')]);
      await cubit.pick();
      final work = files.work;
      files.work = (call) async {
        if (call.source.file.name == 'a') return work(call);
        call.progress(.5);
        expect(cubit.state.overall, closeTo(.5, .001));
        cubit.cancel();
        expect(call.cancelled(), isTrue);
        throw AppFailure.cancelled;
      };
      await cubit.run();
      expect(files.calls, hasLength(2));
      expect(cubit.state.failure, AppFailure.cancelled);
      expect(
        [for (final item in cubit.state.items) item.finished],
        [true, false, false],
      );
    });

    test('full storage ends the run', () async {
      await cubit.pick();
      files.work = (_) async => throw AppFailure.storageFull;
      await cubit.run();
      expect(files.calls, hasLength(1));
      expect(cubit.state.failure, AppFailure.storageFull);
    });

    test('leaving mid-conversion releases the files afterwards', () async {
      await cubit.pick();
      final gate = Completer<void>();
      files.work = (call) async {
        await gate.future;
        expect(call.cancelled(), isTrue);
        throw AppFailure.cancelled;
      };
      final run = cubit.run();
      await cubit.close();
      expect(files.discarded, isEmpty);
      gate.complete();
      await run;
      expect(files.discarded, ['a.flac', 'b.flac']);
      expect(files.calls, hasLength(1));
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
  });

  group('page', () {
    Future<void> openTool(WidgetTester tester, AppLocalizations s) async {
      await tapVisible(tester, find.text(s.categoryAudio));
      await tapVisible(tester, find.text(s.audioConvert).last);
    }

    for (final (language, appearance) in [
      (AppLanguage.en, Appearance.light),
      (AppLanguage.ar, Appearance.dark),
    ]) {
      for (final size in const [Size(320, 640), Size(1024, 768)]) {
        testWidgets('converts files in ${language.name} at $size', (
          tester,
        ) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          tester.platformDispatcher.textScaleFactorTestValue = 1.5;
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          final s = lookupAppLocalizations(Locale(language.name));
          final files = TestConverter()..history = (() async => [testClip]);
          files.next = () async => (
            sources: [
              testSong('a.flac'),
              testSong('b.m4a', container: SoundContainer.m4a, aac: true),
              testSong('c.mp3', container: SoundContainer.mp3),
            ],
            failed: 1,
            failure: AudioFailure.noSound,
            limited: false,
          );
          await launch(
            tester,
            initial: Preferences(language: language, appearance: appearance),
            converter: files,
          );
          await openTool(tester, s);
          expect(find.text(s.audioConvertHelp(convertLimit)), findsOneWidget);
          expect(find.text(testClip.name), findsOneWidget);
          await tapVisible(tester, find.text(s.audioPickMany));
          expect(find.textContaining(s.audioNoSound), findsOneWidget);
          expect(find.text(s.audioCount(3, convertLimit)), findsOneWidget);
          expect(find.textContaining(s.fileSize(1440000)), findsNWidgets(2));
          expect(find.byType(AppSwitch), findsNothing);
          await tapVisible(tester, find.text(s.audioQualityHigh));
          expect(find.text(s.audioQualityInfo(320)), findsOneWidget);

          await tapVisible(tester, find.text('M4A'));
          expect(find.byType(AppSwitch), findsOneWidget);
          expect(find.text(s.alreadyFormat('\u2066M4A\u2069')), findsOneWidget);
          await tapVisible(tester, find.byType(AppSwitch));
          expect(find.text(s.alreadyFormat('\u2066M4A\u2069')), findsNothing);
          await tapVisible(tester, find.text('WAV'));
          expect(find.text(s.audioQuality), findsNothing);

          await tapVisible(tester, find.text('MP3'));
          await tapVisible(tester, find.text(s.audioConvertAction));
          expect(files.calls, hasLength(2));
          expect(files.calls.first.conversion.quality, AudioQuality.high);
          expect(find.text(s.batchSaved(2, 3)), findsOneWidget);
          await tapVisible(tester, find.text(s.shareAll));
          expect(files.shared.single, hasLength(2));
          await tapVisible(tester, find.byTooltip(s.audioShare).first);
          expect(files.shared.last, hasLength(1));
          await tapVisible(tester, find.text(s.audioConvertNew));
          expect(find.text(s.audioPickMany), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('surround sound is explained', (tester) async {
      final s = lookupAppLocalizations(const Locale('en'));
      final files = TestConverter();
      files.next = () async => (
        sources: [testSong('six.wav', channels: 6)],
        failed: 0,
        failure: null,
        limited: false,
      );
      await launch(tester, converter: files);
      await openTool(tester, s);
      await tapVisible(tester, find.text(s.audioPickMany));
      expect(find.text(s.audioConvertChannels), findsOneWidget);
      await tapVisible(tester, find.text(s.audioConvertAction));
      expect(files.calls, isEmpty);
      await tapVisible(tester, find.text('M4A'));
      expect(find.text(s.audioConvertSurround), findsOneWidget);
    });

    testWidgets('progress and cancelling are shown', (tester) async {
      final s = lookupAppLocalizations(const Locale('en'));
      final files = TestConverter();
      final gate = Completer<AudioFile>();
      await launch(tester, converter: files);
      await openTool(tester, s);
      await tapVisible(tester, find.text(s.audioPickMany));
      files.work = (call) {
        call.progress(.5);
        return gate.future;
      };
      await tester.ensureVisible(find.text(s.audioConvertAction));
      await tester.pumpAndSettle();
      await tester.tap(find.text(s.audioConvertAction));
      await tester.pump();
      expect(find.text(s.audioConverting(1, 2)), findsOneWidget);
      expect(find.text(s.audioConvertingThis), findsOneWidget);
      expect(find.text(s.batchWaiting), findsOneWidget);
      await tester.ensureVisible(find.text(s.cancel));
      await tester.tap(find.text(s.cancel));
      await tester.pump();
      expect(find.text(s.cancellingPhoto), findsOneWidget);
      gate.completeError(AppFailure.cancelled);
      await tester.pumpAndSettle();
      expect(find.text(s.cancelledPhoto), findsOneWidget);
      expect(find.text(s.audioNotConverted), findsNWidgets(2));
    });

    testWidgets('settings opens the licenses', (tester) async {
      final s = lookupAppLocalizations(const Locale('en'));
      await launch(tester);
      await openSettings(tester);
      await tester.tap(find.text(s.licenses));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(LicensePage), findsOneWidget);
    });
  });
}
