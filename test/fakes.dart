import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:path/path.dart' as p;
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/audio/domain/audio_convert.dart';
import 'package:toolix/features/audio/domain/audio_merge.dart';
import 'package:toolix/features/audio/domain/audio_trim.dart';
import 'package:toolix/features/images/domain/metadata.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/core/services/file_selection.dart';
import 'package:toolix/features/device/domain/device_details.dart';
import 'package:toolix/features/device/domain/motion.dart';
import 'package:toolix/features/downloads/domain/download.dart';
import 'package:toolix/features/files/domain/saved_file.dart';
import 'package:toolix/features/network/domain/dns.dart';
import 'package:toolix/features/network/domain/monitor.dart';
import 'package:toolix/features/network/domain/network_info.dart';
import 'package:toolix/features/network/domain/speed_test.dart';
import 'package:toolix/features/pdf/domain/pdf.dart';
import 'package:toolix/features/pdf/domain/pdf_compress.dart';
import 'package:toolix/features/pdf/domain/pdf_merge.dart';
import 'package:toolix/features/pdf/domain/pdf_pages.dart';
import 'package:toolix/features/pdf/domain/pdf_extract.dart';
import 'package:toolix/features/pdf/domain/pdf_protect.dart';
import 'package:toolix/features/pdf/domain/pdf_unlock.dart';
import 'package:toolix/features/pdf/domain/pdf_reorder.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/text/domain/image_text.dart';
import 'package:toolix/features/text/domain/speech.dart';
import 'package:toolix/features/text/domain/transcript.dart';
import 'package:toolix/features/utilities/data/device_values.dart';
import 'package:toolix/features/utilities/data/secret_clipboard.dart';
import 'package:toolix/features/workflows/domain/workflow.dart';

class MemoryPreferences implements PreferencesRepository {
  MemoryPreferences([this.value = const Preferences()]);
  Preferences value;
  bool fail = false;
  final writes = <Preferences>[];
  @override
  Future<Preferences> load() async {
    if (fail) throw StateError('unavailable');
    return value;
  }

  @override
  Future<void> save(Preferences preferences) async {
    writes.add(preferences);
    if (fail) throw StateError('unavailable');
    value = preferences;
  }
}

class TestFiles implements FileSelection {
  Future<SelectedFile?> Function() next = () async => null;
  @override
  Future<SelectedFile?> pick() => next();
}

class TestPaths implements AppDirectories {
  TestPaths(this.root, {Directory? temporary}) : scratch = temporary ?? root;
  final Directory root;
  final Directory scratch;
  @override
  Future<Directory> documents() async => root;
  @override
  Future<Directory> temporary() async => scratch;
}

/// A valid one-pixel image, so previews decode without platform code.
final pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

Photo testPhoto([
  String? name = 'holiday.png',
  PixelSize size = const PixelSize(4000, 3000),
  PhotoFormat format = PhotoFormat.png,
  int frames = 1,
  bool canWriteHeic = true,
]) => Photo(
  path: '/picked/$name',
  name: name,
  bytes: 2400000,
  size: size,
  format: format,
  preview: pixel,
  frames: frames,
  canWriteHeic: canWriteHeic,
);

const testCopy = (
  name: 'toolix-1.jpg',
  path: '/documents/toolix-1.jpg',
  bytes: 600000,
);

typedef ProcessCall = ({
  PhotoJob job,
  bool Function() cancelled,
  void Function(double) saving,
  void Function() committing,
});

class TestPhotos implements PhotoRepository {
  Future<Photo?> Function() next = () async => testPhoto();
  Future<Photo?> Function() recovered = () async => null;
  Future<List<SavedPhoto>> Function() history = () async => const [];
  Future<SavedPhoto> Function(ProcessCall call) work = (_) async => testCopy;
  Future<void> Function() sharing = () async {};
  Future<PhotoSelection> Function(int limit) many = (_) async =>
      (photos: const <Photo>[], failed: 0, failure: null, limited: false);
  Future<PhotoSelection> Function() recoveredMany = () async =>
      (photos: const <Photo>[], failed: 0, failure: null, limited: false);
  Future<Set<MetadataKind>> Function(Photo source) found = (_) async => const {
    MetadataKind.location,
  };
  final picks = <({bool fromFiles, bool anyFormat})>[];
  var captures = 0;
  final limits = <int>[];
  final discarded = <String>[];
  final shared = <SavedPhoto>[];

  @override
  Future<Photo?> pick({
    bool recover = false,
    bool fromFiles = false,
    bool fromCamera = false,
    bool anyFormat = false,
  }) {
    if (fromCamera) captures++;
    if (!recover) picks.add((fromFiles: fromFiles, anyFormat: anyFormat));
    return recover ? recovered() : next();
  }

  @override
  Future<PhotoSelection> pickMany({
    required int limit,
    bool recover = false,
    bool fromFiles = false,
    bool anyFormat = false,
  }) {
    if (recover) return recoveredMany();
    picks.add((fromFiles: fromFiles, anyFormat: anyFormat));
    limits.add(limit);
    return many(limit);
  }

  @override
  Future<Set<MetadataKind>> metadata(Photo source) => found(source);

  @override
  Future<void> discard(Photo source) async =>
      discarded.add(p.basename(source.path));
  @override
  Future<List<SavedPhoto>> recent(String operation) => history();
  @override
  Future<SavedPhoto> process(
    Photo source,
    PhotoJob job, {
    required bool Function() cancelled,
    required void Function(double fraction) saving,
    required void Function() committing,
  }) => work((
    job: job,
    cancelled: cancelled,
    saving: saving,
    committing: committing,
  ));
  @override
  Future<void> share(SavedPhoto photo, ShareOrigin origin) async {
    shared.add(photo);
    await sharing();
  }

  @override
  Future<void> shareAll(List<SavedPhoto> photos, ShareOrigin origin) async {
    shared.addAll(photos);
    await sharing();
  }
}

