import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/features/images/presentation/photo_tool_view.dart';
import 'package:toolix/features/home/domain/catalog.dart';
import 'package:toolix/features/home/presentation/tool_views.dart';
import 'package:toolix/features/image_compression/presentation/compression_cubit.dart';
import 'package:toolix/features/image_convert/presentation/convert_cubit.dart';
import 'package:toolix/features/image_metadata/domain/metadata_job.dart';
import 'package:toolix/features/image_metadata/presentation/metadata_cubit.dart';
import 'package:toolix/features/image_resize/domain/resize.dart';
import 'package:toolix/features/image_resize/presentation/resize_cubit.dart';
import 'package:toolix/features/images/domain/metadata.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/images/presentation/photo_batch_cubit.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

PhotoSelection _chosen(
  List<Photo> photos, {
  int failed = 0,
  PhotoFailure? failure,
  bool limited = false,
}) => (photos: photos, failed: failed, failure: failure, limited: limited);

List<Photo> _photos(int count, {PhotoFormat format = PhotoFormat.png}) => [
  for (var i = 0; i < count; i++)
    testPhoto(
      'photo-$i.${format.extension}',
      const PixelSize(4000, 3000),
      format,
    ),
];

SavedPhoto _copy(int i) =>
    (name: 'toolix-$i.png', path: '/documents/toolix-$i.png', bytes: 1000 + i);

/// Saves copies in order, failing or waiting where a test asks.
class _Work {
  _Work(this.photos);
  final TestPhotos photos;
  var calls = 0;
  final failures = <int, PhotoFailure>{};
  Completer<void>? gate;
  final jobs = <PhotoJob>[];

  void install() => photos.work = (call) async {
    final index = calls++;
    jobs.add(call.job);
    call.saving(.5);
    if (gate case final gate?) await gate.future;
    if (call.cancelled()) throw PhotoFailure.cancelled;
    if (failures[index] case final failure?) throw failure;
    return _copy(index);
  };
}

