import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/core/design/controls.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/videos/domain/merge.dart';
import 'package:toolix/features/videos/domain/video.dart';
import 'package:toolix/features/videos/presentation/merge_cubit.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'widget_test.dart' show launch, tapVisible;

const output = (name: 'merged.mp4', path: '/merged.mp4', bytes: 9000);

VideoFile file(int index) =>
    (name: 'clip$index.mp4', path: '/clip$index.mp4', bytes: 1000 + index);

MergeClip clip(
  int index, {
  VideoSize size = (width: 1920, height: 1080),
  int seconds = 10,
  bool audio = true,
}) => MergeClip(file(index), size, Duration(seconds: seconds), audio: audio);

class _Videos implements VideoRepository {
  final done = Completer<void>();
  final discarded = <String>[];
  var picks = <VideoFile>[file(1), file(2)];
  int failed = 0;
  bool fromFiles = false;
  bool shared = false;
  bool fail = false;
  VideoMerge? merged;

  @override
  Future<({List<VideoFile> files, int failed})> pickMany({
    bool fromFiles = false,
  }) async {
    this.fromFiles = fromFiles;
    return (files: picks, failed: failed);
  }

  @override
  Future<MergeClip> clip(VideoFile file) async {
    if (file.name == 'broken.mp4') throw AppFailure.unsupported;
    final index = int.parse(RegExp(r'clip(\d+)').firstMatch(file.name)![1]!);
    return MergeClip(
      file,
      index == 2 ? (width: 720, height: 1280) : (width: 1920, height: 1080),
      Duration(seconds: 10 * index),
      audio: index != 2,
    );
  }

  @override
  Future<void> discard(VideoFile source) async => discarded.add(source.name);

  @override
  Future<VideoFile> merge(
    VideoMerge job, {
    required bool Function() cancelled,
    required void Function(double?) progress,
    required void Function() committing,
  }) async {
    merged = job;
    progress(.4);
    await done.future;
    if (cancelled()) throw AppFailure.cancelled;
    if (fail) throw VideoFailure.merge;
    committing();
    return output;
  }

