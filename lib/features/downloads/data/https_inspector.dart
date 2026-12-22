import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:injectable/injectable.dart';

import '../../videos/data/video_container.dart';
import '../../videos/domain/video.dart' show VideoFormat;
import '../domain/download.dart';
import 'file_names.dart';
import 'video_page.dart';

typedef _Answer = ({
  Uri url,
  Uint8List head,
  int? bytes,
  bool resumable,
  String? mime,
  String? disposition,
  bool partial,
});

/// Asks a server for the first bytes of a link and reads its headers.
@LazySingleton(as: LinkInspector)
class HttpsInspector implements LinkInspector {
  HttpsInspector({
    this.timeout = const Duration(seconds: 15),
    this.allowHttp = false,
  });

  @factoryMethod
  HttpsInspector.secure() : this();

  final Duration timeout;

  /// For tests against a server on this machine.
  final bool allowHttp;

  /// Enough for any container's header.
  static const _head = 4096;
  static const _pageBytes = 4 * 1024 * 1024;
  static const _redirects = 5;

  /// Links tried on one page, and how many at once.
  static const _tries = 12, _together = 4;

  @override
  Future<RemoteFile> file(DownloadLink link) => _connect(link, (client) async {
    final answer = await _ask(client, link.url);
    if (isStream(answer.url, answer.mime)) throw DownloadFailure.streaming;
    final attached =
        answer.disposition?.trimLeft().toLowerCase().startsWith('attachment') ??
        false;
    if (_isPage(answer.mime) && !attached) throw DownloadFailure.webPage;
    return RemoteFile(
      url: link.url,
      name: downloadName(
        answer.url,
        disposition: answer.disposition,
        mime: answer.mime,
      ),
      bytes: answer.bytes,
      resumable: answer.resumable,
    );
  });

  @override
  Future<List<RemoteFile>> videos(DownloadLink link) => _connect(link, (
    client,
  ) async {
    final answer = await _ask(client, link.url, wholePage: true);
    if (_video(answer, link.url) case final video?) return [video];
    if (isStream(answer.url, answer.mime)) throw DownloadFailure.streaming;
    if (!_isPage(answer.mime)) throw DownloadFailure.notVideo;

    final source = answer.partial
        ? await _page(client, answer.url)
        : utf8.decode(answer.head, allowMalformed: true);
    final address = answer.url;
    final page = await Isolate.run(() => readVideoPage(source, address));
    final links = page.videos
        .where((url) => !isRestricted(url))
        .take(_tries)
        .toList();
    final found = <RemoteFile>[];
    for (var i = 0; i < links.length; i += _together) {
      found.addAll(
        (await Future.wait([
          for (final url in links.skip(i).take(_together))
            _tryVideo(client, url),
        ])).nonNulls,
      );
    }
    if (found.isNotEmpty) return found;
    throw page.streams ? DownloadFailure.streaming : DownloadFailure.noVideo;
  });

  Future<RemoteFile?> _tryVideo(HttpClient client, Uri url) async {
    try {
      return _video(await _ask(client, url), url);
    } on Exception {
      // One dead link must not hide the page's other videos.
      return null;
    }
  }

  static RemoteFile? _video(_Answer answer, Uri url) {
    final format = videoFormat(answer.head);
    if (format == null) return null;
    final name = downloadName(answer.url, disposition: answer.disposition);
    final known = VideoFormat.values.any(
      (format) => name.toLowerCase().endsWith('.${format.extension}'),
    );
    return RemoteFile(
      url: url,
      name: known ? name : withExtension(name, format.extension),
      bytes: answer.bytes,
      resumable: answer.resumable,
      format: format,
    );
  }

  static bool _isPage(String? mime) =>
      mime == 'text/html' || mime == 'application/xhtml+xml';

