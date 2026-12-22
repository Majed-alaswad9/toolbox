import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/services/errors.dart';
import 'package:toolix/core/services/file_selection.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/showcase/presentation/file_example.dart';

import 'fakes.dart';

void main() {
  late Directory root;
  late LocalFiles files;
  late HistoryStore history;
  setUpAll(sqfliteFfiInit);
  setUp(() async {
    root = await Directory.systemTemp.createTemp('toolix-test-');
    final db = createDatabaseFactoryFfi(noIsolate: true);
    await db.setDatabasesPath(root.path);
    history = HistoryStore(db);
    files = LocalFiles(TestPaths(root), history);
  });
  tearDown(() async {
    await history.close();
    await root.delete(recursive: true);
  });

  test(
    'streams unique outputs and keeps history after reopening SQLite',
    () async {
      final original = await File(p.join(root.path, 'same.txt'))
          .writeAsString('source');
      final progress = <int>[];
      Future<File> save() => files.save(
        operation: 'test',
        name: 'same.txt',
        chunks: Stream.fromIterable([
          [1, 2],
          [3],
        ]),
        onProgress: progress.add,
      );
      final first = await save();
      final second = await save();
      expect(first.path, isNot(second.path));
      expect(await first.readAsBytes(), [1, 2, 3]);
      expect(await original.readAsString(), 'source');
      expect(progress, [2, 3, 2, 3]);
      await history.close();
      final latest = (await history.recent(limit: 1)).single;
      expect(latest.bytes, 3);
      expect(p.join(root.path, latest.output), second.path);
      expect((await history.recent()).length, 2);
      expect(history.recent(limit: 0), throwsArgumentError);
    },
  );

  test('rejects unsafe output names before writing', () async {
    for (final name in [
      '',
      '..',
      '.',
      '/tmp/x',
      '../outside',
      r'..\outside',
      'a\x00b',
    ]) {
      await expectLater(
        files.save(operation: 'test', name: name, chunks: const Stream.empty()),
        throwsA(AppFailure.unsupported),
      );
    }
    expect(await root.list().isEmpty, isTrue);
  });

  test('cancellation and disk exhaustion remove partial files', () async {
    var cancel = false;
    await expectLater(
      files.save(
        operation: 'test',
        name: 'x',
        chunks: Stream.fromIterable([
          [0],
          [1],
        ]),
        isCancelled: () => cancel,
        onProgress: (_) => cancel = true,
      ),
      throwsA(AppFailure.cancelled),
    );
    await expectLater(
      files.save(
        operation: 'test',
        name: 'x',
        chunks: Stream.error(
          const FileSystemException('full', 'private', OSError('full', 28)),
        ),
      ),
      throwsA(AppFailure.storageFull),
    );
    expect(await root.list().isEmpty, isTrue);
    expect(await history.recent(), isEmpty);
  });

  test(
    'failed jobs clean scratch, release the slot and reject concurrent work',
    () async {
      final entered = Completer<Directory>();
      final release = Completer<void>();
      final first = files.withWorkspace((dir) async {
        entered.complete(dir);
        await release.future;
        throw const FormatException();
      });
      final scratch = await entered.future;
      await expectLater(
        files.withWorkspace((_) async => true),
        throwsA(AppFailure.busy),
      );
      release.complete();
      await expectLater(first, throwsFormatException);
      expect(await scratch.exists(), isFalse);
      expect(await files.withWorkspace((dir) => dir.exists()), isTrue);
      expect(await root.list().isEmpty, isTrue);
    },
  );

  test('picker prevents duplicate requests, preserves selection on cancel and ignores late replies', () async {
    final source = TestFiles();
    final selection = SelectedFile(XFile('one.txt'), 4);
    source.next = () async => selection;
    final cubit = SelectionCubit(source);
    await cubit.pick();
    source.next = () async => null;
    await cubit.pick();
    expect(cubit.state.file, selection);
    source.next = () async => throw UnsupportedError('unknown');
    await cubit.pick();
    expect(cubit.state.error, AppFailure.unsupported);
    cubit.clear();
    var calls = 0;
    final result = Completer<SelectedFile?>();
    source.next = () {
      calls++;
      return result.future;
    };
    final pending = cubit.pick();
    await cubit.pick();
    expect(calls, 1);
    expect(cubit.state.busy, isTrue);
    await cubit.close();
    result.complete(selection);
    await pending;
  });

  test(
    'first job clears interrupted work but never finished outputs',
    () async {
      final done = await files.save(
        operation: 'test',
        name: 'done.txt',
        chunks: Stream.value([1]),
      );
      final scratch = Directory(p.join(root.path, 'toolix-work-old'));
      final partial = Directory(p.join(root.path, 'toolix-part-old'));
      final unrelated = Directory(p.join(root.path, 'picked'));
      for (final folder in [scratch, partial, unrelated]) {
        await folder.create();
      }
      await files.withWorkspace((_) async {});
      expect(await scratch.exists(), isFalse);
      expect(await partial.exists(), isFalse);
      expect(await unrelated.exists(), isTrue);
      expect(await done.exists(), isTrue);
    },
  );

  test('discards temporary copies only', () async {
    final temporary = await Directory(p.join(root.path, 'tmp')).create();
    final scoped = LocalFiles(TestPaths(root, temporary: temporary), history);
    final copy = await File(p.join(temporary.path, 'a.jpg')).writeAsString('a');
    final original = await File(p.join(root.path, 'a.jpg')).writeAsString('a');
    final link = await Link(p.join(temporary.path, 'link.jpg'))
        .create(original.path);
    for (final path in [copy.path, original.path, link.path, '/missing']) {
      await scoped.discardTemporary(path);
    }
    expect(await copy.exists(), isFalse);
    expect(await original.exists(), isTrue);
  });

  test('a draft survives the first job but not the next launch', () async {
    final draft = await files.createDraft();
    await File('${draft.path}/recording.wav').writeAsString('sound');
    await files.withWorkspace((_) async {});
    expect(await draft.exists(), isTrue);
    await LocalFiles(TestPaths(root), history).withWorkspace((_) async {});
    expect(await draft.exists(), isFalse);
  });

  group('deleting', () {
    Future<File> save(String name) => files.save(
      operation: 'image.compress',
      name: name,
      chunks: Stream.value([1, 2, 3]),
    );
    String output(File file) => p.relative(file.path, from: root.path);

    test('removes one copy with its preview and entry', () async {
      final kept = await save('kept.jpg');
      final gone = await save('gone.jpg');
      await File('${gone.path}.preview.png').writeAsBytes([1]);
      var changes = 0;
      final watch = history.changes.listen((_) => changes++);
      await files.remove(output(gone));
      await pumpEventQueue();
      await watch.cancel();
      expect(changes, 1);
      expect(await gone.parent.exists(), isFalse);
      expect(await kept.readAsBytes(), [1, 2, 3]);
      expect((await history.all()).single.output, output(kept));
      expect(root.listSync().whereType<Directory>().map((e) => e.path), [
        kept.parent.path,
      ]);
    });

    test('forgets a copy whose file is gone already', () async {
      final gone = await save('gone.jpg');
      await gone.parent.delete(recursive: true);
      await files.remove(output(gone));
      expect(await history.all(), isEmpty);
    });

    test('touches nothing but saved copies', () async {
      final other = await File(p.join(root.path, 'other', 'a.txt'))
          .create(recursive: true);
      for (final path in [
        'other/a.txt',
        'a.txt',
        '',
        'toolix-x/..',
        'toolix-x/y/a.txt',
        '../toolix-x/a.txt',
        '/toolix-x/a.txt',
        'toolix-work-x/a.txt',
      ]) {
        await expectLater(
          files.remove(path),
          throwsA(AppFailure.unsupported),
          reason: path,
        );
      }
      expect(await other.exists(), isTrue);
    });

    test('a copy that cannot be removed stays listed', () async {
      final file = await save('kept.jpg');
      // Renaming needs a writable parent.
      await Process.run('chmod', ['500', root.path]);
      try {
        await expectLater(
          files.remove(output(file)),
          throwsA(isA<AppFailure>()),
        );
      } finally {
        await Process.run('chmod', ['700', root.path]);
      }
      expect(await file.exists(), isTrue);
      expect(await history.all(), hasLength(1));
    });
  });

  test('history filters by operation', () async {
    for (final operation in ['a', 'b']) {
      await files.save(
        operation: operation,
        name: 'x',
        chunks: const Stream.empty(),
      );
    }
    expect((await history.recent(operation: 'a')).single.operation, 'a');
    expect(await history.recent(operation: 'c'), isEmpty);
  });
}
