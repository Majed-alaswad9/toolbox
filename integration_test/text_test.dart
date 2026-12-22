import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/features/images/data/photo_picker.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/text/domain/image_text.dart';

/// Black text on paper, as a photo of a page would show it.
Future<Uint8List> page(
  String text, {
  double fontSize = 44,
  double degrees = 0,
  int width = 1400,
  int height = 1800,
  String? font = 'Tajawal',
  ui.TextDirection direction = ui.TextDirection.rtl,
  ui.Color paper = const ui.Color(0xfff4f1ea),
  ui.Color ink = const ui.Color(0xff202020),
  bool dim = false,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)
    ..drawColor(paper, ui.BlendMode.src)
    ..translate(width / 2, height / 2)
    ..rotate(degrees * pi / 180);
  final turned = degrees.abs() == 90;
  final inside = (turned ? height : width) - 200.0;
  final builder =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(
            textDirection: direction,
            fontFamily: font,
            fontSize: fontSize,
            height: 1.7,
          ),
        )
        ..pushStyle(ui.TextStyle(color: ink))
        ..addText(text);
  final paragraph = builder.build()
    ..layout(ui.ParagraphConstraints(width: inside));
  canvas.drawParagraph(
    paragraph,
    ui.Offset(-inside / 2, -paragraph.height / 2),
  );
  if (dim) {
    // Uneven light and grain, as from a phone in a dark room.
    canvas.drawPaint(
      ui.Paint()
        ..shader = ui.Gradient.linear(
          ui.Offset(-width / 2, -height / 2),
          ui.Offset(width / 2, height / 2),
          const [ui.Color(0x10000000), ui.Color(0xa0000000)],
        ),
    );
    final random = Random(3);
    canvas.drawRawPoints(
      ui.PointMode.points,
      Float32List.fromList([
        for (var i = 0; i < 120000; i++) ...[
          (random.nextDouble() - .5) * width,
          (random.nextDouble() - .5) * height,
        ],
      ]),
      ui.Paint()
        ..color = const ui.Color(0x30ffffff)
        ..strokeWidth = 2,
    );
  }
  final image = await recorder.endRecording().toImage(width, height);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}

class _Picked extends PhotoPicker {
  _Picked(this.path);
  final String path;
  @override
  Future<PickedPhoto?> pick() async => (path: path, name: 'page.png');
}

/// Edits needed to turn [a] into [b], per character of [b].
double errorRate(String a, String b) {
  var row = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      next.add(
        min(
          min(next[j - 1], row[j]) + 1,
          row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
        ),
      );
    }
    row = next;
  }
  return row.last / b.length;
}

const arabic =
    'فاتورة مبيعات رقم 2045\n'
    'التاريخ: 15/03/2026\n'
    'السعر الإجمالي 125.50 ريال\n'
    'شكرًا لزيارتكم (الفرع الرئيسي)\n'
    'يرجى الاحتفاظ بهذه الورقة، ولا تُقبل الإعادة بعد أسبوع.\n'
    'هل لديك سؤال؟ اتصل بنا على ٠١٢٣٤٥٦٧٨٩';
const english =
    'Invoice number 2045\n'
    'Date: 15/03/2026\n'
    'Please keep this paper (no refunds after 7 days).\n'
    'Contact: help@example.com\n'
    'Total: \$125.50';
const mixed =
    'حمّل تطبيق Toolix الآن\n'
    'يعمل على iPhone 15 بسهولة\n'
    'Visit our branch today\n'
    'السعر USD 99.99 فقط\n'
    'افتح الموقع example.com للمزيد';
const accented =
    'Café déjà vu à Paris\nGrüße aus München\nMañana será otro día';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  final services = configureDependencies()..allowReassignment = true;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('text-test-');
  });
  tearDown(() => folder.delete(recursive: true));

  Future<Photo> photo(Uint8List bytes) async {
    final file = File(p.join(folder.path, 'page'));
    await file.writeAsBytes(bytes);
    await services.resetLazySingleton<PhotoRepository>();
    services.registerLazySingleton<PhotoPicker>(() => _Picked(file.path));
    return (await services<PhotoRepository>().pick(anyFormat: true))!;
  }

  Future<String> read(Uint8List bytes) async => services<ImageTextRepository>()
      .read(await photo(bytes), cancelled: () => false, progress: (_) {});

  const ltr = ui.TextDirection.ltr;
  // The limits leave a little room for other processors. Arabic is short of
  // perfect mostly because of missing vowel marks.
  for (final (name, text, limit, draw) in [
    ('Arabic', arabic, .03, () => page(arabic)),
    ('Arabic in the system font', arabic, .05, () => page(arabic, font: null)),
    ('small Arabic', arabic, .05, () => page(arabic, fontSize: 24)),
    ('tilted Arabic', arabic, .04, () => page(arabic, degrees: 6)),
    ('sideways Arabic', arabic, .04, () => page(arabic, degrees: 90)),
    ('Arabic turned left', arabic, .04, () => page(arabic, degrees: -90)),
    ('upside-down Arabic', arabic, .04, () => page(arabic, degrees: 180)),
    ('a dim photo', arabic, .06, () => page(arabic, degrees: -4, dim: true)),
    (
      'light on dark',
      arabic,
      .04,
      () => page(
        arabic,
        paper: const ui.Color(0xff101418),
        ink: const ui.Color(0xfff0f0f0),
      ),
    ),
    ('English', english, .02, () => page(english, direction: ltr)),
    (
      'small English',
      english,
      .02,
      () => page(english, direction: ltr, fontSize: 22),
    ),
    (
      'upside-down English',
      english,
      .02,
      () => page(english, direction: ltr, degrees: 180),
    ),
    ('mixed', mixed, .03, () => page(mixed)),
    ('accented', accented, .02, () => page(accented, direction: ltr)),
    (
      'a full page',
      List.filled(6, arabic).join('\n'),
      .06,
      () => page(
        List.filled(6, arabic).join('\n'),
        fontSize: 40,
        width: 2400,
        height: 3000,
      ),
    ),
  ]) {
    testWidgets('reads $name', (_) async {
      final bytes = await draw();
      final watch = Stopwatch()..start();
      final found = await read(bytes);
      final rate = errorRate(found, text);
      debugPrint(
        'OCR $name ${(rate * 100).toStringAsFixed(1)}% '
        '${watch.elapsedMilliseconds} ms',
      );
      expect(rate, lessThanOrEqualTo(limit), reason: found);
    });
  }

  testWidgets('a photo without text says so', (_) async {
    await expectLater(read(await page('')), throwsA(PhotoFailure.noText));
  });

  testWidgets('cancelling stops early and the next photo still reads', (
    _,
  ) async {
    final text = List.filled(6, arabic).join('\n');
    final source = await photo(
      await page(text, fontSize: 40, width: 2400, height: 3000),
    );
    var cancelled = false;
    final steps = <double>[];
    await expectLater(
      services<ImageTextRepository>().read(
        source,
        cancelled: () => cancelled,
        progress: (fraction) {
          steps.add(fraction);
          cancelled = steps.length > 3;
        },
      ),
      throwsA(PhotoFailure.cancelled),
    );
    expect(steps.last, lessThan(1));
    expect(await read(await page('مرحبا')), 'مرحبا');
  });

  testWidgets('saves corrected text as a file', (_) async {
    final texts = services<ImageTextRepository>();
    final file = await texts.save(mixed);
    expect(await File(file.path).readAsString(), mixed);
    expect((await texts.recent()).first, file);
    await File(file.path).parent.delete(recursive: true);
    expect(await texts.recent(), isNot(contains(file)));
  });
}