void main() {
  group('batch flow', () {
    late TestPhotos photos;
    late CompressionBatchCubit cubit;
    setUp(() {
      photos = TestPhotos();
      cubit = CompressionBatchCubit(photos);
    });
    tearDown(() => cubit.close());

    test('adds photos up to the limit and removes or clears them', () async {
      await cubit.initialize();
      expect(cubit.state.phase, BatchPhase.idle);
      photos.many = (limit) async => _chosen(_photos(3));
      await cubit.pick();
      expect(cubit.state.items, hasLength(3));
      expect(photos.limits, [batchLimit]);
      photos.many = (limit) async => _chosen(
        [testPhoto('more.png')],
        failed: 2,
        failure: PhotoFailure.unsupported,
        limited: true,
      );
      await cubit.pick(fromFiles: true);
      expect(photos.limits.last, batchLimit - 3);
      expect(cubit.state.items, hasLength(4));
      expect(
        cubit.state.notice,
        const BatchNotice(
          failure: PhotoFailure.unsupported,
          failed: 2,
          limited: true,
        ),
      );
      cubit.remove(cubit.state.items.first);
      expect(cubit.state.items, hasLength(3));
      expect(photos.discarded, ['photo-0.png']);
      cubit.clear();
      expect(cubit.state.phase, BatchPhase.idle);
      expect(photos.discarded, hasLength(4));
    });

    test('a full batch accepts no more photos', () async {
      await cubit.initialize();
      photos.many = (limit) async => _chosen(_photos(batchLimit));
      await cubit.pick();
      expect(cubit.state.canAdd, isFalse);
      await cubit.pick();
      expect(photos.limits, [batchLimit]);
    });

    test('processes every photo and continues after a failure', () async {
      final work = _Work(photos)
        ..failures[1] = PhotoFailure.noReduction
        ..install();
      await cubit.initialize();
      photos.many = (_) async => _chosen(_photos(3));
      await cubit.pick();
      cubit.setQuality(0);
      final phases = <(BatchPhase, int?)>[];
      final listening = cubit.stream.listen(
        (state) => phases.add((state.phase, state.current)),
      );
      await cubit.run();
      await pumpEventQueue();
      await listening.cancel();
      expect(work.jobs.map((job) => job.quality), [10, 10, 10]);
      expect(
        phases.where((p) => p.$1 == BatchPhase.running).map((p) => p.$2),
        containsAllInOrder([0, 1, 2]),
      );
      final items = cubit.state.items;
      expect(cubit.state.phase, BatchPhase.done);
      expect(items[0].copy, _copy(0));
      expect(items[1].failure, PhotoFailure.noReduction);
      expect(items[2].copy, _copy(2));
      expect(cubit.state.copies, [_copy(0), _copy(2)]);
      expect(cubit.state.recent.take(2), [_copy(2), _copy(0)]);
      expect(cubit.state.failure, isNull);
      expect(
        await cubit.share(cubit.state.copies, (
          x: 0,
          y: 0,
          width: 1,
          height: 1,
        )),
        isTrue,
      );
      expect(photos.shared, [_copy(0), _copy(2)]);
      expect(
        await cubit.share([testCopy], (x: 0, y: 0, width: 1, height: 1)),
        isFalse,
      );
    });

    test('full storage stops the batch', () async {
      _Work(photos)
        ..failures[0] = PhotoFailure.storageFull
        ..install();
      await cubit.initialize();
      photos.many = (_) async => _chosen(_photos(2));
      await cubit.pick();
      await cubit.run();
      expect(cubit.state.failure, PhotoFailure.storageFull);
      expect(cubit.state.items[1].finished, isFalse);
    });

    test('cancelling keeps finished copies and leaves the rest', () async {
      final work = _Work(photos)..install();
      await cubit.initialize();
      photos.many = (_) async => _chosen(_photos(3));
      await cubit.pick();
      work.gate = Completer();
      final running = cubit.run();
      await pumpEventQueue();
      cubit.cancel();
      expect(cubit.state.phase, BatchPhase.cancelling);
      work.gate!.complete();
      await running;
      expect(cubit.state.phase, BatchPhase.done);
      expect(cubit.state.failure, PhotoFailure.cancelled);
      expect(cubit.state.items.where((item) => item.finished), isEmpty);
      expect(work.calls, 1);
    });

    test('closing while running releases every photo afterwards', () async {
      final work = _Work(photos)..install();
      await cubit.initialize();
      photos.many = (_) async => _chosen(_photos(2));
      await cubit.pick();
      work.gate = Completer();
      final running = cubit.run();
      await pumpEventQueue();
      await cubit.close();
      expect(photos.discarded, isEmpty);
      work.gate!.complete();
      await running;
      expect(photos.discarded, hasLength(2));
    });

    test('recovers photos the system returned after a restart', () async {
      photos.recoveredMany = () async => _chosen(_photos(2));
      await cubit.initialize();
      expect(cubit.state.phase, BatchPhase.ready);
      expect(cubit.state.items, hasLength(2));
    });
  });

  group('tool rules', () {
    test('resize rules skip photos that are already small', () {
      const rule = ResizeRule.edge(1600);
      expect(
        rule.sizeFor(const PixelSize(4000, 3000)),
        const PixelSize(1600, 1200),
      );
      expect(rule.sizeFor(const PixelSize(1200, 900)), isNull);
      expect(
        const ResizeRule.percent(50).sizeFor(const PixelSize(10000, 500)),
        const PixelSize(4096, 205),
      );
      final cubit = ResizeBatchCubit(TestPhotos());
      expect(
        cubit.jobFor(testPhoto(), const ResizeRule.percent(25))!.size,
        const PixelSize(1000, 750),
      );
      expect(
        cubit.jobFor(
          testPhoto('a.png', const PixelSize(900, 600)),
          const ResizeRule.edge(1080),
        ),
        isNull,
      );
    });

    test('conversion skips photos already in the target format', () {
      final cubit = ConvertBatchCubit(TestPhotos());
      expect(cubit.jobFor(testPhoto(), PhotoFormat.png), isNull);
      expect(
        cubit.jobFor(testPhoto(), PhotoFormat.webp)!.format,
        PhotoFormat.webp,
      );
      expect(
        cubit.jobFor(
          testPhoto('a.png', const PixelSize(9, 9), PhotoFormat.png, 1, false),
          PhotoFormat.heif,
        ),
        isNull,
      );
    });

    test('metadata jobs copy the file as it is, or skip it', () async {
      final photos = TestPhotos()
        ..found = (photo) async => switch (photo.name) {
          'clean.png' => const {},
          'broken.png' => throw PhotoFailure.unsupported,
          _ => const {MetadataKind.location, MetadataKind.device},
        };
      final cubit = MetadataCubit(photos);
      addTearDown(cubit.close);
      await cubit.initialize();
      photos.many = (_) async => _chosen([
        testPhoto('gps.png'),
        testPhoto('clean.png'),
        testPhoto('broken.png'),
      ]);
      await cubit.pick();
      final findings = cubit.state.settings;
      final [gps, clean, broken] = [
        for (final item in cubit.state.items) item.source,
      ];
      expect(findings[gps], {MetadataKind.location, MetadataKind.device});
      expect(findings[clean], isEmpty);
      expect(findings[broken], isNull);
      final job = metadataJob(gps, findings)!;
      expect(job.stripMetadata, isTrue);
      expect((job.size, job.format), (gps.size, gps.format));
      expect(metadataJob(clean, findings), isNull);
      // Removing reports why an unreadable file failed.
      expect(metadataJob(broken, findings), isNotNull);
      expect(photos.picks.single.anyFormat, isTrue);
    });
  });

  group('pages', () {
    Future<AppLocalizations> open(
      WidgetTester tester,
      TestPhotos photos,
      Tool tool, {
      AppLanguage language = AppLanguage.en,
      Appearance appearance = Appearance.light,
    }) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await launch(
        tester,
        photos: photos,
        initial: Preferences(language: language, appearance: appearance),
      );
      final strings = lookupAppLocalizations(Locale(language.name));
      await tapVisible(tester, find.text(strings.categoryImages));
      await tapVisible(tester, find.text(strings.toolName(tool)));
      return strings;
    }

    for (final language in [AppLanguage.en, AppLanguage.ar]) {
      for (final appearance in [Appearance.light, Appearance.dark]) {
        testWidgets('metadata in ${language.name} ${appearance.name}', (
          tester,
        ) async {
          final photos = TestPhotos()
            ..found = (photo) async => photo.name == 'clean.png'
                ? const {}
                : const {MetadataKind.location, MetadataKind.date};
          var saved = 0;
          photos.work = (call) async => _copy(saved++);
          photos.many = (_) async =>
              _chosen([testPhoto('gps.png'), testPhoto('clean.png')]);
          final strings = await open(
            tester,
            photos,
            Tool.metadata,
            language: language,
            appearance: appearance,
          );
          expect(find.text(strings.metadataHelp), findsOneWidget);
          await tapVisible(tester, find.text(strings.choosePhotos));
          final found = strings.metadataFound(
            [
              strings.metadataLocation,
              strings.metadataDate,
            ].join(strings.listSeparator),
          );
          expect(find.text(found), findsOneWidget);
          expect(find.text(strings.metadataNone), findsOneWidget);
          expect(find.text(strings.batchCount(2, batchLimit)), findsOneWidget);
          await tapVisible(tester, find.text(strings.metadataAction(2)));
          expect(find.text(strings.batchSaved(1, 2)), findsOneWidget);
          expect(
            find.text(
              strings.metadataRemoved(
                [
                  strings.metadataLocation,
                  strings.metadataDate,
                ].join(strings.listSeparator),
              ),
            ),
            findsOneWidget,
          );
          // A single copy is shared with the singular label.
          await tapVisible(tester, find.text(strings.shareCopy).first);
          expect(photos.shared, [_copy(0)]);
          await tapVisible(tester, find.text(strings.newBatch));
          expect(find.text(strings.choosePhotos), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('single tools open their batch page', (tester) async {
      final photos = TestPhotos()
        ..many = ((_) async => _chosen(_photos(2)))
        ..work = ((call) async => _copy(call.job.quality));
      final strings = await open(tester, photos, Tool.compress);
      await tapVisible(tester, find.text(strings.severalPhotos));
      expect(find.text(strings.batchPhotoHelp), findsOneWidget);
      await tapVisible(tester, find.text(strings.choosePhotos));
      expect(find.text(strings.compressBatchAction(2)), findsOneWidget);
      await tapVisible(tester, find.byTooltip(strings.removePhoto).first);
      expect(find.text(strings.compressBatchAction(1)), findsOneWidget);
      await tapVisible(tester, find.text(strings.compressBatchAction(1)));
      expect(find.text(strings.batchSaved(1, 1)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('resize and convert batches describe each photo', (
      tester,
    ) async {
      final photos = TestPhotos()
        ..many = (_) async => _chosen([
          testPhoto('big.png'),
          testPhoto('small.png', const PixelSize(800, 600)),
        ]);
      var strings = await open(tester, photos, Tool.resize);
      await tapVisible(tester, find.text(strings.severalPhotos));
      await tapVisible(tester, find.text(strings.choosePhotos));
      expect(
        find.text(
          strings.resizeTo(strings.photoSize(const PixelSize(2000, 1500))),
        ),
        findsOneWidget,
      );
      await tapVisible(tester, find.text(strings.pixels(1080)));
      expect(find.text(strings.alreadySmaller), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      strings = await open(
        tester,
        photos,
        Tool.convert,
        language: AppLanguage.ar,
      );
      await tapVisible(tester, find.text(strings.severalPhotos));
      await tapVisible(tester, find.text(strings.choosePhotos));
      expect(photos.picks.last.anyFormat, isTrue);
      await tapVisible(tester, find.text(strings.convertBatchAction(2)));
      expect(find.text(strings.batchSaved(2, 2)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('search finds the privacy tool and batch modes', (
      tester,
    ) async {
      await launch(tester);
      final english = lookupAppLocalizations(const Locale('en'));
      final arabic = lookupAppLocalizations(const Locale('ar'));
      expect(findTools('exif', english.toolWords), [Tool.metadata]);
      expect(findTools('GPS', arabic.toolWords), [Tool.metadata]);
      expect(findTools('batch', english.toolWords), Tool.batched.toList());
      expect(findTools('دفعة', arabic.toolWords), Tool.batched.toList());
    });
  });
}