  Future<T> _connect<T>(
    DownloadLink link,
    Future<T> Function(HttpClient client) work,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = 'Toolix'
      ..autoUncompress = false;
    try {
      return await work(client);
    } on DownloadFailure {
      rethrow;
    } on TlsException {
      throw DownloadFailure.insecure;
    } on IOException {
      // The site may simply not answer on the secure port.
      throw link.upgraded ? DownloadFailure.insecure : DownloadFailure.offline;
    } on TimeoutException {
      throw link.upgraded ? DownloadFailure.insecure : DownloadFailure.offline;
    } finally {
      client.close(force: true);
    }
  }

  /// Follows redirects by hand, so none leaves HTTPS or reaches a
  /// restricted site.
  Future<(HttpClientResponse, Uri)> _get(
    HttpClient client,
    Uri url, {
    String? range,
  }) async {
    for (var hop = 0; hop <= _redirects; hop++) {
      if (!url.isScheme('https') && !(allowHttp && url.isScheme('http'))) {
        throw DownloadFailure.insecure;
      }
      if (isRestricted(url)) throw DownloadFailure.restricted;
      final request = await client.getUrl(url)
        ..followRedirects = false
        ..headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      if (range != null) request.headers.set(HttpHeaders.rangeHeader, range);
      final response = await request.close().timeout(timeout);
      final location = response.headers.value(HttpHeaders.locationHeader);
      if (response.isRedirect && location != null) {
        await response.listen(null).cancel();
        try {
          url = url.resolve(location).removeFragment();
        } on FormatException {
          throw DownloadFailure.server;
        }
        continue;
      }
      return (response, url);
    }
    throw DownloadFailure.server;
  }

  /// With [wholePage], a page sent in full is read in full, so it is not
  /// asked for twice.
  Future<_Answer> _ask(
    HttpClient client,
    Uri link, {
    bool wholePage = false,
  }) async {
    var (response, url) = await _get(
      client,
      link,
      range: 'bytes=0-${_head - 1}',
    );
    // An empty file has no first byte to ask for.
    if (response.statusCode == HttpStatus.requestedRangeNotSatisfiable) {
      await response.listen(null).cancel();
      (response, url) = await _get(client, link);
    }
    _check(response.statusCode);
    final headers = response.headers;
    final partial = response.statusCode == HttpStatus.partialContent;
    final tag = headers.value(HttpHeaders.etagHeader);
    final mime = headers
        .value(HttpHeaders.contentTypeHeader)
        ?.split(';')
        .first
        .trim()
        .toLowerCase();
    final whole = wholePage && !partial && _isPage(mime);
    return (
      url: url,
      head: await _read(response, whole ? _pageBytes : _head),
      bytes: partial
          ? int.tryParse(
              headers.value(HttpHeaders.contentRangeHeader)?.split('/').last ??
                  '',
            )
          : response.contentLength < 0
          ? null
          : response.contentLength,
      // A weak tag can't prove that both halves come from the same file.
      resumable: partial && !(tag?.startsWith('W/') ?? false),
      mime: mime,
      disposition: headers.value('content-disposition'),
      partial: partial,
    );
  }

  Future<String> _page(HttpClient client, Uri url) async {
    final (response, _) = await _get(client, url);
    _check(response.statusCode);
    return utf8.decode(await _read(response, _pageBytes), allowMalformed: true);
  }

  /// Stops the transfer once [limit] bytes arrived.
  Future<Uint8List> _read(HttpClientResponse response, int limit) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(timeout)) {
      bytes.add(chunk);
      if (bytes.length >= limit) break;
    }
    final all = bytes.takeBytes();
    return all.length > limit ? Uint8List.sublistView(all, 0, limit) : all;
  }

  static void _check(int status) {
    if (status == HttpStatus.ok || status == HttpStatus.partialContent) return;
    throw switch (status) {
      404 || 410 => DownloadFailure.notFound,
      401 || 402 || 403 || 407 || 451 => DownloadFailure.denied,
      _ => DownloadFailure.server,
    };
  }
}
