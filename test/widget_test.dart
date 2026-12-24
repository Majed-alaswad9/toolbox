import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:toolix/app/toolix.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/core/services/file_selection.dart';
import 'package:toolix/features/audio/presentation/convert_audio_cubit.dart';
import 'package:toolix/features/audio/presentation/merge_audio_cubit.dart';
import 'package:toolix/features/audio/presentation/trim_cubit.dart';
import 'package:toolix/features/files/presentation/files_cubit.dart';
import 'package:toolix/features/image_compression/presentation/compression_cubit.dart';
import 'package:toolix/features/downloads/presentation/download_cubit.dart';
import 'package:toolix/features/home/presentation/home_screen.dart';
import 'package:toolix/features/image_convert/presentation/convert_cubit.dart';
import 'package:toolix/features/image_crop/presentation/crop_cubit.dart';
import 'package:toolix/features/image_rotate/presentation/rotate_cubit.dart';
import 'package:toolix/features/image_watermark/presentation/watermark_cubit.dart';
import 'package:toolix/features/image_background/presentation/background_cubit.dart';
import 'package:toolix/features/image_metadata/presentation/metadata_cubit.dart';
import 'package:toolix/features/image_resize/presentation/resize_cubit.dart';
import 'package:toolix/features/network/presentation/dns_cubit.dart';
import 'package:toolix/features/network/presentation/monitor_cubit.dart';
import 'package:toolix/features/network/presentation/network_info_cubit.dart';
import 'package:toolix/features/network/presentation/speed_cubit.dart';
import 'package:toolix/features/pdf/presentation/images_to_pdf_cubit.dart';
import 'package:toolix/features/pdf/presentation/compress_pdf_cubit.dart';
import 'package:toolix/features/pdf/presentation/extract_pdf_cubit.dart';
import 'package:toolix/features/pdf/presentation/protect_pdf_cubit.dart';
import 'package:toolix/features/pdf/presentation/reorder_pdf_cubit.dart';
import 'package:toolix/features/pdf/presentation/unlock_pdf_cubit.dart';
import 'package:toolix/features/pdf/presentation/merge_pdf_cubit.dart';
import 'package:toolix/features/pdf/presentation/pdf_to_images_cubit.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/device/presentation/detail_cubit.dart';
import 'package:toolix/features/device/presentation/live_cubit.dart';
import 'package:toolix/features/settings/presentation/settings_cubit.dart';
import 'package:toolix/features/settings/presentation/settings_screen.dart';
import 'package:toolix/features/showcase/presentation/gallery_screen.dart';

import 'package:toolix/features/text/presentation/counter_cubit.dart';
import 'package:toolix/features/text/presentation/image_text_cubit.dart';
import 'package:toolix/features/text/presentation/lines_cubit.dart';
import 'package:toolix/features/text/presentation/sort_cubit.dart';
import 'package:toolix/features/text/presentation/speech_cubit.dart';
import 'package:toolix/features/text/presentation/transcript_cubit.dart';
import 'package:toolix/features/utilities/presentation/password_cubit.dart';
import 'package:toolix/features/utilities/presentation/color_cubit.dart';
import 'package:toolix/features/utilities/presentation/dates_cubit.dart';
import 'package:toolix/features/utilities/presentation/age_cubit.dart';
import 'package:toolix/features/utilities/presentation/base64_cubit.dart';
import 'package:toolix/features/utilities/presentation/json_cubit.dart';
import 'package:toolix/features/utilities/presentation/url_cubit.dart';
import 'package:toolix/features/utilities/presentation/uuid_cubit.dart';
import 'package:toolix/features/videos/presentation/details_cubit.dart';
import 'package:toolix/features/videos/presentation/merge_cubit.dart';
import 'package:toolix/features/videos/presentation/video_cubit.dart';
import 'package:toolix/features/videos/domain/video.dart';
import 'package:toolix/features/workflows/presentation/workflow_editor_cubit.dart';
import 'package:toolix/features/workflows/presentation/workflow_run_cubit.dart';
import 'package:toolix/features/workflows/presentation/workflows_cubit.dart';

import 'fakes.dart';

