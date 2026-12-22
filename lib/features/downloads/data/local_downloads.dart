import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show Rect;

import 'package:injectable/injectable.dart';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/services/errors.dart';
import '../../../core/services/device_saver.dart';
import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../../videos/data/video_container.dart';
import '../domain/download.dart';
import 'download_engine.dart';

/// Follows the engine's transfers, checks each finished file and moves it to
/// the app's saved files and history.
@LazySingleton(as: Downloads, dispose: closeDownloads)
class LocalDownloads implements Downloads {
  LocalDownloads(
    this._engine,
    this._files,
    this._history,
    this._paths,
    this._saver,
  );
  final DownloadEngine _engine;
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;
  final DeviceSaver _saver;

  final _active = <String, Download>{};

  /// Jobs that left the list during this launch.
  final _dropped = <String>{};
  final _changes = StreamController<void>.broadcast();
  final _finished = StreamController<DownloadKind>.broadcast();
  StreamSubscription<EngineUpdate>? _updates;
  Future<void>? _opening;

  /// News that arrived before [initialize] knew the job.
  Map<String, EngineUpdate>? _early;

  @override
  List<Download> get active => [..._active.values.toList().reversed];

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Stream<DownloadKind> get finished => _finished.stream;

  @override
  Stream<DownloadKind> get opened => _engine.taps;

  @override
  Future<void> localize(DownloadNotices notices) => _engine.localize(notices);

  @override
  Future<void> initialize() => _opening ??= _open();

  Future<void> _open() async {
    try {
      final early = _early = {};
      _updates ??= _engine.updates.listen(_apply);
      final jobs = await _engine.open();
      _early = null;
      for (final (job, update) in jobs) {
        _active[job.id] = Download(
          id: job.id,
          kind: job.kind,
          name: job.name,
          bytes: job.bytes,
          resumable: job.resumable,
        );
        _apply(early[job.id] ?? update);
      }
    } catch (_) {
      _early = null;
      _opening = null;
      throw DownloadFailure.failed;
    }
  }

  void _apply(EngineUpdate update) {
    final download = _active[update.id];
    if (download == null) {
      if (update.status == null) return;
      // The engine stores this news too, which brings back the record.
      if (_dropped.contains(update.id)) {
        unawaited(_forget(update.id));
      } else {
        _early?[update.id] = update;
      }
      return;
    }
    // The file is already here. Late news no longer matters.
    if (download.status == DownloadStatus.saving) return;
    switch (update.status) {
      case null:
        if (download.status == DownloadStatus.failed) return;
        _set(
          download.update(
            progress: update.progress,
            speed: update.speed,
            remaining: update.remaining,
          ),
        );
      case EngineStatus.waiting:
        _set(download.update(status: DownloadStatus.waiting));
      case EngineStatus.running:
        _set(
          download.update(
            status: DownloadStatus.running,
            progress: update.progress,
          ),
        );
      case EngineStatus.paused:
        _set(
          download.update(
            status: DownloadStatus.paused,
            progress: update.progress,
          ),
        );
      case EngineStatus.retrying:
        _set(download.update(status: DownloadStatus.retrying));
      case EngineStatus.failed:
        _set(
          download.update(
            status: DownloadStatus.failed,
            failure: update.failure ?? DownloadFailure.failed,
          ),
        );
      case EngineStatus.cancelled:
        unawaited(_drop(update.id));
      case EngineStatus.complete:
        unawaited(_finish(download));
    }
  }

  void _set(Download download) {
    _active[download.id] = download;
    _changes.add(null);
  }

  Future<void> _drop(String id) async {
    _active.remove(id);
    _changes.add(null);
    await _forget(id);
  }

  Future<void> _forget(String id) async {
    _dropped.add(id);
    try {
      await _engine.forget(id);
    } catch (_) {
      // The record is dropped the next time the app opens.
    }
  }

