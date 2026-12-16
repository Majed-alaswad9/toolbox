import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef PickedPhoto = ({String path, String? name});

/// Hands over a private copy of the file the platform delivers.
///
/// On iOS image_picker decodes and re-encodes every photo. The native picker
/// avoids that step. iOS can still re-encode some JPEGs before delivery.
@lazySingleton
class PhotoPicker {
  static const _channel = MethodChannel('com.ma.toolix/photos');
  final _android = ImagePicker();

  Future<PickedPhoto?> pick() async {
    if (Platform.isAndroid) {
      return _picked(
        await _android.pickImage(
          source: ImageSource.gallery,
          requestFullMetadata: false,
        ),
      );
    }
    final reply = await _channel.invokeMapMethod<String, String?>('pick');
    return reply == null ? null : (path: reply['path']!, name: reply['name']);
  }

  /// Reaches formats the photo library does not hold, such as SVG and TIFF.
  Future<PickedPhoto?> pickFile() async {
    final file = await FilePicker.pickFile();
    if (file == null) return null;
    final path = file.path;
    if (path == null) throw const FormatException();
    if (!Platform.isIOS) return (path: path, name: file.name);
    // The plugin's folder is outside the directory we clean. The native
    // picker's prefix also covers a copy left behind by a killed process.
    final copy = File(path);
    final caches = await getTemporaryDirectory();
    final moved = await copy.rename(
      p.join(
        caches.path,
        'toolix-pick-${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    await copy.parent.delete();
    return (path: moved.path, name: file.name);
  }

  /// Android can end the app while its picker is open.
  Future<PickedPhoto?> recover() async {
    if (!Platform.isAndroid) return null;
    final lost = await _android.retrieveLostData();
    if (lost.exception case final error?) throw error;
    return _picked(lost.file ?? lost.files?.firstOrNull);
  }

  static PickedPhoto? _picked(XFile? file) =>
      file == null ? null : (path: file.path, name: file.name);
}
