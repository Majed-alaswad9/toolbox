// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'package:get_it/get_it.dart' as _i174;
import 'package:injectable/injectable.dart' as _i526;
import 'package:sqflite/sqflite.dart' as _i779;
import 'package:toolix/core/di/dependencies.dart' as _i316;
import 'package:toolix/core/services/device_saver.dart' as _i46;
import 'package:toolix/core/services/file_selection.dart' as _i88;
import 'package:toolix/core/services/history.dart' as _i657;
import 'package:toolix/core/services/local_files.dart' as _i68;
import 'package:toolix/features/audio/data/local_audio.dart' as _i728;
import 'package:toolix/features/audio/data/local_audio_convert.dart' as _i895;
import 'package:toolix/features/audio/data/local_audio_merge.dart' as _i157;
import 'package:toolix/features/audio/domain/audio_convert.dart' as _i131;
import 'package:toolix/features/audio/domain/audio_merge.dart' as _i135;
import 'package:toolix/features/audio/domain/audio_trim.dart' as _i887;
import 'package:toolix/features/audio/presentation/convert_audio_cubit.dart'
    as _i248;
import 'package:toolix/features/audio/presentation/merge_audio_cubit.dart'
    as _i636;
import 'package:toolix/features/audio/presentation/trim_cubit.dart' as _i1032;
import 'package:toolix/features/device/data/local_device.dart' as _i405;
import 'package:toolix/features/device/data/local_motion.dart' as _i992;
import 'package:toolix/features/device/domain/device_details.dart' as _i691;
import 'package:toolix/features/device/domain/motion.dart' as _i410;
import 'package:toolix/features/device/presentation/detail_cubit.dart' as _i453;
import 'package:toolix/features/device/presentation/live_cubit.dart' as _i296;
import 'package:toolix/features/downloads/data/download_engine.dart' as _i827;
import 'package:toolix/features/downloads/data/https_inspector.dart' as _i116;
import 'package:toolix/features/downloads/data/local_downloads.dart' as _i915;
import 'package:toolix/features/downloads/domain/download.dart' as _i596;
import 'package:toolix/features/downloads/presentation/download_cubit.dart'
    as _i442;
import 'package:toolix/features/files/data/local_saved_files.dart' as _i914;
import 'package:toolix/features/files/domain/saved_file.dart' as _i1029;
import 'package:toolix/features/files/presentation/files_cubit.dart' as _i993;
import 'package:toolix/features/image_background/presentation/background_cubit.dart'
    as _i885;
import 'package:toolix/features/image_compression/presentation/compression_cubit.dart'
    as _i468;
import 'package:toolix/features/image_convert/presentation/convert_cubit.dart'
    as _i839;
import 'package:toolix/features/image_crop/presentation/crop_cubit.dart'
    as _i160;
import 'package:toolix/features/image_metadata/presentation/metadata_cubit.dart'
    as _i907;
import 'package:toolix/features/image_resize/presentation/resize_cubit.dart'
    as _i810;
import 'package:toolix/features/image_rotate/presentation/rotate_cubit.dart'
    as _i542;
import 'package:toolix/features/image_watermark/presentation/watermark_cubit.dart'
    as _i813;
import 'package:toolix/features/images/data/image_codec.dart' as _i467;
import 'package:toolix/features/images/data/local_photos.dart' as _i1040;
import 'package:toolix/features/images/data/photo_picker.dart' as _i754;
import 'package:toolix/features/images/data/photo_transcoder.dart' as _i1065;
import 'package:toolix/features/images/domain/photo.dart' as _i948;
import 'package:toolix/features/network/data/cloudflare_speed_tester.dart'
    as _i323;
import 'package:toolix/features/network/data/dns_history_store.dart' as _i714;
import 'package:toolix/features/network/data/dns_over_https.dart' as _i450;
import 'package:toolix/features/network/data/https_probe.dart' as _i671;
import 'package:toolix/features/network/data/local_network.dart' as _i632;
import 'package:toolix/features/network/data/monitor_history_store.dart'
    as _i75;