/// Plays back a scripted test. Each run gets its own controller, so a test
/// can push progress, fail or watch for cancellation.
class TestSpeedTester implements SpeedTester {
  final runs = <StreamController<SpeedProgress>>[];
  var cancelled = 0;

  StreamController<SpeedProgress> get current => runs.last;

  @override
  Stream<SpeedProgress> run() {
    final run = StreamController<SpeedProgress>(onCancel: () => cancelled++);
    runs.add(run);
    return run.stream;
  }

  /// A complete test with these readings.
  void finish(SpeedResult result) {
    current
      ..add(const SpeedServerFound('AMS'))
      ..add(SpeedLatency(ping: result.ping, jitter: result.jitter, done: 1))
      ..add(
        SpeedThroughput(
          SpeedPhase.download,
          rate: result.download,
          done: 1,
          bytes: result.bytes ~/ 2,
        ),
      )
      ..add(SpeedMeasured(SpeedPhase.download, result.download))
      ..add(
        SpeedThroughput(
          SpeedPhase.upload,
          rate: result.upload,
          done: 1,
          bytes: result.bytes,
        ),
      )
      ..add(SpeedDone(result));
  }
}

class MemorySpeedHistory implements SpeedHistory {
  MemorySpeedHistory([List<SpeedResult>? results]) : results = results ?? [];
  final List<SpeedResult> results;
  bool fail = false;

  @override
  Future<void> record(SpeedResult result) async {
    if (fail) throw StateError('unavailable');
    results.insert(0, result);
  }

  @override
  Future<List<SpeedResult>> recent() async {
    if (fail) throw StateError('unavailable');
    return [...results];
  }
}

/// Network details set by the test. [changed] stands in for the system's
/// change events.
class TestNetwork implements NetworkRepository {
  TestNetwork({
    this.snapshot = const NetworkSnapshot(),
    this.name,
    this.nameFailure = WifiNameFailure.denied,
    this.public = const PublicAddress(ip: '203.0.113.7', country: 'NL'),
  });

  NetworkSnapshot snapshot;
  String? name;
  WifiNameFailure nameFailure;

  /// Granted once the user is asked.
  bool grantsOnAsk = true;
  PublicAddress public;
  Object? publicError;
  Object? readError;
  final asks = <bool>[];
  int reads = 0;
  int lookups = 0;
  int settingsOpened = 0;
  final changed = StreamController<void>.broadcast();

  @override
  Future<NetworkSnapshot> read() async {
    reads++;
    if (readError case final error?) throw error;
    return snapshot;
  }

  @override
  Stream<void> changes() => changed.stream;

  @override
  Future<String> wifiName({required bool ask}) async {
    asks.add(ask);
    if (ask && grantsOnAsk && name == null) name = 'Home';
    return name ?? (throw nameFailure);
  }

  @override
  Future<void> openSettings() async => settingsOpened++;

  @override
  Future<PublicAddress> publicAddress() async {
    lookups++;
    if (publicError case final error?) throw error;
    return public;
  }
}

/// Answers set by the test, per record type.
class TestDns implements DnsLookup {
  TestDns([Map<DnsType, List<DnsRecord>>? records]) : records = records ?? {};
  final Map<DnsType, List<DnsRecord>> records;
  DnsStatus? status;
  Object? error;
  Completer<void>? hold;
  final asked = <(DnsQuery, DnsType, DnsResolver)>[];

  @override
  Future<DnsAnswer> lookup(
    DnsQuery query,
    DnsType type,
    DnsResolver resolver,
  ) async {
    asked.add((query, type, resolver));
    await hold?.future;
    if (error case final error?) throw error;
    final found = records[type] ?? const [];
    return DnsAnswer(
      query: query.name,
      type: type,
      resolver: resolver,
      status: status ?? (found.isEmpty ? DnsStatus.empty : DnsStatus.found),
      elapsed: const Duration(milliseconds: 24),
      records: found,
      authenticated: true,
    );
  }
}

class MemoryDnsHistory implements DnsHistory {
  MemoryDnsHistory({this.names = const [], this.resolver});
  List<String> names;
  DnsResolver? resolver;
  bool fail = false;

  @override
  Future<({List<String> names, DnsResolver? resolver})> load() async {
    if (fail) throw StateError('unavailable');
    return (names: names, resolver: resolver);
  }

  @override
  Future<void> saveNames(List<String> names) async {
    if (fail) throw StateError('unavailable');
    this.names = names;
  }

  @override
  Future<void> saveResolver(DnsResolver resolver) async {
    if (fail) throw StateError('unavailable');
    this.resolver = resolver;
  }
}

/// Answers each check with the next queued result, or success.
class TestProbe implements ConnectionProbe {
  final queue = <ProbeFailure?>[];
  Duration latency = const Duration(milliseconds: 40);
  int probes = 0;
  bool closed = false;

  @override
  Future<ProbeResult> probe() async {
    probes++;
    final failure = queue.isEmpty ? null : queue.removeAt(0);
    final at = DateTime.now();
    return failure == null
        ? ProbeResult.ok(at, latency)
        : ProbeResult.failed(at, failure);
  }

  @override
  void close() => closed = true;
}

class MemoryMonitorHistory implements MonitorHistory {
  MemoryMonitorHistory([List<MonitorSummary>? saved]) : saved = saved ?? [];
  final List<MonitorSummary> saved;
  bool fail = false;

  @override
  Future<void> record(MonitorSummary summary) async {
    if (fail) throw StateError('unavailable');
    saved.insert(0, summary);
  }

  @override
  Future<List<MonitorSummary>> recent() async {
    if (fail) throw StateError('unavailable');
    return [...saved];
  }

  @override
  Future<void> clear() async {
    if (fail) throw StateError('unavailable');
    saved.clear();
  }
}

