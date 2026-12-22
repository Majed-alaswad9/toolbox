import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart' show ShareOrigin;
import '../domain/saved_file.dart';

enum FilesPhase { loading, ready, failed }

final class FilesState extends Equatable {
  const FilesState({
    this.phase = FilesPhase.loading,
    this.files = const [],
    this.kind,
    this.order = FileOrder.newest,
    this.selected,
    this.deleting = false,
  });
  final FilesPhase phase;

  /// Newest first.
  final List<SavedFile> files;

  /// Shows only this kind. Null shows all.
  final FileKind? kind;
  final FileOrder order;

  /// The paths of the chosen files. Null outside selection.
  final Set<String>? selected;
  final bool deleting;

  bool get selecting => selected != null;

  /// The kinds there are, in a fixed order.
  List<FileKind> get kinds {
    final found = {for (final file in files) kindOf(file.name)};
    return [
      for (final kind in FileKind.values)
        if (found.contains(kind)) kind,
    ];
  }

  List<SavedFile> get shown {
    final shown = [
      for (final file in files)
        if (kind == null || kindOf(file.name) == kind) file,
    ];
    if (order == FileOrder.largest) {
      shown.sort((a, b) => b.bytes.compareTo(a.bytes));
    }
    return shown;
  }

  List<SavedFile> get chosen => [
    for (final file in shown)
      if (selected?.contains(file.path) ?? false) file,
  ];

  FilesState copyWith({
    FilesPhase? phase,
    List<SavedFile>? files,
    FileKind? Function()? kind,
    FileOrder? order,
    Set<String>? Function()? selected,
    bool? deleting,
  }) => FilesState(
    phase: phase ?? this.phase,
    files: files ?? this.files,
    kind: kind == null ? this.kind : kind(),
    order: order ?? this.order,
    selected: selected == null ? this.selected : selected(),
    deleting: deleting ?? this.deleting,
  )._valid();

  /// Drops a filter without files and chosen files that are not on screen, so
  /// nothing hidden can be deleted.
  FilesState _valid() {
    final kind = kinds.contains(this.kind) ? this.kind : null;
    final next = FilesState(
      phase: phase,
      files: files,
      kind: kind,
      order: order,
      deleting: deleting,
    );
    if (selected == null || next.shown.isEmpty) return next;
    final paths = {for (final file in next.shown) file.path};
    return FilesState(
      phase: phase,
      files: files,
      kind: kind,
      order: order,
      selected: Set.unmodifiable(selected!.intersection(paths)),
      deleting: deleting,
    );
  }

  @override
  List<Object?> get props => [phase, files, kind, order, selected, deleting];
}

@injectable
class FilesCubit extends Cubit<FilesState> {
  FilesCubit(this._files) : super(const FilesState());
  final SavedFiles _files;
  StreamSubscription<void>? _changes;
  Future<void>? _loading;
  bool _outdated = false;
  bool _handing = false;

  Future<void> initialize() {
    // The tab stays alive while tools save and downloads finish.
    _changes = _files.changes.listen((_) {
      if (!state.deleting) unawaited(load());
    });
    return load();
  }

  /// Reads the list again. Calls during a read share one more read.
  Future<void> load() {
    _outdated = true;
    return _loading ??= _read().whenComplete(() => _loading = null);
  }

  Future<void> _read() async {
    while (_outdated && !isClosed) {
      _outdated = false;
      try {
        final files = await _files.all();
        if (isClosed) return;
        emit(state.copyWith(phase: FilesPhase.ready, files: files));
      } catch (_) {
        if (isClosed) return;
        // An older list is still true enough to keep.
        if (state.phase != FilesPhase.ready) {
          emit(state.copyWith(phase: FilesPhase.failed));
        }
      }
    }
  }

  void retry() {
    emit(state.copyWith(phase: FilesPhase.loading));
    unawaited(load());
  }

  void show(FileKind? kind) => emit(state.copyWith(kind: () => kind));

  void sort(FileOrder order) => emit(state.copyWith(order: order));

  void select([SavedFile? file]) {
    if (state.deleting) return;
    emit(state.copyWith(selected: () => {...?state.selected, ?file?.path}));
  }

  void toggle(SavedFile file) {
    final selected = state.selected;
    if (selected == null || state.deleting) return;
    emit(
      state.copyWith(
        selected: () => selected.contains(file.path)
            ? selected.difference({file.path})
            : {...selected, file.path},
      ),
    );
  }

  void selectAll() {
    if (state.deleting) return;
    emit(
      state.copyWith(
        selected: () => {for (final file in state.shown) file.path},
      ),
    );
  }

  void stopSelecting() {
    if (state.deleting) return;
    emit(state.copyWith(selected: () => null));
  }

  /// Deletes [files] and returns how many could not be.
  Future<int> delete(List<SavedFile> files) async {
    if (state.deleting) return 0;
    emit(state.copyWith(deleting: true));
    var failed = 0;
    for (final file in files) {
      try {
        await _files.delete(file);
      } catch (_) {
        failed++;
      }
    }
    if (isClosed) return failed;
    await load();
    if (isClosed) return failed;
    emit(state.copyWith(deleting: false, selected: () => null));
    return failed;
  }

  /// What went wrong, or null.
  Future<OpenFailure?> open(SavedFile file) async {
    if (_handing) return null;
    _handing = true;
    try {
      await _files.open(file);
      return null;
    } catch (error) {
      return error is OpenFailure ? error : OpenFailure.failed;
    } finally {
      _handing = false;
    }
  }

  /// False only when nothing could be handed to the platform.
  Future<bool> share(List<SavedFile> files, ShareOrigin origin) async {
    if (_handing || files.isEmpty) return true;
    _handing = true;
    try {
      await _files.share(files, origin);
      return true;
    } catch (_) {
      return false;
    } finally {
      _handing = false;
    }
  }

  /// False when the user cancelled and null when it failed.
  Future<bool?> saveToDevice(SavedFile file) async {
    try {
      return await _files.saveToDevice(file);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