import 'package:toolix/features/network/data/speed_history_store.dart' as _i982;
import 'package:toolix/features/network/domain/dns.dart' as _i916;
import 'package:toolix/features/network/domain/monitor.dart' as _i828;
import 'package:toolix/features/network/domain/network_info.dart' as _i715;
import 'package:toolix/features/network/domain/speed_test.dart' as _i936;
import 'package:toolix/features/network/presentation/dns_cubit.dart' as _i598;
import 'package:toolix/features/network/presentation/monitor_cubit.dart'
    as _i780;
import 'package:toolix/features/network/presentation/network_info_cubit.dart'
    as _i61;
import 'package:toolix/features/network/presentation/speed_cubit.dart' as _i247;
import 'package:toolix/features/pdf/data/local_pdf_compress.dart' as _i34;
import 'package:toolix/features/pdf/data/local_pdf_merge.dart' as _i801;
import 'package:toolix/features/pdf/data/local_pdf_pages.dart' as _i198;
import 'package:toolix/features/pdf/data/local_pdf_protect.dart' as _i6;
import 'package:toolix/features/pdf/data/local_pdf_reorder.dart' as _i202;
import 'package:toolix/features/pdf/data/local_pdf_unlock.dart' as _i342;
import 'package:toolix/features/pdf/data/local_pdfs.dart' as _i11;
import 'package:toolix/features/pdf/data/pdf_renderer.dart' as _i679;
import 'package:toolix/features/pdf/domain/pdf.dart' as _i677;
import 'package:toolix/features/pdf/domain/pdf_compress.dart' as _i299;
import 'package:toolix/features/pdf/domain/pdf_extract.dart' as _i635;
import 'package:toolix/features/pdf/domain/pdf_merge.dart' as _i788;
import 'package:toolix/features/pdf/domain/pdf_pages.dart' as _i720;
import 'package:toolix/features/pdf/domain/pdf_protect.dart' as _i298;
import 'package:toolix/features/pdf/domain/pdf_reorder.dart' as _i986;
import 'package:toolix/features/pdf/domain/pdf_unlock.dart' as _i924;
import 'package:toolix/features/pdf/presentation/compress_pdf_cubit.dart'
    as _i774;
import 'package:toolix/features/pdf/presentation/extract_pdf_cubit.dart'
    as _i305;
import 'package:toolix/features/pdf/presentation/images_to_pdf_cubit.dart'
    as _i90;
import 'package:toolix/features/pdf/presentation/merge_pdf_cubit.dart' as _i580;
import 'package:toolix/features/pdf/presentation/pdf_to_images_cubit.dart'
    as _i89;
import 'package:toolix/features/pdf/presentation/protect_pdf_cubit.dart'
    as _i934;
import 'package:toolix/features/pdf/presentation/reorder_pdf_cubit.dart'
    as _i1031;
import 'package:toolix/features/pdf/presentation/unlock_pdf_cubit.dart'
    as _i133;
import 'package:toolix/features/settings/data/local_preferences.dart' as _i845;
import 'package:toolix/features/settings/domain/preferences.dart' as _i737;
import 'package:toolix/features/settings/presentation/settings_cubit.dart'
    as _i66;
import 'package:toolix/features/text/data/local_image_text.dart' as _i142;
import 'package:toolix/features/text/data/local_recorder.dart' as _i929;
import 'package:toolix/features/text/data/local_speech.dart' as _i291;
import 'package:toolix/features/text/data/local_transcripts.dart' as _i447;
import 'package:toolix/features/text/domain/image_text.dart' as _i161;
import 'package:toolix/features/text/domain/speech.dart' as _i427;
import 'package:toolix/features/text/domain/transcript.dart' as _i846;
import 'package:toolix/features/text/presentation/counter_cubit.dart' as _i470;
import 'package:toolix/features/text/presentation/image_text_cubit.dart'
    as _i856;
import 'package:toolix/features/text/presentation/lines_cubit.dart' as _i379;
import 'package:toolix/features/text/presentation/sort_cubit.dart' as _i287;
import 'package:toolix/features/text/presentation/speech_cubit.dart' as _i1000;
import 'package:toolix/features/text/presentation/transcript_cubit.dart'
    as _i556;
import 'package:toolix/features/utilities/data/device_values.dart' as _i710;
import 'package:toolix/features/utilities/data/secret_clipboard.dart' as _i930;
import 'package:toolix/features/utilities/presentation/age_cubit.dart' as _i101;
import 'package:toolix/features/utilities/presentation/base64_cubit.dart'
    as _i1014;
