import '../../images/domain/photo.dart';

const compressionOperation = 'image.compress';

PhotoJob compressionJob(Photo source, int quality) => PhotoJob(
  operation: compressionOperation,
  size: source.size.within(2560),
  format: PhotoFormat.jpeg,
  quality: quality,
  mustShrink: true,
);
