import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

/// Writes [files] to a new ZIP at [target] as image-01, image-02 and so on,
/// then reads all of it back. Images are compressed already, so they are
/// stored as they are. Synchronous, so run it in an isolate.
void writeImageZip(List<String> files, String target) {
  final digits = '${files.length}'.length.clamp(2, 9);
  final names = [
    for (final (index, path) in files.indexed)
      'image-${'${index + 1}'.padLeft(digits, '0')}${p.extension(path)}',
  ];
  final encoder = ZipFileEncoder()..create(target, level: ZipFileEncoder.store);
  for (final (index, path) in files.indexed) {
    encoder.addFileSync(File(path), names[index]);
  }
  encoder.closeSync();
  final input = InputFileStream(target);
  try {
    // Verifying compares every checksum with the content.
    final archive = ZipDecoder().decodeStream(input, verify: true);
    final entries = archive.files;
    if (entries.length != files.length) {
      throw const FormatException('Entries are missing');
    }
    for (final (index, entry) in entries.indexed) {
      if (entry.name != names[index] ||
          entry.size != File(files[index]).lengthSync()) {
        throw const FormatException('An entry differs');
      }
    }
  } finally {
    input.closeSync();
  }
}
