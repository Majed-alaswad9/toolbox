import 'dart:convert';
import 'dart:io';

import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;

/// Longest name in UTF-8. File systems allow 255 bytes; this leaves room for
/// a suffix added by the place it is copied to.
const _longest = 180;

/// A safe local name for a download: the server's own, else the last part of
/// the link, else the site's name.
String downloadName(Uri url, {String? disposition, String? mime}) {
  final offered = disposition == null ? null : dispositionName(disposition);
  final last = url.pathSegments.lastWhere(
    (part) => part.isNotEmpty,
    orElse: () => '',
  );
  var name = safeName(offered ?? '');
  if (name.isEmpty) name = safeName(last);
  if (name.isEmpty) name = safeName(url.host);
  if (name.isEmpty) name = 'download';
  // "report" or "example.com" says nothing about the type. The header does.
  final known = lookupMimeType(name) != null;
  final extension = mime == null || mime == 'application/octet-stream'
      ? null
      : extensionFromMime(mime);
  return known || extension == null ? name : withExtension(name, extension);
}

String withExtension(String name, String extension) =>
    safeName('$name.$extension');

/// The file name in a Content-Disposition header, preferring the encoded
/// `filename*` form (RFC 6266).
String? dispositionName(String header) {
  final Map<String, String?> values;
  try {
    values = HeaderValue.parse(header, preserveBackslash: false).parameters;
  } on Exception {
    return null;
  }
  if (values['filename*'] case final encoded?) {
    final parts = encoded.split("'");
    if (parts.length == 3) {
      try {
        return Uri.decodeComponent(parts[2]);
      } on ArgumentError {
        // Not UTF-8. The plain name follows.
      }
    }
  }
  final plain = values['filename'];
  if (plain == null) return null;
  try {
    // Many servers send raw UTF-8, which HttpClient reads as Latin-1.
    return utf8.decode(latin1.encode(plain));
  } on Object {
    return plain;
  }
}

/// Drops folders, control and direction characters, and characters that
/// Android, iOS or Windows refuse, then shortens the name around its
/// extension.
String safeName(String raw) {
  var name = raw
      .split(RegExp(r'[/\\]'))
      .last
      // Direction overrides can make "gpj.exe" read as "exe.jpg".
      .replaceAll(
        RegExp(
          r'[\x00-\x1f\x7f-\x9f\u061c\u200e\u200f\u202a-\u202e\u2066-\u2069]',
        ),
        '',
      )
      .replaceAll(RegExp(r'[:*?"<>|]'), '_')
      .trim()
      .replaceFirst(RegExp(r'^\.+'), '')
      .replaceFirst(RegExp(r'[. ]+$'), '');
  if (utf8.encode(name).length <= _longest) return name;
  var extension = p.extension(name);
  if (utf8.encode(extension).length > 16) extension = '';
  final stem = name.substring(0, name.length - extension.length).runes.toList();
  final room = _longest - utf8.encode(extension).length;
  while (utf8.encode(String.fromCharCodes(stem)).length > room) {
    stem.removeLast();
  }
  return '${String.fromCharCodes(stem).trimRight()}$extension';
}