import 'package:toolix/features/utilities/presentation/color_cubit.dart'
    as _i265;
import 'package:toolix/features/utilities/presentation/dates_cubit.dart'
    as _i733;
import 'package:toolix/features/utilities/presentation/json_cubit.dart' as _i19;
import 'package:toolix/features/utilities/presentation/password_cubit.dart'
    as _i117;
import 'package:toolix/features/utilities/presentation/url_cubit.dart' as _i43;
import 'package:toolix/features/utilities/presentation/uuid_cubit.dart'
    as _i341;
import 'package:toolix/features/videos/data/local_videos.dart' as _i897;
import 'package:toolix/features/videos/domain/video.dart' as _i140;
import 'package:toolix/features/videos/presentation/details_cubit.dart'
    as _i374;
import 'package:toolix/features/videos/presentation/merge_cubit.dart' as _i41;
import 'package:toolix/features/videos/presentation/video_cubit.dart' as _i245;
import 'package:toolix/features/workflows/data/local_workflow_runner.dart'
    as _i392;
import 'package:toolix/features/workflows/data/local_workflows.dart' as _i814;
import 'package:toolix/features/workflows/domain/workflow.dart' as _i949;
import 'package:toolix/features/workflows/presentation/workflow_editor_cubit.dart'
    as _i1023;
import 'package:toolix/features/workflows/presentation/workflow_run_cubit.dart'
    as _i734;