  Future<void> _finish(Download download) async {
    _set(download.update(status: DownloadStatus.saving, progress: 1));
    try {
      final file = await _engine.file(download.id);
      await _check(download, file);
      await _files.adopt(operation: download.kind.operation, file: file);
    } catch (error) {
      _set(
        download.update(
          status: DownloadStatus.failed,
          failure: switch (error) {
            DownloadFailure() => error,
            _ when AppFailure.from(error) == AppFailure.storageFull =>
              DownloadFailure.storageFull,
            _ => DownloadFailure.failed,
          },
        ),
      );
      return;
    }
    await _drop(download.id);
    _finished.add(download.kind);
  }

  static Future<void> _check(Download download, File file) async {
    final expected = download.bytes;
    if (expected != null && await file.length() != expected) {
      await file.delete();
      throw DownloadFailure.incomplete;
    }
    if (download.kind != DownloadKind.video) return;
    // An expired link can answer with a page instead of the video.
    final stream = await file.open();
    final List<int> head;
    try {
      head = await stream.read(4096);
    } finally {
      await stream.close();
    }
    if (videoFormat(head) == null) {
      await file.delete();
      throw DownloadFailure.notVideo;
    }
  }

  @override
  Future<void> start(RemoteFile file, DownloadKind kind) async {
    await initialize();
    final id =
        '${DateTime.now().microsecondsSinceEpoch}'
        '-${Random().nextInt(1 << 32).toRadixString(36)}';
    _set(
      Download(
        id: id,
        kind: kind,
        name: file.name,
        bytes: file.bytes,
        resumable: file.resumable,
      ),
    );
    try {
      await _engine.start((
        id: id,
        kind: kind,
        url: file.url,
        name: file.name,
        bytes: file.bytes,
        resumable: file.resumable,
      ));
    } catch (_) {
      await _drop(id);
      throw DownloadFailure.failed;
    }
    // Cancelled while the system asked about notifications.
    if (!_active.containsKey(id)) {
      await _engine.cancel(id);
      await _engine.forget(id);
    }
  }

  @override
  Future<void> pause(String id) async {
    if (_active[id]?.status.canPause ?? false) await _engine.pause(id);
  }

  @override
  Future<void> resume(String id) async {
    final download = _active[id];
    if (download == null ||
        download.status != DownloadStatus.paused &&
            download.status != DownloadStatus.failed) {
      return;
    }
    _set(download.update(status: DownloadStatus.waiting));
    try {
      await _engine.resume(id);
    } catch (_) {
      _set(
        download.update(
          status: DownloadStatus.failed,
          failure: DownloadFailure.failed,
        ),
      );
    }
  }

  @override
  Future<void> cancel(String id) async {
    final download = _active[id];
    if (download == null || download.status == DownloadStatus.saving) return;
    if (download.status != DownloadStatus.failed) {
      _active.remove(id);
      _changes.add(null);
      await _engine.cancel(id);
    }
    await _drop(id);
  }

  @override
  Future<List<SavedDownload>> recent(DownloadKind kind) async {
    final entries = await _history.recent(limit: 5, operation: kind.operation);
    final root = await _paths.documents();
    final files = <SavedDownload>[];
    for (final entry in entries) {
      final path = p.normalize(p.join(root.path, entry.output));
      if (!p.isWithin(root.path, path) || !await File(path).exists()) continue;
      files.add((name: p.basename(path), path: path, bytes: entry.bytes));
    }
    return List.unmodifiable(files);
  }

  @override
  Future<void> share(SavedDownload file, ShareOrigin origin) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: lookupMimeType(file.name))],
        sharePositionOrigin: Rect.fromLTWH(
          origin.x,
          origin.y,
          origin.width,
          origin.height,
        ),
      ),
    );
  }

  @override
  Future<bool> saveToDevice(SavedDownload file) => _saver.save(File(file.path));

  Future<void> close() async {
    await _updates?.cancel();
    await _changes.close();
    await _finished.close();
  }
}

Future<void> closeDownloads(Downloads downloads) =>
    (downloads as LocalDownloads).close();
