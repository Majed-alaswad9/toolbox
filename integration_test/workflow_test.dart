import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:toolix/core/di/dependencies.dart';
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/files/domain/saved_file.dart';
import 'package:toolix/features/images/data/photo_picker.dart';
import 'package:toolix/features/images/data/raster.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/workflows/domain/workflow.dart';
import 'package:toolix/features/workflows/presentation/workflow_run_cubit.dart';

/// Only the system picker's own interface is replaced.
class _Picked extends PhotoPicker {
  _Picked(this.paths);
  final List<String> paths;
  @override
  Future<List<PickedPhoto?>> pickMany(int limit) async => [
    for (final path in paths) (path: path, name: p.basename(path)),
  ];
  @override
  Future<List<PickedPhoto>> recoverMany() async => const [];
}

/// A 12-megapixel scene with texture and an EXIF maker.
Future<void> _writePhoto(String path, int seed) => Isolate.run(() {
  final random = Random(seed);
  final image = img.Image(width: 4000, height: 3000);
  for (final pixel in image) {
    final wave = 40 * sin(pixel.x / (20 + seed)) * cos(pixel.y / 35);
    final noise = random.nextInt(16);
    pixel.setRgb(
      60 + pixel.x * 120 ~/ 4000 + wave.round() + noise,
      60 + pixel.y * 120 ~/ 3000 + noise,
      110 + wave.round() + noise,
    );
  }
  image.exif.imageIfd['Make'] = 'Secret';
  File(path).writeAsBytesSync(img.encodeJpg(image, quality: 92));
});

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> run(
    Workflow workflow,
    int count,
    Future<void> Function(WorkflowRunCubit cubit, Duration elapsed) check,
  ) async {
    final services = configureDependencies();
    final temporary = await services<AppDirectories>().temporary();
    final folder = await temporary.createTemp('workflow-test-');
    final paths = [for (var i = 0; i < count; i++) '${folder.path}/$i.jpg'];
    for (final (index, path) in paths.indexed) {
      await _writePhoto(path, index + 1);
    }
    await services.unregister<PhotoPicker>();
    services.registerSingleton<PhotoPicker>(_Picked(paths));
    final saved = services<SavedFiles>();
    final before = {for (final file in await saved.all()) file.path};
    final cubit = services<WorkflowRunCubit>(param1: workflow);
    await cubit.initialize();
    await cubit.pick();
    expect(cubit.state.items, hasLength(count));
    final watch = Stopwatch()..start();
    await cubit.run();
    try {
      await check(cubit, watch.elapsed);
    } finally {
      // Deletes only what this run saved.
      for (final file in await saved.all()) {
        if (!before.contains(file.path)) await saved.delete(file);
      }
      await cubit.close();
      await folder.delete(recursive: true);
      await services.reset();
    }
  }

  testWidgets('prepares images for a website in one ZIP', (tester) async {
    const workflow = Workflow(
      name: 'Website',
      edge: 1080,
      removeMetadata: true,
      format: PhotoFormat.webp,
      kilobytes: 200,
      zip: true,
    );
    await run(workflow, 3, (cubit, elapsed) async {
      expect(cubit.state.failure, isNull);
      final bytes = await File(cubit.state.pack!.path).readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes, verify: true);
      expect(archive.files, hasLength(3));
      for (final entry in archive.files) {
        final content = Uint8List.fromList(entry.content);
        expect(sniffFormat(content), PhotoFormat.webp);
        expect(content.length, lessThanOrEqualTo(200000));
        final image = img.decodeWebP(content)!;
        expect((image.width, image.height), (1080, 810));
        expect(String.fromCharCodes(content), isNot(contains('Secret')));
      }
      debugPrint(
        'WebP: ${[for (final entry in archive.files) entry.size]} '
        'in ${elapsed.inMilliseconds} ms',
      );
    });
  }, timeout: const Timeout(Duration(minutes: 5)));

  for (final (format, kilobytes) in [
    (PhotoFormat.jpeg, 300),
    (PhotoFormat.avif, 100),
    (PhotoFormat.png, 500),
  ]) {
    testWidgets('limits a full-size photo as ${format.name}', (tester) async {
      final workflow = Workflow(
        name: 'Limit',
        edge: format == PhotoFormat.jpeg ? null : 1080,
        format: format,
        kilobytes: kilobytes,
      );
      await run(workflow, 1, (cubit, elapsed) async {
        final item = cubit.state.items.single;
        expect(item.failure, isNull);
        expect(item.copy!.bytes, lessThanOrEqualTo(kilobytes * 1000));
        expect(item.size!.width / item.size!.height, closeTo(4 / 3, .02));
        debugPrint(
          '${format.name}: ${item.copy!.bytes} B, ${item.size!.width} × '
          '${item.size!.height} in ${elapsed.inMilliseconds} ms',
        );
      });
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
