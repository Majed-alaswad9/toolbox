import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/photo.dart';

typedef PickedPhoto = ({String path, String? name});

/// Hands over a private copy of the file the platform delivers.
///
/// On iOS image_picker decodes and re-encodes every photo. The native picker
/// avoids that step. iOS can still re-encode some JPEGs before delivery.
@lazySingleton
class PhotoPicker {
  static const _channel = MethodChannel('com.ma.toolix/photos');
  final _plugin = ImagePicker();

  Future<PickedPhoto?> pick() async {
    if (Platform.isAndroid) {
      return _picked(
        await _plugin.pickImage(
          source: ImageSource.gallery,
          requestFullMetadata: false,
        ),
      );
    }
    final reply = await _channel.invokeMapMethod<String, String?>('pick');
    return reply == null ? null : (path: reply['path']!, name: reply['name']);
  }

  /// Takes a new photo with the system camera. The plugin's encoding is fine
  /// here, because there is no original to preserve.
  Future<PickedPhoto?> capture() async {
    final XFile? file;
    try {
      file = await _plugin.pickImage(
        source: ImageSource.camera,
        requestFullMetadata: false,
      );
    } on PlatformException catch (error) {
      throw switch (error.code) {
        'camera_access_denied' ||
        'camera_access_restricted' ||
        'no_available_camera' => PhotoFailure.noCamera,
        _ => PhotoFailure.read,
      };
    }
    if (file == null || !Platform.isIOS) return _picked(file);
    return (path: (await _claim(File(file.path), 0)).path, name: null);
  }

  /// Reaches formats the photo library does not hold, such as SVG and TIFF.
  Future<PickedPhoto?> pickFile() async {
    final file = await FilePicker.pickFile();
    return file == null ? null : (await _own([file])).single;
  }

  /// Up to [limit] photos from the library, in the order chosen. A null
  /// entry is a photo the system could not hand over.
  Future<List<PickedPhoto?>> pickMany(int limit) async {
    if (Platform.isAndroid) {
      final files = await _plugin.pickMultiImage(
        limit: limit,
        requestFullMetadata: false,
      );
      return [for (final file in files) _picked(file)];
    }
    final reply = await _channel.invokeListMethod<Object?>('pickMany', {
      'limit': limit,
    });
    return [
      for (final item in reply ?? const [])
        if (item case {'path': final String path})
          (path: path, name: item['name'] as String?)
        else
          null,
    ];
  }

  /// Several files. The system file picker has no limit of its own.
  Future<List<PickedPhoto>> pickFiles() async =>
      _own(await FilePicker.pickFiles());

  Future<List<PickedPhoto>> _own(List<PlatformFile> files) async {
    final picked = <PickedPhoto>[];
    for (final file in files) {
      final path = file.path;
      if (path == null) throw const FormatException();
      picked.add((path: path, name: file.name));
    }
    if (!Platform.isIOS) return picked;
    final moved = <PickedPhoto>[];
    final folders = <Directory>{};
    for (final (index, item) in picked.indexed) {
      final copy = File(item.path);
      folders.add(copy.parent);
      final target = await _claim(copy, index);
      moved.add((path: target.path, name: item.name));
    }
    for (final folder in folders) {
      try {
        await folder.delete();
      } on FileSystemException {
        // Not empty or already gone. Leave it to the plugin.
      }
    }
    return moved;
  }

  /// iOS plugins leave their files outside the directory we clean. The native
  /// picker's prefix also covers a copy left behind by a killed process.
  static Future<File> _claim(File copy, int index) async {
    final caches = await getTemporaryDirectory();
    return copy.rename(
      p.join(
        caches.path,
        'toolix-pick-${DateTime.now().microsecondsSinceEpoch}-$index',
      ),
    );
  }

  /// Android can end the app while its picker is open.
  Future<PickedPhoto?> recover() async => (await recoverMany()).firstOrNull;

  Future<List<PickedPhoto>> recoverMany() async {
    if (!Platform.isAndroid) return const [];
    final lost = await _plugin.retrieveLostData();
    if (lost.exception case final error?) throw error;
    return [
      for (final file in lost.files ?? [?lost.file]) _picked(file)!,
    ];
  }

  static PickedPhoto? _picked(XFile? file) =>
      file == null ? null : (path: file.path, name: file.name);
}
