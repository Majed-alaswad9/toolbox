import '../../images/domain/photo.dart';

const backgroundOperation = 'image.background';

PhotoJob backgroundJob(Photo source) => PhotoJob(
  operation: backgroundOperation,
  size: source.size.within(2560),
  format: PhotoFormat.png,
  quality: 100,
  removeBackground: true,
);