const testPdf = (
  name: 'toolix-1.pdf',
  path: '/documents/toolix-1.pdf',
  bytes: 480000,
);

typedef PdfCall = ({
  List<Photo> photos,
  PdfOptions options,
  bool Function() cancelled,
  void Function(double) progress,
  void Function() committing,
});

class TestPdfs implements PdfRepository {
  Future<({SavedPdf pdf, int pages})> Function(PdfCall call) work = (
    call,
  ) async => (pdf: testPdf, pages: call.photos.length);
  Future<List<SavedPdf>> Function() history = () async => const [];
  final calls = <PdfCall>[];
  final shared = <SavedPdf>[];

  @override
  Future<({SavedPdf pdf, int pages})> create(
    List<Photo> photos,
    PdfOptions options, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  }) {
    final call = (
      photos: photos,
      options: options,
      cancelled: cancelled,
      progress: progress,
      committing: committing,
    );
    calls.add(call);
    return work(call);
  }

  @override
  Future<List<SavedPdf>> recent() => history();

  @override
  Future<void> share(SavedPdf pdf, ShareOrigin origin) async => shared.add(pdf);
}

/// An A4 PDF with [pages] portrait pages.
PdfFile testPdfFile({int pages = 3}) => PdfFile(
  path: '/tmp/flutter_file_picker/1/report.pdf',
  name: 'report.pdf',
  bytes: 420000,
  pages: List.filled(pages, (width: 595.0, height: 842.0)),
);

SavedPhoto testPageCopy(int page, [String extension = 'jpg']) => (
  name: 'toolix-1-page-${page + 1}.$extension',
  path: '/documents/toolix-1-page-${page + 1}.$extension',
  bytes: 120000,
);

typedef PdfPagesCall = ({
  PdfFile file,
  List<int> pages,
  PdfPagesOptions options,
  bool Function() cancelled,
  void Function(double fraction) progress,
  void Function(SavedPhoto copy) saved,
});

class TestPdfPages implements PdfPagesRepository {
  Future<PdfFile?> Function() next = () async => testPdfFile();
  Future<Uint8List> Function(int page) drawn = (_) async => pixel;

  /// Saves every page unless replaced.
  Future<void> Function(PdfPagesCall call) work = (call) async {
    for (final (index, page) in call.pages.indexed) {
      if (call.cancelled()) throw PdfPagesFailure.cancelled;
      call.saved(testPageCopy(page, call.options.format.photo.extension));
      call.progress((index + 1) / call.pages.length);
    }
  };
  final calls = <PdfPagesCall>[];
  final discarded = <PdfFile>[];
  final thumbnails = <int>[];

  @override
  Future<PdfFile?> pick() => next();

  @override
  Future<void> discard(PdfFile file) async => discarded.add(file);

  @override
  Future<Uint8List> thumbnail(PdfFile file, int page) {
    thumbnails.add(page);
    return drawn(page);
  }

  @override
  Future<void> render(
    PdfFile file,
    List<int> pages,
    PdfPagesOptions options, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function(SavedPhoto copy) saved,
  }) {
    final call = (
      file: file,
      pages: pages,
      options: options,
      cancelled: cancelled,
      progress: progress,
      saved: saved,
    );
    calls.add(call);
    return work(call);
  }
}

PdfDocumentFile testPdfDocument(int index, {int pages = 2}) => PdfDocumentFile(
  path: '/tmp/flutter_file_picker/$index/doc$index.pdf',
  name: 'doc$index.pdf',
  bytes: 100000 * index,
  pages: pages,
);

PdfFileSelection pdfSelection(
  List<PdfDocumentFile> files, {
  int failed = 0,
  PdfMergeFailure? failure,
  bool limited = false,
}) => (files: files, failed: failed, failure: failure, limited: limited);

typedef PdfMergeCall = ({
  List<PdfDocumentFile> files,
  bool Function() cancelled,
  void Function(double fraction) progress,
  void Function() committing,
});

class TestPdfMerge implements PdfMergeRepository {
  Future<PdfFileSelection> Function(int limit) picked = (_) async =>
      pdfSelection(const []);
  Future<({SavedPdf pdf, int pages})> Function(PdfMergeCall call) work =
      (call) async => (
        pdf: testPdf,
        pages: call.files.fold(0, (sum, file) => sum + file.pages),
      );
  Future<List<SavedPdf>> Function() history = () async => const [];
  final calls = <PdfMergeCall>[];
  final limits = <int>[];
  final discarded = <PdfDocumentFile>[];
  final shared = <SavedPdf>[];

  @override
  Future<PdfFileSelection> pickMany({required int limit}) {
    limits.add(limit);
    return picked(limit);
  }

  @override
  Future<void> discard(PdfDocumentFile file) async => discarded.add(file);

  @override
  Future<({SavedPdf pdf, int pages})> merge(
    List<PdfDocumentFile> files, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  }) {
    final call = (
      files: files,
      cancelled: cancelled,
      progress: progress,
      committing: committing,
    );
    calls.add(call);
    return work(call);
  }

  @override
  Future<List<SavedPdf>> recent() => history();

  @override
  Future<void> share(SavedPdf pdf, ShareOrigin origin) async => shared.add(pdf);
}

/// A PDF that is mostly pictures, so Balanced is recommended.
PdfCompressFile testCompressFile({
  String name = 'report.pdf',
  int bytes = 4000000,
  int imageBytes = 3000000,
  int images = 3,
  int sharpImages = 2,
  bool signed = false,
}) => PdfCompressFile(
  path: '/tmp/$name',
  name: name,
  content: PdfContent(
    pages: 4,
    bytes: bytes,
    imageBytes: imageBytes,
    fontBytes: bytes ~/ 10,
    images: images,
    sharpImages: sharpImages,
    signed: signed,
  ),
);

