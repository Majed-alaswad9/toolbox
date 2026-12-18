import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/videos/domain/video.dart';
import 'package:toolix/features/videos/presentation/video_cubit.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'widget_test.dart' show launch, tapVisible;

const source = (name: 'clip.mov', path: '/clip.mov', bytes: 10000);
const output = (name: 'copy.mp4', path: '/copy.mp4', bytes: 5000);

class _Videos implements VideoRepository {
  final done = Completer<void>();
  int discarded = 0;
  int runs = 0;
  bool shared = false;
  bool fromFiles = false;
  bool fail = false;
  VideoJob? selected;

  @override
  Future<VideoFile?> pick({bool fromFiles = false}) async {
    this.fromFiles = fromFiles;
    return source;
  }

  @override
  Future<void> discard(VideoFile source) async {
    discarded++;
  }

  @override
  Future<void> share(VideoFile copy, Rect origin) async {
    expect(copy, output);
    expect(origin.isEmpty, isFalse);
    shared = true;
  }

  @override
  Future<VideoConversion> conversion(String path) async => VideoConversion(
    input: VideoFormat.mov,
    size: (width: 1920, height: 1080),
    audio: true,
    formats: VideoFormat.values.take(4),
  );
  @override
  Future<VideoSize> inspect(String path) async => (width: 1920, height: 1080);

  @override
  Future<VideoFile> process(
    VideoFile source,
    VideoJob job, {
    required bool Function() cancelled,
    required void Function(double?) progress,
    required void Function() committing,
  }) async {
    selected = job;
    runs++;
    progress(.5);
    await done.future;
    if (cancelled()) throw AppFailure.cancelled;
    if (fail) throw VideoFailure.noReduction;
    committing();
    return output;
  }
}