Future<SettingsCubit> launch(
  WidgetTester tester, {
  Preferences initial = const Preferences(),
  TestFiles? files,
  TestPhotos? photos,
  VideoRepository? videos,
  TestSpeedTester? speed,
  MemorySpeedHistory? speedHistory,
  TestNetwork? network,
  TestDns? dns,
  MemoryDnsHistory? dnsHistory,
  TestProbe? probe,
  MemoryMonitorHistory? monitorHistory,
  TestPdfs? pdfs,
  TestPdfPages? pdfPages,
  TestPdfMerge? pdfMerge,
  TestPdfCompress? pdfCompress,
  TestPdfReorder? pdfReorder,
  TestPdfExtract? pdfExtract,
  TestPdfProtect? pdfProtect,
  TestPdfUnlock? pdfUnlock,
  TestAudio? audio,
  TestConverter? converter,
  TestMerger? merger,
  TestInspector? inspector,
  TestDownloads? downloads,
  TestImageTexts? texts,
  TestSpeeches? speeches,
  TestTranscripts? transcripts,
  TestRecorder? recorder,
  TestSavedFiles? saved,
  TestDevice? device,
  TestDetails? facts,
  TestMotion? motion,
  TestClipboard? clipboard,
  MemoryWorkflows? workflows,
  TestRunner? runner,
  bool receiveJson = false,
}) async {
  final flows = workflows ?? MemoryWorkflows();
  final cubit = SettingsCubit(MemoryPreferences(initial));
  await cubit.restore();
  await tester.pumpWidget(
    ToolixApp(
      settings: cubit,
      galleryFiles: files,
      downloads: downloads,
      receiveJson: receiveJson,
      tools: (
        video: () => VideoCubit(videos!),
        merge: () => VideoMergeCubit(videos!),
        details: () => VideoDetailsCubit(videos!),
        audioTrim: () => TrimCubit(audio ?? TestAudio()),
        audioConvert: () => ConvertAudioCubit(converter ?? TestConverter()),
        audioMerge: () => MergeAudioCubit(merger ?? TestMerger()),
        compression: () => CompressionCubit(photos ?? TestPhotos()),
        convert: () => ConvertCubit(photos ?? TestPhotos()),
        crop: () => CropCubit(photos ?? TestPhotos()),
        rotate: () => RotateCubit(photos ?? TestPhotos()),
        watermark: () => WatermarkCubit(photos ?? TestPhotos()),
        background: () => BackgroundCubit(photos ?? TestPhotos()),
        resize: () => ResizeCubit(photos ?? TestPhotos()),
        metadata: () => MetadataCubit(photos ?? TestPhotos()),
        compressionBatch: () => CompressionBatchCubit(photos ?? TestPhotos()),
        resizeBatch: () => ResizeBatchCubit(photos ?? TestPhotos()),
        convertBatch: () => ConvertBatchCubit(photos ?? TestPhotos()),
        workflows: () => WorkflowsCubit(flows),
        workflowEditor: (workflow) => WorkflowEditorCubit(flows, workflow),
        workflowRun: (workflow) => WorkflowRunCubit(
          photos ?? TestPhotos(),
          runner ?? TestRunner(),
          workflow,
        ),
        speed: () => SpeedTestCubit(
          speed ?? TestSpeedTester(),
          speedHistory ?? MemorySpeedHistory(),
        ),
        network: () => NetworkInfoCubit(network ?? TestNetwork()),
        dns: () => DnsCubit(dns ?? TestDns(), dnsHistory ?? MemoryDnsHistory()),
        monitor: () => MonitorCubit(
          probe ?? TestProbe(),
          network ?? TestNetwork(),
          monitorHistory ?? MemoryMonitorHistory(),
        ),
        pdf: () => ImagesToPdfCubit(photos ?? TestPhotos(), pdfs ?? TestPdfs()),
        pdfPages: () => PdfToImagesCubit(
          pdfPages ?? TestPdfPages(),
          photos ?? TestPhotos(),
        ),
        pdfMerge: () => MergePdfCubit(pdfMerge ?? TestPdfMerge()),
        pdfCompress: () => CompressPdfCubit(pdfCompress ?? TestPdfCompress()),
        pdfReorder: () => ReorderPdfCubit(pdfReorder ?? TestPdfReorder()),
        pdfExtract: () => ExtractPdfCubit(pdfExtract ?? TestPdfExtract()),
        pdfProtect: () => ProtectPdfCubit(pdfProtect ?? TestPdfProtect()),
        pdfUnlock: () => UnlockPdfCubit(pdfUnlock ?? TestPdfUnlock()),
        imageText: () =>
            ImageTextCubit(photos ?? TestPhotos(), texts ?? TestImageTexts()),
        speech: () =>
            SpeechCubit(speeches ?? TestSpeeches(), audio ?? TestAudio()),
        counter: CounterCubit.new,
        lines: LinesCubit.new,
        sort: SortCubit.new,
        transcript: () => TranscriptCubit(
          transcripts ?? TestTranscripts(),
          recorder ?? TestRecorder(),
        ),
        download: (kind) => DownloadCubit(
          inspector ?? TestInspector(),
          downloads ?? TestDownloads(),
          kind,
        ),
        password: () =>
            PasswordCubit(device ?? TestDevice(), clipboard ?? TestClipboard()),
        color: ColorCubit.new,
        dates: () => DatesCubit(device ?? TestDevice()),
        age: () => AgeCubit(device ?? TestDevice()),
        base64: Base64Cubit.new,
        url: UrlCubit.new,
        json: JsonCubit.withoutPicker,
        deviceInfo: () => DeviceInfoCubit(facts ?? TestDetails()),
        battery: () => BatteryCubit(facts ?? TestDetails()),
        storage: () => StorageCubit(facts ?? TestDetails()),
        screen: () => ScreenCubit(facts ?? TestDetails()),
        accelerometer: () => AccelerometerCubit(motion ?? TestMotion()),
        gyroscope: () => GyroscopeCubit(motion ?? TestMotion()),
        compass: () => CompassCubit(motion ?? TestMotion()),
        uuid: () => UuidCubit(device ?? TestDevice()),
        files: () => FilesCubit(saved ?? TestSavedFiles()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return cubit;
}

/// Opens the settings tab in either language.
Future<void> openSettings(WidgetTester tester) => tapVisible(
  tester,
  find.descendant(
    of: find.byType(NavigationBar),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          (widget.data == 'Settings' || widget.data == 'الإعدادات'),
    ),
  ),
);

Future<void> tapVisible(WidgetTester tester, Finder target) async {
  // Lazy lists do not build rows beyond their cache extent.
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'system follows platform brightness and locale with English fallback',
    (tester) async {
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      addTearDown(platform.clearLocalesTestValue);
      platform.localesTestValue = const [Locale('ar', 'SY')];
      platform.platformBrightnessTestValue = Brightness.dark;
      await launch(tester);
      final view = tester.element(find.byType(HomeScreen));
      expect(Theme.of(view).brightness, Brightness.dark);
      expect(Directionality.of(view), TextDirection.rtl);
      platform.platformBrightnessTestValue = Brightness.light;
      platform.localesTestValue = const [Locale('fr')];
      await tester.pumpAndSettle();
      expect(Theme.of(view).brightness, Brightness.light);
      expect(find.text('Categories'), findsOneWidget);
      await openSettings(tester);
      expect(find.text('Preferences'), findsOneWidget);
    },
  );

  testWidgets('gallery exposes loading and error states through its dropdown', (
    tester,
  ) async {
    await launch(tester, files: TestFiles());
    await openSettings(tester);
    await tapVisible(tester, find.text('Component gallery'));
    await tester.enterText(
      find.descendant(
        of: find.byType(AppSearchField),
        matching: find.byType(TextField),
      ),
      'states',
    );
    await tester.pumpAndSettle();
    await tapVisible(
      tester,
      find.byWidgetPredicate((widget) => widget is DropdownMenu),
    );
    await tapVisible(tester, find.text('Error').last);
    expect(find.byType(AppErrorView), findsOneWidget);
    await tapVisible(
      tester,
      find.byWidgetPredicate((widget) => widget is DropdownMenu),
    );
    await tester.tap(find.text('Loading').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.byType(AppLoading), findsOneWidget);
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets(
        'gallery on narrow screens in ${language.name} / ${appearance.name}',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 780));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final settings = await launch(
            tester,
            files: TestFiles(),
            initial: Preferences(language: language, appearance: appearance),
          );
          await openSettings(tester);
          final title = language == AppLanguage.en
              ? 'Component gallery'
              : 'معرض المكوّنات';
          await tapVisible(tester, find.text(title));
          final context = tester.element(find.byType(GalleryScreen));
          expect(
            Directionality.of(context),
            language == AppLanguage.en ? TextDirection.ltr : TextDirection.rtl,
          );
          expect(
            Theme.of(context).brightness,
            appearance == Appearance.dark ? Brightness.dark : Brightness.light,
          );
          expect(find.byType(BeforeAfterPreview), findsOneWidget);
          expect(find.byType(ProcessingProgress), findsOneWidget);
          expect(find.byType(AppFilePicker), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          expect(settings.isClosed, isTrue);
        },
      );
    }
  }

  testWidgets(
    'gallery cannot be opened without debug services, including direct routes',
    (tester) async {
      await launch(tester);
      await openSettings(tester);
      expect(find.text('Component gallery'), findsNothing);
      GoRouter.of(tester.element(find.byType(SettingsScreen))).go('/gallery');
      await tester.pumpAndSettle();
      expect(find.text('Page unavailable'), findsOneWidget);
      await tapVisible(tester, find.text('Back to home'));
      expect(find.byType(HomeScreen), findsOneWidget);
    },
  );

  testWidgets(
    'live appearance and locale changes preserve gallery navigation',
    (tester) async {
      final settings = await launch(tester, files: TestFiles());
      await openSettings(tester);
      await tapVisible(tester, find.text('Dark'));
      expect(settings.state.preferences.appearance, Appearance.dark);
      await tapVisible(tester, find.text('Component gallery'));
      await tapVisible(tester, find.byIcon(Icons.tune_rounded));
      await tapVisible(tester, find.byType(DropdownMenu<AppLanguage>));
      await tapVisible(tester, find.text('العربية').last);
      expect(settings.state.preferences.language, AppLanguage.ar);
      await tapVisible(tester, find.text('فاتح'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(GalleryScreen), findsOneWidget);
      expect(find.text('معرض المكوّنات'), findsOneWidget);
      expect(
        Theme.of(tester.element(find.byType(GalleryScreen))).brightness,
        Brightness.light,
      );
    },
  );

  testWidgets(
    'search filters sections and file selection renders only real metadata',
    (tester) async {
      final files = TestFiles()
        ..next = () async => SelectedFile(XFile('/private/notes.txt'), 42);
      await launch(tester, files: files);
      await openSettings(tester);
      await tapVisible(tester, find.text('Component gallery'));
      final search = find.descendant(
        of: find.byType(AppSearchField),
        matching: find.byType(TextField),
      );
      await tester.enterText(search, 'zzzz');
      await tester.pumpAndSettle();
      expect(find.text('No matching sections'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Clear'));
      expect(find.byType(ProcessingResultView), findsOneWidget);
      await tester.enterText(search, 'file');
      await tester.pumpAndSettle();
      expect(find.byType(ProcessingResultView), findsNothing);
      await tapVisible(tester, find.text('Choose a file'));
      expect(find.text('notes.txt'), findsOneWidget);
      expect(find.text('42 bytes'), findsOneWidget);
      expect(find.textContaining('/private'), findsNothing);
      await tapVisible(tester, find.byTooltip('Remove selection'));
      expect(find.byType(AppFileCard), findsNothing);
    },
  );

  testWidgets(
    'gallery dialog, sheet, snackbar and switches respond to interaction',
    (tester) async {
      await launch(tester, files: TestFiles());
      await openSettings(tester);
      await tapVisible(tester, find.text('Component gallery'));
      await tapVisible(tester, find.text('Open dialog'));
      expect(find.byType(AlertDialog), findsOneWidget);
      await tapVisible(tester, find.text('Dismiss'));
      await tapVisible(tester, find.text('Show sheet'));
      expect(find.byType(BottomSheet), findsOneWidget);
      await tapVisible(tester, find.text('Dismiss'));
      await tapVisible(tester, find.text('Include details'));
      expect(
        tester.widget<AppCheckbox>(find.byType(AppCheckbox)).value,
        isTrue,
      );
      await tapVisible(tester, find.text('Show preview'));
      expect(tester.widget<AppSwitch>(find.byType(AppSwitch)).value, isFalse);
      await tapVisible(tester, find.text('Show message'));
      expect(find.byType(SnackBar), findsOneWidget);
    },
  );

  testWidgets('progress and comparison sliders change independently', (
    tester,
  ) async {
    await launch(tester, files: TestFiles());
    await openSettings(tester);
    await tapVisible(tester, find.text('Component gallery'));
    final controls = find.byType(Slider);
    await tapVisible(tester, controls.first);
    expect(
      tester
          .widget<AppProgressIndicator>(find.byType(AppProgressIndicator))
          .value,
      isNot(0.6),
    );
    await tapVisible(tester, find.text('Reset'));
    expect(
      tester
          .widget<AppProgressIndicator>(find.byType(AppProgressIndicator))
          .value,
      0.6,
    );
    await tester.ensureVisible(controls.last);
    await tester.pumpAndSettle();
    await tester.drag(controls.last, const Offset(85, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(controls.last).value, greaterThan(0.5));
  });
}