typedef PdfCompressCall = ({
  PdfCompressFile file,
  PdfCompressLevel level,
  bool Function() cancelled,
  void Function(double fraction) progress,
  void Function() committing,
});

class TestPdfCompress implements PdfCompressRepository {
  Future<PdfCompressFile?> Function() picked = () async => null;
  Future<({SavedPdf pdf, int pages})> Function(PdfCompressCall call) work = (
    call,
  ) async => (pdf: testPdf, pages: call.file.content.pages);
  Future<List<SavedPdf>> Function() history = () async => const [];
  final calls = <PdfCompressCall>[];
  final discarded = <PdfCompressFile>[];
  final shared = <SavedPdf>[];

  @override
  Future<PdfCompressFile?> pick() => picked();

  @override
  Future<void> discard(PdfCompressFile file) async => discarded.add(file);

  @override
  Future<({SavedPdf pdf, int pages})> compress(
    PdfCompressFile file,
    PdfCompressLevel level, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  }) {
    final call = (
      file: file,
      level: level,
      cancelled: cancelled,
      progress: progress,
      committing: committing,
    );
    calls.add(call);
    return work(call);
  }

  @override
  Future<List<SavedPdf>> recent() => history();

  @override
  Future<void> share(SavedPdf pdf, ShareOrigin origin) async => shared.add(pdf);
}

PdfReorderFile testReorderFile({
  String name = 'report.pdf',
  int pages = 4,
  bool signed = false,
}) => PdfReorderFile(
  path: '/tmp/$name',
  name: name,
  bytes: 250000,
  pages: List.unmodifiable([
    for (var page = 0; page < pages; page++)
      page.isEven
          ? (width: 595.0, height: 842.0)
          : (width: 842.0, height: 595.0),
  ]),
  signed: signed,
);

typedef PdfReorderCall = ({
  PdfReorderFile file,
  List<PdfPageEdit> pages,
  bool Function() cancelled,
  void Function(double fraction) progress,
  void Function() committing,
});

class TestPdfReorder implements PdfReorderRepository {
  Future<PdfReorderFile?> Function() picked = () async => null;
  Future<({SavedPdf pdf, int pages})> Function(PdfReorderCall call) work = (
    call,
  ) async => (pdf: testPdf, pages: call.pages.length);
  Future<Uint8List> Function(int page) drawn = (_) async => pixel;
  Future<List<SavedPdf>> Function() history = () async => const [];
  final calls = <PdfReorderCall>[];
  final thumbnails = <int>[];
  final discarded = <PdfReorderFile>[];
  final shared = <SavedPdf>[];

  @override
  Future<PdfReorderFile?> pick() => picked();

  @override
  Future<void> discard(PdfReorderFile file) async => discarded.add(file);

  @override
  Future<Uint8List> thumbnail(PdfReorderFile file, int page) {
    thumbnails.add(page);
    return drawn(page);
  }

  @override
  Future<({SavedPdf pdf, int pages})> save(
    PdfReorderFile file,
    List<PdfPageEdit> pages, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  }) {
    final call = (
      file: file,
      pages: pages,
      cancelled: cancelled,
      progress: progress,
      committing: committing,
    );
    calls.add(call);
    return work(call);
  }

  @override
  Future<List<SavedPdf>> recent() => history();

  @override
  Future<void> share(SavedPdf pdf, ShareOrigin origin) async => shared.add(pdf);
}

/// Extract Pages uses the same files and writer as Reorder PDF.
class TestPdfExtract extends TestPdfReorder implements PdfExtractRepository {}

PdfProtectFile testProtectFile({
  String name = 'report.pdf',
  int pages = 3,
  bool signed = false,
}) => PdfProtectFile(
  path: '/tmp/$name',
  name: name,
  bytes: 180000,
  pages: pages,
  signed: signed,
);

typedef PdfProtectCall = ({
  PdfProtectFile file,
  String password,
  bool Function() cancelled,
  void Function(double fraction) progress,
  void Function() committing,
});

class TestPdfProtect implements PdfProtectRepository {
  Future<PdfProtectFile?> Function() picked = () async => null;
  Future<({SavedPdf pdf, int pages})> Function(PdfProtectCall call) work = (
    call,
  ) async => (pdf: testPdf, pages: call.file.pages);
  Future<List<SavedPdf>> Function() history = () async => const [];
  final calls = <PdfProtectCall>[];
  final discarded = <PdfProtectFile>[];
  final shared = <SavedPdf>[];

  @override
  Future<PdfProtectFile?> pick() => picked();

  @override
  Future<void> discard(PdfProtectFile file) async => discarded.add(file);

  @override
  Future<({SavedPdf pdf, int pages})> protect(
    PdfProtectFile file,
    String password, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  }) {
    final call = (
      file: file,
      password: password,
      cancelled: cancelled,
      progress: progress,
      committing: committing,
    );
    calls.add(call);
    return work(call);
  }

  @override
  Future<List<SavedPdf>> recent() => history();

  @override
  Future<void> share(SavedPdf pdf, ShareOrigin origin) async => shared.add(pdf);
}

PdfUnlockFile testUnlockFile({
  String name = 'locked.pdf',
  bool needsPassword = true,
  PdfLockCipher cipher = PdfLockCipher.aes256,
  int bits = 256,
  int? pages,
  bool signed = false,
}) => PdfUnlockFile(
  path: '/tmp/$name',
  name: name,
  bytes: 180000,
  cipher: cipher,
  bits: bits,
  needsPassword: needsPassword,
  pages: pages,
  signed: signed,
);

typedef PdfUnlockCall = ({
  PdfUnlockFile file,
  String password,
  bool Function() cancelled,
  void Function(double fraction) progress,
  void Function() committing,
});

