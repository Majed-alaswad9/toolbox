import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/text/data/text_boxes.dart';
import 'package:toolix/features/text/data/text_order.dart';
import 'package:toolix/features/text/data/text_reader.dart';
import 'package:toolix/features/text/domain/image_text.dart';
import 'package:toolix/features/text/presentation/image_text_cubit.dart';

import 'fakes.dart';

/// How [logical] looks on paper, one character after another from the left.
String visual(String logical) =>
    String.fromCharCodes(logical.runes.toList().reversed);

PlacedText placed(String text, double x, double y, {double width = 100}) =>
    (text: text, x: x, y: y, width: width, height: 20);

void main() {
  group('reading order', () {
    test('Arabic is turned around', () {
      expect(logicalOrder(visual('مرحبا بكم')), 'مرحبا بكم');
      expect(logicalOrder(visual('مُدَرِّس')), 'مُدَرِّس');
    });

    test('numbers and Latin words inside Arabic stay as they are', () {
      expect(
        logicalOrder('2045 ${visual('رقم')} ${visual('فاتورة')}'),
        'فاتورة رقم 2045',
      );
      expect(
        logicalOrder('15/03/2026 :${visual('التاريخ')}'),
        'التاريخ: 15/03/2026',
      );
      expect(
        logicalOrder('15/03/2026:${visual('التاريخ')}'),
        'التاريخ:15/03/2026',
      );
      expect(
        logicalOrder('${visual('الآن')} Toolix Pro ${visual('حمّل')}'),
        'حمّل Toolix Pro الآن',
      );
      expect(logicalOrder('iPhone 15 ${visual('على')}'), 'على iPhone 15');
      expect(logicalOrder('٠١٢٣ ${visual('هاتف')}'), 'هاتف ٠١٢٣');
      expect(logicalOrder('3.5${visual('نحو')}'), 'نحو3.5');
    });

    test('brackets face the other way and marks touch their word', () {
      expect(
        logicalOrder('(${visual('الفرع')}) ${visual('هنا')}'),
        'هنا (الفرع)',
      );
      expect(logicalOrder('؟ ${visual('سؤال')}'), 'سؤال؟');
    });

    test('Latin lines keep their order around an Arabic phrase', () {
      expect(logicalOrder('Visit us (today)'), 'Visit us (today)');
      expect(
        logicalOrder('Visit ${visual('سوق المدينة')} on Friday'),
        'Visit سوق المدينة on Friday',
      );
      expect(logicalOrder('  '), '');
    });

    test('rows run down the page, and across it in its direction', () {
      expect(
        layOut([
          placed('Total', 60, 102),
          placed('5.00', 400, 98),
          placed('Shop', 200, 20),
        ]),
        'Shop\nTotal 5.00',
      );
      expect(
        layOut([
          placed('5.00', 60, 102),
          placed('المجموع', 400, 98),
          placed('Wi-Fi', 60, 150),
          placed('5G', 400, 150),
          placed('7', 60, 200),
          placed('8', 400, 200),
        ]),
        'المجموع 5.00\nWi-Fi 5G\n8 7',
      );
      expect(layOut(const []), '');
    });

    test('lines one above the other never share a row', () {
      expect(
        layOut([placed('two', 100, 28), placed('one', 100, 20)]),
        'one\ntwo',
      );
    });

    test('direction follows most of the letters', () {
      expect(readsRightToLeft('سعر USD'), isTrue);
      expect(readsRightToLeft('Total مبلغ وصل'), isTrue);
      expect(readsRightToLeft('Invoice رقم'), isFalse);
      expect(readsRightToLeft('12 / 5'), isNull);
    });
  });

  group('line boxes', () {
    /// Fills a tilted bar in a [size] square map.
    Float32List bar(
      int size,
      Point<double> center,
      double w,
      double h,
      double angle,
    ) {
      final map = Float32List(size * size);
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          final dx = x - center.x, dy = y - center.y;
          final u = dx * cos(angle) + dy * sin(angle);
          final v = dy * cos(angle) - dx * sin(angle);
          if (u.abs() <= w / 2 && v.abs() <= h / 2) map[y * size + x] = .95;
        }
      }
      return map;
    }

    test('surround the marked core with room to spare', () {
      final box = findBoxes(
        bar(200, const Point(100, 80), 120, 10, 0),
        200,
        200,
      ).single;
      expect(box.center.x, closeTo(100.5, .6));
      expect(box.center.y, closeTo(80.5, .6));
      // Grown by area × 1.5 / perimeter on each side.
      expect(box.width, closeTo(120 + 2 * 6.9, 1.5));
      expect(box.height, closeTo(10 + 2 * 6.9, 1.5));
      expect(box.right.x, greaterThan(0));
      expect(box.down.y, greaterThan(0));
    });

    test('follow a slant', () {
      for (final angle in [-.3, .2]) {
        final box = findBoxes(
          bar(240, const Point(120, 120), 150, 14, angle),
          240,
          240,
        ).single;
        expect(atan2(box.right.y, box.right.x), closeTo(angle, .03));
        expect(box.width, greaterThan(box.height * 4));
      }
    });

    test('skip specks and doubtful areas', () {
      expect(
        findBoxes(bar(100, const Point(50, 50), 2, 2, 0), 100, 100),
        isEmpty,
      );
      final faint = bar(100, const Point(50, 50), 60, 10, 0);
      for (var i = 0; i < faint.length; i++) {
        faint[i] *= .5;
      }
      expect(findBoxes(faint, 100, 100), isEmpty);
      expect(findBoxes(Float32List(100 * 100), 100, 100), isEmpty);
    });

    test('turn a quarter at a time and split along their width', () {
      const box = TextBox(Point(50, 50), Point(40, 0), Point(0, 10));
      expect(box.turned(1).right, const Point(0, 10));
      expect(box.turned(1).down, const Point(-40, 0));
      expect(box.turned(2).right, const Point(-40, 0));
      expect(box.turned(4).right, box.right);
      final part = box.part(.25, .5);
      expect(part.center, const Point(40, 50));
      expect(part.width, 20);
      expect(part.height, 20);
    });
  });

  group('text reader', () {
    const arabic = ['A', 'ا', 'ب', '1'], latin = ['A', 'B'];

    /// Scripted answers for one line that fills the middle of the page.
    Future<String> read(
      List<(int, double)> Function(TextModel model, int steps) answer, {
      List<double>? progress,
    }) {
      const width = 640, height = 160;
      final rgba = Uint8List(width * height * 4)
        ..fillRange(0, width * height * 4, 255);
      return TextReader(
        (model, input) async {
          if (model == TextModel.detector) {
            final [_, _, h, w] = input.shape;
            final map = Float32List(w * h);
            for (var y = h ~/ 2 - 6; y < h ~/ 2 + 6; y++) {
              map.fillRange(y * w + 60, y * w + w - 60, .9);
            }
            return (values: map, shape: [1, 1, h, w]);
          }
          final classes =
              (model == TextModel.arabic ? arabic : latin).length + 2;
          final steps = input.shape[3] ~/ 8;
          expect(input.values, hasLength(3 * 48 * input.shape[3]));
          final values = Float32List(steps * classes);
          final path = answer(model, steps);
          for (var step = 0; step < steps; step++) {
            final (best, sure) = step < path.length ? path[step] : (0, 1.0);
            values[step * classes + best] = sure;
          }
          return (values: values, shape: [1, steps, classes]);
        },
        arabic: arabic,
        latin: latin,
      ).read(rgba, width, height, (progress ?? []).add);
    }

    test('joins repeats and keeps doubled letters apart', () async {
      final progress = <double>[];
      final text = await read(
        (model, _) => model == TextModel.latin
            ? [(1, .9), (1, .9), (0, .9), (1, .9), (3, .9), (2, .9)]
            : [(1, .6)],
        progress: progress,
      );
      expect(text, 'AA B');
      expect(progress.last, 1);
    });

    test('drops lines it cannot be sure of', () async {
      expect(await read((_, _) => [(1, .4)]), '');
      expect(await read((_, _) => const []), '');
    });

    test('refuses a model that does not fit its characters', () {
      expect(
        TextReader(
          (model, input) async => model == TextModel.detector
              ? (
                  values: Float32List(input.shape[2] * input.shape[3])
                    ..fillRange(0, input.shape[2] * input.shape[3], .9),
                  shape: [1, 1, input.shape[2], input.shape[3]],
                )
              : (values: Float32List(40 * 9), shape: [1, 40, 9]),
          arabic: arabic,
          latin: latin,
        ).read(Uint8List(64 * 64 * 4), 64, 64, (_) {}),
        throwsFormatException,
      );
    });
  });

  group('cubit', () {
    late TestPhotos photos;
    late TestImageTexts texts;
    late ImageTextCubit cubit;
    setUp(() async {
      photos = TestPhotos();
      texts = TestImageTexts();
      cubit = ImageTextCubit(photos, texts);
      await cubit.initialize();
    });
    tearDown(() => cubit.close());

    test('reads a photo as soon as it is chosen', () async {
      final seen = <ImageTextPhase>[];
      final sub = cubit.stream.listen((state) => seen.add(state.phase));
      await cubit.pick(PhotoOrigin.library);
      expect(cubit.state.text, 'مرحبا\nHello');
      await pumpEventQueue();
      expect(seen, [
        ImageTextPhase.picking,
        ImageTextPhase.ready,
        ImageTextPhase.reading,
        ImageTextPhase.done,
      ]);
      expect(photos.picks.single, (fromFiles: false, anyFormat: true));
      await sub.cancel();
      cubit.clear();
      expect(cubit.state.phase, ImageTextPhase.idle);
      expect(photos.discarded, ['holiday.png']);
    });

    test('opens the camera and files, and explains a missing camera', () async {
      photos.next = () async => null;
      await cubit.pick(PhotoOrigin.camera);
      expect(photos.captures, 1);
      expect(cubit.state.phase, ImageTextPhase.idle);
      await cubit.pick(PhotoOrigin.files);
      expect(photos.picks.last.fromFiles, isTrue);
      photos.next = () async => throw PhotoFailure.noCamera;
      await cubit.pick(PhotoOrigin.camera);
      expect(cubit.state.failure, PhotoFailure.noCamera);
      expect(cubit.state.phase, ImageTextPhase.idle);
    });

    test('keeps the photo after a failure so it can be read again', () async {
      final work = texts.work;
      texts.work = (_) async => throw PhotoFailure.noText;
      await cubit.pick(PhotoOrigin.library);
      expect(cubit.state.phase, ImageTextPhase.ready);
      expect(cubit.state.failure, PhotoFailure.noText);
      texts.work = work;
      await cubit.read();
      expect(cubit.state.phase, ImageTextPhase.done);
      expect(cubit.state.failure, isNull);
    });

    test('cancelling wins over a result that arrives late', () async {
      final gate = Completer<String>();
      late ReadCall call;
      texts.work = (c) {
        call = c;
        return gate.future;
      };
      final reading = cubit.pick(PhotoOrigin.library);
      await pumpEventQueue();
      call.progress(.4);
      expect(cubit.state.progress, .4);
      cubit.cancel();
      expect(call.cancelled(), isTrue);
      call.progress(.6);
      expect(cubit.state.phase, ImageTextPhase.cancelling);
      gate.complete('late');
      await reading;
      expect(cubit.state.phase, ImageTextPhase.ready);
      expect(cubit.state.failure, PhotoFailure.cancelled);
      expect(cubit.state.text, isNull);
    });

    test('leaving while reading releases the photo afterwards', () async {
      final gate = Completer<String>();
      late ReadCall call;
      texts.work = (c) {
        call = c;
        return gate.future;
      };
      final reading = cubit.pick(PhotoOrigin.library);
      await pumpEventQueue();
      await cubit.close();
      expect(call.cancelled(), isTrue);
      expect(photos.discarded, isEmpty);
      gate.complete('late');
      await reading;
      expect(photos.discarded, ['holiday.png']);
    });

    test('reads a photo recovered after a restart', () async {
      photos.recovered = () async => testPhoto('camera.jpg');
      final next = ImageTextCubit(photos, texts);
      await next.initialize();
      expect(next.state.phase, ImageTextPhase.done);
      await next.close();
      expect(photos.discarded, ['camera.jpg']);
    });

    test('saves the corrected text and lists it', () async {
      await cubit.pick(PhotoOrigin.library);
      expect(await cubit.save('fixed'), isNull);
      expect(texts.saved, ['fixed']);
      expect(cubit.state.recent.single.name, 'toolix-1.txt');
      texts.saveError = PhotoFailure.storageFull;
      expect(await cubit.save('again'), PhotoFailure.storageFull);
      expect(cubit.state.recent, hasLength(1));
    });

    test('says when saved files cannot be listed', () async {
      texts.history = () async => throw StateError('unavailable');
      final next = ImageTextCubit(photos, texts);
      await next.initialize();
      expect(next.state.failure, PhotoFailure.history);
      await next.close();
    });
  });
}
