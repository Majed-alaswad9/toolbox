import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:background_downloader/background_downloader.dart'
    show
        DownloadTask,
        FileDownloader,
        TaskConnectionException,
        TaskException,
        TaskFileSystemException,
        TaskHttpException;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/downloads/data/device_saver.dart';
import 'package:toolix/features/downloads/data/download_engine.dart';
import 'package:toolix/features/downloads/data/file_names.dart';
import 'package:toolix/features/downloads/data/https_inspector.dart';
import 'package:toolix/features/downloads/data/local_downloads.dart';
import 'package:toolix/features/downloads/data/video_page.dart';
import 'package:toolix/features/downloads/domain/download.dart';
import 'package:toolix/features/videos/data/video_container.dart';
import 'package:toolix/features/videos/domain/video.dart' show VideoFormat;

import 'fakes.dart';

const notices = (
  left: 'l $noticeTime',
  running: 'r',
  complete: 'c',
  failed: 'f',
  paused: 'p',
  cancel: 'x',
  pause: 'y',
  resume: 'z',
);

/// The start of an MP4 file, padded to [length].
Uint8List mp4([int length = 64, String brand = 'isom']) =>
    Uint8List(length)..setAll(0, [0, 0, 0, 24, ...latin1.encode('ftyp$brand')]);

/// Writes files where a test says, instead of over the network.
class FakeEngine implements DownloadEngine {
  FakeEngine(this.root);
  final Directory root;
  final news = StreamController<EngineUpdate>.broadcast(sync: true);
  final calls = <String>[];
  final jobs = <String, EngineJob>{};
  List<(EngineJob, EngineUpdate)> stored = [];
  void Function()? whileOpening;
  bool broken = false;
  Completer<void>? starting;

  EngineUpdate say(
    String id,
    EngineStatus? status, {
    double? progress,
    double? speed,
    DownloadFailure? failure,
  }) => (
    id: id,
    status: status,
    progress: progress,
    speed: speed,
    remaining: null,
    failure: failure,
  );

  void tell(
    String id,
    EngineStatus? status, {
    double? progress,
    double? speed,
    DownloadFailure? failure,
  }) => news.add(
    say(id, status, progress: progress, speed: speed, failure: failure),
  );

  Future<void> arrive(String id, List<int> bytes) async {
    final target = await file(id);
    await target.create(recursive: true);
    await target.writeAsBytes(bytes);
    tell(id, EngineStatus.complete);
  }

  @override
  Stream<EngineUpdate> get updates => news.stream;
  @override
  Stream<DownloadKind> get taps => const Stream.empty();
  @override
  Future<List<(EngineJob, EngineUpdate)>> open() async {
    if (broken) throw StateError('no system service');
    whileOpening?.call();
    for (final (job, _) in stored) {
      jobs[job.id] = job;
    }
    return stored;
  }

  @override
  Future<void> localize(DownloadNotices notices) async =>
      calls.add('localize ${notices.running}');

  @override
  Future<void> start(EngineJob job) async {
    await starting?.future;
    if (broken) throw DownloadFailure.failed;
    calls.add('start');
    jobs[job.id] = job;
  }

  @override
  Future<void> pause(String id) async => calls.add('pause');
  @override
  Future<void> resume(String id) async {
    if (broken) throw DownloadFailure.failed;
    calls.add('resume');
  }

  @override
  Future<void> cancel(String id) async => calls.add('cancel');
  @override
  Future<File> file(String id) async =>
      File(p.join(root.path, 'support', id, jobs[id]!.name));
  @override
  Future<void> forget(String id) async {
    calls.add('forget');
    final job = jobs[id];
    if (job == null) return;
    final folder = (await file(id)).parent;
    if (await folder.exists()) await folder.delete(recursive: true);
    jobs.remove(id);
  }
}