  @override
  Future<void> share(VideoFile copy, Rect origin) async {
    expect(copy, output);
    shared = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  test('the first video sets an even frame with a capped short side', () {
    expect(VideoMerge([clip(1), clip(2)]).frame, (width: 1920, height: 1080));
    expect(
      VideoMerge([clip(1, size: (width: 2160, height: 3840)), clip(2)]).frame,
      (width: 1080, height: 1920),
    );
    expect(VideoMerge([clip(1, size: (width: 639, height: 359))]).frame, (
      width: 640,
      height: 360,
    ));
    final job = VideoMerge([
      clip(1, seconds: 4, audio: false),
      clip(2, seconds: 6),
    ]);
    expect(job.duration, const Duration(seconds: 10));
    expect(job.audio, isTrue);
    expect(job.ready, isTrue);
    expect(VideoMerge([clip(1)]).ready, isFalse);
    expect(VideoMerge([clip(1, audio: false)]).audio, isFalse);
  });

  test(
    'adding keeps order, skips unreadable files and stops at the limit',
    () async {
      final videos = _Videos()
        ..picks = [file(1), (name: 'broken.mp4', path: '/b', bytes: 1), file(3)]
        ..failed = 1;
      final cubit = VideoMergeCubit(videos);
      await cubit.add(fromFiles: true);
      expect(videos.fromFiles, isTrue);
      expect(cubit.state.clips.map((c) => c.file.name), [
        'clip1.mp4',
        'clip3.mp4',
      ]);
      expect(cubit.state.failed, 2);
      expect(videos.discarded, ['broken.mp4']);

      videos
        ..failed = 0
        ..picks = [for (var i = 4; i < 14; i++) file(i)];
      await cubit.add();
      expect(cubit.state.clips, hasLength(mergeLimit));
      expect(cubit.state.limited, isTrue);
      expect(videos.discarded, hasLength(3));
      expect(cubit.state.canAdd, isFalse);
      await cubit.add();
      expect(cubit.state.clips, hasLength(mergeLimit));

      cubit.move(0, 2);
      expect(cubit.state.clips.take(3).map((c) => c.file.name), [
        'clip3.mp4',
        'clip4.mp4',
        'clip1.mp4',
      ]);
      cubit.move(2, 0);
      expect(cubit.state.clips.first.file.name, 'clip1.mp4');

      await cubit.remove(cubit.state.clips.first);
      expect(videos.discarded.last, 'clip1.mp4');
      expect(cubit.state.clips, hasLength(mergeLimit - 1));
      await cubit.close();
      // Closing discards every remaining copy.
      expect(videos.discarded, hasLength(4 + mergeLimit - 1));
    },
  );

  test('merging locks the list and a failure keeps the videos', () async {
    final videos = _Videos()..fail = true;
    final cubit = VideoMergeCubit(videos);
    await cubit.add();
    final run = cubit.merge();
    await pumpEventQueue();
    expect(cubit.state.phase, MergePhase.merging);
    expect(cubit.state.progress, 40);
    cubit.move(0, 1);
    await cubit.remove(cubit.state.clips.first);
    expect(cubit.state.clips.first.file.name, 'clip1.mp4');
    expect(cubit.state.clips, hasLength(2));
    videos.done.complete();
    await run;
    expect(cubit.state.failure, VideoFailure.merge);
    expect(cubit.state.clips, hasLength(2));
    expect(videos.merged!.clips, cubit.state.clips);
    await cubit.close();
  });

  test('cancelling reports a cancellation and saves nothing', () async {
    final videos = _Videos();
    final cubit = VideoMergeCubit(videos);
    await cubit.add();
    final run = cubit.merge();
    await pumpEventQueue();
    cubit.cancel();
    expect(cubit.state.phase, MergePhase.cancelling);
    videos.done.complete();
    await run;
    expect(cubit.state.failure, AppFailure.cancelled);
    expect(cubit.state.copy, isNull);
    await cubit.close();
  });

  test(
    'closing while merging discards the copies once the merge stops',
    () async {
      final videos = _Videos();
      final cubit = VideoMergeCubit(videos);
      await cubit.add();
      final run = cubit.merge();
      await pumpEventQueue();
      await cubit.close();
      expect(videos.discarded, isEmpty);
      videos.done.complete();
      await run;
      expect(videos.discarded, ['clip1.mp4', 'clip2.mp4']);
    },
  );

  for (final language in [AppLanguage.ar, AppLanguage.en]) {
    testWidgets('merge two videos and share in ${language.name}', (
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
          appearance: language == AppLanguage.ar
              ? Appearance.dark
              : Appearance.light,
        ),
      );
      final s = lookupAppLocalizations(Locale(language.name));
      await tapVisible(tester, find.text(s.categoryVideo));
      await tapVisible(tester, find.text(s.videoMerge));
      expect(find.text(s.videoMergeHelp), findsOneWidget);
      await tapVisible(tester, find.text(s.videoPick));
      expect(find.text('clip1.mp4'), findsOneWidget);
      expect(find.text('clip2.mp4'), findsOneWidget);
      expect(find.text(s.mergeSummary(2, '0:30.0')), findsOneWidget);
      expect(find.text(s.mergeFrame(s.dimensions(1920, 1080))), findsOneWidget);
      expect(find.text(s.mergeSilent), findsOneWidget);

      // Drag the second video above the first by its handle.
      final handle = find.byIcon(Icons.drag_handle_rounded).last;
      await tester.timedDrag(
        handle,
        const Offset(0, -150),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      final first = tester.getTopLeft(find.text('clip2.mp4')).dy;
      expect(first, lessThan(tester.getTopLeft(find.text('clip1.mp4')).dy));
      expect(find.text(s.mergeFrame(s.dimensions(720, 1280))), findsOneWidget);

      await tapVisible(tester, find.byTooltip(s.removeVideo).first);
      expect(find.text('clip2.mp4'), findsNothing);
      expect(find.text(s.mergeNeedMore), findsOneWidget);
      videos.picks = [file(3)];
      await tapVisible(tester, find.text(s.mergeAdd));
      // The page title reads the same as the button.
      await tapVisible(tester, find.widgetWithText(AppButton, s.mergeAction));
      expect(find.text(s.merging), findsOneWidget);
      expect(videos.merged!.clips.map((c) => c.file.name), [
        'clip1.mp4',
        'clip3.mp4',
      ]);
      videos.done.complete();
      await tester.pumpAndSettle();
      expect(find.text(s.savedInApp), findsOneWidget);
      expect(find.text(output.name), findsOneWidget);
      await tapVisible(tester, find.text(s.shareCopy));
      expect(videos.shared, isTrue);
    });
  }
}
