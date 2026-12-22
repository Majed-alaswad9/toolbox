import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/files/domain/saved_file.dart';

/// Works only on files it saves itself. The last test leaves the system's
/// viewer open, so it stays last.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final services = configureDependencies();
  final files = services<LocalFiles>();
  final saved = services<SavedFiles>();
  tearDownAll(services.reset);

  Future<SavedFile> save(String name) async {
    final file = await files.save(
      operation: 'text.image',
      name: name,
      chunks: Stream.value(utf8.encode('Toolix ملفاتي')),
    );
    return (await saved.all()).singleWhere((e) => p.equals(e.path, file.path));
  }

  testWidgets('a saved copy is listed, deleted and forgotten', (_) async {
    final before = await saved.all();
    final kept = await save('kept.txt');
    final gone = await save('gone.txt');
    addTearDown(() => saved.delete(kept));
    expect((await saved.all()).take(2), [gone, kept]);
    final change = saved.changes.first;
    await saved.delete(gone);
    await change;
    expect(await Directory(p.dirname(gone.path)).exists(), isFalse);
    expect(await File(kept.path).readAsString(), 'Toolix ملفاتي');
    expect(await saved.all(), [kept, ...before]);
  });

  testWidgets('files outside the saved folder never open', (_) async {
    final note = await save('note.txt');
    addTearDown(() => saved.delete(note));
    SavedFile at(String path) => (
      operation: note.operation,
      name: p.basename(path),
      path: path,
      preview: null,
      bytes: note.bytes,
      created: note.created,
    );
    await expectLater(
      saved.open(at('${note.path}.missing')),
      throwsA(OpenFailure.failed),
    );
    if (Platform.isAndroid) {
      final other = File(
        p.join((await getApplicationSupportDirectory()).path, 'private.txt'),
      );
      await other.writeAsString('private');
      addTearDown(other.delete);
      await expectLater(
        saved.open(at(other.path)),
        throwsA(OpenFailure.failed),
      );
    }
  });

  testWidgets('a saved copy opens in the system viewer', (_) async {
    final note = await save('note.txt');
    // Deleted at once, so nothing is left behind even with the viewer open.
    addTearDown(() => saved.delete(note));
    // iOS presents nothing before the app's window is on screen.
    await Future<void>.delayed(const Duration(seconds: 2));
    await saved.open(note);
    if (Platform.isIOS) {
      // One preview at a time.
      await expectLater(saved.open(note), throwsA(OpenFailure.failed));
    }
    await Future<void>.delayed(const Duration(seconds: 4));
  });
}
