// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Toolix';

  @override
  String get settings => 'Preferences';

  @override
  String get appearance => 'Appearance';

  @override
  String get language => 'Language';

  @override
  String get system => 'System';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get english => 'English';

  @override
  String get arabic => 'العربية';

  @override
  String get development => 'Development';

  @override
  String get showcase => 'Component gallery';

  @override
  String get showcaseHint => 'Explore the design system';

  @override
  String get readFailed =>
      'Couldn’t load your preferences. Using system defaults.';

  @override
  String get saveFailed => 'Couldn’t save preferences on this device.';

  @override
  String get missing => 'Page unavailable';

  @override
  String get home => 'Back to home';

  @override
  String get retry => 'Try again';

  @override
  String get dismiss => 'Dismiss';

  @override
  String get clear => 'Clear';

  @override
  String get search => 'Search sections';

  @override
  String get noMatches => 'No matching sections';

  @override
  String get colors => 'Color and type';

  @override
  String get primary => 'Primary';

  @override
  String get accent => 'Accent';

  @override
  String get success => 'Success';

  @override
  String get error => 'Error';

  @override
  String get titleSample => 'A place for every tool';

  @override
  String get bodySample =>
      'Preview text, colors and controls in both languages.';

  @override
  String get actions => 'Actions and overlays';

  @override
  String get dialog => 'Open dialog';

  @override
  String get sheet => 'Show sheet';

  @override
  String get snackbar => 'Show message';

  @override
  String get message => 'This is a preview of a short message.';

  @override
  String get favorite => 'Favorite';

  @override
  String get inputs => 'Form controls';

  @override
  String get name => 'Display name';

  @override
  String get checked => 'Include details';

  @override
  String get enabled => 'Show preview';

  @override
  String get level => 'Level';

  @override
  String get states => 'Loading, empty and error states';

  @override
  String get loading => 'Loading…';

  @override
  String get empty => 'No files selected';

  @override
  String get problem => 'Something went wrong';

  @override
  String get chooseState => 'Preview state';

  @override
  String get emptyLabel => 'Empty';

  @override
  String get busy => 'Loading';

  @override
  String get files => 'File selection';

  @override
  String get chooseFile => 'Choose a file';

  @override
  String get fileHint =>
      'Preview the file name and size locally. Nothing is uploaded.';

  @override
  String get fileFailed => 'Couldn’t read this file. Choose another one.';

  @override
  String get storageFull => 'There isn’t enough space on this device.';

  @override
  String get unsupported => 'This file type isn’t supported.';

  @override
  String get remove => 'Remove selection';

  @override
  String bytes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString bytes';
  }

  @override
  String get processing => 'Progress and results';

  @override
  String get sampleOnly =>
      'Component preview only. Move the slider to change the progress.';

  @override
  String get progress => 'Progress';

  @override
  String get cancel => 'Cancel';

  @override
  String get reset => 'Reset';

  @override
  String get result => 'Result preview';

  @override
  String get comparison => 'Before and after';

  @override
  String get before => 'Before';

  @override
  String get after => 'After';

  @override
  String get reveal => 'Reveal original';

  @override
  String kilobytes(double size) {
    final intl.NumberFormat sizeNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String sizeString = sizeNumberFormat.format(size);

    return '$sizeString KB';
  }

  @override
  String megabytes(double size) {
    final intl.NumberFormat sizeNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String sizeString = sizeNumberFormat.format(size);

    return '$sizeString MB';
  }

  @override
  String get imageCompression => 'Compress image';

  @override
  String get compressionHint => 'Make a smaller JPEG copy';

  @override
  String get imageResize => 'Resize image';

  @override
  String get resizeHint => 'Make a copy with smaller dimensions';

  @override
  String get newSize => 'New size';

  @override
  String get widthPx => 'Width (px)';

  @override
  String get heightPx => 'Height (px)';

  @override
  String sizeRange(int most) {
    final intl.NumberFormat mostNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String mostString = mostNumberFormat.format(most);

    return 'Enter 1 to $mostString';
  }

  @override
  String dimensions(int width, int height) {
    return '$width × $height';
  }

  @override
  String get resizeInfo =>
      'The aspect ratio is kept. PNG stays PNG, and other photos are saved as JPEG. Up to 4,096 px on the longest side. Original metadata is removed.';

  @override
  String get resizeAction => 'Resize and save';

  @override
  String get resizingPhoto => 'Resizing photo…';

  @override
  String get choosePhoto => 'Choose a photo';

  @override
  String get selectedPhoto => 'Selected photo';

  @override
  String get changePhoto => 'Change photo';

  @override
  String get photoHelp =>
      'Choose a JPEG, PNG or a supported HEIC photo. Your original stays unchanged.';

  @override
  String get jpegInfo =>
      'JPEG · Up to 2,560 px on the longest side. Transparent areas become white. Original metadata is removed.';

  @override
  String get quality => 'JPEG quality';

  @override
  String percentValue(int value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String valueString = valueNumberFormat.format(value);

    return '$valueString%';
  }

  @override
  String get smaller => 'Smaller file';

  @override
  String get clearer => 'Higher quality';

  @override
  String get compressAction => 'Compress and save';

  @override
  String get encodingPhoto => 'Compressing photo…';

  @override
  String get savingPhoto => 'Saving copy…';

  @override
  String get finishingPhoto => 'Recording result…';

  @override
  String get cancellingPhoto => 'Finishing the current step before cancelling…';

  @override
  String get cancelledPhoto => 'Cancelled. No copy was saved.';

  @override
  String get savedInApp => 'Saved in Toolix';

  @override
  String savedBytes(String size) {
    return 'Saved $size';
  }

  @override
  String get anotherPhoto => 'Choose another photo';

  @override
  String get shareCopy => 'Share copy';

  @override
  String get recentCopies => 'Recent copies';

  @override
  String get photoUnsupported =>
      'Choose a still JPEG, PNG or a supported HEIC photo.';

  @override
  String get photoTooLarge =>
      'This photo is too large for the available memory. Choose a smaller one.';

  @override
  String get photoBusy => 'Another operation is running. Try again shortly.';

  @override
  String get photoNotSmaller =>
      'This setting didn’t reduce the file size. No copy was saved. Try a lower quality or another photo.';

  @override
  String get photoProcessFailed =>
      'Couldn’t process this photo. Try a different one.';

  @override
  String get photoShareFailed => 'Couldn’t open this copy for sharing.';

  @override
  String get photoHistoryFailed => 'Recent copies couldn’t be loaded.';

  @override
  String get photoPreview => 'Photo preview';

  @override
  String get imageConvert => 'Convert image';

  @override
  String get convertHint =>
      'JPEG, PNG, HEIC, GIF, WebP, AVIF, SVG, BMP and TIFF';

  @override
  String get convertAction => 'Convert and save';

  @override
  String get convertingPhoto => 'Converting photo…';

  @override
  String get jpegFormat => 'JPEG';

  @override
  String get pngFormat => 'PNG';

  @override
  String get heifFormat => 'HEIF / HEIC';

  @override
  String inputFormat(String format) {
    return 'Original format · $format';
  }

  @override
  String get chooseFormat => 'Choose the output format';

  @override
  String keptDimensions(String size) {
    return 'Same dimensions · $size px';
  }

  @override
  String limitedDimensions(String size) {
    return 'This large photo will be reduced to $size px.';
  }

  @override
  String convertJpegInfo(String quality) {
    return 'JPEG quality is $quality. Transparent areas become white.';
  }

  @override
  String get convertPngInfo =>
      'PNG keeps every pixel and transparency. The file may be larger.';

  @override
  String get convertHelp =>
      'Choose a photo from your library, or open an SVG, TIFF or any other image from Files. Your original stays unchanged.';

  @override
  String get chooseImageFile => 'Choose from Files';

  @override
  String get convertUnsupported =>
      'This image can’t be read. Choose a JPEG, PNG, HEIC, GIF, WebP, AVIF, SVG, BMP or TIFF file.';

  @override
  String get gifFormat => 'GIF';

  @override
  String get webpFormat => 'WebP';

  @override
  String get avifFormat => 'AVIF';

  @override
  String get svgFormat => 'SVG';

  @override
  String get bmpFormat => 'BMP';

  @override
  String get tiffFormat => 'TIFF';

  @override
  String convertHeicInfo(String quality) {
    return 'HEIC quality is $quality. Files are small, but some devices and websites can’t open them. Transparent areas become white.';
  }

  @override
  String get convertGifInfo =>
      'GIF is limited to 256 colors, so photos can look grainy. Soft transparent edges become hard.';

  @override
  String get convertWebpInfo =>
      'WebP gives small files at high quality and keeps transparency.';

  @override
  String get convertAvifInfo =>
      'AVIF gives very small files and keeps transparency. Older devices can’t open it.';

  @override
  String get convertSvgInfo =>
      'The picture is placed inside an SVG file. It isn’t traced into shapes, so enlarging it still shows pixels.';

  @override
  String get convertBmpInfo =>
      'BMP isn’t compressed, so the file will be large. Transparent areas become white.';

  @override
  String get convertTiffInfo =>
      'TIFF is saved uncompressed for printing and archiving, so the file will be large. Transparency is kept.';

  @override
  String get convertMetadataInfo =>
      'Location and other original metadata are removed.';

  @override
  String animationKept(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'All $countString frames of the animation are kept.';
  }

  @override
  String animationLost(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'This image has $countString frames. Only the first one will be saved. Choose GIF, WebP or AVIF to keep the animation.';
  }

  @override
  String pagesLost(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'This file has $countString pages. Only the first one will be saved.';
  }

  @override
  String get heicUnavailable => 'This device can’t save HEIC files.';

  @override
  String drawingDimensions(String size) {
    return 'This drawing will be saved at $size px.';
  }

  @override
  String get tagline => 'Everything you need.';

  @override
  String get searchTools => 'Search for a tool…';

  @override
  String get categories => 'Categories';

  @override
  String get viewAll => 'View all';

  @override
  String get quickTools => 'Quick tools';

  @override
  String get categoryImages => 'Images';

  @override
  String get navHome => 'Home';

  @override
  String get navTools => 'Tools';

  @override
  String get navSettings => 'Settings';

  @override
  String noToolsFound(String query) {
    return 'No tools match “$query”.';
  }

  @override
  String get switchToDark => 'Switch to dark mode';

  @override
  String get switchToLight => 'Switch to light mode';

  @override
  String get toolCrop => 'Crop';

  @override
  String get toolCompress => 'Compress';

  @override
  String get toolResize => 'Resize';

  @override
  String get toolConvert => 'Convert';

  @override
  String get convertShortHint => 'Change the image format';

  @override
  String get imageCrop => 'Crop image';

  @override
  String get cropHint => 'Keep only the part you need';

  @override
  String get cropAction => 'Crop and save';

  @override
  String get croppingPhoto => 'Cropping photo…';

  @override
  String get cropShape => 'Shape';

  @override
  String get aspectFree => 'Free';

  @override
  String get aspectOriginal => 'Original';

  @override
  String cropSize(String size) {
    return 'Crop area · $size px';
  }

  @override
  String get resetCrop => 'Reset';

  @override
  String get cropInfo =>
      'Drag inside the frame to move it, or drag a corner to resize it. PNG stays PNG, and other photos are saved as JPEG. Original metadata is removed.';

  @override
  String get cropEditorLabel =>
      'Crop frame. Drag inside to move it, or drag a corner to resize it.';

  @override
  String get imageRotate => 'Rotate and flip image';

  @override
  String get toolRotate => 'Rotate & flip';

  @override
  String get rotateHint => 'Rotate, straighten or mirror a photo';

  @override
  String get rotateAction => 'Save copy';

  @override
  String get rotatingPhoto => 'Applying changes…';

  @override
  String get flipHorizontal => 'Flip horizontal';

  @override
  String get flipVertical => 'Flip vertical';

  @override
  String get rotationAngle => 'Fine rotation';

  @override
  String get quarterTurn => 'Rotate 90° clockwise';

  @override
  String get resetRotation => 'Reset rotation and flips';

  @override
  String get rotateHelp =>
      'Drag the scale or tap either side of the marker to adjust by 0.1°. The edges are cropped automatically to fill the frame.';

  @override
  String get rotateInfo =>
      'PNG stays PNG. Other photos are saved as JPEG. Original metadata is removed.';

  @override
  String get imageWatermark => 'Watermark image';

  @override
  String get toolWatermark => 'Watermark';

  @override
  String get watermarkHint => 'Add text or a logo to a photo';

  @override
  String get watermarkAction => 'Save watermarked copy';

  @override
  String get watermarkWorking => 'Adding watermark…';

  @override
  String get markText => 'Text';

  @override
  String get markLogo => 'Logo';

  @override
  String get logoPick => 'Choose a logo';

  @override
  String get logoChange => 'Change logo';

  @override
  String get markInput => 'Watermark text';

  @override
  String get markSize => 'Size';

  @override
  String get markOpacity => 'Opacity';

  @override
  String get markPosition => 'Position';

  @override
  String get markWhite => 'White';

  @override
  String get markBlack => 'Black';

  @override
  String get markHelp =>
      'PNG keeps transparency. Other photos become JPEG. Original metadata is removed.';

  @override
  String get markTopLeft => 'Top left';

  @override
  String get markTop => 'Top center';

  @override
  String get markTopRight => 'Top right';

  @override
  String get markLeft => 'Middle left';

  @override
  String get markCenter => 'Center';

  @override
  String get markRight => 'Middle right';

  @override
  String get markBottomLeft => 'Bottom left';

  @override
  String get markBottom => 'Bottom center';

  @override
  String get markBottomRight => 'Bottom right';

  @override
  String get imageBackground => 'Remove background';

  @override
  String get toolBackground => 'Remove background';

  @override
  String get backgroundHint => 'Isolate the main subject as a transparent PNG';

  @override
  String get backgroundAction => 'Remove background and save';

  @override
  String get backgroundWorking => 'Separating the subject…';

  @override
  String backgroundOutput(String size) {
    return 'Transparent PNG · $size px';
  }

  @override
  String get backgroundHelp =>
      'Works offline. Choose a photo with a clear subject. Fine hair and overlapping objects may lose detail. The longest side is limited to 2,560 px.';

  @override
  String get backgroundResult =>
      'The checkerboard shows transparency. It is not part of the saved PNG.';

  @override
  String get noSubject =>
      'Couldn’t separate the subject. Try a photo with a clearer background.';
}
