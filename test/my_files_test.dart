import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/core/services/device_saver.dart';
import 'package:toolix/core/services/history.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/files/data/local_saved_files.dart';
import 'package:toolix/features/files/domain/saved_file.dart';
import 'package:toolix/features/files/presentation/file_views.dart';
import 'package:toolix/features/files/presentation/files_cubit.dart';
import 'package:toolix/features/files/presentation/files_screen.dart';
import 'package:toolix/features/home/presentation/tools_screen.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

const _origin = (x: 0.0, y: 0.0, width: 1.0, height: 1.0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('names tell the kind', () {
    for (final (name, kind) in [
      ('a.jpg', FileKind.image),
      ('a.HEIC', FileKind.image),
      ('a.avif', FileKind.image),
      ('a.svg', FileKind.image),
      ('a.gif', FileKind.image),
      ('a.mp4', FileKind.video),
      ('a.webm', FileKind.video),
      ('a.m4a', FileKind.audio),
      ('a.mp3', FileKind.audio),
      ('a.wav', FileKind.audio),
      ('a.pdf', FileKind.pdf),
      ('a.txt', FileKind.text),
      ('a.zip', FileKind.other),
      ('a', FileKind.other),
    ]) {
      expect(kindOf(name), kind, reason: name);
    }
  });

  test('every operation in the app belongs to its tool', () {
    // Every name that a tool writes to history, found in the code itself.
    final pattern = RegExp(
      r"'((?:image|video|audio|pdf|text|download)\.(?!dart')[a-z]+)'",
    );
    final found = {
      for (final file in Directory('lib/features').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.contains('/files/'))
          for (final match in pattern.allMatches(file.readAsStringSync()))
            match[1]!,
    };
    expect(found.length, greaterThanOrEqualTo(30));
    for (final operation in found) {
      expect(toolOf(operation), isNotNull, reason: operation);
    }
    expect(toolOf('unknown'), isNull);
  });

  test('a Latin word in an Arabic title keeps the date together', () async {
    await initializeDateFormatting('ar');
    final text = lookupAppLocalizations(const Locale('ar'))
        .fileOrigin(savedFile('a.pdf', operation: 'pdf.merge'));
    expect(text, startsWith('\u2068دمج ملفات PDF\u2069 · \u2068'));
    expect(text, contains('23 ديسمبر 2026'));
  });

  group('repository', () {
    const channel = MethodChannel('com.ma.toolix/files');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late Directory root;
    late HistoryStore history;
    late LocalFiles files;
    late LocalSavedFiles saved;
    setUpAll(sqfliteFfiInit);
    setUp(() async {
      root = await Directory.systemTemp.createTemp('toolix-files-test');
      final db = createDatabaseFactoryFfi(noIsolate: true);
      await db.setDatabasesPath(root.path);
      history = HistoryStore(db);
      final paths = TestPaths(root);
      files = LocalFiles(paths, history);
      saved = LocalSavedFiles(files, history, paths, DeviceSaver());
    });
    tearDown(() async {
      messenger.setMockMethodCallHandler(channel, null);
      await history.close();
      await root.delete(recursive: true);
    });

    Future<File> save(String name, [String operation = 'image.convert']) =>
        files.save(
          operation: operation,
          name: name,
          chunks: Stream.value([1, 2, 3]),
        );

    test('lists what still exists, newest first, with previews', () async {
      final heic = await save('a.heic');
      await File('${heic.path}.preview.png').writeAsBytes(pixel);
      final lost = await save('b.pdf', 'pdf.merge');
      await save('c.txt', 'text.image');
      await lost.delete();
      final list = await saved.all();
      expect(list.map((file) => file.name), ['c.txt', 'a.heic']);
      expect(list.last.preview, '${heic.path}.preview.png');
      expect(list.first.preview, isNull);
      expect(list.first.bytes, 3);
      await saved.delete(list.last);
      expect((await saved.all()).single.name, 'c.txt');
      expect(await heic.parent.exists(), isFalse);
    });

    test('opens through the system and explains refusals', () async {
      await save('a.pdf', 'pdf.merge');
      final file = (await saved.all()).single;
      Map<Object?, Object?>? sent;
      messenger.setMockMethodCallHandler(channel, (call) async {
        sent = call.arguments as Map<Object?, Object?>;
        return null;
      });
      await saved.open(file);
      expect(sent, {'path': file.path, 'mime': 'application/pdf'});
      for (final (code, failure) in [
        ('noApp', OpenFailure.noApp),
        ('io', OpenFailure.failed),
      ]) {
        messenger.setMockMethodCallHandler(
          channel,
          (_) async => throw PlatformException(code: code),
        );
        await expectLater(saved.open(file), throwsA(failure));
      }
    });
  });

  group('cubit', () {
    final photo = savedFile('a.jpg', bytes: 10);
    final film = savedFile('b.mp4', bytes: 900);
    final note = savedFile('c.txt', bytes: 50);
    late TestSavedFiles saved;
    late FilesCubit cubit;
    setUp(() async {
      saved = TestSavedFiles([photo, film, note]);
      cubit = FilesCubit(saved);
      await cubit.initialize();
    });
    tearDown(() => cubit.close());

    test('filters by kind and sorts by size', () {
      expect(cubit.state.kinds, [
        FileKind.image,
        FileKind.video,
        FileKind.text,
      ]);
      cubit.sort(FileOrder.largest);
      expect(cubit.state.shown, [film, note, photo]);
      cubit.show(FileKind.text);
      expect(cubit.state.shown, [note]);
    });

    test('follows new files and joins reads', () async {
      final before = saved.reads;
      saved.add(savedFile('new.png'));
      await pumpEventQueue();
      expect(cubit.state.files, hasLength(4));
      expect(saved.reads - before, 1);
      await Future.wait([for (var i = 0; i < 10; i++) cubit.load()]);
      expect(saved.reads - before, lessThanOrEqualTo(3));
    });

    test('nothing hidden can be deleted', () async {
      cubit
        ..select()
        ..selectAll()
        ..show(FileKind.text);
      expect(cubit.state.chosen, [note]);
      expect(cubit.state.selected, {note.path});
      cubit.show(null);
      expect(cubit.state.chosen, [note]);
      expect(await cubit.delete(cubit.state.chosen), 0);
      expect(cubit.state.files, [photo, film]);
      expect(cubit.state.selecting, isFalse);
    });

    test('a filter goes with its last file', () async {
      cubit.show(FileKind.text);
      await cubit.delete([note]);
      expect(cubit.state.kind, isNull);
      expect(cubit.state.shown, [photo, film]);
    });

    test('files that stay are counted', () async {
      saved.stuck.add(film.name);
      expect(await cubit.delete([photo, film, note]), 1);
      expect(cubit.state.files, [film]);
      expect(cubit.state.deleting, isFalse);
    });

    test('a failed read keeps an older list and can be repeated', () async {
      saved.loadError = StateError('x');
      await cubit.load();
      expect(cubit.state.phase, FilesPhase.ready);
      final other = FilesCubit(saved);
      addTearDown(other.close);
      await other.initialize();
      expect(other.state.phase, FilesPhase.failed);
      saved.loadError = null;
      other.retry();
      await pumpEventQueue();
      expect(other.state.files, hasLength(3));
    });

    test('opening reports why it failed', () async {
      expect(await cubit.open(photo), isNull);
      saved.openError = OpenFailure.noApp;
      expect(await cubit.open(photo), OpenFailure.noApp);
      saved.openError = StateError('x');
      expect(await cubit.open(photo), OpenFailure.failed);
      expect(await cubit.share([photo, note], _origin), isTrue);
      expect(saved.shared.single, [photo, note]);
    });
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      final look = '${language.name} / ${appearance.name}';
      final s = lookupAppLocalizations(Locale(language.name));

      Future<void> open(WidgetTester tester, TestSavedFiles saved) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await launch(
          tester,
          saved: saved,
          initial: Preferences(language: language, appearance: appearance),
        );
        await tapVisible(tester, find.text(s.navFiles));
      }

      testWidgets('an empty list leads to the tools in $look', (tester) async {
        final saved = TestSavedFiles();
        await open(tester, saved);
        expect(find.text(s.filesEmpty), findsOneWidget);
        expect(find.byTooltip(s.filesSelect), findsNothing);
        await tapVisible(tester, find.text(s.filesBrowse));
        expect(find.byType(ToolsScreen), findsOneWidget);
        // The tab learns about files saved while it is hidden.
        saved.add(savedFile('new.pdf', operation: 'pdf.merge'));
        await tapVisible(tester, find.text(s.navFiles));
        expect(find.text('new.pdf'), findsOneWidget);
        expect(find.textContaining(s.mergePdf), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('one file opens, shares, saves and goes in $look', (
        tester,
      ) async {
        final saved = TestSavedFiles([
          savedFile('photo.jpg'),
          savedFile('song.mp3', operation: 'audio.trim', bytes: 5000),
        ]);
        await open(tester, saved);
        expect(find.text(s.filesSummary(2, s.fileSize(6000))), findsOneWidget);
        Future<void> choose(String action) async {
          await tapVisible(tester, find.text('song.mp3'));
          await tapVisible(tester, find.text(action));
        }

        await choose(s.filesOpen);
        expect(saved.opened.single.name, 'song.mp3');
        await choose(s.filesShare);
        expect(saved.shared.single.single.name, 'song.mp3');
        await choose(s.dlSaveToDevice);
        expect(find.text(s.dlSavedToDevice), findsOneWidget);
        saved.openError = OpenFailure.noApp;
        await choose(s.filesOpen);
        expect(find.text(s.filesNoApp), findsOneWidget);
        await choose(s.filesDelete);
        expect(find.text(s.filesDeleteTitle(1)), findsOneWidget);
        await tapVisible(tester, find.text(s.cancel));
        expect(saved.files, hasLength(2));
        await choose(s.filesDelete);
        await tapVisible(tester, find.text(s.filesDelete));
        expect(saved.files.single.name, 'photo.jpg');
        expect(find.text('song.mp3'), findsNothing);
        expect(find.text(s.filesDeleted(1)), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('several files are chosen and deleted in $look', (
        tester,
      ) async {
        final saved = TestSavedFiles([
          for (var i = 0; i < 5; i++) savedFile('$i.jpg', bytes: 100 + i),
          savedFile('clip.mp4', operation: 'video.gif', bytes: 9000),
        ]);
        await open(tester, saved);
        await tester.longPress(find.text('1.jpg'));
        await tester.pumpAndSettle();
        expect(find.text(s.filesSelected(1)), findsOneWidget);
        // Back leaves the selection, not the tab.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text(s.filesSelected(1)), findsNothing);
        expect(find.byType(FilesScreen), findsOneWidget);
        await tapVisible(tester, find.byTooltip(s.filesSelect));
        await tapVisible(tester, find.text('0.jpg'));
        await tapVisible(tester, find.byType(Checkbox).at(1));
        expect(find.text(s.filesSelected(2)), findsOneWidget);
        await tapVisible(tester, find.byTooltip(s.filesShare));
        expect(saved.shared.single, hasLength(2));
        // The kinds are at the top of the list.
        await tester.drag(find.text('2.jpg'), const Offset(0, 600));
        await tester.pumpAndSettle();
        await tapVisible(
          tester,
          find.widgetWithText(ChoiceChip, s.categoryImages),
        );
        await tapVisible(tester, find.byTooltip(s.filesSelectAll));
        expect(find.text(s.filesSelected(5)), findsOneWidget);
        saved.stuck.add('3.jpg');
        await tapVisible(tester, find.byTooltip(s.filesDelete));
        await tapVisible(
          tester,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(s.filesDelete),
          ),
        );
        expect(find.text(s.filesDeleteFailed(1)), findsOneWidget);
        expect(saved.files.map((file) => file.name), ['3.jpg', 'clip.mp4']);
        await tapVisible(tester, find.widgetWithText(ChoiceChip, s.filesAll));
        await tapVisible(tester, find.byTooltip(s.filesSort));
        await tapVisible(
          tester,
          find.widgetWithText(CheckedPopupMenuItem<FileOrder>, s.filesLargest),
        );
        expect(
          tester.getTopLeft(find.text('clip.mp4')).dy,
          lessThan(tester.getTopLeft(find.text('3.jpg')).dy),
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a list that cannot be read offers another try', (tester) async {
    final saved = TestSavedFiles([savedFile('a.jpg')])
      ..loadError = StateError('x');
    await launch(tester, saved: saved);
    await tapVisible(tester, find.text('My files'));
    expect(find.text('Couldn’t load your files.'), findsOneWidget);
    saved.loadError = null;
    await tapVisible(tester, find.text('Try again'));
    expect(find.text('a.jpg'), findsOneWidget);
  });
}
