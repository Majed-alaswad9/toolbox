import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/downloads/domain/download.dart';
import 'package:toolix/features/downloads/presentation/download_screen.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/settings/presentation/settings_cubit.dart';
import 'package:toolix/features/videos/domain/video.dart' show VideoFormat;
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

final _file = RemoteFile(
  url: Uri.parse('https://files.example/archive.zip'),
  name: 'archive.zip',
  bytes: 40000000,
  resumable: true,
);
final _videos = [
  for (final name in ['one.mp4', 'two.webm'])
    RemoteFile(
      url: Uri.parse('https://media.example/$name'),
      name: name,
      format: name.endsWith('mp4') ? VideoFormat.mp4 : VideoFormat.webm,
    ),
];

/// An indeterminate bar never settles.
Future<void> tapNow(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      final look = '${language.name} / ${appearance.name}';
      final initial = Preferences(language: language, appearance: appearance);
      final s = lookupAppLocalizations(Locale(language.name));

      testWidgets('file downloader in $look', (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final inspector = TestInspector([_file]);
        final downloads = TestDownloads();
        await launch(
          tester,
          inspector: inspector,
          downloads: downloads,
          initial: initial,
        );
        await tapVisible(tester, find.text(s.categoryDownloads));
        await tapVisible(tester, find.text(s.toolFileDownloader));
        expect(find.byType(DownloadScreen), findsOneWidget);
        await tapVisible(tester, find.text(s.dlCheckFile));
        expect(find.text(s.dlEmptyLink), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'youtu.be/1');
        await tapVisible(tester, find.text(s.dlCheckFile));
        expect(find.text(s.dlRestricted), findsOneWidget);
        expect(inspector.asked, isEmpty);

        await tester.enterText(find.byType(TextField), 'files.example/a');
        await tapVisible(tester, find.text(s.dlCheckFile));
        expect(
          inspector.asked.single.url.toString(),
          'https://files.example/a',
        );
        expect(find.text('archive.zip'), findsOneWidget);
        expect(find.textContaining(s.fileSize(40000000)), findsOneWidget);

        await tapNow(tester, find.text(s.dlDownload));
        expect(downloads.calls, ['start archive.zip']);
        expect(downloads.notices, s.downloadNotices);
        expect(downloads.localizedFirst, isTrue);
        expect(find.text(s.dlDownload), findsNothing);
        expect(find.text(s.dlWaiting), findsOneWidget);

        final download = downloads.active.single;
        downloads.set([
          download.update(
            status: DownloadStatus.running,
            progress: .25,
            speed: 2000000,
            remaining: const Duration(seconds: 15),
          ),
        ]);
        await tester.pumpAndSettle();
        expect(find.textContaining(s.dlLeft('0:15')), findsOneWidget);
        await tapVisible(tester, find.text(s.dlPause));
        downloads.set([
          download.update(status: DownloadStatus.paused, progress: .25),
        ]);
        await tester.pumpAndSettle();
        await tapVisible(tester, find.text(s.dlResume));
        downloads.set([
          download.update(
            status: DownloadStatus.failed,
            failure: DownloadFailure.offline,
          ),
        ]);
        await tester.pumpAndSettle();
        expect(find.text(s.dlOffline), findsOneWidget);
        await tapVisible(tester, find.text(s.retry));
        expect(downloads.calls.skip(1), [
          'pause archive.zip',
          'resume archive.zip',
          'resume archive.zip',
        ]);

        downloads.finish(download, (
          name: 'archive.zip',
          path: '/saved/archive.zip',
          bytes: 40000000,
        ));
        await tester.pumpAndSettle();
        expect(find.text(s.dlActive), findsNothing);
        expect(find.text(s.dlRecent), findsOneWidget);
        await tapVisible(tester, find.text(s.dlShare));
        await tapVisible(tester, find.text(s.dlSaveToDevice));
        expect(downloads.calls.skip(4), [
          'share archive.zip',
          'place archive.zip',
        ]);
        expect(find.text(s.dlSavedToDevice), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('video downloader in $look', (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final downloads = TestDownloads();
        await launch(
          tester,
          inspector: TestInspector(_videos),
          downloads: downloads,
          initial: initial,
        );
        await tapVisible(tester, find.text(s.categoryDownloads));
        await tapVisible(tester, find.text(s.toolVideoDownloader));
        await tester.enterText(find.byType(TextField), 'media.example');
        await tapVisible(tester, find.text(s.dlCheckVideo));
        expect(find.text(s.dlFound(2)), findsOneWidget);
        expect(find.textContaining(s.dlUnknownSize), findsNWidgets(2));
        expect(find.text(s.dlNoResume), findsNWidgets(2));

        // Nothing starts before the user confirms the permission.
        await tapVisible(tester, find.text(s.dlDownload).first);
        expect(downloads.calls, isEmpty);
        await tapVisible(tester, find.text(s.dlPermission));
        await tapNow(tester, find.text(s.dlDownload).first);
        expect(downloads.calls, ['start one.mp4']);
        expect(find.text(s.dlFound(1)), findsOneWidget);
        // Pausing would lose what was downloaded.
        expect(find.text(s.dlPause), findsNothing);
        await tapNow(tester, find.text(s.cancel));
        expect(downloads.calls.last, 'cancel one.mp4');
        expect(find.text(s.dlActive), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('failures are explained and checking can be stopped', (
    tester,
  ) async {
    final s = lookupAppLocalizations(const Locale('en'));
    final inspector = TestInspector([_file]);
    await launch(tester, inspector: inspector);
    await tapVisible(tester, find.text(s.categoryDownloads));
    await tapVisible(tester, find.text(s.toolFileDownloader));
    await tester.enterText(find.byType(TextField), 'files.example/a');
    for (final failure in DownloadFailure.values) {
      inspector.error = failure;
      await tapVisible(tester, find.text(s.dlCheckFile));
      expect(find.text(s.downloadFailure(failure)), findsOneWidget);
    }
    inspector.error = null;
    final gate = inspector.gate = Completer<void>();
    await tapNow(tester, find.text(s.dlCheckFile));
    expect(find.text(s.dlCheckingFile), findsOneWidget);
    await tapNow(tester, find.text(s.cancel));
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text(s.dlCheckFile), findsOneWidget);
    expect(find.text('archive.zip'), findsNothing);
  });

  testWidgets('paste fills the field only when tapped', (tester) async {
    final s = lookupAppLocalizations(const Locale('en'));
    String? clip;
    var reads = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method != 'Clipboard.getData') return null;
        reads++;
        return clip == null ? null : {'text': clip};
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await launch(tester);
    await tapVisible(tester, find.text(s.categoryDownloads));
    await tapVisible(tester, find.text(s.toolFileDownloader));
    expect(reads, 0);
    await tapVisible(tester, find.byTooltip(s.dlPaste));
    expect(find.text(s.dlPasteEmpty), findsOneWidget);
    clip = ' https://a.example/x ';
    await tapVisible(tester, find.byTooltip(s.dlPaste));
    expect(find.text('https://a.example/x'), findsOneWidget);
  });

  testWidgets('saving to the device tells failure from cancelling', (
    tester,
  ) async {
    final s = lookupAppLocalizations(const Locale('en'));
    final downloads = TestDownloads(
      saved: {
        DownloadKind.file: [(name: 'a.zip', path: '/a.zip', bytes: 5)],
      },
    );
    await launch(tester, downloads: downloads);
    await tapVisible(tester, find.text(s.categoryDownloads));
    await tapVisible(tester, find.text(s.toolFileDownloader));
    downloads.placed = false;
    await tapVisible(tester, find.text(s.dlSaveToDevice));
    expect(find.byType(SnackBar), findsNothing);
    downloads.placed = null;
    await tapVisible(tester, find.text(s.dlSaveToDevice));
    expect(find.text(s.dlSaveFailed), findsOneWidget);
  });

  testWidgets('notifications follow the app language', (tester) async {
    final downloads = TestDownloads();
    await launch(tester, downloads: downloads);
    final en = lookupAppLocalizations(const Locale('en'));
    final ar = lookupAppLocalizations(const Locale('ar'));
    expect(downloads.notices, en.downloadNotices);
    unawaited(
      tester
          .element(find.byType(Navigator).first)
          .read<SettingsCubit>()
          .setLanguage(AppLanguage.ar),
    );
    await tester.pumpAndSettle();
    expect(downloads.notices, ar.downloadNotices);
  });

  testWidgets('a tapped notification opens its tool once', (tester) async {
    final s = lookupAppLocalizations(const Locale('en'));
    final downloads = TestDownloads();
    await launch(tester, downloads: downloads);
    for (var i = 0; i < 2; i++) {
      downloads.taps.add(DownloadKind.video);
      await tester.pumpAndSettle();
      expect(find.text(s.videoDownloader), findsOneWidget);
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(DownloadScreen), findsNothing);
  });
}