class TestPdfUnlock implements PdfUnlockRepository {
  Future<PdfUnlockFile?> Function() picked = () async => null;
  Future<({SavedPdf pdf, int pages})> Function(PdfUnlockCall call) work = (
    call,
  ) async => (pdf: testPdf, pages: call.file.pages ?? 3);
  Future<List<SavedPdf>> Function() history = () async => const [];
  final calls = <PdfUnlockCall>[];
  final discarded = <PdfUnlockFile>[];
  final shared = <SavedPdf>[];

  @override
  Future<PdfUnlockFile?> pick() => picked();

  @override
  Future<void> discard(PdfUnlockFile file) async => discarded.add(file);

  @override
  Future<({SavedPdf pdf, int pages})> unlock(
    PdfUnlockFile file,
    String password, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function() committing,
  }) {
    final call = (
      file: file,
      password: password,
      cancelled: cancelled,
      progress: progress,
      committing: committing,
    );
    calls.add(call);
    return work(call);
  }

  @override
  Future<List<SavedPdf>> recent() => history();

  @override
  Future<void> share(SavedPdf pdf, ShareOrigin origin) async => shared.add(pdf);
}

AudioSource testSound({
  String name = 'song.mp3',
  Duration duration = const Duration(seconds: 60),
  SoundContainer container = SoundContainer.mp3,
  bool aac = false,
}) => AudioSource(
  file: (name: name, path: '/picked/$name', bytes: 960000),
  track: (duration: duration, aac: aac, sampleRate: 44100, channels: 2),
  container: container,
  waveform: Waveform(
    Uint8List.fromList([
      for (var i = 0; i < duration.inMilliseconds ~/ 50; i++) i % 200,
    ]),
  ),
);

const AudioFile testClip = (
  name: 'toolix-1.mp3',
  path: '/documents/toolix-1/toolix-1.mp3',
  bytes: 160000,
);

typedef AudioCall = ({
  bool Function() cancelled,
  void Function(double? fraction) progress,
  void Function() committing,
});

class TestAudio implements AudioRepository {
  AudioSource source = testSound();
  Future<AudioFile?> Function()? next;
  Future<AudioSource> Function(AudioCall call)? reading;
  Future<AudioFile> Function(AudioCall call) work = (_) async => testClip;
  Future<void> Function() playing = () async {};
  Future<List<AudioFile>> Function() history = () async => const [];
  Duration? time = Duration.zero;
  final trims = <AudioTrim>[];
  final played = <AudioTrim>[];
  final discarded = <AudioFile>[];
  final shared = <AudioFile>[];
  int stops = 0;

  @override
  Future<AudioFile?> pick() => next?.call() ?? Future.value(source.file);

  @override
  Future<AudioSource> open(
    AudioFile file, {
    required bool Function() cancelled,
    required void Function(double? fraction) progress,
  }) async =>
      await reading?.call((
        cancelled: cancelled,
        progress: progress,
        committing: () {},
      )) ??
      source;

  @override
  Future<AudioFile> trim(
    AudioTrim job, {
    required bool Function() cancelled,
    required void Function(double? fraction) progress,
    required void Function() committing,
  }) {
    trims.add(job);
    return work((
      cancelled: cancelled,
      progress: progress,
      committing: committing,
    ));
  }

  @override
  Future<void> play(AudioTrim part) {
    played.add(part);
    return playing();
  }

  @override
  Future<Duration?> position() async => time;

  @override
  Future<void> stop() async => stops++;

  @override
  Future<List<AudioFile>> recent() => history();

  @override
  Future<void> share(AudioFile copy, ShareOrigin origin) async =>
      shared.add(copy);

  @override
  Future<void> discard(AudioFile file) async => discarded.add(file);
}

ConvertSource testSong(
  String name, {
  SoundContainer container = SoundContainer.other,
  bool aac = false,
  int channels = 2,
  int sampleRate = 44100,
  Duration duration = const Duration(seconds: 60),
}) => (
  file: (name: name, path: '/picked/$name', bytes: 960000),
  track: (
    duration: duration,
    aac: aac,
    sampleRate: sampleRate,
    channels: channels,
  ),
  container: container,
);

typedef ConvertCall = ({
  ConvertSource source,
  AudioConversion conversion,
  bool Function() cancelled,
  void Function(double? fraction) progress,
});

class TestConverter implements AudioConverter {
  Future<ConvertSelection> Function() next = () async => (
    sources: [testSong('a.flac'), testSong('b.flac')],
    failed: 0,
    failure: null,
    limited: false,
  );
  Future<AudioFile> Function(ConvertCall call) work = (call) async {
    final extension = call.conversion.format.extension;
    final name = 'toolix-${call.source.file.name}.$extension';
    return (name: name, path: '/documents/$name', bytes: 1440000);
  };
  Future<List<AudioFile>> Function() history = () async => const [];
  final picks = <({int limit, Set<String> kept})>[];
  final calls = <ConvertCall>[];
  final shared = <List<AudioFile>>[];
  final discarded = <String>[];

  @override
  Future<ConvertSelection> pick({
    required int limit,
    Set<String> kept = const {},
  }) {
    picks.add((limit: limit, kept: kept));
    return next();
  }

  @override
  Future<AudioFile> convert(
    ConvertSource source,
    AudioConversion conversion, {
    required bool Function() cancelled,
    required void Function(double? fraction) progress,
  }) {
    final call = (
      source: source,
      conversion: conversion,
      cancelled: cancelled,
      progress: progress,
    );
    calls.add(call);
    return work(call);
  }

  @override
  Future<List<AudioFile>> recent() => history();

  @override
  Future<void> share(List<AudioFile> copies, ShareOrigin origin) async =>
      shared.add(copies);

  @override
  Future<void> discard(AudioFile file) async => discarded.add(file.name);
}

typedef MergeCall = ({
  AudioMerge job,
  bool Function() cancelled,
  void Function(double? fraction) progress,
  void Function() committing,
});