void main() {
  group('links', () {
    Object read(String text) {
      try {
        final link = DownloadLink.parse(text);
        return (link.url.toString(), link.upgraded);
      } on LinkError catch (error) {
        return error;
      }
    }

    test('come alone, without a scheme or inside shared text', () {
      expect(read(' https://a.example/f.zip#top '), (
        'https://a.example/f.zip',
        false,
      ));
      expect(read('files.example.com/a.zip'), (
        'https://files.example.com/a.zip',
        false,
      ));
      expect(read('files.example.com:8443/a'), (
        'https://files.example.com:8443/a',
        false,
      ));
      expect(read('Look at this https://a.example/v.mp4?x=1 now'), (
        'https://a.example/v.mp4?x=1',
        false,
      ));
      expect(read('HTTP://a.example/f'), ('https://a.example/f', true));
    });

    test('are refused with a reason', () {
      expect(read('  '), LinkError.empty);
      for (final text in [
        'hello',
        'two words.com x',
        'ftp://a.example/f',
        'javascript:alert(1)',
        'file:///etc/passwd',
        'https://user:secret@a.example/f',
        'https://',
      ]) {
        expect(read(text), LinkError.invalid, reason: text);
      }
      for (final text in [
        'https://www.youtube.com/watch?v=1',
        'youtu.be/1',
        'https://rr1---sn.googlevideo.com/videoplayback',
        'https://vm.TikTok.com/x',
        'https://x.com/a',
      ]) {
        expect(read(text), LinkError.restricted, reason: text);
      }
      // Only whole names count.
      expect(read('https://netx.com/a'), isNot(LinkError.restricted));
      expect(read('https://notyoutube.com/a'), isNot(LinkError.restricted));
    });
  });

  group('names', () {
    final url = Uri.parse('https://a.example/files/My%20report.txt?token=1');

    test('come from the header, then the link, then the site', () {
      expect(downloadName(url), 'My report.txt');
      expect(
        downloadName(url, disposition: 'attachment; filename="list.csv"'),
        'list.csv',
      );
      expect(
        downloadName(
          url,
          disposition:
              'attachment; filename="x.pdf"; '
              "filename*=UTF-8''%D8%AA%D9%82%D8%B1%D9%8A%D8%B1.pdf",
        ),
        'تقرير.pdf',
      );
      // Raw UTF-8, as HttpClient hands it over.
      final raw = latin1.decode(utf8.encode('ملف.zip'));
      expect(
        downloadName(url, disposition: 'attachment; filename="$raw"'),
        'ملف.zip',
      );
      expect(downloadName(url, disposition: 'inline'), 'My report.txt');
      expect(
        downloadName(Uri.parse('https://a.example/'), mime: 'application/zip'),
        'a.example.zip',
      );
      expect(
        downloadName(
          Uri.parse('https://a.example/get'),
          mime: 'application/octet-stream',
        ),
        'get',
      );
    });

    test('never leave their folder, mislead or run too long', () {
      expect(safeName('../../etc/passwd'), 'passwd');
      expect(safeName(r'C:\temp\a.txt'), 'a.txt');
      expect(safeName('..'), '');
      expect(safeName('.hidden'), 'hidden');
      expect(safeName('a\x00b\n.txt'), 'ab.txt');
      expect(safeName('photo\u202Egpj.exe'), 'photogpj.exe');
      expect(safeName('a:b?.txt'), 'a_b_.txt');
      final long = safeName('${'م' * 300}.pdf');
      expect(utf8.encode(long).length, lessThanOrEqualTo(180));
      expect(long, endsWith('م.pdf'));
      expect(utf8.encode(safeName('a' * 300)).length, lessThanOrEqualTo(180));
    });
  });

  group('pages', () {
    VideoPage read(String html) =>
        readVideoPage(html, Uri.parse('https://a.example/watch/page.html'));
    List<String> links(String html) => [
      for (final url in read(html).videos) url.toString(),
    ];

    test('offer the videos they publish, once each', () {
      expect(
        links('''
<base href="/media/">
<video src="one.mp4#t=5"><source src="two.webm" type="video/webm"></video>
<meta property="og:video" content="https://cdn.example/three">
<meta property="og:video:type" content="video/mp4">
<script type="application/ld+json">
{"@graph":[{"@type":["VideoObject"],"contentUrl":"http://cdn.example/four"}]}
</script>
<script type="application/ld+json">{broken</script>
<a href="one.mp4">Again</a> <a href="notes.pdf">Notes</a>
<a href="five.MOV">Five</a>'''),
        [
          'https://a.example/media/one.mp4',
          'https://a.example/media/two.webm',
          'https://cdn.example/three',
          'https://cdn.example/four',
          'https://a.example/media/five.MOV',
        ],
      );
    });

    test('tell players and streams apart from files', () {
      final player = read('''
<meta property="og:video" content="https://a.example/embed/1">
<meta property="og:video:type" content="text/html">''');
      expect(player.videos, isEmpty);
      expect(player.streams, isFalse);
      for (final html in [
        '<video src="blob:https://a.example/1"></video>',
        '<video src="live.m3u8"></video>',
        '<video><source src="x" type="application/x-mpegURL"></video>',
        '<video><source src="x.mpd"></video>',
      ]) {
        expect(read(html).videos, isEmpty, reason: html);
        expect(read(html).streams, isTrue, reason: html);
      }
      // Scripts are data here, never code or links.
      expect(links('<script>var v="https://a.example/x.mp4"</script>'), []);
    });
  });

  test('sound and pictures in an MP4 structure are not videos', () {
    expect(videoFormat(mp4()), VideoFormat.mp4);
    expect(videoFormat(mp4(64, 'qt  ')), VideoFormat.mov);
    for (final brand in ['M4A ', 'heic', 'avif', 'mif1', 'crx ']) {
      expect(videoFormat(mp4(64, brand)), isNull, reason: brand);
    }
    expect(videoFormat(const []), isNull);
    expect(videoFormat(utf8.encode('<!DOCTYPE html><html>')), isNull);
  });

  group('inspector', () {
    late HttpServer server;
    late String base;
    final asked = <String>[];
    final ranges = <String?>[];
    final routes = <String, void Function(HttpRequest)>{};
    final inspector = HttpsInspector(
      allowHttp: true,
      timeout: const Duration(seconds: 1),
    );
    DownloadLink link(String path) => DownloadLink(Uri.parse('$base$path'));

    void bytes(
      HttpRequest request,
      List<int> body, {
      String? type,
      String? tag,
      String? disposition,
      bool ranged = true,
    }) {
      final response = request.response;
      if (type != null) response.headers.set('content-type', type);
      if (tag != null) response.headers.set('etag', tag);
      if (disposition != null) {
        response.headers.set('content-disposition', disposition);
      }
      final range = request.headers.value('range');
      if (ranged && range != null) {
        final end = int.parse(range.split('-').last).clamp(0, body.length - 1);
        response
          ..statusCode = 206
          ..headers.set('content-range', 'bytes 0-$end/${body.length}')
          ..contentLength = end + 1
          ..add(body.sublist(0, end + 1));
      } else {
        response
          ..contentLength = body.length
          ..add(body);
      }
      unawaited(response.close().then((_) {}, onError: (_) {}));
    }

    setUp(() async {
      asked.clear();
      ranges.clear();
      routes.clear();
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      base = 'http://127.0.0.1:${server.port}';
      server.listen((request) {
        asked.add(request.uri.path);
        ranges.add(request.headers.value('range'));
        final route = routes[request.uri.path];
        if (route != null) return route(request);
        request.response
          ..statusCode = 404
          ..close();
      });
    });
    tearDown(() => server.close(force: true));

    test('reads name, size and whether it can continue', () async {
      final body = List.filled(10000, 7);
      routes['/a.bin'] = (r) => bytes(r, body, tag: '"1"');
      routes['/weak.bin'] = (r) => bytes(r, body, tag: 'W/"1"');
      routes['/plain.bin'] = (r) => bytes(r, body, ranged: false);
      final file = await inspector.file(link('/a.bin'));
      expect((file.name, file.bytes, file.resumable), ('a.bin', 10000, true));
      expect(ranges, ['bytes=0-4095']);
      expect((await inspector.file(link('/weak.bin'))).resumable, isFalse);
      final plain = await inspector.file(link('/plain.bin'));
      expect((plain.bytes, plain.resumable), (10000, false));
    });

    test('follows redirects but keeps the link that was given', () async {
      routes['/go'] = (r) => r.response.redirect(Uri.parse('/real/b.zip'));
      routes['/real/b.zip'] = (r) => bytes(r, [1, 2, 3]);
      final file = await inspector.file(link('/go'));
      expect((file.name, file.bytes), ('b.zip', 3));
      expect(file.url.path, '/go');

      routes['/loop'] = (r) => r.response.redirect(Uri.parse('/loop'));
      await expectLater(
        inspector.file(link('/loop')),
        throwsA(DownloadFailure.server),
      );
      routes['/yt'] = (r) =>
          r.response.redirect(Uri.parse('https://www.youtube.com/watch'));
      await expectLater(
        inspector.file(link('/yt')),
        throwsA(DownloadFailure.restricted),
      );
    });

    test('a page is not a file, unless it is sent as one', () async {
      final html = utf8.encode('<html></html>');
      routes['/'] = (r) => bytes(r, html, type: 'text/html; charset=utf-8');
      routes['/export'] = (r) => bytes(
        r,
        html,
        type: 'text/html',
        disposition: 'attachment; filename="page.html"',
      );
      routes['/live.m3u8'] = (r) => bytes(r, utf8.encode('#EXTM3U'));
      await expectLater(
        inspector.file(link('/')),
        throwsA(DownloadFailure.webPage),
      );
      expect((await inspector.file(link('/export'))).name, 'page.html');
      await expectLater(
        inspector.file(link('/live.m3u8')),
        throwsA(DownloadFailure.streaming),
      );
    });

    test('an empty file has no first byte to ask for', () async {
      routes['/empty.txt'] = (r) {
        r.response.statusCode = r.headers.value('range') == null ? 200 : 416;
        r.response
          ..contentLength = 0
          ..close();
      };
      expect((await inspector.file(link('/empty.txt'))).bytes, 0);
    });

    test('names what went wrong', () async {
      for (final (status, failure) in [
        (404, DownloadFailure.notFound),
        (410, DownloadFailure.notFound),
        (401, DownloadFailure.denied),
        (403, DownloadFailure.denied),
        (500, DownloadFailure.server),
      ]) {
        routes['/x'] = (r) => r.response
          ..statusCode = status
          ..close();
        await expectLater(
          inspector.file(link('/x')),
          throwsA(failure),
          reason: '$status',
        );
      }
      routes['/slow'] = (_) {};
      await expectLater(
        inspector.file(link('/slow')),
        throwsA(DownloadFailure.offline),
      );
      // The shipped inspector never uses plain HTTP.
      asked.clear();
      await expectLater(
        HttpsInspector.secure().file(link('/x')),
        throwsA(DownloadFailure.insecure),
      );
      expect(asked, isEmpty);
      // A server without TLS on this port.
      final secure = DownloadLink(
        Uri.parse('https://127.0.0.1:${server.port}/x'),
      );
      await expectLater(
        HttpsInspector.secure().file(secure),
        throwsA(DownloadFailure.insecure),
      );
      await server.close(force: true);
      await expectLater(
        inspector.file(link('/x')),
        throwsA(DownloadFailure.offline),
      );
      await expectLater(
        inspector.file(DownloadLink(Uri.parse('$base/x'), upgraded: true)),
        throwsA(DownloadFailure.insecure),
      );
    });

    test('finds a direct video by its content, not its name', () async {
      routes['/get.php'] = (r) => bytes(r, mp4(5000), type: 'text/plain');
      routes['/fake.mp4'] = (r) => bytes(r, utf8.encode('not a video at all'));
      final video = (await inspector.videos(link('/get.php'))).single;
      expect(
        (video.name, video.format, video.bytes),
        ('get.php.mp4', VideoFormat.mp4, 5000),
      );
      await expectLater(
        inspector.videos(link('/fake.mp4')),
        throwsA(DownloadFailure.notVideo),
      );
    });

    test('checks every video a page offers', () async {
      void page(String html, {bool ranged = true}) =>
          routes['/page'] = (r) =>
              bytes(r, utf8.encode(html), type: 'text/html', ranged: ranged);
      routes['/one.mp4'] = (r) => bytes(r, mp4(100));
      routes['/song.mp4'] = (r) => bytes(r, mp4(100, 'M4A '));
      page(
        '${' ' * 5000}<video src="one.mp4"></video>'
        '<a href="gone.mp4">x</a><a href="song.mp4">y</a>'
        '<a href="https://www.youtube.com/a.mp4">z</a>',
      );
      final found = await inspector.videos(link('/page'));
      expect([for (final v in found) v.name], ['one.mp4']);
      expect(asked, containsAll(['/gone.mp4', '/song.mp4']));
      expect(asked.where((path) => path == '/page'), hasLength(2));

      // A page that came in full is not asked for twice.
      asked.clear();
      page('${' ' * 9000}<video src="one.mp4"></video>', ranged: false);
      expect(await inspector.videos(link('/page')), hasLength(1));
      expect(asked, ['/page', '/one.mp4']);

      page('<p>Nothing here</p>');
      await expectLater(
        inspector.videos(link('/page')),
        throwsA(DownloadFailure.noVideo),
      );
      page('<video src="live.m3u8"></video>');
      await expectLater(
        inspector.videos(link('/page')),
        throwsA(DownloadFailure.streaming),
      );
    });
  });

  test('transfer errors keep their meaning', () {
    DownloadFailure of(TaskException? error) =>
        BackgroundEngine.failureOf(error);
    expect(of(TaskHttpException('', 403)), DownloadFailure.denied);
    expect(of(TaskHttpException('', 404)), DownloadFailure.notFound);
    expect(of(TaskHttpException('', 503)), DownloadFailure.server);
    expect(of(TaskConnectionException('')), DownloadFailure.offline);
    expect(
      of(TaskFileSystemException('Insufficient space to store the file')),
      DownloadFailure.storageFull,
    );
    expect(of(TaskFileSystemException('denied')), DownloadFailure.failed);
    expect(of(null), DownloadFailure.failed);
  });

  test('a job from an earlier launch gets its notification back', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await BackgroundEngine().localize(notices);
    for (final kind in DownloadKind.values) {
      // Stored tasks come back with their group and nothing about texts.
      final config = FileDownloader().notificationConfigForTask(
        DownloadTask(url: 'https://a.example/a', group: kind.name),
      );
      expect(config?.running?.title, 'r');
      expect(config?.complete?.title, 'c');
      expect(config?.error?.title, 'f');
      expect(config?.paused?.title, 'p');
      expect(config?.progressBar, isTrue);
    }
  });

  test('only Android shows the percentage and time in the notification', () {
    final android = BackgroundEngine.runningNotice(notices, android: true);
    expect(android.title, 'r {progress}');
    expect(android.body, 'l {timeRemaining} · {displayName}');
    final ios = BackgroundEngine.runningNotice(notices, android: false);
    expect(ios.title, 'r');
    expect(ios.body, '{displayName}');
  });

  test(
    'partial files without a download are deleted, and only those',
    () async {
      final folder = await Directory.systemTemp.createTemp('toolix-partials');
      addTearDown(() => folder.delete(recursive: true));
      const kept = [
        'com.bbflight.background_downloader.db',
        'com.bbflight.background_downloader12.txt',
        'notes12',
      ];
      for (final name in [
        'com.bbflight.background_downloader1714736402',
        'com.bbflight.background_downloader-394079773',
        ...kept,
      ]) {
        await File('${folder.path}/$name').writeAsString('x');
      }
      await Directory('${folder.path}/com.bbflight.background_downloader7')
          .create();
      await BackgroundEngine.clearPartials([
        Directory('${folder.path}/missing'),
        folder,
      ]);
      expect(folder.listSync().map((e) => e.uri.pathSegments.last).toSet(), {
        ...kept,
        '', // The folder, whose URI ends with a slash.
      });
    },
  );

  group('downloads', () {
    late Directory root, documents;
    late HistoryStore history;
    late FakeEngine engine;
    late LocalDownloads downloads;
    final url = Uri.parse('https://a.example/a');
    setUpAll(sqfliteFfiInit);
    setUp(() async {
      root = await Directory.systemTemp.createTemp('toolix-test-');
      documents = await Directory(p.join(root.path, 'documents')).create();
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      history = HistoryStore(db);
      engine = FakeEngine(root);
      final paths = TestPaths(documents, temporary: root);
      downloads = LocalDownloads(
        engine,
        LocalFiles(paths, history),
        history,
        paths,
        DeviceSaver(),
      );
    });
    tearDown(() async {
      await downloads.close();
      await history.close();
      await root.delete(recursive: true);
    });

    Future<String> start({
      String name = 'a.bin',
      int? bytes = 3,
      DownloadKind kind = DownloadKind.file,
    }) async {
      await downloads.start(
        RemoteFile(url: url, name: name, bytes: bytes, resumable: true),
        kind,
      );
      return downloads.active.first.id;
    }

    /// Waits until the download failed.
    Future<Download> failure() async {
      while (downloads.active.single.status != DownloadStatus.failed) {
        await downloads.changes.first;
      }
      return downloads.active.single;
    }

    EngineJob job(String id, {int? bytes = 3}) => (
      id: id,
      kind: DownloadKind.file,
      url: url,
      name: 'old.bin',
      bytes: bytes,
      resumable: true,
    );

    test('are moved to saved files once complete', () async {
      final id = await start();
      engine.tell(id, EngineStatus.running);
      engine.tell(id, null, progress: .5, speed: 1000);
      final running = downloads.active.single;
      expect(
        (running.status, running.progress, running.speed),
        (DownloadStatus.running, .5, 1000),
      );
      final source = await engine.file(id);
      final finished = downloads.finished.first;
      await engine.arrive(id, [1, 2, 3]);
      expect(await finished, DownloadKind.file);
      expect(downloads.active, isEmpty);
      final saved = (await downloads.recent(DownloadKind.file)).single;
      expect((saved.name, saved.bytes), ('a.bin', 3));
      expect(await File(saved.path).readAsBytes(), [1, 2, 3]);
      expect(p.isWithin(documents.path, saved.path), isTrue);
      expect(await source.parent.exists(), isFalse);
      expect(await downloads.recent(DownloadKind.video), isEmpty);
    });

    test('equal names are kept apart', () async {
      for (var i = 0; i < 2; i++) {
        final id = await start();
        final finished = downloads.finished.first;
        await engine.arrive(id, [i, i, i]);
        await finished;
      }
      final saved = await downloads.recent(DownloadKind.file);
      expect(saved.map((file) => file.path).toSet(), hasLength(2));
    });

    test('a wrong size or content is never saved', () async {
      final short = await start();
      await engine.arrive(short, [1]);
      expect((await failure()).failure, DownloadFailure.incomplete);
      await downloads.cancel(short);
      expect(downloads.active, isEmpty);

      final page = utf8.encode('<html>Please sign in</html>');
      final video = await start(
        kind: DownloadKind.video,
        name: 'v.mp4',
        bytes: null,
      );
      await engine.arrive(video, page);
      expect((await failure()).failure, DownloadFailure.notVideo);
      expect(await history.recent(), isEmpty);
      expect(await documents.list().isEmpty, isTrue);

      // Trying again gets the real file.
      await downloads.resume(video);
      expect(downloads.active.single.status, DownloadStatus.waiting);
      final finished = downloads.finished.first;
      await engine.arrive(video, mp4());
      expect(await finished, DownloadKind.video);
    });

    test('pause, resume and cancel reach the system', () async {
      final id = await start();
      await downloads.pause(id);
      expect(engine.calls, ['start'], reason: 'not running yet');
      engine.tell(id, EngineStatus.running);
      await downloads.pause(id);
      engine.tell(id, EngineStatus.paused);
      expect(downloads.active.single.status, DownloadStatus.paused);
      await downloads.resume(id);
      expect(engine.calls, ['start', 'pause', 'resume']);
      await downloads.cancel(id);
      expect(downloads.active, isEmpty);
      expect(engine.calls.skip(3), ['cancel', 'forget']);
      // The engine stores its late news, so the job is forgotten again.
      engine.tell(id, null, progress: .9);
      expect(engine.calls, hasLength(5));
      engine.tell(id, EngineStatus.cancelled);
      expect(downloads.active, isEmpty);
      expect(engine.calls.last, 'forget');
      expect(engine.calls, hasLength(6));
    });

    test('cancelled from its notification, it leaves the list', () async {
      final id = await start();
      engine.tell(id, EngineStatus.cancelled);
      expect(downloads.active, isEmpty);
    });

    test('cancelled while starting, it does not run on', () async {
      final gate = engine.starting = Completer<void>();
      final starting = start().catchError((Object _) => '');
      while (downloads.active.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
      await downloads.cancel(downloads.active.single.id);
      gate.complete();
      await starting;
      expect(engine.calls, ['cancel', 'forget', 'start', 'cancel', 'forget']);
      expect(engine.jobs, isEmpty);
    });

    test('a failed start leaves nothing behind', () async {
      await downloads.initialize();
      engine.broken = true;
      await expectLater(start(), throwsA(DownloadFailure.failed));
      expect(downloads.active, isEmpty);
    });

    test('earlier launches are picked up', () async {
      final done = engine.jobs['done'] = job('done');
      final target = await engine.file('done');
      await target.create(recursive: true);
      await target.writeAsBytes([1, 2, 3]);
      engine.stored = [
        (done, engine.say('done', EngineStatus.complete)),
        (job('half'), engine.say('half', EngineStatus.running)),
        (job('still'), engine.say('still', EngineStatus.paused, progress: .4)),
        (
          job('bad'),
          engine.say(
            'bad',
            EngineStatus.failed,
            failure: DownloadFailure.denied,
          ),
        ),
        (job('gone'), engine.say('gone', EngineStatus.complete)),
        (job('stopped'), engine.say('stopped', EngineStatus.cancelled)),
      ];
      // Arrives before the list is known, and is newer than it.
      engine.whileOpening = () => engine.tell('half', EngineStatus.paused);
      final finished = downloads.finished.first;
      await downloads.initialize();
      await finished;
      while (downloads.active.any((d) => d.status == DownloadStatus.saving)) {
        await downloads.changes.first;
      }
      final states = {for (final d in downloads.active) d.id: d};
      expect(states.keys, unorderedEquals(['half', 'still', 'bad', 'gone']));
      expect(states['half']!.status, DownloadStatus.paused);
      expect(states['still']!.status, DownloadStatus.paused);
      expect(states['still']!.progress, .4);
      expect(states['bad']!.failure, DownloadFailure.denied);
      expect(states['gone']!.status, DownloadStatus.failed);
      expect(await downloads.recent(DownloadKind.file), hasLength(1));
    });

    test('opening is tried again after a failure', () async {
      engine.broken = true;
      await expectLater(
        downloads.initialize(),
        throwsA(DownloadFailure.failed),
      );
      engine.broken = false;
      await downloads.initialize();
    });
  });
}
