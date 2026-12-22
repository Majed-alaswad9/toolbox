import 'package:equatable/equatable.dart';

import '../../images/domain/photo.dart' show ShareOrigin;
import '../../videos/domain/video.dart' show VideoFormat;

/// Which tool a download belongs to. [operation] groups its history.
enum DownloadKind {
  file('download.file'),
  video('download.video');

  const DownloadKind(this.operation);
  final String operation;
}

/// Why the typed text can't be used as a link.
enum LinkError implements Exception { empty, invalid, restricted }

/// Sites whose terms forbid saving their videos, with their media servers.
/// Subdomains count too.
const restrictedSites = {
  'youtube.com', 'youtu.be', 'youtube-nocookie.com', 'googlevideo.com', //
  'tiktok.com', 'tiktokcdn.com', 'tiktokv.com',
  'instagram.com', 'cdninstagram.com', 'facebook.com', 'fb.watch', 'fb.com',
  'fbcdn.net', 'threads.net', 'threads.com',
  'x.com', 'twitter.com', 'twimg.com', 'snapchat.com', 'sc-cdn.net',
  'twitch.tv', 'ttvnw.net', 'dailymotion.com', 'dmcdn.net',
  'netflix.com', 'nflxvideo.net', 'primevideo.com', 'disneyplus.com',
  'hulu.com', 'max.com', 'hbomax.com', 'shahid.net', 'shahid.mbc.net',
  'spotify.com', 'scdn.co',
};

bool isRestricted(Uri url) {
  final host = url.host.toLowerCase();
  return restrictedSites.any((site) => host == site || host.endsWith('.$site'));
}

/// A link to look at. Toolix only connects over HTTPS, so a plain `http`
/// link is tried securely and [upgraded] says so.
final class DownloadLink extends Equatable {
  const DownloadLink(this.url, {this.upgraded = false});

  /// Accepts a link alone, without its scheme, or inside shared text.
  factory DownloadLink.parse(String input) {
    final text = input.trim();
    if (text.isEmpty) throw LinkError.empty;
    var link = RegExp(r'https?://\S+', caseSensitive: false).stringMatch(text);
    if (link == null) {
      if (text.contains(RegExp(r'\s')) ||
          RegExp(
            r'^[a-z][a-z0-9+.-]*:(?!\d)',
            caseSensitive: false,
          ).hasMatch(text)) {
        throw LinkError.invalid;
      }
      link = 'https://$text';
    }
    final url = Uri.tryParse(link)?.removeFragment();
    if (url == null ||
        url.userInfo.isNotEmpty ||
        !RegExp(r'^[^\s.]+(\.[^\s.]+)+$').hasMatch(url.host)) {
      throw LinkError.invalid;
    }
    if (isRestricted(url)) throw LinkError.restricted;
    return url.isScheme('http')
        ? DownloadLink(url.replace(scheme: 'https'), upgraded: true)
        : DownloadLink(url);
  }

  final Uri url;
  final bool upgraded;

  @override
  List<Object?> get props => [url, upgraded];
}

/// A file a server offers, as its headers and first bytes describe it.
final class RemoteFile extends Equatable {
  const RemoteFile({
    required this.url,
    required this.name,
    this.bytes,
    this.resumable = false,
    this.format,
  });
  final Uri url;
  final String name;

  /// Null when the server doesn't say.
  final int? bytes;

  /// The server can continue a download from where it stopped.
  final bool resumable;

  /// The detected container, for videos.
  final VideoFormat? format;

  @override
  List<Object?> get props => [url, name, bytes, resumable, format];
}

enum DownloadFailure implements Exception {
  offline,

  /// No trusted HTTPS connection.
  insecure,
  notFound,

  /// The server wants a sign-in or refuses.
  denied,
  server,

  /// A page, not a file.
  webPage,

  /// A page without an openly published video file.
  noVideo,

  /// Only offered as a stream of small pieces.
  streaming,

  /// Leads to one of [restrictedSites].
  restricted,

  /// Not a video in a known container.
  notVideo,
  storageFull,

  /// Shorter or longer than the server announced.
  incomplete,

  /// Could not be started, moved or read.
  failed,
}

/// Reads what a link leads to without saving anything.
abstract interface class LinkInspector {
  Future<RemoteFile> file(DownloadLink link);

  /// The video at [link], or the videos its page openly publishes.
  Future<List<RemoteFile>> videos(DownloadLink link);
}

enum DownloadStatus {
  waiting,
  running,
  paused,

  /// Waits to try again by itself.
  retrying,

  /// Checked and moved to the app's saved files.
  saving,
  failed;

  bool get canPause => this == running;
}

/// An unfinished download. Finished ones become a [SavedDownload].
final class Download extends Equatable {
  const Download({
    required this.id,
    required this.kind,
    required this.name,
    this.bytes,
    this.resumable = false,
    this.status = DownloadStatus.waiting,
    this.progress,
    this.speed,
    this.remaining,
    this.failure,
  });
  final String id;
  final DownloadKind kind;
  final String name;
  final int? bytes;
  final bool resumable;
  final DownloadStatus status;

  /// From 0 to 1, or null while unknown.
  final double? progress;

  /// Bytes per second, while running.
  final double? speed;
  final Duration? remaining;
  final DownloadFailure? failure;

  /// Keeps the last [progress] unless a new one is given. The speed and time
  /// left only describe the moment they arrive.
  Download update({
    DownloadStatus? status,
    double? progress,
    double? speed,
    Duration? remaining,
    DownloadFailure? failure,
  }) => Download(
    id: id,
    kind: kind,
    name: name,
    bytes: bytes,
    resumable: resumable,
    status: status ?? this.status,
    progress: progress ?? this.progress,
    speed: speed,
    remaining: remaining,
    failure: failure,
  );

  @override
  List<Object?> get props => [
    id,
    kind,
    name,
    bytes,
    resumable,
    status,
    progress,
    speed,
    remaining,
    failure,
  ];
}

typedef SavedDownload = ({String name, String path, int bytes});

/// Stands for the time in [DownloadNotices.left].
const noticeTime = '{time}';

/// Localized text for system notifications, which outlive the app.
typedef DownloadNotices = ({
  String running,

  /// The time left, with [noticeTime] where the time goes.
  String left,
  String complete,
  String failed,
  String paused,
  String cancel,
  String pause,
  String resume,
});

/// Downloads that keep running when the app is left. One instance serves
/// every screen.
abstract interface class Downloads {
  /// Sets the texts of every notification. Call it before [initialize] and
  /// after a language change, because downloads outlive a launch and their
  /// texts do not.
  Future<void> localize(DownloadNotices notices);

  /// Picks up downloads from earlier launches. Later calls do nothing.
  Future<void> initialize();

  /// Unfinished downloads of both tools, newest first.
  List<Download> get active;

  /// Fires after [active] changes.
  Stream<void> get changes;

  /// Fires after a download was saved.
  Stream<DownloadKind> get finished;

  /// The tool whose notification was tapped.
  Stream<DownloadKind> get opened;

  Future<void> start(RemoteFile file, DownloadKind kind);
  Future<void> pause(String id);

  /// Continues a paused download, or tries a failed one again.
  Future<void> resume(String id);

  /// Stops a download or dismisses a failed one, with its partial file.
  Future<void> cancel(String id);

  Future<List<SavedDownload>> recent(DownloadKind kind);
  Future<void> share(SavedDownload file, ShareOrigin origin);

  /// Copies a file to where the user chooses. False when they cancel.
  Future<bool> saveToDevice(SavedDownload file);
}