class TestMerger implements AudioMerger {
  Future<ConvertSelection> Function() next = () async => (
    sources: [testSong('a.flac'), testSong('b.mp3')],
    failed: 0,
    failure: null,
    limited: false,
  );
  Future<AudioFile> Function(MergeCall call) work = (_) async => testClip;
  Future<List<AudioFile>> Function() history = () async => const [];
  final picks = <({int limit, Set<String> kept})>[];
  final calls = <MergeCall>[];
  final shared = <AudioFile>[];
  final discarded = <String>[];

  @override
  Future<ConvertSelection> pick({
    required int limit,
    Set<String> kept = const {},
  }) {
    picks.add((limit: limit, kept: kept));
    return next();
  }

  @override
  Future<AudioFile> merge(
    AudioMerge job, {
    required bool Function() cancelled,
    required void Function(double? fraction) progress,
    required void Function() committing,
  }) {
    final call = (
      job: job,
      cancelled: cancelled,
      progress: progress,
      committing: committing,
    );
    calls.add(call);
    return work(call);
  }

  @override
  Future<List<AudioFile>> recent() => history();

  @override
  Future<void> share(AudioFile copy, ShareOrigin origin) async =>
      shared.add(copy);

  @override
  Future<void> discard(AudioFile file) async => discarded.add(file.name);
}

class TestInspector implements LinkInspector {
  TestInspector([this.found = const []]);
  List<RemoteFile> found;
  DownloadFailure? error;
  final asked = <DownloadLink>[];

  /// Holds the answer back until completed.
  Completer<void>? gate;

  @override
  Future<RemoteFile> file(DownloadLink link) async =>
      (await videos(link)).single;

  @override
  Future<List<RemoteFile>> videos(DownloadLink link) async {
    asked.add(link);
    await gate?.future;
    if (error case final error?) throw error;
    return found;
  }
}

/// Keeps downloads in memory. Tests move them along with [set] and [finish].
class TestDownloads implements Downloads {
  TestDownloads({Map<DownloadKind, List<SavedDownload>>? saved})
    : saved = saved ?? {};
  final Map<DownloadKind, List<SavedDownload>> saved;
  final calls = <String>[];
  final taps = StreamController<DownloadKind>.broadcast();
  final _changes = StreamController<void>.broadcast();
  final _finished = StreamController<DownloadKind>.broadcast();
  DownloadNotices? notices;

  /// Whether the notifications had texts before downloads were picked up.
  bool? localizedFirst;
  DownloadFailure? error;
  bool? placed = true;

  @override
  List<Download> active = const [];
  @override
  Stream<void> get changes => _changes.stream;
  @override
  Stream<DownloadKind> get finished => _finished.stream;
  @override
  Stream<DownloadKind> get opened => taps.stream;

  void set(List<Download> next) {
    active = next;
    _changes.add(null);
  }

  void finish(Download download, SavedDownload file) {
    set([
      for (final other in active)
        if (other.id != download.id) other,
    ]);
    saved[download.kind] = [file, ...?saved[download.kind]];
    _finished.add(download.kind);
  }

  @override
  Future<void> localize(DownloadNotices notices) async =>
      this.notices = notices;

  @override
  Future<void> initialize() async {
    localizedFirst ??= notices != null;
    if (error case final error?) throw error;
  }

  @override
  Future<void> start(RemoteFile file, DownloadKind kind) async {
    if (error case final error?) throw error;
    calls.add('start ${file.name}');
    set([
      Download(
        id: file.name,
        kind: kind,
        name: file.name,
        bytes: file.bytes,
        resumable: file.resumable,
      ),
      ...active,
    ]);
  }

  @override
  Future<void> pause(String id) async => calls.add('pause $id');
  @override
  Future<void> resume(String id) async => calls.add('resume $id');
  @override
  Future<void> cancel(String id) async {
    calls.add('cancel $id');
    set([
      for (final other in active)
        if (other.id != id) other,
    ]);
  }

  @override
  Future<List<SavedDownload>> recent(DownloadKind kind) async => [
    ...?saved[kind],
  ];
  @override
  Future<void> share(SavedDownload file, ShareOrigin origin) async =>
      calls.add('share ${file.name}');
  @override
  Future<bool> saveToDevice(SavedDownload file) async {
    calls.add('place ${file.name}');
    return placed ?? (throw const FormatException());
  }
}

/// A fixed day and repeatable random numbers.
class TestDevice extends DeviceValues {
  TestDevice([DateTime? time]) : time = time ?? DateTime(2026, 12, 22, 9);
  DateTime time;

  @override
  final Random random = Random(7);

  @override
  DateTime now() => time;
}

class TestClipboard implements SecretClipboard {
  final copied = <String>[];
  bool fails = false;

  @override
  Future<void> copy(String secret) async {
    if (fails) throw PlatformException(code: 'clipboard');
    copied.add(secret);
  }
}

typedef ReadCall = ({
  Photo photo,
  bool Function() cancelled,
  void Function(double fraction) progress,
});

class TestImageTexts implements ImageTextRepository {
  Future<String> Function(ReadCall call) work = (_) async => 'مرحبا\nHello';
  Future<List<SavedText>> Function() history = () async => const [];
  Object? saveError;
  final saved = <String>[];
  final shared = <SavedText>[];
  final sharedTexts = <String>[];

  @override
  Future<String> read(
    Photo photo, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
  }) => work((photo: photo, cancelled: cancelled, progress: progress));

  @override
  Future<SavedText> save(String text) async {
    if (saveError case final error?) throw error;
    saved.add(text);
    final name = 'toolix-${saved.length}.txt';
    return (name: name, path: '/documents/$name', bytes: text.length);
  }

  @override
  Future<List<SavedText>> recent() => history();

  @override
  Future<void> share(SavedText file, ShareOrigin origin) async =>
      shared.add(file);

  @override
  Future<void> shareText(String text, ShareOrigin origin) async =>
      sharedTexts.add(text);
}

