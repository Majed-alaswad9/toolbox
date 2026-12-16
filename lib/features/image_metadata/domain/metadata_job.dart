import 'package:equatable/equatable.dart';

import '../../images/domain/metadata.dart';
import '../../images/domain/photo.dart';

const metadataOperation = 'image.metadata';

/// What each chosen photo carries, by its private path. A null entry could
/// not be read; removing will report why.
final class MetadataFindings extends Equatable {
  const MetadataFindings([this.byPath = const {}]);
  final Map<String, Set<MetadataKind>?> byPath;

  bool scanned(Photo source) => byPath.containsKey(source.path);
  Set<MetadataKind>? operator [](Photo source) => byPath[source.path];

  @override
  List<Object?> get props => [byPath];
}

/// The same file without metadata, or null when there is nothing to remove.
PhotoJob? metadataJob(Photo source, MetadataFindings findings) {
  if (!findings.scanned(source)) return null;
  if (findings[source]?.isEmpty ?? false) return null;
  return PhotoJob(
    operation: metadataOperation,
    size: source.size,
    format: source.format,
    quality: 100,
    stripMetadata: true,
  );
}
