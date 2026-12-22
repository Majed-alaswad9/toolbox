import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/download.dart';

/// A download as the engine stores it, so it survives a restart of the app.
typedef EngineJob = ({
  String id,
  DownloadKind kind,
  Uri url,
  String name,
  int? bytes,
  bool resumable,
});

enum EngineStatus {
  waiting,
  running,
  paused,
  retrying,
  complete,
  failed,
  cancelled,
}

/// News about one job. A null [status] only brings progress.
typedef EngineUpdate = ({
  String id,
  EngineStatus? status,
  double? progress,
  double? speed,
  Duration? remaining,
  DownloadFailure? failure,
});

/// Runs transfers outside the app's lifetime.
abstract interface class DownloadEngine {
  Stream<EngineUpdate> get updates;
  Stream<DownloadKind> get taps;

  /// Sets the notifications of new, continued and recovered jobs.
  Future<void> localize(DownloadNotices notices);

  /// Reconnects to the system and lists the jobs it still knows.
  Future<List<(EngineJob, EngineUpdate)>> open();
  Future<void> start(EngineJob job);
  Future<void> pause(String id);
  Future<void> resume(String id);
  Future<void> cancel(String id);

  /// Where a complete job's file is.
  Future<File> file(String id);

  /// Drops a job's record, with its link, and anything left of its file.
  Future<void> forget(String id);
}

/// `background_downloader`: a user-initiated job on Android 14 and later,
/// WorkManager before that, and a background URLSession on iOS.
@LazySingleton(as: DownloadEngine, dispose: closeEngine)
class BackgroundEngine implements DownloadEngine {
  final _updates = StreamController<EngineUpdate>.broadcast();
  final _taps = StreamController<DownloadKind>.broadcast();
  final _tasks = <String, Task>{};
  Future<void>? _asked;

  static const _folder = 'downloads';
  static final _partial = RegExp(
    r'^com\.bbflight\.background_downloader-?\d+$',
  );

  /// Transfers that run at the same time. More wait their turn.
  static const _together = 3;

  /// Megabytes that must stay free after a download.
  static const _spare = 50;

  FileDownloader get _downloader => FileDownloader();

  @override
  Stream<EngineUpdate> get updates => _updates.stream;

  @override
  Stream<DownloadKind> get taps => _taps.stream;

  /// Set per group, not per task: a task from an earlier launch comes back
  /// without its texts, and Android then runs it without a notification and
  /// as a job that power management may block.
  @override
  Future<void> localize(DownloadNotices notices) async {
    for (final kind in DownloadKind.values) {
      _downloader.configureNotificationForGroup(
        kind.name,
        running: runningNotice(notices, android: Platform.isAndroid),
        complete: TaskNotification(notices.complete, '{displayName}'),
        error: TaskNotification(notices.failed, '{displayName}'),
        // The Pause button only appears with this one.
        paused: TaskNotification(notices.paused, '{displayName}'),
        progressBar: true,
      );
    }
    await _downloader.configure(
      iOSConfig: (
        Config.localize,
        {
          'Cancel': notices.cancel,
          'Pause': notices.pause,
          'Resume': notices.resume,
        },
      ),
    );
  }

  /// Android updates the percentage and the time left. They come before the
  /// name, which can be long. Without a known size the percentage is empty
  /// and the time shows dashes. iOS can't update a notification.
  static TaskNotification runningNotice(
    DownloadNotices notices, {
    required bool android,
  }) => android
      ? TaskNotification(
          '${notices.running} {progress}',
          '${notices.left.replaceFirst(noticeTime, '{timeRemaining}')}'
              ' · {displayName}',
        )
      : TaskNotification(notices.running, '{displayName}');

  @override
  Future<List<(EngineJob, EngineUpdate)>> open() async {
    for (final kind in DownloadKind.values) {
      _downloader.registerCallbacks(
        group: kind.name,
        taskStatusCallback: _status,
        taskProgressCallback: _progress,
        taskNotificationTapCallback: (_, _) => _taps.add(kind),
      );
    }
    await _downloader.configure(
      globalConfig: [
        (Config.holdingQueue, (_together, null, null)),
        (Config.checkAvailableSpace, _spare),
      ],
      // The system gives up after 4 hours otherwise.
      iOSConfig: (Config.resourceTimeout, const Duration(hours: 24)),
    );
    await _downloader.start();
    final jobs = <(EngineJob, EngineUpdate)>[];
    for (final record in await _downloader.database.allRecords()) {
      final job = _job(record.task);
      if (job == null) continue;
      _tasks[job.id] = record.task;
      jobs.add((
        job,
        _update(
          record.task,
          record.status,
          record.exception,
          // Zero or less stands for a status.
          progress: record.progress > 0 ? record.progress : null,
        ),
      ));
    }
    if (jobs.isEmpty && Platform.isAndroid) {
      await clearPartials([
        await getApplicationSupportDirectory(),
        await getTemporaryDirectory(),
      ]);
    }
    return jobs;
  }

  /// Deletes partial files whose download is gone. Android starts a new one
  /// when a force stop comes before the engine noted the old one. Only safe
  /// while there are no jobs.
  static Future<void> clearPartials(List<Directory> folders) async {
    for (final folder in folders) {
      try {
        await for (final entry in folder.list(followLinks: false)) {
          if (entry is File && _partial.hasMatch(p.basename(entry.path))) {
            await entry.delete();
          }
        }
      } on FileSystemException {
        // Tried again at the next launch.
      }
    }
  }