const majed = Voice(
  id: 'majed',
  language: 'ar-001',
  languageName: 'Arabic',
  name: 'Majed',
  quality: 1,
);
const samantha = Voice(
  id: 'samantha',
  language: 'en-US',
  languageName: 'English (United States)',
  name: 'Samantha',
  quality: 1,
);

/// Named only by a code, as on Android.
const coded = Voice(
  id: 'en-us-x-iob-local',
  language: 'en-US',
  languageName: 'English (United States)',
  quality: 1,
);

typedef SpeakCall = ({
  SpeechRequest request,
  bool Function() cancelled,
  void Function(double fraction) progress,
});

class TestSpeeches implements SpeechRepository {
  Future<List<Voice>> Function() installed = () async => const [
    majed,
    samantha,
    coded,
  ];
  Future<AudioSource> Function(SpeakCall call) work = (_) async => testSound(
    name: 'speech.wav',
    duration: const Duration(seconds: 10),
    container: SoundContainer.wav,
  );
  Future<AudioFile> Function(ClipFormat format) saving = (format) async => (
    name: 'toolix-1.${format.extension}',
    path: '/documents/toolix-1/toolix-1.${format.extension}',
    bytes: 160000,
  );
  Future<List<AudioFile>> Function() history = () async => const [];
  bool settingsOpen = true;
  final requests = <SpeechRequest>[];
  final discarded = <AudioSource>[];
  final shared = <AudioFile>[];
  int settings = 0;
  int releases = 0;

  @override
  bool hasVoiceSettings = true;

  @override
  Future<List<Voice>> voices(String language) => installed();

  @override
  Future<AudioSource> speak(
    SpeechRequest request, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
  }) {
    requests.add(request);
    return work((request: request, cancelled: cancelled, progress: progress));
  }

  @override
  Future<AudioFile> save(
    AudioSource speech,
    ClipFormat format, {
    required bool Function() cancelled,
    required void Function(double? fraction) progress,
  }) => saving(format);

  @override
  Future<void> discard(AudioSource speech) async => discarded.add(speech);

  @override
  Future<List<AudioFile>> recent() => history();

  @override
  Future<void> share(AudioFile copy, ShareOrigin origin) async =>
      shared.add(copy);

  @override
  Future<bool> openVoiceSettings() async {
    settings++;
    return settingsOpen;
  }

  @override
  Future<void> release() async => releases++;
}

SpokenSound spoken({
  String name = 'note.m4a',
  Duration duration = const Duration(seconds: 65),
  bool recorded = false,
}) => (
  name: name,
  path: '/picked/$name',
  bytes: 480000,
  duration: duration,
  recorded: recorded,
);

typedef ListenCall = ({
  SpokenSound sound,
  SpokenLanguage language,
  bool Function() cancelled,
  void Function(double fraction) progress,
  void Function(String text) heard,
});

class TestTranscripts implements TranscriptRepository {
  Future<SpokenSound?> Function() next = () async => spoken();
  Future<String> Function(ListenCall call) work = (call) async =>
      call.language == SpokenLanguage.arabic ? 'مرحبا بكم' : 'Hello there';
  Future<List<SavedText>> Function() history = () async => const [];
  Object? saveError;
  final heard = <(SpokenSound, SpokenLanguage)>[];
  final discarded = <SpokenSound>[];
  final saved = <String>[];
  final shared = <SavedText>[];
  final sharedTexts = <String>[];

  @override
  Future<SpokenSound?> pick() => next();

  @override
  Future<String> listen(
    SpokenSound sound,
    SpokenLanguage language, {
    required bool Function() cancelled,
    required void Function(double fraction) progress,
    required void Function(String text) heard,
  }) {
    this.heard.add((sound, language));
    return work((
      sound: sound,
      language: language,
      cancelled: cancelled,
      progress: progress,
      heard: heard,
    ));
  }

  @override
  Future<void> discard(SpokenSound sound) async => discarded.add(sound);

  @override
  Future<SavedText> save(String text) async {
    if (saveError case final error?) throw error;
    saved.add(text);
    final name = 'toolix-${saved.length}.txt';
    return (name: name, path: '/documents/$name', bytes: text.length);
  }

  @override
  Future<List<SavedText>> recent() => history();

  @override
  Future<void> share(SavedText file, ShareOrigin origin) async =>
      shared.add(file);

  @override
  Future<void> shareText(String text, ShareOrigin origin) async =>
      sharedTexts.add(text);
}

class TestRecorder implements SpeechRecorder {
  Future<void> Function() starting = () async {};
  ({Duration time, double level})? now = (
    time: const Duration(seconds: 3),
    level: .5,
  );
  Object? stopError;
  int starts = 0, stops = 0, cancels = 0, settings = 0;

  @override
  Future<void> start() {
    starts++;
    return starting();
  }

  @override
  Future<({Duration time, double level})?> status() async => now;

  @override
  Future<SpokenSound> stop() async {
    stops++;
    if (stopError case final error?) throw error;
    return spoken(
      name: '',
      duration: const Duration(seconds: 3),
      recorded: true,
    );
  }

  @override
  Future<void> cancel() async => cancels++;

  @override
  Future<void> openSettings() async => settings++;
}

SavedFile savedFile(
  String name, {
  String operation = 'image.compress',
  int bytes = 1000,
  DateTime? created,
}) => (
  operation: operation,
  name: name,
  path: '/documents/toolix-$name/$name',
  preview: null,
  bytes: bytes,
  created: created ?? DateTime.utc(2026, 12, 23, 10, 30),
);

class TestSavedFiles implements SavedFiles {
  TestSavedFiles([List<SavedFile> files = const []]) : files = [...files];
  final List<SavedFile> files;
  final _changes = StreamController<void>.broadcast();
  final stuck = <String>{};
  final opened = <SavedFile>[];
  final shared = <List<SavedFile>>[];
  final exported = <SavedFile>[];
  Object? loadError;
  Object? openError;
  bool places = true;
  int reads = 0;

