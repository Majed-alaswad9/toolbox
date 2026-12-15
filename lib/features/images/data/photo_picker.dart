import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:injectable/injectable.dart';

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
