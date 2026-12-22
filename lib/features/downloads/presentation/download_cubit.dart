import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart' show ShareOrigin;
import '../domain/download.dart';

final class DownloadState extends Equatable {
  const DownloadState({
    this.checking = false,
    this.linkError,
    this.failure,
    this.found = const [],
    this.permitted = false,
    this.active = const [],
    this.recent = const [],
  });
  final bool checking;
  final LinkError? linkError;
  final DownloadFailure? failure;

  /// What the last link offers and was not started yet.
  final List<RemoteFile> found;

  /// The user confirmed they may save the videos. Kept for this visit.
  final bool permitted;
  final List<Download> active;
  final List<SavedDownload> recent;

  DownloadState copyWith({
    bool? checking,
    LinkError? Function()? linkError,
    DownloadFailure? Function()? failure,
    List<RemoteFile>? found,
    bool? permitted,
    List<Download>? active,
    List<SavedDownload>? recent,
  }) => DownloadState(
    checking: checking ?? this.checking,
    linkError: linkError == null ? this.linkError : linkError(),
    failure: failure == null ? this.failure : failure(),
    found: found ?? this.found,
    permitted: permitted ?? this.permitted,
    active: active ?? this.active,
    recent: recent ?? this.recent,
  );

  @override
  List<Object?> get props => [
    checking,
    linkError,
    failure,
    found,
    permitted,
    active,
    recent,
  ];
}

/// One visit to a download tool. The downloads themselves belong to
/// [Downloads] and go on after this closes.
@injectable
class DownloadCubit extends Cubit<DownloadState> {
  DownloadCubit(this._inspector, this._downloads, @factoryParam this.kind)
    : super(const DownloadState());

  final LinkInspector _inspector;
  final Downloads _downloads;
  final DownloadKind kind;
  StreamSubscription<void>? _changes;
  StreamSubscription<DownloadKind>? _finished;
  int _runs = 0;

  bool get _needsPermission => kind == DownloadKind.video && !state.permitted;

  Future<void> initialize() async {
    _changes = _downloads.changes.listen((_) => _showActive());
    _finished = _downloads.finished.listen((finished) {
      if (finished == kind) unawaited(_loadRecent());
    });
    try {
      await _downloads.initialize();
      _showActive();
    } on DownloadFailure catch (failure) {
      _emit((state) => state.copyWith(failure: () => failure));
    }
    await _loadRecent();
  }

  void _emit(DownloadState Function(DownloadState state) change) {
    if (!isClosed) emit(change(state));
  }

  void _showActive() => _emit(
    (state) => state.copyWith(
      active: [
        for (final download in _downloads.active)
          if (download.kind == kind) download,
      ],
    ),
  );

  Future<void> _loadRecent() async {
    try {
      final recent = await _downloads.recent(kind);
      _emit((state) => state.copyWith(recent: recent));
    } catch (_) {
      // Downloading works without the list.
    }
  }

  /// Clears a link error once the user edits the field.
  void edited() {
    if (state.linkError != null) emit(state.copyWith(linkError: () => null));
  }

  void permit(bool permitted) => emit(state.copyWith(permitted: permitted));

  Future<void> check(String input) async {
    final DownloadLink link;
    try {
      link = DownloadLink.parse(input);
    } on LinkError catch (error) {
      emit(state.copyWith(linkError: () => error));
      return;
    }
    final run = ++_runs;
    emit(
      state.copyWith(
        checking: true,
        linkError: () => null,
        failure: () => null,
        found: const [],
      ),
    );
    var found = const <RemoteFile>[];
    DownloadFailure? failure;
    try {
      found = switch (kind) {
        DownloadKind.file => [await _inspector.file(link)],
        DownloadKind.video => await _inspector.videos(link),
      };
    } on DownloadFailure catch (error) {
      failure = error;
    } catch (_) {
      failure = DownloadFailure.failed;
    }
    if (run != _runs) return;
    _emit(
      (state) =>
          state.copyWith(checking: false, found: found, failure: () => failure),
    );
  }

  void stopChecking() {
    _runs++;
    emit(state.copyWith(checking: false));
  }

  Future<void> download(RemoteFile file) async {
    // Starting removes the offer, so a double tap can't start it twice.
    if (_needsPermission || !state.found.contains(file)) return;
    emit(
      state.copyWith(
        failure: () => null,
        found: [
          for (final other in state.found)
            if (other != file) other,
        ],
      ),
    );
    await _try(() => _downloads.start(file, kind));
  }

  Future<void> pause(String id) => _try(() => _downloads.pause(id));
  Future<void> resume(String id) => _try(() => _downloads.resume(id));
  Future<void> cancel(String id) => _try(() => _downloads.cancel(id));

  Future<void> _try(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      _emit(
        (state) => state.copyWith(
          failure: () =>
              error is DownloadFailure ? error : DownloadFailure.failed,
        ),
      );
    }
  }

  /// False when the share sheet could not open.
  Future<bool> share(SavedDownload file, ShareOrigin origin) async {
    try {
      await _downloads.share(file, origin);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Null when it failed, and false when the user cancelled.
  Future<bool?> saveToDevice(SavedDownload file) async {
    try {
      return await _downloads.saveToDevice(file);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    await _finished?.cancel();
    return super.close();
  }
}