  @override
  Future<void> start(EngineJob job) async {
    await (_asked ??= _askForNotifications());
    final task = DownloadTask(
      taskId: job.id,
      url: job.url.toString(),
      filename: job.name,
      // One folder each, so equal names never collide.
      directory: p.join(_folder, job.id),
      baseDirectory: BaseDirectory.applicationSupport,
      group: job.kind.name,
      updates: Updates.statusAndProgress,
      retries: 3,
      // A compressed transfer would hide the size and can't be continued.
      headers: const {'Accept-Encoding': 'identity'},
      transferHints: const {TransferHint.userInitiated, TransferHint.largeFile},
      metaData: jsonEncode({'bytes': job.bytes, 'resumable': job.resumable}),
      displayName: job.name,
    );
    _tasks[job.id] = task;
    if (!await _downloader.enqueue(task)) throw DownloadFailure.failed;
  }

  /// Asked once per launch, with the first download. A refusal only hides
  /// the notifications.
  Future<void> _askForNotifications() async {
    try {
      final permissions = _downloader.permissions;
      const type = PermissionType.notifications;
      if (await permissions.status(type) != PermissionStatus.granted) {
        await permissions.request(type);
      }
    } on Exception {
      // Downloads work without notifications.
    }
  }

  @override
  Future<void> pause(String id) async {
    if (_tasks[id] case final DownloadTask task) await _downloader.pause(task);
  }

  @override
  Future<void> resume(String id) async {
    final task = _tasks[id];
    if (task is! DownloadTask) throw DownloadFailure.failed;
    // Without a usable partial file it starts over.
    if (!await _downloader.resume(task) && !await _downloader.enqueue(task)) {
      throw DownloadFailure.failed;
    }
  }

  @override
  Future<void> cancel(String id) => _downloader.cancelTaskWithId(id);

  @override
  Future<File> file(String id) async {
    final task = _tasks[id];
    if (task == null) throw DownloadFailure.failed;
    return File(await task.filePath());
  }

  @override
  Future<void> forget(String id) async {
    final task = _tasks.remove(id);
    await _downloader.database.deleteRecordWithId(id);
    if (task == null) return;
    try {
      await File(await task.filePath()).parent.delete(recursive: true);
    } on FileSystemException {
      // It was never created.
    }
  }

  void _status(TaskStatusUpdate update) {
    // Late news about a forgotten job, so it can be forgotten again.
    _tasks[update.task.taskId] ??= update.task;
    _updates.add(_update(update.task, update.status, update.exception));
  }

  void _progress(TaskProgressUpdate update) {
    // Negative values repeat a status.
    if (update.progress < 0) return;
    _updates.add((
      id: update.task.taskId,
      status: null,
      progress: update.progress,
      speed: update.hasNetworkSpeed ? update.networkSpeed * 1000000 : null,
      remaining: update.hasTimeRemaining ? update.timeRemaining : null,
      failure: null,
    ));
  }

  static EngineUpdate _update(
    Task task,
    TaskStatus status,
    TaskException? error, {
    double? progress,
  }) => (
    id: task.taskId,
    status: switch (status) {
      TaskStatus.enqueued => EngineStatus.waiting,
      TaskStatus.running => EngineStatus.running,
      TaskStatus.paused => EngineStatus.paused,
      TaskStatus.waitingToRetry => EngineStatus.retrying,
      TaskStatus.complete => EngineStatus.complete,
      TaskStatus.canceled => EngineStatus.cancelled,
      TaskStatus.notFound || TaskStatus.failed => EngineStatus.failed,
    },
    progress: progress,
    speed: null,
    remaining: null,
    failure: switch (status) {
      TaskStatus.notFound => DownloadFailure.notFound,
      TaskStatus.failed => failureOf(error),
      _ => null,
    },
  );

  static DownloadFailure failureOf(TaskException? error) => switch (error) {
    TaskHttpException(httpResponseCode: 404 || 410) => DownloadFailure.notFound,
    TaskHttpException(httpResponseCode: 401 || 402 || 403 || 407 || 451) =>
      DownloadFailure.denied,
    TaskHttpException() => DownloadFailure.server,
    TaskConnectionException() => DownloadFailure.offline,
    TaskFileSystemException(:final description)
        when description.contains(
          RegExp('space|ENOSPC', caseSensitive: false),
        ) =>
      DownloadFailure.storageFull,
    _ => DownloadFailure.failed,
  };

  /// Null for a record this version can't read.
  static EngineJob? _job(Task task) {
    final kind = DownloadKind.values.asNameMap()[task.group];
    final url = Uri.tryParse(task.url);
    if (kind == null || url == null) return null;
    Object? data;
    try {
      data = jsonDecode(task.metaData);
    } on FormatException {
      return null;
    }
    if (data is! Map) return null;
    return (
      id: task.taskId,
      kind: kind,
      url: url,
      name: task.filename,
      bytes: data['bytes'] as int?,
      resumable: data['resumable'] == true,
    );
  }

  Future<void> close() async {
    for (final kind in DownloadKind.values) {
      _downloader.unregisterCallbacks(group: kind.name);
    }
    await _updates.close();
    await _taps.close();
  }
}

Future<void> closeEngine(DownloadEngine engine) =>
    (engine as BackgroundEngine).close();
