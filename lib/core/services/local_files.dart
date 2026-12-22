import 'dart:io';

import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'errors.dart';
import 'history.dart';

@lazySingleton
class AppDirectories {
  Future<Directory> temporary() => getTemporaryDirectory();
  Future<Directory> documents() => getApplicationDocumentsDirectory();
}

/// A single app-scoped worker slot. Cancellation is cooperative.
@lazySingleton
class LocalFiles {
  LocalFiles(this._paths, this._history);
  final AppDirectories _paths;
  final HistoryStore _history;
  bool _busy = false;
  Future<void>? _swept;

  // Only these prefixes are ever swept. Finished outputs never carry them.
  static const _scratch = 'toolix-work-';
  static const _partial = 'toolix-part-';

  Future<T> withWorkspace<T>(
    Future<T> Function(Directory scratch) operation,
  ) async {
    if (_busy) throw AppFailure.busy;
    _busy = true;
    try {
      final temporary = await _paths.temporary();
      await (_swept ??= _clean(temporary));
      final scratch = await temporary.createTemp(_scratch);
      try {
        return await operation(scratch);
      } finally {
        await _discard(scratch);
      }
    } on FileSystemException catch (error) {
      throw AppFailure.from(error);
    } finally {
      _busy = false;
    }
  }

  /// A folder for work that outlives one job, such as a recording. Its owner
  /// deletes it. The next launch removes it if the app is killed.
  Future<Directory> createDraft() async {
    final temporary = await _paths.temporary();
    // Later, the first job would remove this folder too.
    await (_swept ??= _clean(temporary));
    return temporary.createTemp(_scratch);
  }

  /// A unique parent prevents name collisions. Store only a relative path
  /// because iOS can move the app's documents directory between launches.
  Future<File> save({
    required String operation,
    required String name,
    required Stream<List<int>> chunks,
    File? preview,
    bool Function()? isCancelled,
    void Function(int bytes)? onProgress,
    void Function()? onCommitting,
  }) async {
    if (name.trim().isEmpty ||
        name == '.' ||
        name == '..' ||
        name.contains(RegExp(r'[/\\\x00]'))) {
      throw AppFailure.unsupported;
    }
    void checkCancelled() {
      if (isCancelled?.call() ?? false) throw AppFailure.cancelled;
    }

    checkCancelled();
    Directory? folder;
    try {
      final root = await _paths.documents();
      folder = await root.createTemp(_partial);
      final sink = await File(p.join(folder.path, name))
          .open(mode: FileMode.writeOnly);
      var bytes = 0;
      try {
        await for (final chunk in chunks) {
          checkCancelled();
          await sink.writeFrom(chunk);
          bytes += chunk.length;
          onProgress?.call(bytes);
        }
      } finally {
        await sink.close();
      }
      checkCancelled();
      if (preview != null) {
        await preview.copy(p.join(folder.path, '$name.preview.png'));
        checkCancelled();
      }
      onCommitting?.call();
      // Renaming marks the output as complete, so an interrupted write is
      // always recognizable and a finished copy is never swept.
      folder = await folder.rename(
        p.join(
          root.path,
          p.basename(folder.path).replaceFirst(_partial, 'toolix-'),
        ),
      );
      final output = File(p.join(folder.path, name));
      await _history.record((
        operation: operation,
        output: p.relative(output.path, from: root.path),
        bytes: bytes,
        created: DateTime.now().toUtc(),
      ));
      return output;
    } catch (error) {
      if (folder != null) await _discard(folder);
      throw AppFailure.from(error);
    }
  }

  /// Moves a finished [file] from the app's own storage into its saved files,
  /// without a second copy on disk. The file stays in place on failure.
  Future<File> adopt({required String operation, required File file}) async {
    final root = await _paths.documents();
    // Never the partial prefix: a sweep may run at the same time.
    final folder = await root.createTemp('toolix-');
    final output = File(p.join(folder.path, p.basename(file.path)));
    try {
      final bytes = await file.length();
      await file.rename(output.path);
      try {
        await _history.record((
          operation: operation,
          output: p.relative(output.path, from: root.path),
          bytes: bytes,
          created: DateTime.now().toUtc(),
        ));
      } catch (_) {
        await output.rename(file.path);
        rethrow;
      }
      return output;
    } catch (error) {
      await _discard(folder);
      throw AppFailure.from(error);
    }
  }

  /// Deletes a saved copy and its history entry. [output] is the relative
  /// path that history holds.
  Future<void> remove(String output) async {
    final parts = p.split(output);
    // Every copy has a folder of its own. Nothing else is ever deleted.
    if (parts.length != 2 ||
        !parts.first.startsWith('toolix-') ||
        parts.first.startsWith(_scratch) ||
        parts.last == '..' ||
        parts.last == '.') {
      throw AppFailure.unsupported;
    }
    final root = await _paths.documents();
    final folder = Directory(p.join(root.path, parts.first));
    try {
      if (await folder.exists()) {
        // Renaming hides all of it at once. If the app is killed now, the
        // next launch sweeps the rest.
        final name = parts.first.replaceFirst('toolix-', _partial);
        await _discard(await folder.rename(p.join(root.path, name)));
      }
      await _history.remove(output);
    } catch (error) {
      throw AppFailure.from(error);
    }
  }

  /// Remove a picker's private copy. Anything outside the app's temporary
  /// directory could be an original and is left alone.
  Future<void> discardTemporary(String path) async {
    try {
      final root = await (await _paths.temporary()).resolveSymbolicLinks();
      final file = File(await File(path).resolveSymbolicLinks());
      if (p.isWithin(root, file.path)) await file.delete();
    } on FileSystemException {
      // Already evicted by the OS.
    }
  }

  /// Remove a copy made by the system file picker (file_picker).
  Future<void> discardPicked(String path) async {
    if (!Platform.isIOS) return discardTemporary(path);
    final file = File(path);
    try {
      // Darwin gives each pick a private subdirectory outside the app cache.
      final root = p.join(Directory.systemTemp.path, 'flutter_file_picker');
      if (p.equals(
        await file.parent.parent.resolveSymbolicLinks(),
        await Directory(root).resolveSymbolicLinks(),
      )) {
        await file.delete();
        await file.parent.delete();
      }
    } on FileSystemException {
      // The OS may have evicted the temporary copy.
    }
  }

  /// Clear what a killed process left behind, once, before the first job.
  Future<void> _clean(Directory temporary) async {
    await _sweep(temporary, _scratch);
    await _sweep(await _paths.documents(), _partial);
  }

  Future<void> _sweep(Directory root, String prefix) async {
    try {
      await for (final entry in root.list(followLinks: false)) {
        if (entry is Directory && p.basename(entry.path).startsWith(prefix)) {
          await _discard(entry);
        }
      }
    } on FileSystemException {
      // Cleanup is best effort and must not block new work.
    }
  }

  Future<void> _discard(Directory folder) async {
    try {
      await folder.delete(recursive: true);
    } on FileSystemException {
      // The OS may already have evicted a temporary directory. Never retry
      // against a parent directory or mask the original operation's error.
    }
  }
}