import 'package:toolix/features/workflows/presentation/workflows_cubit.dart'
    as _i346;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  _i174.GetIt init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    final platformModule = _$PlatformModule();
    gh.factory<_i779.DatabaseFactory>(() => platformModule.database);
    gh.factory<_i470.CounterCubit>(() => _i470.CounterCubit());
    gh.factory<_i379.LinesCubit>(() => _i379.LinesCubit());
    gh.factory<_i287.SortCubit>(() => _i287.SortCubit());
    gh.factory<_i710.DeviceValues>(() => _i710.DeviceValues());
    gh.factory<_i930.SecretClipboard>(() => _i930.SecretClipboard());
    gh.factory<_i1014.Base64Cubit>(() => _i1014.Base64Cubit());
    gh.factory<_i265.ColorCubit>(() => _i265.ColorCubit());
    gh.factory<_i43.UrlCubit>(() => _i43.UrlCubit());
    gh.lazySingleton<_i46.DeviceSaver>(() => _i46.DeviceSaver());
    gh.lazySingleton<_i88.FileSelection>(() => _i88.FileSelection());
    gh.lazySingleton<_i68.AppDirectories>(() => _i68.AppDirectories());
    gh.lazySingleton<_i467.ImageCodec>(() => _i467.ImageCodec());
    gh.lazySingleton<_i754.PhotoPicker>(() => _i754.PhotoPicker());
    gh.lazySingleton<_i679.PdfPageRenderer>(() => _i679.PdfPageRenderer());
    gh.lazySingleton<_i828.MonitorHistory>(
      () => _i75.MonitorHistoryStore(gh<_i779.DatabaseFactory>()),
      dispose: _i75.closeMonitorHistory,
    );
    gh.factory<_i936.SpeedTester>(
      () => _i323.CloudflareSpeedTester.cloudflare(),
    );
    gh.lazySingleton<_i827.DownloadEngine>(
      () => _i827.BackgroundEngine(),
      dispose: _i827.closeEngine,
    );
    gh.lazySingleton<_i916.DnsHistory>(() => _i714.DnsHistoryStore());
    gh.factory<_i828.ConnectionProbe>(() => _i671.HttpsProbe.cloudflare());
    gh.lazySingleton<_i410.DeviceMotion>(() => const _i992.LocalMotion());
    gh.factory<_i916.DnsLookup>(() => _i450.DnsOverHttps.public());
    gh.lazySingleton<_i936.SpeedHistory>(
      () => _i982.SpeedHistoryStore(gh<_i779.DatabaseFactory>()),
      dispose: _i982.closeSpeedHistory,
    );
    gh.lazySingleton<_i715.NetworkRepository>(
      () => _i632.LocalNetwork.device(),
    );
    gh.lazySingleton<_i657.HistoryStore>(
      () => _i657.HistoryStore(gh<_i779.DatabaseFactory>()),
      dispose: (i) => i.close(),
    );
    gh.lazySingleton<_i737.PreferencesRepository>(
      () => _i845.LocalPreferences(),
    );
    gh.lazySingleton<_i596.LinkInspector>(() => _i116.HttpsInspector.secure());
    gh.lazySingleton<_i691.DeviceDetails>(() => const _i405.LocalDevice());
    gh.factory<_i117.PasswordCubit>(
      () => _i117.PasswordCubit(
        gh<_i710.DeviceValues>(),
        gh<_i930.SecretClipboard>(),
      ),
    );
    gh.factory<_i780.MonitorCubit>(
      () => _i780.MonitorCubit(
        gh<_i828.ConnectionProbe>(),
        gh<_i715.NetworkRepository>(),
        gh<_i828.MonitorHistory>(),
      ),
    );
    gh.factory<_i66.SettingsCubit>(
      () => _i66.SettingsCubit(gh<_i737.PreferencesRepository>()),
    );
    gh.factory<_i101.AgeCubit>(() => _i101.AgeCubit(gh<_i710.DeviceValues>()));
    gh.factory<_i733.DatesCubit>(
      () => _i733.DatesCubit(gh<_i710.DeviceValues>()),
    );
    gh.factory<_i341.UuidCubit>(
      () => _i341.UuidCubit(gh<_i710.DeviceValues>()),
    );
    gh.factory<_i61.NetworkInfoCubit>(
      () => _i61.NetworkInfoCubit(gh<_i715.NetworkRepository>()),
    );
    gh.factory<_i453.DeviceInfoCubit>(
      () => _i453.DeviceInfoCubit(gh<_i691.DeviceDetails>()),
    );
    gh.factory<_i453.BatteryCubit>(
      () => _i453.BatteryCubit(gh<_i691.DeviceDetails>()),
    );
    gh.factory<_i453.StorageCubit>(
      () => _i453.StorageCubit(gh<_i691.DeviceDetails>()),
    );
    gh.factory<_i453.ScreenCubit>(
      () => _i453.ScreenCubit(gh<_i691.DeviceDetails>()),
    );
    gh.factory<_i296.AccelerometerCubit>(
      () => _i296.AccelerometerCubit(gh<_i410.DeviceMotion>()),
    );
    gh.factory<_i296.GyroscopeCubit>(
      () => _i296.GyroscopeCubit(gh<_i410.DeviceMotion>()),
    );
    gh.factory<_i296.CompassCubit>(
      () => _i296.CompassCubit(gh<_i410.DeviceMotion>()),
    );
    gh.lazySingleton<_i1065.PhotoTranscoder>(
      () => _i1065.PhotoTranscoder(gh<_i467.ImageCodec>()),
    );
    gh.factory<_i598.DnsCubit>(
      () => _i598.DnsCubit(gh<_i916.DnsLookup>(), gh<_i916.DnsHistory>()),
    );
    gh.factory<_i247.SpeedTestCubit>(
      () => _i247.SpeedTestCubit(
        gh<_i936.SpeedTester>(),
        gh<_i936.SpeedHistory>(),
      ),
    );
    gh.lazySingleton<_i68.LocalFiles>(
      () =>
          _i68.LocalFiles(gh<_i68.AppDirectories>(), gh<_i657.HistoryStore>()),
    );
    gh.lazySingleton<_i1029.SavedFiles>(
      () => _i914.LocalSavedFiles(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
        gh<_i46.DeviceSaver>(),
      ),
    );
    gh.lazySingleton<_i140.VideoRepository>(
      () => _i897.LocalVideos(gh<_i68.LocalFiles>()),
    );
    gh.lazySingleton<_i948.PhotoRepository>(
      () => _i1040.LocalPhotos(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
        gh<_i1065.PhotoTranscoder>(),
        gh<_i754.PhotoPicker>(),
      ),
    );
    gh.lazySingleton<_i677.PdfRepository>(
      () => _i11.LocalPdfs(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
        gh<_i1065.PhotoTranscoder>(),
      ),
    );
    gh.factory<_i993.FilesCubit>(
      () => _i993.FilesCubit(gh<_i1029.SavedFiles>()),
    );
    gh.factory<_i374.VideoDetailsCubit>(
      () => _i374.VideoDetailsCubit(gh<_i140.VideoRepository>()),
    );
    gh.factory<_i41.VideoMergeCubit>(
      () => _i41.VideoMergeCubit(gh<_i140.VideoRepository>()),
    );
    gh.factory<_i245.VideoCubit>(
      () => _i245.VideoCubit(gh<_i140.VideoRepository>()),
    );
    gh.factory<_i90.ImagesToPdfCubit>(
      () => _i90.ImagesToPdfCubit(
        gh<_i948.PhotoRepository>(),
        gh<_i677.PdfRepository>(),
      ),
    );
    gh.lazySingleton<_i427.SpeechRepository>(
      () => _i291.LocalSpeech(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
      ),
    );
    gh.lazySingleton<_i299.PdfCompressRepository>(
      () => _i34.LocalPdfCompress(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
      ),
    );
    gh.lazySingleton<_i788.PdfMergeRepository>(
      () => _i801.LocalPdfMerge(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
      ),
    );
    gh.lazySingleton<_i846.TranscriptRepository>(
      () => _i447.LocalTranscripts(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
      ),
    );
    gh.lazySingleton<_i949.WorkflowRunner>(
      () => _i392.LocalWorkflowRunner(
        gh<_i68.LocalFiles>(),
        gh<_i1065.PhotoTranscoder>(),
      ),
    );
    gh.factory<_i774.CompressPdfCubit>(
      () => _i774.CompressPdfCubit(gh<_i299.PdfCompressRepository>()),
    );
    gh.lazySingleton<_i986.PdfReorderRepository>(
      () => _i202.LocalPdfReorder(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
        gh<_i679.PdfPageRenderer>(),
      ),
    );
    gh.factory<_i19.JsonCubit>(() => _i19.JsonCubit(gh<_i68.LocalFiles>()));
    gh.factory<_i885.BackgroundCubit>(
      () => _i885.BackgroundCubit(gh<_i948.PhotoRepository>()),
    );
    gh.factory<_i468.CompressionCubit>(
      () => _i468.CompressionCubit(gh<_i948.PhotoRepository>()),
    );
    gh.factory<_i468.CompressionBatchCubit>(
      () => _i468.CompressionBatchCubit(gh<_i948.PhotoRepository>()),
    );
    gh.factory<_i839.ConvertCubit>(
      () => _i839.ConvertCubit(gh<_i948.PhotoRepository>()),
    );
    gh.factory<_i839.ConvertBatchCubit>(
      () => _i839.ConvertBatchCubit(gh<_i948.PhotoRepository>()),
    );
    gh.factory<_i160.CropCubit>(
      () => _i160.CropCubit(gh<_i948.PhotoRepository>()),
    );
    gh.factory<_i810.ResizeCubit>(
      () => _i810.ResizeCubit(gh<_i948.PhotoRepository>()),
    );
    gh.factory<_i810.ResizeBatchCubit>(
      () => _i810.ResizeBatchCubit(gh<_i948.PhotoRepository>()),
    );
    gh.factory<_i542.RotateCubit>(
      () => _i542.RotateCubit(gh<_i948.PhotoRepository>()),
    );
    gh.factoryParam<_i734.WorkflowRunCubit, _i949.Workflow, dynamic>(
      (workflow, _) => _i734.WorkflowRunCubit(
        gh<_i948.PhotoRepository>(),
        gh<_i949.WorkflowRunner>(),
        workflow,
      ),
    );
    gh.lazySingleton<_i131.AudioConverter>(
      () => _i895.LocalAudioConvert(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
      ),
    );
    gh.factory<_i1031.ReorderPdfCubit>(
      () => _i1031.ReorderPdfCubit(gh<_i986.PdfReorderRepository>()),
    );
    gh.lazySingleton<_i924.PdfUnlockRepository>(
      () => _i342.LocalPdfUnlock(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
      ),
    );
    gh.lazySingleton<_i135.AudioMerger>(
      () => _i157.LocalAudioMerge(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
      ),
    );
    gh.lazySingleton<_i596.Downloads>(
      () => _i915.LocalDownloads(
        gh<_i827.DownloadEngine>(),
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
        gh<_i46.DeviceSaver>(),
      ),
      dispose: _i915.closeDownloads,
    );
    gh.lazySingleton<_i887.AudioRepository>(
      () => _i728.LocalAudio(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
      ),
    );
    gh.lazySingleton<_i298.PdfProtectRepository>(
      () => _i6.LocalPdfProtect(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
      ),
    );
    gh.lazySingleton<_i720.PdfPagesRepository>(
      () => _i198.LocalPdfPages(
        gh<_i68.LocalFiles>(),
        gh<_i679.PdfPageRenderer>(),
      ),
    );
    gh.lazySingleton<_i161.ImageTextRepository>(
      () => _i142.LocalImageText(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
        gh<_i1065.PhotoTranscoder>(),
      ),
    );
    gh.lazySingleton<_i635.PdfExtractRepository>(
      () => _i202.LocalPdfExtract(
        gh<_i68.LocalFiles>(),
        gh<_i657.HistoryStore>(),
        gh<_i68.AppDirectories>(),
        gh<_i679.PdfPageRenderer>(),
      ),
    );
    gh.factory<_i133.UnlockPdfCubit>(
      () => _i133.UnlockPdfCubit(gh<_i924.PdfUnlockRepository>()),
    );
    gh.factory<_i1000.SpeechCubit>(
      () => _i1000.SpeechCubit(
        gh<_i427.SpeechRepository>(),
        gh<_i887.AudioRepository>(),
      ),
    );
    gh.lazySingleton<_i949.WorkflowRepository>(
      () => _i814.LocalWorkflows(gh<_i68.LocalFiles>()),
    );
    gh.lazySingleton<_i846.SpeechRecorder>(
      () => _i929.LocalRecorder(gh<_i68.LocalFiles>()),
    );
    gh.factoryParam<_i442.DownloadCubit, _i596.DownloadKind, dynamic>(
      (kind, _) => _i442.DownloadCubit(
        gh<_i596.LinkInspector>(),
        gh<_i596.Downloads>(),
        kind,
      ),
    );
    gh.factory<_i305.ExtractPdfCubit>(
      () => _i305.ExtractPdfCubit(gh<_i635.PdfExtractRepository>()),
    );
    gh.factory<_i934.ProtectPdfCubit>(
      () => _i934.ProtectPdfCubit(gh<_i298.PdfProtectRepository>()),
    );
    gh.factory<_i580.MergePdfCubit>(
      () => _i580.MergePdfCubit(gh<_i788.PdfMergeRepository>()),
    );
    gh.factory<_i907.MetadataCubit>(
      () => _i907.MetadataCubit(gh<_i948.PhotoRepository>()),
    );
    gh.factory<_i813.WatermarkCubit>(
      () => _i813.WatermarkCubit(gh<_i948.PhotoRepository>()),
    );
    gh.factory<_i636.MergeAudioCubit>(
      () => _i636.MergeAudioCubit(gh<_i135.AudioMerger>()),
    );
    gh.factory<_i856.ImageTextCubit>(
      () => _i856.ImageTextCubit(
        gh<_i948.PhotoRepository>(),
        gh<_i161.ImageTextRepository>(),
      ),
    );
    gh.factory<_i1032.TrimCubit>(
      () => _i1032.TrimCubit(gh<_i887.AudioRepository>()),
    );
    gh.factory<_i248.ConvertAudioCubit>(
      () => _i248.ConvertAudioCubit(gh<_i131.AudioConverter>()),
    );
    gh.factory<_i556.TranscriptCubit>(
      () => _i556.TranscriptCubit(
        gh<_i846.TranscriptRepository>(),
        gh<_i846.SpeechRecorder>(),
      ),
    );
    gh.factoryParam<_i1023.WorkflowEditorCubit, _i949.Workflow, dynamic>(
      (workflow, _) =>
          _i1023.WorkflowEditorCubit(gh<_i949.WorkflowRepository>(), workflow),
    );
    gh.factory<_i89.PdfToImagesCubit>(
      () => _i89.PdfToImagesCubit(
        gh<_i720.PdfPagesRepository>(),
        gh<_i948.PhotoRepository>(),
      ),
    );
    gh.factory<_i346.WorkflowsCubit>(
      () => _i346.WorkflowsCubit(gh<_i949.WorkflowRepository>()),
    );
    return this;
  }
}

class _$PlatformModule extends _i316.PlatformModule {}
