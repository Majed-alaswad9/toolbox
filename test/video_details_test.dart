import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/videos/domain/details.dart';
import 'package:toolix/features/videos/domain/video.dart';
import 'package:toolix/features/videos/presentation/details_cubit.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'widget_test.dart' show launch, tapVisible;

const clip = (name: 'trip.mov', path: '/trip.mov', bytes: 25000000);

const hdr = VideoDetails(
  file: clip,
  container: VideoFormat.mov,
  size: (width: 2160, height: 3840),
  duration: Duration(seconds: 20),
  codec: 'hvc1',
  frameRate: 29.97003,
  hdr: true,
  sound: (codec: 'aac ', sampleRate: 48000, channels: 2),
);

class _Videos implements VideoRepository {
  VideoFile? picked = clip;
  Object? failure;
  VideoDetails result = hdr;
  final discarded = <VideoFile>[];
  bool fromFiles = false;

  @override
  Future<VideoFile?> pick({bool fromFiles = false}) async {
    this.fromFiles = fromFiles;
    return picked;
  }

  @override
  Future<VideoDetails> details(VideoFile file) async {
    if (failure case final error?) throw error;
    return result;
  }

  @override
  Future<void> discard(VideoFile source) async => discarded.add(source);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  test('codec names come from Android MIME types and iOS codes', () {
    expect(VideoCodec.read('video/avc'), VideoCodec.h264);
    expect(VideoCodec.read('avc1'), VideoCodec.h264);
    expect(VideoCodec.read('video/hevc'), VideoCodec.hevc);
    expect(VideoCodec.read('hvc1'), VideoCodec.hevc);
    expect(VideoCodec.read('video/x-vnd.on2.vp9'), VideoCodec.vp9);
    expect(VideoCodec.read('apcn'), VideoCodec.proRes);
    expect(VideoCodec.read('video/unknown'), isNull);
    expect(AudioCodec.read('audio/mp4a-latm'), AudioCodec.aac);
    expect(AudioCodec.read('aac '), AudioCodec.aac);
    expect(AudioCodec.read('audio/opus'), AudioCodec.opus);
    expect(AudioCodec.read('lpcm'), AudioCodec.pcm);
    const other = VideoDetails(
      file: (name: 'a', path: '/a', bytes: 1000),
      size: (width: 320, height: 240),
      duration: Duration(seconds: 4),
      codec: 'video/x-odd',
      sound: (codec: 'audio/x-odd', sampleRate: 8000, channels: 1),
    );
    // Unknown codecs are shown as the device reports them.
    expect(other.codecName, 'video/x-odd');
    expect(other.soundName, 'audio/x-odd');
    expect(other.resolutionName, isNull);
    expect(other.bitrate, 2000);
    expect(hdr.codecName, 'H.265 (HEVC)');
    expect(hdr.soundName, 'AAC');
    expect(hdr.resolutionName, '4K');
    expect(hdr.bitrate, 10000000);
  });

  test('the picked copy is deleted after reading, also on failure', () async {
    final videos = _Videos();
    final cubit = VideoDetailsCubit(videos);
    await cubit.pick(fromFiles: true);
    expect(videos.fromFiles, isTrue);
    expect(cubit.state, const DetailsState(details: hdr));
    expect(videos.discarded, [clip]);

    // Cancelling the picker keeps the shown details.
    videos.picked = null;
    await cubit.pick();
    expect(cubit.state.details, hdr);

    videos
      ..picked = clip
      ..failure = AppFailure.unsupported;
    await cubit.pick();
    expect(cubit.state.failure, AppFailure.unsupported);
    expect(cubit.state.details, isNull);
    expect(videos.discarded, [clip, clip]);
    await cubit.close();
  });

  for (final language in [AppLanguage.ar, AppLanguage.en]) {
    testWidgets('show video details in ${language.name}', (tester) async {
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
      await tapVisible(tester, find.text(s.videoDetails));
      expect(find.text(s.videoDetailsHelp), findsOneWidget);
      await tapVisible(tester, find.text(s.videoPick));
      expect(find.text('trip.mov'), findsOneWidget);
      expect(find.text('0:20.0'), findsOneWidget);
      expect(find.text('${s.dimensions(2160, 3840)} · 4K'), findsOneWidget);
      expect(find.text(s.detailsFps(29.97)), findsOneWidget);
      expect(find.text('H.265 (HEVC) · HDR'), findsOneWidget);
      expect(find.text(s.detailsMbps(10)), findsOneWidget);
      expect(find.text('AAC'), findsOneWidget);
      expect(find.text(s.detailsKhz(48)), findsOneWidget);
      expect(find.text(s.detailsChannelCount(2)), findsOneWidget);
      expect(find.byType(SelectionArea), findsOneWidget);

      videos.result = const VideoDetails(
        file: (name: 'quiet.mp4', path: '/q', bytes: 800000),
        container: VideoFormat.mp4,
        size: (width: 640, height: 360),
        duration: Duration(seconds: 8),
        codec: 'video/avc',
      );
      await tapVisible(tester, find.text(s.detailsAnother));
      expect(find.text('quiet.mp4'), findsOneWidget);
      expect(find.text(s.detailsNoSound), findsOneWidget);
      expect(find.text(s.detailsNotReported), findsOneWidget);
      expect(find.text(s.detailsKbps(800)), findsOneWidget);
      expect(videos.discarded, hasLength(2));
    });
  }
}
