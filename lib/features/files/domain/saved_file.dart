import 'package:mime/mime.dart';

import '../../images/domain/photo.dart' show ShareOrigin;

enum FileKind { image, video, audio, pdf, text, other }

enum FileOrder { newest, largest }

/// A copy that a tool saved in the app.
typedef SavedFile = ({
  /// The tool's name in history.
  String operation,
  String name,
  String path,

  /// A picture the app can draw, for formats it can't.
  String? preview,
  int bytes,
  DateTime created,
});

FileKind kindOf(String name) => switch (lookupMimeType(name)) {
  'application/pdf' => FileKind.pdf,
  final type? => switch (type.split('/').first) {
    'image' => FileKind.image,
    'video' => FileKind.video,
    'audio' => FileKind.audio,
    'text' => FileKind.text,
    _ => FileKind.other,
  },
  null => FileKind.other,
};

enum OpenFailure implements Exception {
  /// Nothing on the device shows this format.
  noApp,
  failed,
}

/// Everything the tools saved. The files stay on the device.
abstract interface class SavedFiles {
  /// Fires after a file was saved or deleted.
  Stream<void> get changes;

  /// Every saved file that still exists, newest first.
  Future<List<SavedFile>> all();

  /// Shows a file in the system's viewer or another app. Throws an
  /// [OpenFailure].
  Future<void> open(SavedFile file);
  Future<void> share(List<SavedFile> files, ShareOrigin origin);

  /// Copies a file to where the user chooses. False when they cancel.
  Future<bool> saveToDevice(SavedFile file);

  /// Deletes a file for good.
  Future<void> delete(SavedFile file);
}
