import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/home/domain/catalog.dart';
import 'package:toolix/features/home/presentation/tool_views.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/images/presentation/photo_tool_view.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/features/workflows/domain/workflow.dart';
import 'package:toolix/features/workflows/domain/workflow_json.dart';
import 'package:toolix/features/workflows/presentation/workflow_editor_cubit.dart';
import 'package:toolix/features/workflows/presentation/workflow_run_cubit.dart';
import 'package:toolix/features/workflows/presentation/workflow_views.dart';
import 'package:toolix/features/workflows/presentation/workflows_cubit.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

const _website = Workflow(
  id: '1',
  name: 'Website',
  edge: 1080,
  removeMetadata: true,
  format: PhotoFormat.webp,
  kilobytes: 200,
  zip: true,
);
const _origin = (x: 0.0, y: 0.0, width: 1.0, height: 1.0);

Photo _photo(
  PhotoFormat format, {
  PixelSize size = const PixelSize(800, 600),
  int bytes = 90000,
  int frames = 1,
  bool canWriteHeic = true,
  String name = 'a',
}) => Photo(
  path: '/picked/$name.${format.extension}',
  name: '$name.${format.extension}',
  bytes: bytes,
  size: size,
  format: format,
  preview: pixel,
  frames: frames,
  canWriteHeic: canWriteHeic,
);

PhotoSelection _chosen(List<Photo> photos) =>
    (photos: photos, failed: 0, failure: null, limited: false);

