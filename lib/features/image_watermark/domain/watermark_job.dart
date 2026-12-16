import '../../images/domain/photo.dart';
import '../../images/domain/watermark.dart';

const watermarkOperation = 'image.watermark';

PhotoJob? watermarkJob(Photo source, Watermark mark) => !mark.ready
    ? null
    : PhotoJob(
        operation: watermarkOperation,
        size: source.size.within(photoEdgeLimit),
        format: source.format == PhotoFormat.png
            ? PhotoFormat.png
            : PhotoFormat.jpeg,
        quality: 92,
        watermark: mark,
      );
