import 'dart:convert';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

/// Links to video files a page openly publishes, best guess first, and
/// whether it also names a stream.
typedef VideoPage = ({List<Uri> videos, bool streams});

const _files = {'mp4', 'm4v', 'mov', 'webm', 'mkv', 'avi', '3gp'};
const _streams = {'m3u8', 'mpd'};

/// Reads video tags, Open Graph and Twitter tags, schema.org data and plain
/// links. Scripts are never run, so a player's private addresses stay out.
VideoPage readVideoPage(String source, Uri address) {
  final page = html.parse(source);
  var base = address;
  if (page.querySelector('base[href]')?.attributes['href'] case final href?) {
    base = _resolve(address, href) ?? address;
  }
  final videos = <Uri>{};
  var streams = false;

  void add(String? link, {bool sure = true}) {
    if (link == null || link.trim().isEmpty) return;
    if (link.trimLeft().startsWith('blob:')) {
      streams = true;
      return;
    }
    final url = _resolve(base, link);
    if (url == null) return;
    final extension = _extension(url);
    if (_streams.contains(extension)) {
      streams = true;
    } else if (sure || _files.contains(extension)) {
      videos.add(url);
    }
  }

  for (final video in page.querySelectorAll('video')) {
    add(video.attributes['src']);
    for (final source in video.querySelectorAll('source')) {
      if (_streamType(source.attributes['type'])) {
        streams = true;
      } else {
        add(source.attributes['src']);
      }
    }
  }

  String? meta(Element tag) => tag.attributes['content'];
  final tags = page.querySelectorAll('meta[content]');
  Iterable<Element> named(Set<String> names) => tags.where(
    (tag) => names.contains(
      (tag.attributes['property'] ?? tag.attributes['name'])?.toLowerCase(),
    ),
  );
  // Without a video type these often name a player page instead of a file.
  final types = named({'og:video:type', 'twitter:player:stream:content_type'});
  final typed = types.any((tag) => meta(tag)!.startsWith('video/'));
  if (types.any((tag) => _streamType(meta(tag)))) streams = true;
  for (final tag in named({
    'og:video',
    'og:video:url',
    'og:video:secure_url',
    'twitter:player:stream',
  })) {
    add(meta(tag), sure: typed);
  }

  for (final script in page.querySelectorAll(
    'script[type="application/ld+json"]',
  )) {
    try {
      _published(jsonDecode(script.text), add);
    } on FormatException {
      // Broken data on a page is common.
    }
  }

  for (final link in page.querySelectorAll('a[href]')) {
    add(link.attributes['href'], sure: false);
  }
  return (videos: videos.toList(growable: false), streams: streams);
}

/// Finds `contentUrl` of every schema.org VideoObject in [data].
void _published(Object? data, void Function(String?) add) {
  if (data is List) {
    for (final entry in data) {
      _published(entry, add);
    }
  } else if (data is Map) {
    final type = data['@type'];
    if (type == 'VideoObject' || type is List && type.contains('VideoObject')) {
      if (data['contentUrl'] case final String url) add(url);
    }
    for (final entry in data.values) {
      _published(entry, add);
    }
  }
}

Uri? _resolve(Uri base, String link) {
  try {
    final url = base.resolve(link.trim()).removeFragment();
    // A page can mix in plain links. They are only ever tried securely.
    if (url.isScheme('http') && base.isScheme('https')) {
      return url.replace(scheme: 'https');
    }
    return (url.isScheme('https') || url.isScheme('http')) &&
            url.host.isNotEmpty
        ? url
        : null;
  } on FormatException {
    return null;
  }
}

String _extension(Uri url) {
  final name = url.path.split('/').last;
  final dot = name.lastIndexOf('.');
  return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
}

bool isStream(Uri url, String? mime) =>
    _streams.contains(_extension(url)) || _streamType(mime);

bool _streamType(String? mime) {
  final type = mime?.toLowerCase() ?? '';
  return type.contains('mpegurl') || type.contains('dash+xml');
}
