import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;

/// Opens the system's save dialog for a file of any size. No permission is
/// needed, because the user picks the place.
@lazySingleton
class DeviceSaver {
  static const _channel = MethodChannel('com.ma.toolix/files');

  /// False when the user cancels.
  Future<bool> save(File file) async {
    if (Platform.isIOS) {
      return await _channel.invokeMethod<bool>('export', {'path': file.path}) ??
          false;
    }
    final name = p.basename(file.path);
    final place = await FilePicker.saveFileFromStream(
      fileName: name,
      data: file.openRead().map(
        (chunk) => chunk is Uint8List ? chunk : Uint8List.fromList(chunk),
      ),
      mimeType: lookupMimeType(name) ?? 'application/octet-stream',
    );
    return place != null;
  }
}
