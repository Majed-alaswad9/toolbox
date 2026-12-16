import '../../images/domain/photo.dart';

const rotateOperation = 'image.rotate';

PhotoJob rotationJob(Photo source, PhotoRotation rotation) => PhotoJob(
  operation: rotateOperation,
  size: rotation.apply(source.size.within(photoEdgeLimit)),
  format: source.format == PhotoFormat.png ? PhotoFormat.png : PhotoFormat.jpeg,
  quality: 92,
  rotation: rotation,
);
