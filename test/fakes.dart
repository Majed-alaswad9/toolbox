import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:toolix/core/services/local_files.dart';
import 'package:toolix/features/images/domain/metadata.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/core/services/file_selection.dart';
import 'package:toolix/features/settings/domain/preferences.dart';

class MemoryPreferences implements PreferencesRepository {
  MemoryPreferences([this.value = const Preferences()]);
  Preferences value;
  bool fail = false;
  final writes = <Preferences>[];
  @override
  Future<Preferences> load() async {
    if (fail) throw StateError('unavailable');
    return value;
  }

  @override
  Future<void> save(Preferences preferences) async {
    writes.add(preferences);
    if (fail) throw StateError('unavailable');
    value = preferences;
  }
}

class TestFiles implements FileSelection {
  Future<SelectedFile?> Function() next = () async => null;
  @override
  Future<SelectedFile?> pick() => next();
}

class TestPaths implements AppDirectories {
  TestPaths(this.root, {Directory? temporary}) : scratch = temporary ?? root;
  final Directory root;
  final Directory scratch;
  @override
  Future<Directory> documents() async => root;
  @override
  Future<Directory> temporary() async => scratch;
}

/// A valid one-pixel image, so previews decode without platform code.
final pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

Photo testPhoto([
  String? name = 'holiday.png',
  PixelSize size = const PixelSize(4000, 3000),
  PhotoFormat format = PhotoFormat.png,
  int frames = 1,
  bool canWriteHeic = true,
]) => Photo(
  path: '/picked/$name',
  name: name,
  bytes: 2400000,
  size: size,
  format: format,
  preview: pixel,
  frames: frames,
  canWriteHeic: canWriteHeic,
);

const testCopy = (
  name: 'toolix-1.jpg',
  path: '/documents/toolix-1.jpg',
  bytes: 600000,
);

typedef ProcessCall = ({
  PhotoJob job,
  bool Function() cancelled,
  void Function(double) saving,
  void Function() committing,
});

class TestPhotos implements PhotoRepository {
  Future<Photo?> Function() next = () async => testPhoto();
  Future<Photo?> Function() recovered = () async => null;
  Future<List<SavedPhoto>> Function() history = () async => const [];
  Future<SavedPhoto> Function(ProcessCall call) work = (_) async => testCopy;
  Future<void> Function() sharing = () async {};
  Future<PhotoSelection> Function(int limit) many = (_) async =>
      (photos: const <Photo>[], failed: 0, failure: null, limited: false);
  Future<PhotoSelection> Function() recoveredMany = () async =>
      (photos: const <Photo>[], failed: 0, failure: null, limited: false);
  Future<Set<MetadataKind>> Function(Photo source) found = (_) async => const {
    MetadataKind.location,
  };
  final picks = <({bool fromFiles, bool anyFormat})>[];
  final limits = <int>[];
  final discarded = <String>[];
  final shared = <SavedPhoto>[];

  @override
  Future<Photo?> pick({
    bool recover = false,
    bool fromFiles = false,
    bool anyFormat = false,
  }) {
    if (!recover) picks.add((fromFiles: fromFiles, anyFormat: anyFormat));
    return recover ? recovered() : next();
  }

  @override
  Future<PhotoSelection> pickMany({
    required int limit,
    bool recover = false,
    bool fromFiles = false,
    bool anyFormat = false,
  }) {
    if (recover) return recoveredMany();
    picks.add((fromFiles: fromFiles, anyFormat: anyFormat));
    limits.add(limit);
    return many(limit);
  }

  @override
  Future<Set<MetadataKind>> metadata(Photo source) => found(source);

  @override
  Future<void> discard(Photo source) async =>
      discarded.add(p.basename(source.path));
  @override
  Future<List<SavedPhoto>> recent(String operation) => history();
  @override
  Future<SavedPhoto> process(
    Photo source,
    PhotoJob job, {
    required bool Function() cancelled,
    required void Function(double fraction) saving,
    required void Function() committing,
  }) => work((
    job: job,
    cancelled: cancelled,
    saving: saving,
    committing: committing,
  ));
  @override
  Future<void> share(SavedPhoto photo, ShareOrigin origin) async {
    shared.add(photo);
    await sharing();
  }

  @override
  Future<void> shareAll(List<SavedPhoto> photos, ShareOrigin origin) async {
    shared.addAll(photos);
    await sharing();
  }
}
