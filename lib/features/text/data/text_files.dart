import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Rect;

import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/services/history.dart';
import '../../../core/services/local_files.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../domain/image_text.dart' show SavedText;

/// Saves [text] as a UTF-8 file under a general name.
Future<SavedText> saveText(
  LocalFiles files,
  String text, {
  required String operation,
}) async {
  final bytes = utf8.encode(text);
  final name = 'toolix-${DateTime.now().microsecondsSinceEpoch}.txt';
  final file = await files.save(
    operation: operation,
    name: name,
    chunks: Stream.value(bytes),
  );
  return (name: name, path: file.path, bytes: bytes.length);
}

/// The last five files of one tool that still exist.
Future<List<SavedText>> recentTexts(
  HistoryStore history,
  AppDirectories paths, {
  required String operation,
}) async {
  final entries = await history.recent(limit: 5, operation: operation);
  final root = await paths.documents();
  final files = <SavedText>[];
  for (final entry in entries) {
    final path = p.normalize(p.join(root.path, entry.output));
    if (!p.isWithin(root.path, path) || !await File(path).exists()) continue;
    files.add((name: p.basename(path), path: path, bytes: entry.bytes));
  }
  return List.unmodifiable(files);
}

Future<void> shareTextFile(SavedText file, ShareOrigin origin) => _share(
  ShareParams(
    files: [XFile(file.path, mimeType: 'text/plain')],
    sharePositionOrigin: _rect(origin),
  ),
);

Future<void> shareWords(String text, ShareOrigin origin) =>
    _share(ShareParams(text: text, sharePositionOrigin: _rect(origin)));

Future<void> _share(ShareParams params) => SharePlus.instance.share(params);

Rect _rect(ShareOrigin origin) =>
    Rect.fromLTWH(origin.x, origin.y, origin.width, origin.height);
