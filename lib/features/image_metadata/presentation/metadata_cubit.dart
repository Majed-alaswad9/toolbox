import 'package:injectable/injectable.dart';

import '../../images/domain/metadata.dart';
import '../../images/domain/photo.dart';
import '../../images/presentation/photo_batch_cubit.dart';
import '../domain/metadata_job.dart';

/// Reads what each photo carries as it is added, then removes it.
@injectable
class MetadataCubit extends PhotoBatchCubit<MetadataFindings> {
  MetadataCubit(this._photos)
    : super(
        _photos,
        metadataOperation,
        const MetadataFindings(),
        anyFormat: true,
      );
  final PhotoRepository _photos;

  @override
  Future<MetadataFindings> settingsFor(
    List<Photo> photos,
    MetadataFindings current,
  ) async {
    final found = <String, Set<MetadataKind>?>{};
    for (final photo in photos) {
      if (current.scanned(photo)) {
        found[photo.path] = current[photo];
        continue;
      }
      try {
        found[photo.path] = Set.unmodifiable(await _photos.metadata(photo));
      } on Object {
        found[photo.path] = null;
      }
    }
    return MetadataFindings(Map.unmodifiable(found));
  }

  @override
  PhotoJob? jobFor(Photo source, MetadataFindings settings) =>
      metadataJob(source, settings);
}