  void add(SavedFile file) {
    files.insert(0, file);
    _changes.add(null);
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<SavedFile>> all() async {
    reads++;
    if (loadError case final error?) throw error;
    return List.unmodifiable(files);
  }

  @override
  Future<void> open(SavedFile file) async {
    if (openError case final error?) throw error;
    opened.add(file);
  }

  @override
  Future<void> share(List<SavedFile> files, ShareOrigin origin) async =>
      shared.add(files);

  @override
  Future<bool> saveToDevice(SavedFile file) async {
    exported.add(file);
    return places;
  }

  @override
  Future<void> delete(SavedFile file) async {
    if (stuck.contains(file.name)) throw StateError('stuck');
    files.remove(file);
    _changes.add(null);
  }
}

class TestDetails implements DeviceDetails {
  DeviceFacts facts = const DeviceFacts(
    model: 'iPhone 13 mini',
    code: 'iPhone14,4',
    manufacturer: 'Apple',
    system: 'iOS 26.2',
  );
  BatteryFacts power = const BatteryFacts(
    level: 80,
    state: ChargeState.unplugged,
    saver: false,
  );
  StorageFacts space = const StorageFacts(
    total: 128000000000,
    available: 32000000000,
  );
  ScreenFacts display = const ScreenFacts(
    panel: (width: 1080, height: 2340),
    drawn: (width: 1125, height: 2436),
    ratio: 3,
    refresh: 60,
  );
  Object? error;
  int reads = 0;
  final changed = StreamController<void>.broadcast();

  Future<T> _answer<T>(T value) async {
    reads++;
    if (error case final error?) throw error;
    return value;
  }

  @override
  Future<DeviceFacts> device() => _answer(facts);
  @override
  Future<BatteryFacts> battery() => _answer(power);
  @override
  Future<StorageFacts> storage() => _answer(space);
  @override
  Future<ScreenFacts> screen() => _answer(display);
  @override
  Stream<void> batteryChanges() => changed.stream;
}

class TestMotion implements DeviceMotion {
  final force = StreamController<MotionReading>.broadcast();
  final spin = StreamController<MotionReading>.broadcast();
  final heading = StreamController<Heading>.broadcast();

  /// Thrown by every stream when set.
  Object? error;

  Stream<T> _follow<T>(StreamController<T> readings) => switch (error) {
    final error? => Stream.error(error),
    null => readings.stream,
  };

  @override
  Stream<MotionReading> accelerometer() => _follow(force);
  @override
  Stream<MotionReading> gyroscope() => _follow(spin);
  @override
  Stream<Heading> compass() => _follow(heading);
}

class MemoryWorkflows implements WorkflowRepository {
  MemoryWorkflows([List<Workflow>? saved]) : saved = saved ?? [];
  final List<Workflow> saved;
  bool fail = false;
  Future<Workflow?> Function() file = () async => null;
  final shared = <Workflow>[];

  @override
  Future<List<Workflow>> all() async {
    if (fail) throw StateError('unavailable');
    return [...saved];
  }

  @override
  Future<Workflow> save(Workflow workflow) async {
    if (fail) throw StateError('unavailable');
    final index = saved.indexWhere((other) => other.id == workflow.id);
    if (index >= 0) return saved[index] = workflow;
    if (saved.length >= workflowLimit) throw WorkflowFailure.full;
    saved.add(workflow.withId('${saved.length + 1}'));
    return saved.last;
  }

  @override
  Future<void> remove(Workflow workflow) async {
    if (fail) throw StateError('unavailable');
    saved.removeWhere((other) => other.id == workflow.id);
  }

  @override
  Future<Workflow?> open() => file();

  @override
  Future<void> share(Workflow workflow, ShareOrigin origin) async {
    if (fail) throw StateError('unavailable');
    shared.add(workflow);
  }
}

typedef RunnerCall = ({
  PhotoJob job,
  int? maxBytes,
  String? folder,
  bool Function() cancelled,
});

class TestRunner implements WorkflowRunner {
  final calls = <RunnerCall>[];

  /// Returns the final dimensions, or throws.
  Future<PixelSize> Function(RunnerCall call) work = (call) async =>
      call.job.size;
  Future<void> Function() packing = () async {};
  final packed = <List<SavedPhoto>>[];
  final sharedPacks = <SavedPhoto>[];
  var opened = 0;
  final closed = <String>[];

  @override
  Future<WorkflowCopy> process(
    Photo source,
    PhotoJob job, {
    int? maxBytes,
    String? folder,
    required bool Function() cancelled,
    required void Function(double fraction) saving,
  }) async {
    final call = (
      job: job,
      maxBytes: maxBytes,
      folder: folder,
      cancelled: cancelled,
    );
    calls.add(call);
    saving(.5);
    final size = await work(call);
    if (cancelled()) throw PhotoFailure.cancelled;
    final name = 'toolix-${calls.length}.${job.format.extension}';
    return (
      file: (
        name: name,
        path: '${folder ?? '/documents'}/$name',
        bytes: 150000 + calls.length,
      ),
      size: size,
    );
  }

  @override
  Future<String> openFolder() async => '/draft/${++opened}';

  @override
  Future<void> closeFolder(String folder) async => closed.add(folder);

  @override
  Future<SavedPhoto> pack(
    List<SavedPhoto> images, {
    required bool Function() cancelled,
    required void Function(double fraction) saving,
  }) async {
    await packing();
    if (cancelled()) throw PhotoFailure.cancelled;
    packed.add(images);
    return (
      name: 'toolix-9.zip',
      path: '/documents/toolix-9.zip',
      bytes: 450000,
    );
  }

  @override
  Future<void> sharePack(SavedPhoto pack, ShareOrigin origin) async =>
      sharedPacks.add(pack);
}