void main() {
  test('conversion only offers alternative device formats', () {
    final job = VideoConversion(
      input: VideoFormat.mov,
      size: (width: 640, height: 360),
      audio: true,
      formats: [VideoFormat.mov, VideoFormat.mp4, VideoFormat.m4v],
    );
    expect(job.outputs, [VideoFormat.mp4, VideoFormat.m4v]);
    expect(job.output, VideoFormat.mp4);
    expect(() => job.choose(VideoFormat.mov), throwsA(VideoFailure.convert));
    expect(
      () => VideoConversion(
        input: VideoFormat.mp4,
        size: job.size,
        audio: false,
        formats: [VideoFormat.mp4],
      ),
      throwsA(VideoFailure.noFormats),
    );
  });

  for (final language in [AppLanguage.ar, AppLanguage.en]) {
    testWidgets('convert a video from Files and share in ${language.name}', (
      tester,
    ) async {
      final videos = _Videos();
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await launch(
        tester,
        videos: videos,
        initial: Preferences(
          language: language,
          appearance: language == AppLanguage.en
              ? Appearance.light
              : Appearance.dark,
        ),
      );
      final s = lookupAppLocalizations(Locale(language.name));
      await tapVisible(tester, find.text(s.categoryVideo));
      await tapVisible(tester, find.text(s.videoConvert));
      await tapVisible(tester, find.text(s.chooseImageFile));
      expect(videos.fromFiles, isTrue);
      expect(find.widgetWithText(ChoiceChip, 'MOV'), findsNothing);
      await tapVisible(tester, find.text('M4V'));
      await tapVisible(tester, find.text(s.convertAction));
      expect(find.text(s.videoConverting), findsOneWidget);
      expect((videos.selected as VideoConversion).output, VideoFormat.m4v);
      videos.done.complete();
      await tester.pumpAndSettle();
      expect(find.textContaining('M4V'), findsOneWidget);
      await tapVisible(tester, find.text(s.shareCopy));
      expect(videos.shared, isTrue);
    });
  }
  test(
    'standard video resolutions preserve orientation and round to even pixels',
    () {
      const landscape = (width: 1920, height: 1080);
      const portrait = (width: 1080, height: 1920);
      const widths = [640, 854, 1280, 1920];
      for (final r in VideoResolution.values) {
        expect(VideoResize(landscape, r).target, (
          width: widths[r.index],
          height: r.pixels,
        ));
        expect(VideoResize(portrait, r).target, (
          width: r.pixels,
          height: widths[r.index],
        ));
      }
      expect(VideoResize.initial(landscape).resolution, VideoResolution.p720);
      expect(VideoResize.initial((width: 640, height: 360)).enlarges, isTrue);
      expect(
        VideoResize((width: 720, height: 720), VideoResolution.p480).target,
        (width: 480, height: 480),
      );
      expect(VideoResize(landscape, VideoResolution.p1080).unchanged, isTrue);
    },
  );

  for (final language in [AppLanguage.ar, AppLanguage.en]) {
    testWidgets('video resolution selection and result in ${language.name}', (
      tester,
    ) async {
      final videos = _Videos();
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await launch(
        tester,
        videos: videos,
        initial: Preferences(
          language: language,
          appearance: language == AppLanguage.en
              ? Appearance.light
              : Appearance.dark,
        ),
      );
      final s = lookupAppLocalizations(Locale(language.name));
      await tapVisible(tester, find.text(s.categoryVideo));
      await tapVisible(tester, find.text(s.videoResize));
      await tapVisible(tester, find.text(s.videoPick));
      for (final label in ['360p', '480p', '720p', '1080p']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1080p'))
            .onSelected,
        isNull,
      );
      expect(find.text(s.resizeTo(s.dimensions(1280, 720))), findsOneWidget);
      await tapVisible(tester, find.text('480p'));
      expect(find.text(s.resizeTo(s.dimensions(854, 480))), findsOneWidget);
      await tapVisible(tester, find.text(s.resizeAction));
      expect(find.text(s.videoResizing), findsOneWidget);
      expect((videos.selected as VideoResize).target, (
        width: 854,
        height: 480,
      ));
      videos.done.complete();
      await tester.pumpAndSettle();
      expect(find.textContaining(s.dimensions(854, 480)), findsOneWidget);
      await tapVisible(tester, find.text(s.shareCopy));
      expect(videos.shared, isTrue);
    });
  }
  test('cancel and retry after no reduction keep the same input', () async {
    final videos = _Videos();
    final cubit = VideoCubit(videos);
    await cubit.pick();
    final running = cubit.process();
    await cubit.process();
    expect(videos.runs, 1);
    expect(cubit.state.progress, 50);
    cubit.cancel();
    videos.done.complete();
    await running;
    expect(cubit.state.failure, AppFailure.cancelled);
    videos.fail = true;
    await cubit.process();
    expect(cubit.state.failure, VideoFailure.noReduction);
    expect(cubit.state.copy, isNull);
    videos.fail = false;
    cubit.select(VideoQuality.small);
    await cubit.process();
    expect(cubit.state.copy, output);
    await cubit.close();
    expect(videos.discarded, 1);
  });

  test(
    'closing during compression defers input cleanup until export stops',
    () async {
      final videos = _Videos();
      final cubit = VideoCubit(videos);
      await cubit.pick();
      final running = cubit.process();
      await cubit.close();
      expect(videos.discarded, 0);
      videos.done.complete();
      await running;
      expect(videos.discarded, 1);
    },
  );

  for (final language in [AppLanguage.ar, AppLanguage.en]) {
    testWidgets(
      'video selection, progress, result and sharing in ${language.name}',
      (tester) async {
        final videos = _Videos();
        await launch(
          tester,
          videos: videos,
          initial: Preferences(
            language: language,
            appearance: language == AppLanguage.ar
                ? Appearance.dark
                : Appearance.light,
          ),
        );
        final s = lookupAppLocalizations(Locale(language.name));
        await tapVisible(tester, find.text(s.categoryVideo));
        await tapVisible(tester, find.text(s.videoCompression));
        await tapVisible(tester, find.text(s.videoPick));
        await tapVisible(tester, find.text(s.smaller));
        await tapVisible(tester, find.text(s.compressAction));
        expect(find.text(s.videoEncoding), findsOneWidget);
        expect(videos.selected, VideoQuality.small);
        videos.done.complete();
        await tester.pumpAndSettle();
        expect(find.text(s.savedInApp), findsOneWidget);
        await tapVisible(tester, find.text(s.shareCopy));
        expect(videos.shared, isTrue);
        await tapVisible(tester, find.byTooltip(s.remove));
        expect(videos.discarded, 1);
      },
    );
  }
}
