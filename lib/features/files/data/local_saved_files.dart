import 'dart:io';

import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/services/device_saver.dart';
import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../domain/saved_file.dart';

@LazySingleton(as: SavedFiles)
class LocalSavedFiles implements SavedFiles {
  LocalSavedFiles(this._files, this._history, this._paths, this._saver);
  final LocalFiles _files;
  final HistoryStore _history;
  final AppDirectories _paths;
  final DeviceSaver _saver;
  static const _channel = MethodChannel('com.ma.toolix/files');

  @override
  Stream<void> get changes => _history.changes;

  @override
  Future<List<SavedFile>> all() async {
    final entries = await _history.all();
    final root = await _paths.documents();
    final files = <SavedFile>[];
    for (final entry in entries) {
      final path = p.normalize(p.join(root.path, entry.output));
      if (!p.isWithin(root.path, path) || !await File(path).exists()) continue;
      final name = p.basename(path);
      final preview = '$path.preview.png';
      files.add((
        operation: entry.operation,
        name: name,
        path: path,
        preview: kindOf(name) == FileKind.image && await File(preview).exists()
            ? preview
            : null,
        bytes: entry.bytes,
        created: entry.created,
      ));
    }
    return List.unmodifiable(files);
  }

  @override
  Future<void> open(SavedFile file) async {
    try {
      await _channel.invokeMethod<void>('open', {
        'path': file.path,
        'mime': lookupMimeType(file.name),
      });
    } on PlatformException catch (error) {
      throw error.code == 'noApp' ? OpenFailure.noApp : OpenFailure.failed;
    } on MissingPluginException {
      throw OpenFailure.failed;
    }
  }

  @override
  Future<void> share(List<SavedFile> files, ShareOrigin origin) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          for (final file in files)
            XFile(file.path, mimeType: lookupMimeType(file.name)),
        ],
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
  Future<bool> saveToDevice(SavedFile file) => _saver.save(File(file.path));

  @override
  Future<void> delete(SavedFile file) async {
    final root = await _paths.documents();
    await _files.remove(p.relative(file.path, from: root.path));
  }
}
