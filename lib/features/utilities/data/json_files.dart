import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:file_picker/file_picker.dart';

import '../../../core/services/local_files.dart';

/// Files are read into memory only, with the same bound on both native hosts.
const jsonFileLimit = 1024 * 1024;

enum JsonFileFailure { tooLarge, unreadable, unsupported, empty }

final class JsonFileException implements Exception {
  const JsonFileException(this.failure);
  final JsonFileFailure failure;
}

/// A file shared by the OS. Never store this in history or log its data.
final class SharedJson {
  const SharedJson({this.name, this.bytes, this.failure});
  final String? name;
  final Uint8List? bytes;
  final JsonFileFailure? failure;

  factory SharedJson.fromMessage(Map<Object?, Object?> message) => SharedJson(
    name: message['name'] as String?,
    bytes: message['bytes'] as Uint8List?,
    failure: switch (message['error']) {
      'tooLarge' => JsonFileFailure.tooLarge,
      'unsupported' => JsonFileFailure.unsupported,
      null => null,
      _ => JsonFileFailure.unreadable,
    },
  );
}

String readJsonBytes(Uint8List bytes) {
  if (bytes.length > jsonFileLimit) {
    throw const JsonFileException(JsonFileFailure.tooLarge);
  }
  try {
    final text = utf8.decode(bytes);
    if (text.trim().isEmpty) {
      throw const JsonFileException(JsonFileFailure.empty);
    }
    return text;
  } on FormatException {
    throw const JsonFileException(JsonFileFailure.unreadable);
  }
}

Future<SharedJson?> pickJsonFile(LocalFiles files) async {
  // Some messengers lose the JSON MIME type; validate the contents instead.
  final file = await FilePicker.pickFile();
  if (file == null) return null;
  final path = file.path;
  if (path == null) {
    return SharedJson(name: file.name, failure: JsonFileFailure.unreadable);
  }
  try {
    final data = BytesBuilder(copy: false);
    await for (final chunk in File(path).openRead()) {
      if (chunk.length > jsonFileLimit - data.length) {
        return SharedJson(name: file.name, failure: JsonFileFailure.tooLarge);
      }
      data.add(chunk);
    }
    return SharedJson(name: file.name, bytes: data.takeBytes());
  } finally {
    await files.discardPicked(path);
  }
}