void main() {
  group('shared file', () {
    test('holds every step and comes back the same', () {
      final json = jsonDecode(encodeWorkflow(_website));
      expect(json, {
        'type': 'toolix.workflow',
        'version': 1,
        'name': 'Website',
        'steps': [
          {'tool': 'resize', 'longestSide': 1080},
          {'tool': 'removeMetadata'},
          {'tool': 'convert', 'format': 'webp'},
          {'tool': 'compress', 'maxKilobytes': 200},
          {'tool': 'zip'},
        ],
      });
      expect(decodeWorkflow(encodeWorkflow(_website)), _website.withId(''));
      for (final format in workflowFormats) {
        final one = Workflow(name: 'صور 📷', format: format);
        expect(decodeWorkflow(encodeWorkflow(one)), one);
      }
    });

    Map<String, Object?> file([Map<String, Object?> changes = const {}]) => {
      ...jsonDecode(encodeWorkflow(_website)) as Map<String, Object?>,
      ...changes,
    };

    test('refuses anything it would have to guess or leave out', () {
      for (final (text, failure) in [
        ('', WorkflowFailure.invalid),
        ('not json', WorkflowFailure.invalid),
        ('[]', WorkflowFailure.invalid),
        ('{}', WorkflowFailure.invalid),
        (jsonEncode(file({'type': 'other'})), WorkflowFailure.invalid),
        (jsonEncode(file({'version': 2})), WorkflowFailure.newer),
        (jsonEncode(file({'version': '1'})), WorkflowFailure.invalid),
        (jsonEncode(file({'version': 0})), WorkflowFailure.invalid),
        (jsonEncode(file({'name': '  \n '})), WorkflowFailure.invalid),
        (jsonEncode(file({'name': 4})), WorkflowFailure.invalid),
        for (final steps in <Object?>[
          null,
          'zip',
          <Object>[],
          ['zip'],
          [
            {'tool': 'upload'},
          ],
          [
            {'tool': 'zip'},
            {'tool': 'zip'},
          ],
          [
            {'tool': 'zip'},
            {'step': 'zip'},
          ],
          [
            {'tool': 'resize'},
          ],
          [
            {'tool': 'resize', 'longestSide': 15},
          ],
          [
            {'tool': 'resize', 'longestSide': 4097},
          ],
          [
            {'tool': 'resize', 'longestSide': 1080.5},
          ],
          [
            {'tool': 'compress', 'maxKilobytes': -1},
          ],
          [
            {'tool': 'compress', 'maxKilobytes': '200'},
          ],
          [
            {'tool': 'convert', 'format': 'heif'},
          ],
          [
            {'tool': 'convert'},
          ],
        ])
          (jsonEncode(file({'steps': steps})), WorkflowFailure.invalid),
      ]) {
        expect(() => decodeWorkflow(text), throwsA(failure), reason: text);
      }
    });

    test('accepts another order and cleans the name', () {
      final json = file({
        'name': '  Web\u202e\nsite ${'x' * 80}',
        'steps': [
          {'tool': 'zip'},
          {'tool': 'resize', 'longestSide': 640},
        ],
      });
      final workflow = decodeWorkflow(jsonEncode(json));
      expect(workflow.name, startsWith('Web site xxx'));
      expect(workflow.name, hasLength(workflowNameLimit));
      expect(workflow.steps, [WorkflowStep.resize, WorkflowStep.zip]);
      // Emoji are counted whole.
      expect(workflowName('👨‍👩‍👧' * 61), '👨‍👩‍👧' * 60);
    });
  });

  group('one encoding for all steps', () {
    test('joins resizing, converting and limiting', () {
      final job = workflowJob(
        _photo(PhotoFormat.jpeg, size: const PixelSize(4000, 3000)),
        _website,
      )!;
      expect(job.format, PhotoFormat.webp);
      expect(job.size, const PixelSize(1080, 810));
      expect(job.stripMetadata, isFalse);
    });

    test('leaves the picture alone when only metadata has to go', () {
      final photo = _photo(PhotoFormat.webp);
      final job = workflowJob(photo, _website)!;
      expect(job.stripMetadata, isTrue);
      expect((job.format, job.size), (photo.format, photo.size));
      // A larger file has to be encoded again.
      final large = _photo(PhotoFormat.webp, bytes: 200001);
      expect(workflowJob(large, _website)!.stripMetadata, isFalse);
      expect(
        workflowJob(_photo(PhotoFormat.webp, bytes: 200000), _website),
        job,
      );
    });

    test('skips a photo without work, unless a ZIP has to hold it', () {
      const small = Workflow(name: 'a', edge: 1080);
      final photo = _photo(PhotoFormat.png);
      expect(workflowJob(photo, small), isNull);
      final kept = workflowJob(
        photo,
        const Workflow(name: 'a', edge: 1080, zip: true),
      )!;
      expect(kept.stripMetadata, isFalse);
      expect((kept.format, kept.size), (photo.format, photo.size));
    });

    test('keeps the format where it can', () {
      const small = Workflow(name: 'a', edge: 100);
      for (final (photo, format) in [
        (_photo(PhotoFormat.jpeg), PhotoFormat.jpeg),
        (_photo(PhotoFormat.png), PhotoFormat.png),
        (_photo(PhotoFormat.gif), PhotoFormat.gif),
        (_photo(PhotoFormat.avif), PhotoFormat.avif),
        (_photo(PhotoFormat.heif), PhotoFormat.heif),
        (_photo(PhotoFormat.heif, canWriteHeic: false), PhotoFormat.jpeg),
        (_photo(PhotoFormat.bmp), PhotoFormat.png),
        (_photo(PhotoFormat.tiff), PhotoFormat.png),
      ]) {
        final job = workflowJob(photo, small)!;
        expect(job.format, format, reason: '${photo.format}');
        expect(job.size, const PixelSize(100, 75));
      }
      // A drawing has no pixels to reduce until it is converted.
      final drawing = _photo(PhotoFormat.svg);
      expect(workflowJob(drawing, small), isNull);
      expect(
        workflowJob(
          drawing,
          const Workflow(name: 'a', edge: 100, format: PhotoFormat.png),
        )!.size,
        const PixelSize(100, 75),
      );
    });
  });

  group('list and editor', () {
    test('loads, deletes, shares and reports failures', () async {
      final store = MemoryWorkflows([_website]);
      final cubit = WorkflowsCubit(store);
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state.workflows, [_website]);
      expect(await cubit.share(_website, _origin), isTrue);
      expect(store.shared, [_website]);
      store.file = () async => throw WorkflowFailure.newer;
      expect(await cubit.open(), isNull);
      expect(cubit.state.failure, WorkflowFailure.newer);
      expect(cubit.state.workflows, [_website]);
      store.file = () async => _website.withId('');
      expect(await cubit.open(), _website.withId(''));
      expect(cubit.state.failure, isNull);
      store.fail = true;
      await cubit.remove(_website);
      expect(cubit.state.failure, WorkflowFailure.storage);
      expect(await cubit.share(_website, _origin), isFalse);
      store.fail = false;
      await cubit.remove(_website);
      expect(cubit.state.workflows, isEmpty);
      store.fail = true;
      await cubit.load();
      expect(cubit.state.phase, WorkflowsPhase.failed);
    });

    test('saves only complete workflows and keeps values of steps', () async {
      final store = MemoryWorkflows();
      final cubit = WorkflowEditorCubit(store, const Workflow(name: ''));
      addTearDown(cubit.close);
      expect(cubit.state.workflow, isNull);
      expect(await cubit.save(), isFalse);
      cubit.rename('  Mine ');
      expect(cubit.state.workflow, isNull);
      cubit
        ..toggle(WorkflowStep.resize, on: true)
        ..setEdge('9000');
      expect(cubit.state.workflow, isNull);
      cubit
        ..setEdge('1200')
        ..toggle(WorkflowStep.resize, on: false)
        ..toggle(WorkflowStep.compress, on: true)
        ..setKilobytes('')
        ..toggle(WorkflowStep.resize, on: true);
      expect(cubit.state.edge, '1200');
      expect(cubit.state.workflow, isNull);
      cubit.setKilobytes('50');
      expect(await cubit.save(), isTrue);
      expect(store.saved, [
        const Workflow(id: '1', name: 'Mine', edge: 1200, kilobytes: 50),
      ]);
    });

    test('explains a full list and a failed write', () async {
      final store = MemoryWorkflows([
        for (var i = 0; i < workflowLimit; i++) _website.withId('$i'),
      ]);
      final cubit = WorkflowEditorCubit(store, _website.withId(''));
      addTearDown(cubit.close);
      expect(await cubit.save(), isFalse);
      expect(cubit.state.failure, WorkflowFailure.full);
      store.fail = true;
      expect(await cubit.save(), isFalse);
      expect(cubit.state.failure, WorkflowFailure.storage);
      expect(cubit.state.saving, isFalse);
    });
  });

  group('running', () {
    late TestPhotos photos;
    late TestRunner runner;
    setUp(() {
      photos = TestPhotos();
      runner = TestRunner();
    });
    Future<WorkflowRunCubit> ready(
      Workflow workflow, [
      List<Photo>? chosen,
    ]) async {
      photos.many = (_) async => _chosen(
        chosen ??
            [
              for (final name in ['a', 'b', 'c'])
                _photo(
                  PhotoFormat.jpeg,
                  size: const PixelSize(4000, 3000),
                  name: name,
                ),
            ],
      );
      final cubit = WorkflowRunCubit(photos, runner, workflow);
      addTearDown(cubit.close);
      await cubit.initialize();
      await cubit.pick();
      return cubit;
    }

    test('saves one ZIP and removes the folder of its images', () async {
      final cubit = await ready(_website);
      await cubit.run();
      expect(runner.calls.map((call) => call.maxBytes), everyElement(200000));
      expect(runner.calls.map((call) => call.folder), everyElement('/draft/1'));
      expect(runner.packed.single, cubit.state.copies);
      expect(runner.closed, ['/draft/1']);
      expect(cubit.state.failure, isNull);
      expect(cubit.state.pack!.name, 'toolix-9.zip');
      // The images are gone, so none of them can be shared again.
      expect(cubit.state.recent, isEmpty);
      expect(await cubit.share([cubit.state.pack!], _origin), isTrue);
      expect(runner.sharedPacks, [cubit.state.pack]);
      expect(photos.shared, isEmpty);
      cubit.clear();
      expect(cubit.state.pack, isNull);
    });

    test('a photo that fails stays out of the ZIP', () async {
      runner.work = (call) async => runner.calls.length == 2
          ? throw PhotoFailure.targetSize
          : const PixelSize(700, 525);
      final cubit = await ready(_website);
      await cubit.run();
      expect(runner.packed.single, hasLength(2));
      expect(cubit.state.items[1].failure, PhotoFailure.targetSize);
      expect(cubit.state.items[0].size, const PixelSize(700, 525));
    });

    test('saves separate copies without a ZIP', () async {
      final cubit = await ready(const Workflow(name: 'a', edge: 1080), [
        _photo(PhotoFormat.jpeg, size: const PixelSize(4000, 3000)),
        _photo(PhotoFormat.jpeg, name: 'small'),
      ]);
      await cubit.run();
      expect(runner.opened, 0);
      expect(runner.calls.single.folder, isNull);
      expect(cubit.state.items[1].skipped, isTrue);
      expect(cubit.state.pack, isNull);
      expect(cubit.state.recent, cubit.state.copies);
      expect(await cubit.share(cubit.state.copies, _origin), isTrue);
      expect(photos.shared, cubit.state.copies);
    });

    for (final (name, packing) in [('an image', false), ('the ZIP', true)]) {
      test('cancelling during $name saves nothing', () async {
        final gate = Completer<void>();
        final cubit = await ready(_website);
        if (packing) {
          runner.packing = () => gate.future;
        } else {
          runner.work = (call) async {
            if (runner.calls.length == 2) await gate.future;
            return call.job.size;
          };
        }
        final running = cubit.run();
        // A second tap changes nothing.
        await cubit.run();
        await pumpEventQueue();
        cubit.cancel();
        gate.complete();
        await running;
        expect(cubit.state.failure, PhotoFailure.cancelled);
        expect(cubit.state.copies, isEmpty);
        expect(cubit.state.pack, isNull);
        expect(runner.packed, isEmpty);
        expect(runner.closed, ['/draft/1']);
      });
    }

    test('full storage while packing is reported', () async {
      runner.packing = () async => throw PhotoFailure.storageFull;
      final cubit = await ready(_website);
      await cubit.run();
      expect(cubit.state.failure, PhotoFailure.storageFull);
      expect(cubit.state.copies, isEmpty);
      expect(runner.closed, ['/draft/1']);
    });

    test('leaving the page still removes the folder and photos', () async {
      final gate = Completer<void>();
      runner.work = (call) async {
        await gate.future;
        return call.job.size;
      };
      final cubit = await ready(_website);
      final running = cubit.run();
      await pumpEventQueue();
      await cubit.close();
      gate.complete();
      await running;
      expect(runner.packed, isEmpty);
      expect(runner.closed, ['/draft/1']);
      expect(photos.discarded, hasLength(3));
    });
  });

  group('pages', () {
    Future<AppLocalizations> open(
      WidgetTester tester, {
      required MemoryWorkflows store,
      TestPhotos? photos,
      TestRunner? runner,
      AppLanguage language = AppLanguage.en,
      Appearance appearance = Appearance.light,
      Size size = const Size(360, 780),
    }) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await launch(
        tester,
        workflows: store,
        photos: photos,
        runner: runner,
        initial: Preferences(language: language, appearance: appearance),
      );
      final strings = lookupAppLocalizations(Locale(language.name));
      await tapVisible(tester, find.text(strings.categoryImages));
      await tapVisible(tester, find.text(strings.toolName(Tool.workflow)));
      return strings;
    }

    for (final language in [AppLanguage.en, AppLanguage.ar]) {
      for (final appearance in [Appearance.light, Appearance.dark]) {
        testWidgets(
          'example to shared ZIP in ${language.name} ${appearance.name}',
          (tester) async {
            final store = MemoryWorkflows();
            final runner = TestRunner();
            final photos = TestPhotos()
              ..many = (_) async => _chosen([
                testPhoto('big.jpg', const PixelSize(4000, 3000)),
                _photo(PhotoFormat.webp, name: 'clean'),
              ]);
            final strings = await open(
              tester,
              store: store,
              photos: photos,
              runner: runner,
              language: language,
              appearance: appearance,
            );
            expect(find.text(strings.workflowEmpty), findsOneWidget);
            await tapVisible(tester, find.text(strings.workflowExample));
            await tapVisible(tester, find.text(strings.workflowSave));
            expect(store.saved.single.steps, WorkflowStep.values);
            // Back on the list, with every step in words.
            for (final step in WorkflowStep.values) {
              expect(
                find.text(strings.workflowStep(store.saved.single, step)),
                findsOneWidget,
              );
            }
            await tapVisible(tester, find.text(strings.workflowExampleName));
            await tapVisible(tester, find.text(strings.choosePhotos));
            expect(photos.picks.single.anyFormat, isTrue);
            expect(find.text(strings.workflowCleaned), findsOneWidget);
            await tapVisible(tester, find.text(strings.workflowRun));
            expect(find.text(strings.batchPacked(2, 2)), findsOneWidget);
            // The images are only in the ZIP.
            expect(find.byTooltip(strings.shareCopy), findsNothing);
            expect(
              find.textContaining(
                strings.photoSize(const PixelSize(1080, 810)),
              ),
              findsOneWidget,
            );
            await tapVisible(tester, find.text(strings.workflowShareZip));
            expect(runner.sharedPacks, hasLength(1));
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('makes, edits, shares and deletes a workflow', (tester) async {
      final store = MemoryWorkflows();
      final strings = await open(tester, store: store);
      await tapVisible(tester, find.text(strings.workflowNew));
      expect(find.text(strings.workflowNeedsName), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Mail');
      await tester.pump();
      expect(find.text(strings.workflowNeedsStep), findsOneWidget);
      await tapVisible(tester, find.text(strings.stepResize));
      final field = find.descendant(
        of: find.byType(AppNumberField),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, '5');
      await tester.pump();
      expect(find.text(strings.workflowRange(16, 4096)), findsOneWidget);
      await tapVisible(tester, find.text(strings.pixels(1600)));
      expect(find.text(strings.workflowRange(16, 4096)), findsNothing);
      await tapVisible(tester, find.text(strings.workflowSave));
      expect(store.saved.single.edge, 1600);

      Future<void> choose(String action) async {
        await tapVisible(tester, find.byTooltip(strings.workflowMenu('Mail')));
        await tapVisible(tester, find.text(action));
      }

      await choose(strings.workflowEdit);
      await tapVisible(tester, find.text(strings.stepMetadata));
      await tapVisible(tester, find.text(strings.workflowSave));
      expect(store.saved.single.removeMetadata, isTrue);
      await choose(strings.workflowShare);
      expect(store.shared.single.name, 'Mail');
      await choose(strings.workflowDelete);
      await tapVisible(tester, find.text(strings.cancel));
      expect(store.saved, hasLength(1));
      await choose(strings.workflowDelete);
      await tapVisible(tester, find.text(strings.workflowDelete));
      expect(store.saved, isEmpty);
      expect(find.text(strings.workflowEmpty), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a shared workflow is shown before it is saved', (
      tester,
    ) async {
      final store = MemoryWorkflows()
        ..file = () async => throw WorkflowFailure.invalid;
      final strings = await open(tester, store: store);
      await tapVisible(tester, find.text(strings.workflowImport));
      expect(find.text(strings.workflowInvalid), findsOneWidget);
      store.file = () async => _website.withId('');
      await tapVisible(tester, find.text(strings.workflowImport));
      expect(store.saved, isEmpty);
      expect(find.text('Website'), findsOneWidget);
      await tapVisible(tester, find.text(strings.workflowSave));
      expect(store.saved.single.withId(''), _website.withId(''));
    });

    for (final language in [AppLanguage.en, AppLanguage.ar]) {
      testWidgets('fits a small screen with large text in ${language.name}', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final store = MemoryWorkflows([_website]);
        final strings = await open(
          tester,
          store: store,
          language: language,
          size: const Size(320, 568),
        );
        await tapVisible(
          tester,
          find.byTooltip(strings.workflowMenu('Website')),
        );
        await tapVisible(tester, find.text(strings.workflowEdit));
        await tester.scrollUntilVisible(
          find.text(strings.stepZipInfo),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('search finds it', (tester) async {
      await launch(tester);
      final english = lookupAppLocalizations(const Locale('en'));
      final arabic = lookupAppLocalizations(const Locale('ar'));
      expect(findTools('workflow', english.toolWords), [Tool.workflow]);
      expect(findTools('automation', english.toolWords), [Tool.workflow]);
      expect(findTools('سير العمل', arabic.toolWords), [Tool.workflow]);
      expect(findTools('أتمتة', arabic.toolWords), [Tool.workflow]);
    });
  });
}
