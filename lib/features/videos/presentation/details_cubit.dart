import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../core/services/errors.dart';
import '../domain/details.dart';
import '../domain/video.dart';

final class DetailsState extends Equatable {
  const DetailsState({this.reading = false, this.details, this.failure});
  final bool reading;
  final VideoDetails? details;
  final Exception? failure;

  @override
  List<Object?> get props => [reading, details, failure];
}

/// Reads a chosen video's details, then deletes the private copy the picker
/// made. Nothing is saved.
@injectable
class VideoDetailsCubit extends Cubit<DetailsState> {
  VideoDetailsCubit(this._videos) : super(const DetailsState());
  final VideoRepository _videos;

  Future<void> pick({bool fromFiles = false}) async {
    if (state.reading) return;
    final previous = state;
    emit(DetailsState(reading: true, details: state.details));
    VideoFile? file;
    try {
      file = await _videos.pick(fromFiles: fromFiles);
      final details = file == null ? null : await _videos.details(file);
      if (!isClosed) {
        // A cancelled picker keeps what was shown.
        emit(details == null ? previous : DetailsState(details: details));
      }
    } catch (e) {
      if (!isClosed) {
        emit(DetailsState(failure: e is VideoFailure ? e : AppFailure.from(e)));
      }
    } finally {
      if (file != null) await _videos.discard(file);
    }
  }
}
