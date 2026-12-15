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
