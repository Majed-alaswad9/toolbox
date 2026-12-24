// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get videoDetails => 'Video info';

  @override
  String get videoDetailsHint => 'Duration, codec, frame rate and resolution';

  @override
  String get videoDetailsHelp =>
      'Choose a video from your library or Files to see its duration, codec, frame rate and resolution. Nothing is changed or saved.';

  @override
  String get detailsPicture => 'Picture';

  @override
  String get detailsDuration => 'Duration';

  @override
  String get detailsResolution => 'Resolution';

  @override
  String get detailsFrameRate => 'Frame rate';

  @override
  String detailsFps(double rate) {
    final intl.NumberFormat rateNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String rateString = rateNumberFormat.format(rate);

    return '$rateString fps';
  }

  @override
  String get detailsCodec => 'Codec';

  @override
  String get detailsBitrate => 'Average bitrate';

  @override
  String detailsMbps(double rate) {
    final intl.NumberFormat rateNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String rateString = rateNumberFormat.format(rate);

    return '$rateString Mbps';
  }

  @override
  String detailsKbps(int rate) {
    return '$rate kbps';
  }

  @override
  String get detailsFormat => 'Format';

  @override
  String get detailsSound => 'Sound';

  @override
  String get detailsNoSound => 'This video has no sound.';

  @override
  String get detailsSampleRate => 'Sample rate';

  @override
  String detailsKhz(double rate) {
    final intl.NumberFormat rateNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String rateString = rateNumberFormat.format(rate);

    return '$rateString kHz';
  }

  @override
  String get detailsChannels => 'Channels';

  @override
  String detailsChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count channels',
      two: 'Stereo',
      one: 'Mono',
    );
    return '$_temp0';
  }

  @override
  String get detailsNotReported => 'Not reported';

  @override
  String get detailsLocal =>
      'Read on this device. Nothing was changed or saved. You can select and copy any value.';

  @override
  String get detailsAnother => 'Choose another video';

  @override
  String get videoMerge => 'Merge videos';

  @override
  String get videoMergeHint => 'Join videos in the order you choose';

  @override
  String get videoMergeHelp =>
      'Choose two or more videos from your library or Files to join them into one. Your originals stay unchanged.';

  @override
  String get mergeAdd => 'Add videos';

  @override
  String get mergeOrder =>
      'Videos play from top to bottom. Hold a video or drag its handle to move it.';

  @override
  String mergeSummary(int count, String length) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos · $length',
      one: '1 video · $length',
    );
    return '$_temp0';
  }

  @override
  String mergeFrame(String size) {
    return 'The merged video is $size, like the first video. Others are fitted inside it on black.';
  }

  @override
  String get mergeSilent => 'Videos without sound play silently.';

  @override
  String get mergeNeedMore => 'Add at least one more video to merge.';

  @override
  String mergeLimited(int limit) {
    return 'Only $limit videos can be merged at once.';
  }

  @override
  String get mergeAction => 'Merge videos';

  @override
  String get merging => 'Merging videos…';

  @override
  String get mergeFailed =>
      'These videos couldn’t be merged. Try fewer or other videos.';

  @override
  String get removeVideo => 'Remove video';

  @override
  String videoPosition(int index) {
    return 'Video $index';
  }

  @override
  String get videoAudio => 'Video to audio';

  @override
  String get videoAudioHint => 'Save the sound of a video as M4A or WAV';

  @override
  String get videoAudioHelp =>
      'Choose a video from your library or Files to save its sound. Your original stays unchanged.';

  @override
  String get videoNoAudio =>
      'This video has no sound to save. Choose another video.';

  @override
  String get audioFormat => 'Audio format';

  @override
  String get audioCopyInfo =>
      'M4A keeps the original AAC sound without re-encoding, so quality is unchanged.';

  @override
  String get audioEncodeInfo =>
      'M4A encodes the sound as AAC. Quality can drop slightly.';

  @override
  String audioWavInfo(String size) {
    return 'WAV is uncompressed 16-bit sound for editing apps. About $size.';
  }

  @override
  String get audioInfo =>
      'Only the first sound track is saved, without the picture. Keep this screen open until saving finishes.';

  @override
  String get audioAction => 'Extract audio';

  @override
  String get audioExtracting => 'Extracting audio…';

  @override
  String get audioFailed =>
      'Couldn’t save the sound of this video. Try the other format or another video.';

  @override
  String get videoGif => 'Video to GIF';

  @override
  String get videoGifHint => 'Turn part of a video into an animated GIF';

  @override
  String get videoGifHelp =>
      'Choose a video to make a GIF on this device. Your original stays unchanged.';

  @override
  String get gifClip => 'Part of the video';

  @override
  String gifRange(String start, String end) {
    return '$start to $end';
  }

  @override
  String gifStart(String time) {
    return 'Start: $time';
  }

  @override
  String gifLength(String seconds) {
    return 'Length: $seconds s';
  }

  @override
  String get gifRate => 'Frame rate';

  @override
  String gifRateValue(int rate) {
    return '$rate fps';
  }

  @override
  String get gifSize => 'Longest side';

  @override
  String gifFrames(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'About $count frames',
      one: 'About 1 frame',
    );
    return '$_temp0';
  }

  @override
  String get gifInfo =>
      'No sound. Each frame has up to 256 colors, so a GIF can be larger than its video. Up to 10 seconds. Keep this screen open until saving finishes.';

  @override
  String get gifAction => 'Create GIF';

  @override
  String get gifReading => 'Reading video frames…';

  @override
  String get gifMaking => 'Creating GIF…';

  @override
  String get gifFailed =>
      'Couldn’t create a GIF from this video. Try a shorter part, a smaller size or another video.';

  @override
  String get videoConvert => 'Convert video';

  @override
  String get videoConvertHint => 'Save a video in another format';

  @override
  String get videoConvertHelp =>
      'Choose a video from your library or Files to see available formats. Your original stays unchanged.';

  @override
  String get videoConvertInfo =>
      'The copy keeps the video dimensions. Quality and file size may change. Extra tracks and subtitles may be lost.';

  @override
  String get videoConverting => 'Converting video…';

  @override
  String get videoConvertError =>
      'Couldn’t save this video in the selected format. Try another format or video.';

  @override
  String get videoNoFormats =>
      'This device has no other output format for this video. Choose another video.';

  @override
  String get videoResize => 'Resize video';

  @override
  String get videoResizeHint => 'Change video resolution from 360p to 1080p';

  @override
  String get videoResizeHelp =>
      'Choose a video to resize on this device. Your original stays unchanged.';

  @override
  String get videoResolution => 'Video resolution';

  @override
  String get videoResizeInfo =>
      'The MP4 copy keeps the proportions and orientation. File size may change.';

  @override
  String get videoUpscale =>
      'This resolution exceeds the original. It may increase file size without adding detail.';

  @override
  String get videoReaderMissing =>
      'The video reader is missing from this build. Update and reopen the app.';

  @override
  String get videoResizeFailed =>
      'This device couldn’t export the requested dimensions. Try a different size or video.';

  @override
  String get videoResizing => 'Resizing video…';

  @override
  String get categoryVideo => 'Video';

  @override
  String get videoCompression => 'Compress video';

  @override
  String get videoHint => 'Make a smaller MP4 copy';

  @override
  String get videoPick => 'Choose video';

  @override
  String get videoHelp =>
      'Choose a video to compress on this device. Your original stays unchanged.';

  @override
  String get videoQuality => 'Video quality';

  @override
  String get videoBalanced => 'Balanced';

  @override
  String get videoInfo =>
      'A smaller file can lose detail and resolution. Keep this screen open until saving finishes.';

  @override
  String get videoEncoding => 'Compressing video…';

  @override
  String get videoFailed =>
      'This device couldn’t compress the video. Try another video or quality setting.';

  @override
  String get videoNotSmaller =>
      'No copy saved. Try a lower quality or another video to reduce the size.';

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
  String get savedInApp => 'Saved in My files';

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

  @override
  String get severalPhotos => 'Process several photos at once';

  @override
  String get batchWords => 'batch several multiple photos bulk';

  @override
  String get batchPhotoHelp =>
      'Choose up to 20 JPEG, PNG or supported HEIC photos. Each one gets its own copy. Your originals stay unchanged.';

  @override
  String get choosePhotos => 'Choose photos';

  @override
  String get addPhotos => 'Add photos';

  @override
  String get addImageFiles => 'Add from Files';

  @override
  String get removePhoto => 'Remove this photo';

  @override
  String numberedPhoto(int number) {
    return 'Photo $number';
  }

  @override
  String batchCount(int count, int limit) {
    return '$count of $limit photos';
  }

  @override
  String batchFull(int limit) {
    return 'A batch holds up to $limit photos.';
  }

  @override
  String batchNotAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files weren’t added.',
      one: '1 file wasn’t added.',
    );
    return '$_temp0';
  }

  @override
  String batchLimited(int limit) {
    return 'Only the first $limit photos were added.';
  }

  @override
  String get clearAll => 'Clear all';

  @override
  String batchWorking(int index, int total) {
    return 'Photo $index of $total…';
  }

  @override
  String get batchProcessing => 'Working on this photo…';

  @override
  String get batchWaiting => 'Waiting';

  @override
  String get batchNotProcessed => 'Not processed';

  @override
  String batchSaved(int saved, int total) {
    return '$saved of $total copies saved';
  }

  @override
  String get batchNoneSaved => 'No copies were saved.';

  @override
  String get shareAll => 'Share all copies';

  @override
  String get newBatch => 'Start a new batch';

  @override
  String sizeChange(String before, String after) {
    return '$before to $after';
  }

  @override
  String compressBatchAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Compress $count photos',
      one: 'Compress 1 photo',
    );
    return '$_temp0';
  }

  @override
  String resizeBatchAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Resize $count photos',
      one: 'Resize 1 photo',
    );
    return '$_temp0';
  }

  @override
  String get scaleBy => 'Scale by';

  @override
  String get longestSide => 'Or limit the longest side to';

  @override
  String pixels(int count) {
    return '$count px';
  }

  @override
  String resizeTo(String size) {
    return 'Becomes $size px';
  }

  @override
  String get alreadySmaller => 'Already this small. It will be skipped.';

  @override
  String get resizeBatchInfo =>
      'Proportions are kept and photos are never enlarged. PNG stays PNG and other photos become JPEG at quality 92. Original metadata is removed.';

  @override
  String get convertBatchHelp =>
      'Choose up to 20 photos from your library, or images such as SVG and TIFF from Files. Your originals stay unchanged.';

  @override
  String convertBatchAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Convert $count images',
      one: 'Convert 1 image',
    );
    return '$_temp0';
  }

  @override
  String alreadyFormat(String format) {
    return 'Already $format. It will be skipped.';
  }

  @override
  String get convertBatchInfo =>
      'Images already in this format are skipped. Location and other original metadata are removed.';

  @override
  String get imageMetadata => 'Remove metadata';

  @override
  String get toolMetadata => 'Metadata';

  @override
  String get metadataHint =>
      'Remove location and camera details before sharing';

  @override
  String get metadataWords => 'privacy EXIF GPS location XMP IPTC';

  @override
  String get metadataHelp =>
      'Choose up to 20 images. Toolix shows what each one carries, such as its location, then saves copies without it. Your originals stay unchanged.';

  @override
  String metadataAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remove from $count images',
      one: 'Remove from 1 image',
    );
    return '$_temp0';
  }

  @override
  String get metadataInfo =>
      'The picture, its dimensions, format and quality stay exactly the same because it isn’t re-encoded. Toolix keeps only the orientation and color profile. Anything visible in the picture itself stays.';

  @override
  String metadataFound(String kinds) {
    return 'Contains $kinds';
  }

  @override
  String metadataRemoved(String kinds) {
    return 'Removed $kinds';
  }

  @override
  String get metadataNone => 'No metadata to remove';

  @override
  String get metadataUnreadable => 'Couldn’t read this file’s metadata';

  @override
  String get metadataLocation => 'location';

  @override
  String get metadataDevice => 'device and camera';

  @override
  String get metadataDate => 'dates';

  @override
  String get metadataAuthor => 'author and descriptions';

  @override
  String get metadataSoftware => 'software';

  @override
  String get metadataOther => 'other details';

  @override
  String get listSeparator => ', ';

  @override
  String get categoryNetwork => 'Network';

  @override
  String get speedTest => 'Internet speed test';

  @override
  String get toolSpeed => 'Speed test';

  @override
  String get speedHint => 'Download, upload, ping and jitter';

  @override
  String get speedWords =>
      'internet wifi wi-fi bandwidth connection ping jitter latency download upload mbps network';

  @override
  String get speedStart => 'Start';

  @override
  String get speedStartLabel => 'Start speed test';

  @override
  String get speedAgain => 'Test again';

  @override
  String get speedStop => 'Stop';

  @override
  String get speedDownload => 'Download';

  @override
  String get speedUpload => 'Upload';

  @override
  String get speedPing => 'Ping';

  @override
  String get speedJitter => 'Jitter';

  @override
  String get speedMbps => 'Mbps';

  @override
  String get speedMs => 'ms';

  @override
  String get speedIdle => 'Tap Start to measure your connection.';

  @override
  String get speedMeasuringPing => 'Measuring ping…';

  @override
  String get speedMeasuringDownload => 'Testing download…';

  @override
  String get speedMeasuringUpload => 'Testing upload…';

  @override
  String get speedFinished => 'Test finished';

  @override
  String speedServer(String location) {
    return 'Cloudflare · $location';
  }

  @override
  String get speedServerUnknown => 'Cloudflare';

  @override
  String speedReading(String label, String value, String unit) {
    return '$label: $value $unit';
  }

  @override
  String get speedUses => 'What this connection handles';

  @override
  String get speedUsesNote =>
      'A guide based on common requirements, not a promise.';

  @override
  String get useBrowsing => 'Browsing and email';

  @override
  String get useHdVideo => 'HD video';

  @override
  String get useUhdVideo => '4K video';

  @override
  String get useVideoCalls => 'Video calls';

  @override
  String get useGaming => 'Online gaming';

  @override
  String get speedFits => 'Ready';

  @override
  String get speedStruggles => 'May struggle';

  @override
  String speedDataUsed(String size) {
    return 'Data used: $size';
  }

  @override
  String get speedRecent => 'Recent tests';

  @override
  String speedPrivacy(String size) {
    return 'The test runs over the internet with Cloudflare. Only random test data is sent, and results stay on this device. One test can use up to $size on a fast connection.';
  }

  @override
  String get speedOffline =>
      'Couldn\'t reach the test server. Check your internet connection and try again.';

  @override
  String get speedInterrupted =>
      'The test couldn\'t finish. The connection dropped or the server stopped answering.';

  @override
  String get networkInfo => 'Network info';

  @override
  String get toolNetwork => 'Network info';

  @override
  String get networkHint => 'Wi-Fi, mobile data and IP addresses';

  @override
  String get networkWords =>
      'network information details wifi wi-fi wlan ssid router mobile data cellular sim carrier operator 4g 5g lte ip address local public ipv4 ipv6 gateway dns signal strength connection type vpn';

  @override
  String get netConnection => 'Connection';

  @override
  String get netWifi => 'Wi-Fi';

  @override
  String get netCellular => 'Mobile data';

  @override
  String get netEthernet => 'Ethernet';

  @override
  String get netOther => 'Other connection';

  @override
  String get netNone => 'Not connected';

  @override
  String get netChecking => 'Reading connection…';

  @override
  String get netOnline => 'Internet works';

  @override
  String get netNoInternet => 'No internet access';

  @override
  String get netVpn => 'VPN on';

  @override
  String get netMetered => 'Metered';

  @override
  String get netLowData => 'Data saving on';

  @override
  String get netAddresses => 'IP addresses';

  @override
  String get netLocalIp => 'Local IP';

  @override
  String get netLocalIpv6 => 'Local IPv6';

  @override
  String get netVpnIp => 'VPN address';

  @override
  String get netPublicIp => 'Public IP';

  @override
  String get netShowPublic => 'Show public IP';

  @override
  String get netPublicNote =>
      'Asks Cloudflare which address it sees. Nothing else is sent.';

  @override
  String get netCountry => 'Country';

  @override
  String get netLookingUp => 'Looking up public IP…';

  @override
  String get netPublicOffline =>
      'Couldn\'t reach Cloudflare. Check your internet connection and try again.';

  @override
  String get netPublicFailed =>
      'Cloudflare didn\'t return an address. Try again.';

  @override
  String netCopy(Object label) {
    return 'Copy $label';
  }

  @override
  String netCopied(Object label) {
    return '$label copied';
  }

  @override
  String get netWifiName => 'Network name';

  @override
  String get netShowName => 'Show name';

  @override
  String get netNameWhy =>
      'Android and iOS share the Wi-Fi name only with apps allowed to use location. Toolix doesn\'t read or keep your location.';

  @override
  String get netNameDenied =>
      'Location wasn\'t allowed, so the name stays hidden.';

  @override
  String get netNameBlocked =>
      'Location is off for Toolix. Allow it in Settings to show the name.';

  @override
  String get netNameImprecise =>
      'The name needs precise location. Turn on Precise Location for Toolix in Settings.';

  @override
  String get netNameLocationOff =>
      'Location services are off. Turn them on to show the name.';

  @override
  String get netNameUnavailable => 'The system didn\'t share the network name.';

  @override
  String get netOpenSettings => 'Open Settings';

  @override
  String get netSignal => 'Signal';

  @override
  String get netExcellent => 'Excellent';

  @override
  String get netGood => 'Good';

  @override
  String get netFair => 'Fair';

  @override
  String get netWeak => 'Weak';

  @override
  String netDbm(Object value) {
    return '$value dBm';
  }

  @override
  String netBars(Object count) {
    return '$count of 4 bars';
  }

  @override
  String get netBand => 'Band';

  @override
  String netGhz(Object value) {
    return '$value GHz';
  }

  @override
  String netChannel(Object channel) {
    return 'Channel $channel';
  }

  @override
  String get netLinkSpeed => 'Link speed';

  @override
  String get netLinkNote =>
      'Between this device and the router, not the internet speed.';

  @override
  String get netStandard => 'Standard';

  @override
  String get netGateway => 'Router';

  @override
  String get netDns => 'DNS';

  @override
  String get netNoWifi => 'Not connected to Wi-Fi.';

  @override
  String get netCarrier => 'Carrier';

  @override
  String get netTechnology => 'Network type';

  @override
  String get netDataSwitch => 'Mobile data switch';

  @override
  String get netOn => 'On';

  @override
  String get netOff => 'Off';

  @override
  String get netRoaming => 'Roaming';

  @override
  String get netYes => 'Yes';

  @override
  String get netNo => 'No';

  @override
  String get netNoSim => 'No SIM card.';

  @override
  String get netNoCellular => 'This device has no mobile network.';

  @override
  String get netLimited =>
      'Some details aren\'t shared with apps on this system.';

  @override
  String get netReadFailed => 'Couldn\'t read the network details.';

  @override
  String get netRefresh => 'Refresh';

  @override
  String get netPrivacy =>
      'Everything here is read on this device and nothing is saved. The public IP is looked up only when you tap.';

  @override
  String get dnsLookup => 'DNS lookup';

  @override
  String get toolDns => 'DNS lookup';

  @override
  String get dnsHint => 'A, AAAA, MX, TXT and other records';

  @override
  String get dnsWords =>
      'dns lookup nslookup dig domain name records a aaaa mx mail txt spf ns nameserver soa cname alias caa srv ptr reverse resolver doh';

  @override
  String get dnsField => 'Domain or IP address';

  @override
  String get dnsType => 'Record type';

  @override
  String get dnsResolver => 'Resolver';

  @override
  String get dnsLookUp => 'Look up';

  @override
  String get dnsLooking => 'Looking up…';

  @override
  String get dnsIdle =>
      'Enter a domain to see its records. An IP address is looked up in reverse.';

  @override
  String get dnsEmptyName =>
      'Enter a domain such as example.com, or an IP address.';

  @override
  String get dnsInvalidName => 'That isn\'t a valid domain name.';

  @override
  String get dnsLongName => 'That name is too long for DNS.';

  @override
  String dnsRecords(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count records',
      one: '1 record',
    );
    return '$_temp0';
  }

  @override
  String get dnsDnssec => 'DNSSEC validated';

  @override
  String dnsMissing(Object name) {
    return '$name doesn\'t exist.';
  }

  @override
  String dnsEmpty(Object name, Object type) {
    return '$name has no $type records.';
  }

  @override
  String dnsFailed(Object resolver) {
    return '$resolver couldn\'t answer this lookup. Try another resolver.';
  }

  @override
  String dnsRefused(Object resolver) {
    return '$resolver refused this lookup.';
  }

  @override
  String dnsOffline(Object resolver) {
    return 'Couldn\'t reach $resolver. Check your internet connection and try again.';
  }

  @override
  String dnsServerError(Object resolver) {
    return 'Toolix couldn\'t read the answer from $resolver. Try another resolver.';
  }

  @override
  String dnsTtl(Object value) {
    return 'TTL $value';
  }

  @override
  String dnsSeconds(Object value) {
    return '$value s';
  }

  @override
  String dnsMinutes(Object value) {
    return '$value min';
  }

  @override
  String dnsHours(Object value) {
    return '$value h';
  }

  @override
  String dnsDays(Object value) {
    return '$value d';
  }

  @override
  String get dnsRecent => 'Recent';

  @override
  String get dnsClear => 'Clear';

  @override
  String get dnsPrivacy =>
      'Lookups go over encrypted HTTPS to the resolver you choose, which sees the name and your IP address. Recent names stay on this device.';

  @override
  String get connectionMonitor => 'Connection monitor';

  @override
  String get toolMonitor => 'Connection monitor';

  @override
  String get monitorHint => 'Outages, latency and missed checks over time';

  @override
  String get monitorWords =>
      'connection monitor uptime downtime outage drop disconnect stability stable latency packet loss watch log internet';

  @override
  String get monStart => 'Start monitoring';

  @override
  String get monStop => 'Stop';

  @override
  String get monIdle =>
      'Checks the internet every 2 seconds while this screen is open, and records every outage.';

  @override
  String get monOnline => 'Online';

  @override
  String get monDown => 'No internet';

  @override
  String get monChecking => 'Checking…';

  @override
  String get monPaused => 'Paused while Toolix is in the background';

  @override
  String get monStopped => 'Stopped';

  @override
  String monFor(Object time) {
    return 'Monitored for $time';
  }

  @override
  String get monLatency => 'Latency';

  @override
  String get monChart => 'Last 5 minutes';

  @override
  String monChartLabel(Object answered, Object missed) {
    return 'Latency over the last checks: $answered answered, $missed missed';
  }

  @override
  String get monUptime => 'Uptime';

  @override
  String get monLoss => 'Missed checks';

  @override
  String get monAverage => 'Average latency';

  @override
  String get monOutages => 'Outages';

  @override
  String get monLongest => 'Longest outage';

  @override
  String get monTimeline => 'Timeline';

  @override
  String monEventStarted(Object connection) {
    return 'Started on $connection';
  }

  @override
  String monEventConnection(Object connection) {
    return 'Switched to $connection';
  }

  @override
  String get monEventLost => 'Internet lost';

  @override
  String monEventLostReason(Object reason) {
    return 'Internet lost: $reason';
  }

  @override
  String get monReasonOffline => 'no connection';

  @override
  String get monReasonTimeout => 'no answer';

  @override
  String get monReasonBlocked => 'blocked or a login page';

  @override
  String monEventRestored(Object duration) {
    return 'Internet back after $duration';
  }

  @override
  String get monEventPaused => 'Paused';

  @override
  String get monEventResumed => 'Resumed';

  @override
  String get monSessions => 'Previous sessions';

  @override
  String monOutageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count outages',
      one: '1 outage',
      zero: 'No outages',
    );
    return '$_temp0';
  }

  @override
  String monUptimeShort(Object value) {
    return '$value uptime';
  }

  @override
  String get monClear => 'Delete all';

  @override
  String monPrivacy(Object size) {
    return 'While monitoring, Toolix fetches Cloudflare\'s small trace page about every 2 seconds, about $size an hour. Monitoring pauses when Toolix is in the background. Only session summaries are kept on this device.';
  }

  @override
  String get categoryPdf => 'PDF';

  @override
  String get imagesToPdf => 'Images to PDF';

  @override
  String get toolImagesToPdf => 'Images to PDF';

  @override
  String get imagesToPdfHint => 'Turn several photos into one PDF';

  @override
  String imagesToPdfHelp(int limit) {
    return 'Choose up to $limit photos from your library or Files. Each photo becomes one page, in the order you set. Your originals stay unchanged.';
  }

  @override
  String get pdfWords =>
      'pdf jpg to pdf png to pdf photo to pdf image to pdf picture document scan convert combine';

  @override
  String pdfSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String get pdfOrder =>
      'Pages follow this order. Hold a photo or drag its handle to move it.';

  @override
  String pdfPage(int number) {
    return 'Page $number';
  }

  @override
  String get pdfPageSize => 'Page size';

  @override
  String get pdfFit => 'Fit to photo';

  @override
  String get pdfA4 => 'A4';

  @override
  String get pdfLetter => 'Letter';

  @override
  String get pdfMargin => 'White margin';

  @override
  String get pdfFitHint =>
      'Each page is the size of its photo, without a margin.';

  @override
  String get pdfPaperHint =>
      'Each photo is centered and scaled to fill its page, which turns to match the photo.';

  @override
  String get pdfQuality => 'Photo quality';

  @override
  String get pdfQualityHigh => 'High';

  @override
  String get pdfQualityBalanced => 'Balanced';

  @override
  String get pdfQualitySmall => 'Smaller file';

  @override
  String get pdfCreate => 'Create PDF';

  @override
  String get pdfCreating => 'Creating PDF…';

  @override
  String get pdfShare => 'Share PDF';

  @override
  String get pdfNew => 'New PDF';

  @override
  String get pdfRecent => 'Recent PDFs';

  @override
  String pdfPageFailed(int number) {
    return 'Page $number couldn’t be added.';
  }

  @override
  String get pdfFailed => 'The PDF couldn’t be created. Try again.';

  @override
  String get pdfToImages => 'PDF to images';

  @override
  String get toolPdfToImages => 'PDF to images';

  @override
  String get pdfToImagesHint => 'Save PDF pages as JPEG or PNG images';

  @override
  String get pdfToImagesHelp =>
      'Choose a PDF from Files, pick the pages you want and save each one as an image. The PDF stays unchanged.';

  @override
  String get pdfToImagesWords =>
      'pdf to jpg pdf to png pdf to image convert pages export extract page picture';

  @override
  String get pdfChoose => 'Choose PDF';

  @override
  String get pdfChooseAnother => 'Choose another PDF';

  @override
  String get pdfImageFormat => 'Image format';

  @override
  String get pdfJpegOption => 'JPEG · smaller files';

  @override
  String get pdfPngOption => 'PNG · sharpest text';

  @override
  String get pdfResolution => 'Resolution';

  @override
  String get pdfResScreen => 'Screen · 72 DPI';

  @override
  String get pdfResStandard => 'Standard · 150 DPI';

  @override
  String get pdfResHigh => 'High · 300 DPI';

  @override
  String pdfPixelHint(int number, String size) {
    return 'Page $number becomes $size.';
  }

  @override
  String pdfSelected(int count, int total) {
    return '$count of $total pages selected';
  }

  @override
  String get pdfSelectAll => 'Select all';

  @override
  String get pdfSelectNone => 'Select none';

  @override
  String pdfPageLimit(int limit) {
    return 'Up to $limit pages at a time.';
  }

  @override
  String pdfSaveImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Save $count images',
      one: 'Save 1 image',
    );
    return '$_temp0';
  }

  @override
  String pdfRendering(int index, int total) {
    return 'Page $index of $total…';
  }

  @override
  String pdfImagesSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images saved in Toolix',
      one: '1 image saved in Toolix',
    );
    return '$_temp0';
  }

  @override
  String pdfImagesPartial(int saved, int total) {
    return '$saved of $total images saved in Toolix';
  }

  @override
  String get pdfLocked =>
      'This PDF is protected with a password. Remove the password in another app, then try again.';

  @override
  String get pdfUnsupported =>
      'This file can’t be opened as a PDF. It may be damaged.';

  @override
  String get pdfEmpty => 'This PDF has no pages.';

  @override
  String pdfRenderFailed(int number) {
    return 'Page $number couldn’t be saved as an image.';
  }

  @override
  String get pdfPageFallback => 'Page preview unavailable';

  @override
  String get pdfTooLarge =>
      'This page is too large for the available memory. Choose a lower resolution.';

  @override
  String get pdfCancelled =>
      'Cancelled. Images saved before cancelling are kept.';

  @override
  String get mergePdf => 'Merge PDFs';

  @override
  String get toolMergePdf => 'Merge PDF';

  @override
  String get mergePdfHint => 'Combine several PDFs into one';

  @override
  String mergePdfHelp(int limit) {
    return 'Choose up to $limit PDFs from Files and put them in order. Every page is copied as it is, so text stays sharp and selectable. The originals stay unchanged.';
  }

  @override
  String get mergePdfWords =>
      'merge combine join pdfs documents files append bookmark';

  @override
  String get pdfChooseFiles => 'Choose PDFs';

  @override
  String get pdfAddFiles => 'Add PDFs';

  @override
  String pdfFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String get pdfMergeOrder =>
      'Drag to change the order. Each file gets a bookmark in the merged PDF.';

  @override
  String get pdfMergeNeedsTwo => 'Add at least two PDFs to merge.';

  @override
  String pdfMergeFull(int limit) {
    return 'You’ve added the most PDFs for one merge ($limit).';
  }

  @override
  String pdfMergeLimited(int limit) {
    return 'Only the first $limit PDFs were added.';
  }

  @override
  String get removePdf => 'Remove this PDF';

  @override
  String get pdfMerge => 'Merge PDFs';

  @override
  String get pdfMerging => 'Merging…';

  @override
  String get pdfMergeNew => 'New merge';

  @override
  String pdfMergeFileFailed(int number) {
    return 'File $number couldn’t be merged.';
  }

  @override
  String get pdfMergeLocked =>
      'Encrypted PDFs can’t be merged. Save an unprotected copy in another app, then try again.';

  @override
  String pdfMergeTooBig(String size) {
    return 'PDFs larger than $size can’t be merged.';
  }

  @override
  String get pdfMergeTooLarge =>
      'These PDFs need more memory than is available. Try fewer or smaller files.';

  @override
  String get pdfMergeFailed => 'The PDFs couldn’t be merged.';

  @override
  String get compressPdf => 'Compress PDF';

  @override
  String get toolCompressPdf => 'Compress PDF';

  @override
  String get compressPdfHint => 'Make a PDF smaller based on what’s inside';

  @override
  String get compressPdfHelp =>
      'Choose a PDF from Files. Toolix measures its pictures, fonts and structure, recommends a level and saves a smaller copy. Text stays sharp and selectable, and the original stays unchanged.';

  @override
  String get compressPdfWords =>
      'compress shrink reduce smaller size optimize optimise email upload limit mb';

  @override
  String get pdfInside => 'What’s inside';

  @override
  String get pdfPartImages => 'Pictures';

  @override
  String get pdfPartFonts => 'Fonts';

  @override
  String get pdfPartOther => 'Text and structure';

  @override
  String pdfImageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pictures',
      one: '1 picture',
      zero: 'No pictures',
    );
    return '$_temp0';
  }

  @override
  String pdfSharpImages(int count, int dpi) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pictures are sharper than $dpi DPI where they appear.',
      one: '1 picture is sharper than $dpi DPI where it appears.',
    );
    return '$_temp0';
  }

  @override
  String get pdfSigned =>
      'This PDF is signed. The compressed copy won’t keep a valid signature.';

  @override
  String get pdfLevel => 'Compression level';

  @override
  String get pdfLevelLossless => 'Lossless';

  @override
  String get pdfLevelBalanced => 'Balanced';

  @override
  String get pdfLevelStrong => 'Strong';

  @override
  String get pdfLosslessInfo =>
      'Every picture keeps every pixel. Data is packed tighter, and unused objects, page thumbnails and private editor data are removed.';

  @override
  String pdfBalancedInfo(int dpi) {
    return 'Pictures keep up to $dpi DPI where they appear and are saved as JPEG. Good for screens and everyday printing. Text and drawings stay sharp.';
  }

  @override
  String pdfStrongInfo(int dpi) {
    return 'Pictures keep up to $dpi DPI with stronger JPEG compression. The smallest file, for sharing and reading on screens. Text and drawings stay sharp.';
  }

  @override
  String pdfRecommended(String level) {
    return 'Recommended for this file: $level';
  }

  @override
  String get pdfCompress => 'Compress PDF';

  @override
  String get pdfCompressing => 'Compressing…';

  @override
  String pdfCompressSaved(String percent, String size) {
    return '$percent smaller than the original ($size)';
  }

  @override
  String get pdfCompressNew => 'Compress another PDF';

  @override
  String get pdfCompressNotSmaller =>
      'This PDF is already compact at this level, so no copy was saved.';

  @override
  String get pdfTryStronger => 'Try a stronger level.';

  @override
  String get pdfCompressLocked =>
      'Encrypted PDFs can’t be compressed. Save an unprotected copy in another app, then try again.';

  @override
  String pdfCompressTooBig(String size) {
    return 'PDFs larger than $size can’t be compressed.';
  }

  @override
  String get pdfCompressTooLarge =>
      'This PDF needs more memory than is available.';

  @override
  String get pdfCompressFailed => 'The PDF couldn’t be compressed.';

  @override
  String get reorderPdf => 'Reorder PDF';

  @override
  String get toolReorderPdf => 'Reorder PDF';

  @override
  String get reorderPdfHint => 'Move, turn and delete pages';

  @override
  String get reorderPdfHelp =>
      'Choose a PDF from Files. Drag pages into a new order, turn them or delete them, then save a new copy. Text, links and bookmarks stay, and the original stays unchanged.';

  @override
  String get reorderPdfWords =>
      'reorder rearrange organize organise sort order move pages rotate turn delete remove page arrange';

  @override
  String pdfReorderKept(int count, int total) {
    return '$count of $total pages';
  }

  @override
  String get pdfReverse => 'Reverse';

  @override
  String get pdfReset => 'Reset';

  @override
  String get pdfReorderTip =>
      'Hold a page and drag it to move it. Tap a page to turn, move or delete it.';

  @override
  String get pdfTurnLeft => 'Turn left';

  @override
  String get pdfTurnRight => 'Turn right';

  @override
  String get pdfMoveFirst => 'Move to start';

  @override
  String get pdfMoveEarlier => 'Move back one';

  @override
  String get pdfMoveLater => 'Move forward one';

  @override
  String get pdfMoveLast => 'Move to end';

  @override
  String get pdfDeletePage => 'Delete page';

  @override
  String get pdfLastPage => 'The last page can’t be deleted';

  @override
  String pdfPageWas(int number) {
    return 'originally page $number';
  }

  @override
  String pdfPageTurned(int degrees) {
    return 'turned $degrees°';
  }

  @override
  String pdfPageMoved(int position, int page) {
    return '$position · was $page';
  }

  @override
  String get pdfReorderSave => 'Save new PDF';

  @override
  String get pdfReorderSaving => 'Writing pages…';

  @override
  String get pdfReorderUnchanged =>
      'Move, turn or delete a page to save a new copy.';

  @override
  String get pdfReorderNew => 'Reorder another PDF';

  @override
  String get pdfReorderSigned =>
      'This PDF is signed. The new copy won’t keep a valid signature.';

  @override
  String get pdfReorderLocked =>
      'Encrypted PDFs can’t be reordered. Save an unprotected copy in another app, then try again.';

  @override
  String pdfReorderTooBig(String size) {
    return 'PDFs larger than $size can’t be reordered.';
  }

  @override
  String pdfReorderTooMany(int count) {
    return 'PDFs with more than $count pages can’t be reordered.';
  }

  @override
  String get pdfReorderTooLarge =>
      'This PDF needs more memory than is available.';

  @override
  String get pdfReorderFailed => 'The new PDF couldn’t be saved.';

  @override
  String get extractPdf => 'Extract pages';

  @override
  String get toolExtractPdf => 'Extract pages';

  @override
  String get extractPdfHint => 'Save chosen pages as a new PDF';

  @override
  String get extractPdfHelp =>
      'Choose a PDF from Files. Tap the pages you want, or type them, such as 1-3, 7. Then save them as a new PDF. Text, links and bookmarks to those pages stay, and the original stays unchanged.';

  @override
  String get extractPdfWords =>
      'extract split pages select chosen specific some part range take out separate keep save';

  @override
  String get pdfExtractRanges => 'Pages, such as 1-3, 7';

  @override
  String get pdfExtractTip =>
      'Tap pages to choose them, or type page numbers and ranges.';

  @override
  String get pdfExtractInvalid =>
      'Type page numbers and ranges, such as 1-3, 7.';

  @override
  String pdfExtractOutOfRange(int count) {
    return 'This PDF has pages 1 to $count.';
  }

  @override
  String get pdfExtractNone => 'Choose the pages to keep.';

  @override
  String get pdfExtractEvery =>
      'Every page is chosen. Leave some out to extract the rest.';

  @override
  String get pdfExtractSave => 'Extract pages';

  @override
  String get pdfExtractNew => 'Extract from another PDF';

  @override
  String get pdfExtractLocked =>
      'Pages can’t be extracted from encrypted PDFs. Save an unprotected copy in another app, then try again.';

  @override
  String pdfExtractTooBig(String size) {
    return 'Pages can’t be extracted from PDFs larger than $size.';
  }

  @override
  String pdfExtractTooMany(int count) {
    return 'Pages can’t be extracted from PDFs with more than $count pages.';
  }

  @override
  String get protectPdf => 'Protect PDF';

  @override
  String get toolProtectPdf => 'Protect PDF';

  @override
  String get protectPdfHint => 'Add a password to open a PDF';

  @override
  String get protectPdfHelp =>
      'Choose a PDF from Files and set a password. Toolix saves a copy encrypted with AES-256 that opens only with that password. Pages, text, links and bookmarks stay, and the original stays unchanged.';

  @override
  String get protectPdfWords =>
      'protect password lock encrypt encryption secure aes secret private add password';

  @override
  String get pdfPassword => 'Password';

  @override
  String get pdfPasswordConfirm => 'Type the password again';

  @override
  String get pdfPasswordShow => 'Show password';

  @override
  String get pdfPasswordHide => 'Hide password';

  @override
  String pdfPasswordRules(int count) {
    return 'At least $count characters. Letters in any language, digits, symbols and spaces all count.';
  }

  @override
  String pdfPasswordTooShort(int count) {
    return 'Use at least $count characters.';
  }

  @override
  String get pdfPasswordTooLong =>
      'This password is too long. Use fewer characters.';

  @override
  String get pdfPasswordInvisible =>
      'Remove line breaks and tabs from the password.';

  @override
  String get pdfPasswordMismatch => 'The passwords don’t match.';

  @override
  String get pdfPasswordWarning =>
      'Keep this password safe. Without it the protected copy can’t be opened, and Toolix can’t recover it.';

  @override
  String get pdfProtectSigned =>
      'This PDF is signed. The protected copy won’t keep a valid signature.';

  @override
  String get pdfProtectSave => 'Protect PDF';

  @override
  String get pdfProtectSaving => 'Encrypting the PDF…';

  @override
  String get pdfProtectDone =>
      'Encrypted with AES-256. It opens only with the password.';

  @override
  String get pdfProtectNew => 'Protect another PDF';

  @override
  String get pdfProtectLocked => 'This PDF is already protected or encrypted.';

  @override
  String pdfProtectTooBig(String size) {
    return 'PDFs larger than $size can’t be protected.';
  }

  @override
  String get pdfProtectFailed => 'The protected PDF couldn’t be saved.';

  @override
  String get unlockPdf => 'Unlock PDF';

  @override
  String get toolUnlockPdf => 'Unlock PDF';

  @override
  String get unlockPdfHint => 'Remove a PDF\'s password';

  @override
  String get unlockPdfHelp =>
      'Choose a protected PDF from Files and type its password. Toolix saves a copy that opens without a password and without printing or copying restrictions. Pages, text, links and bookmarks stay, and the original stays unchanged.';

  @override
  String get unlockPdfWords =>
      'unlock remove password decrypt decryption unprotect open restrictions permissions print copy owner password';

  @override
  String pdfUnlockNeedsPassword(String cipher) {
    return 'Opens only with a password · $cipher';
  }

  @override
  String pdfUnlockRestricted(String cipher) {
    return 'Opens without a password, with restrictions on printing, copying or editing · $cipher';
  }

  @override
  String pdfUnlockRc4(int bits) {
    return 'RC4 $bits-bit';
  }

  @override
  String get pdfUnlockNoPassword =>
      'No password is needed. The copy will open anywhere without printing, copying or editing restrictions.';

  @override
  String get pdfUnlockPasswordHint =>
      'Type the password that opens this PDF. Its owner password also works.';

  @override
  String get pdfUnlockWrong => 'That password doesn’t open this PDF.';

  @override
  String get pdfUnlockSigned =>
      'This PDF is signed. The unlocked copy won’t keep a valid signature.';

  @override
  String get pdfUnlockSave => 'Remove password';

  @override
  String get pdfUnlockSaveRestricted => 'Remove restrictions';

  @override
  String get pdfUnlockSaving => 'Decrypting the PDF…';

  @override
  String get pdfUnlockDone => 'Saved without a password or restrictions.';

  @override
  String get pdfUnlockNew => 'Unlock another PDF';

  @override
  String get pdfUnlockNotProtected =>
      'This PDF isn’t protected, so there’s nothing to remove.';

  @override
  String get pdfUnlockUnsupported =>
      'This PDF is damaged or protected in a way Toolix can’t open, such as with a certificate.';

  @override
  String pdfUnlockTooBig(String size) {
    return 'PDFs larger than $size can’t be unlocked.';
  }

  @override
  String get pdfUnlockFailed => 'The unlocked PDF couldn’t be saved.';

  @override
  String get categoryAudio => 'Audio';

  @override
  String get audioTrim => 'Trim audio';

  @override
  String get audioTrimHint => 'Keep one part of a song or recording';

  @override
  String get audioTrimWords =>
      'trim cut shorten split ringtone song music voice recording mp3 m4a wav aac';

  @override
  String get audioTrimHelp =>
      'Choose a sound file from Files, then pick the part to keep. Your original stays unchanged.';

  @override
  String get audioPick => 'Choose audio file';

  @override
  String get audioPickAnother => 'Choose another file';

  @override
  String get audioReading => 'Reading the sound…';

  @override
  String get audioPart => 'Part to keep';

  @override
  String get audioStart => 'Start';

  @override
  String get audioEnd => 'End';

  @override
  String audioLength(String time) {
    return 'Length: $time';
  }

  @override
  String get audioStartEarlier => 'Start 0.1 s earlier';

  @override
  String get audioStartLater => 'Start 0.1 s later';

  @override
  String get audioEndEarlier => 'End 0.1 s earlier';

  @override
  String get audioEndLater => 'End 0.1 s later';

  @override
  String get audioPlay => 'Play this part';

  @override
  String get audioStop => 'Stop';

  @override
  String get audioZoomIn => 'Zoom in';

  @override
  String get audioZoomOut => 'Zoom out';

  @override
  String get audioWhole => 'Drag the start or end to choose a part.';

  @override
  String get audioTrimMp3Info =>
      'The MP3 is cut without re-encoding, so quality is unchanged. The cut can be up to 0.1 s off.';

  @override
  String get audioTrimInfo =>
      'Title, artist and cover aren’t copied. Keep this screen open until saving finishes.';

  @override
  String get audioTrimAction => 'Save this part';

  @override
  String get audioTrimming => 'Trimming audio…';

  @override
  String get audioTrimNew => 'Trim another file';

  @override
  String get audioShare => 'Share audio';

  @override
  String get audioRecent => 'Recent audio';

  @override
  String get audioTrimFailed =>
      'This part couldn’t be saved. Try another format or file.';

  @override
  String get audioNoSound => 'This file has no sound. Choose another one.';

  @override
  String get audioTooShort => 'This file is too short to trim.';

  @override
  String get audioUnsupported =>
      'This sound can’t be read. It may be damaged, protected or in a format this device doesn’t support.';

  @override
  String get audioPlayFailed => 'This part couldn’t be played.';

  @override
  String get audioReaderMissing =>
      'The audio reader is missing from this build. Update and reopen the app.';

  @override
  String get audioConvert => 'Convert audio';

  @override
  String get audioConvertHint =>
      'Change songs and recordings to MP3, M4A or WAV';

  @override
  String get audioConvertWords =>
      'audio converter convert change format mp3 aac m4a wav flac ogg song music voice recording bitrate several files';

  @override
  String audioConvertHelp(int limit) {
    return 'Choose up to $limit sound files from Files. Each one gets its own copy, and your originals stay unchanged.';
  }

  @override
  String get audioPickMany => 'Choose audio files';

  @override
  String get audioAddMore => 'Add files';

  @override
  String get audioRemove => 'Remove this file';

  @override
  String audioCount(int count, int limit) {
    return '$count of $limit files';
  }

  @override
  String audioFull(int limit) {
    return 'You can convert up to $limit files at a time.';
  }

  @override
  String audioLimited(int limit) {
    return 'Only the first $limit files were added.';
  }

  @override
  String audioConvertSize(String format, String size) {
    return '$format, about $size';
  }

  @override
  String get audioConvertMp3Info =>
      'MP3 plays almost everywhere. The sound is encoded again, so quality can drop slightly.';

  @override
  String get audioConvertM4aInfo =>
      'M4A holds AAC sound, which sounds better than MP3 at the same size.';

  @override
  String get audioConvertWavInfo =>
      'WAV is uncompressed 16-bit sound for editing apps. Files are large, and quality doesn’t improve.';

  @override
  String get audioKeepAac => 'Copy AAC sound without re-encoding';

  @override
  String get audioQuality => 'Quality';

  @override
  String get audioQualitySmall => 'Small file';

  @override
  String get audioQualityBalanced => 'Balanced';

  @override
  String get audioQualityHigh => 'High';

  @override
  String audioQualityInfo(int rate) {
    return '$rate kbps for stereo and half that for mono. Sound with a low sample rate gets less.';
  }

  @override
  String get audioConvertInfo =>
      'Title, artist and cover aren’t copied. Keep this screen open until all files are done.';

  @override
  String get audioConvertAction => 'Convert and save';

  @override
  String audioConverting(int index, int total) {
    return 'File $index of $total…';
  }

  @override
  String get audioConvertingThis => 'Converting…';

  @override
  String get audioNotConverted => 'Not converted';

  @override
  String get audioConvertStopped =>
      'Cancelled. The copies that finished were saved.';

  @override
  String get audioConvertNew => 'Convert other files';

  @override
  String get audioConvertFailed =>
      'This file couldn’t be converted. Try another format.';

  @override
  String get audioConvertTooLarge =>
      'This sound is too long for this format. Choose M4A.';

  @override
  String get audioConvertChannels =>
      'MP3 holds mono or stereo only. Choose M4A or WAV for this file.';

  @override
  String get licenses => 'Open-source licenses';

  @override
  String get licensesHint =>
      'The libraries inside Toolix, including the LAME MP3 encoder';

  @override
  String get audioConvertSurround => 'Surround sound may be saved as stereo.';

  @override
  String get audioMerge => 'Merge audio';

  @override
  String get audioMergeHint =>
      'Join songs and recordings in the order you choose';

  @override
  String get audioMergeWords =>
      'audio merger merge join combine stitch concatenate songs music voice recordings mp3 aac m4a wav';

  @override
  String audioMergeHelp(int limit) {
    return 'Choose 2 to $limit sound files from Files to join them into one. They can have different formats. Your originals stay unchanged.';
  }

  @override
  String audioMergeSummary(int count, String length) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files · $length',
      one: '1 file · $length',
    );
    return '$_temp0';
  }

  @override
  String get audioMergeOrder =>
      'Files play from top to bottom. Hold a file or drag its handle to move it.';

  @override
  String audioPosition(int index) {
    return 'File $index';
  }

  @override
  String audioMergeFull(int limit) {
    return 'You can merge up to $limit files at a time.';
  }

  @override
  String get audioMergeNeedMore => 'Add at least one more file to merge.';

  @override
  String get audioGap => 'Silence between files';

  @override
  String get audioGapNone => 'None';

  @override
  String audioGapSeconds(num seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return '$secondsString s';
  }

  @override
  String get audioLevel => 'Even out the volume';

  @override
  String get audioLevelInfo =>
      'Brings quiet and loud files closer together without distortion. Merging takes longer.';

  @override
  String get audioMergeInfo =>
      'The sound is encoded again. Titles, artists and covers aren’t copied. Keep this screen open until saving finishes.';

  @override
  String audioMergeSize(String size) {
    return 'The merged file will be about $size.';
  }

  @override
  String get audioMergeAction => 'Merge and save';

  @override
  String get audioMerging => 'Merging audio…';

  @override
  String get audioMergeNew => 'Merge other files';

  @override
  String get audioMergeFailed =>
      'These files couldn’t be merged. Try another format or fewer files.';

  @override
  String audioMergeFileFailed(String name) {
    return '“$name” couldn’t be read to the end. Remove it and try again.';
  }

  @override
  String get audioMergeTooLong =>
      'The merged sound would be too long. Remove some files.';

  @override
  String get audioMergeSurround =>
      'Surround sound can’t be merged. Choose mono or stereo files.';

  @override
  String get categoryDownloads => 'Downloads';

  @override
  String get fileDownloader => 'File downloader';

  @override
  String get toolFileDownloader => 'Download file';

  @override
  String get fileDownloaderHint => 'Save a file from its direct link';

  @override
  String get fileDownloaderWords => 'downloader save link url web zip';

  @override
  String get videoDownloader => 'Video downloader';

  @override
  String get toolVideoDownloader => 'Download video';

  @override
  String get videoDownloaderHint => 'Save videos you have permission to keep';

  @override
  String get videoDownloaderWords =>
      'downloader save clip movie link url web page mp4 webm';

  @override
  String get dlLink => 'Link';

  @override
  String get dlPaste => 'Paste';

  @override
  String get dlPasteEmpty => 'There is no text to paste.';

  @override
  String get dlCheckFile => 'Check link';

  @override
  String get dlCheckVideo => 'Find videos';

  @override
  String get dlCheckingFile => 'Checking the link…';

  @override
  String get dlCheckingVideo => 'Looking for videos…';

  @override
  String get dlHelpFile =>
      'Paste a direct link to a file. You see its name and size before anything is saved.';

  @override
  String get dlHelpVideo =>
      'Paste a link to a video file, or to a page that openly offers one. Protected and streaming-only videos can’t be saved.';

  @override
  String get dlEmptyLink => 'Enter or paste a link.';

  @override
  String get dlInvalidLink => 'This doesn’t look like a web link.';

  @override
  String get dlRestricted =>
      'This site doesn’t allow saving its content, so Toolix won’t download from it.';

  @override
  String get dlPermission =>
      'I own these videos or have permission to save them';

  @override
  String get dlDownload => 'Download';

  @override
  String dlFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos found',
      one: '1 video found',
    );
    return '$_temp0';
  }

  @override
  String dlDownloadNamed(String name) {
    return 'Download $name';
  }

  @override
  String get dlUnknownSize => 'Size unknown';

  @override
  String get dlActive => 'In progress';

  @override
  String get dlRecent => 'Recent downloads';

  @override
  String get dlWaiting => 'Waiting to start…';

  @override
  String get dlRunning => 'Downloading…';

  @override
  String get dlPaused => 'Paused';

  @override
  String get dlRetrying => 'Connection lost. Trying again soon…';

  @override
  String get dlSaving => 'Saving…';

  @override
  String get dlPause => 'Pause';

  @override
  String get dlResume => 'Resume';

  @override
  String get dlDismiss => 'Remove from list';

  @override
  String dlOf(String done, String total) {
    return '$done of $total';
  }

  @override
  String dlSpeed(String size) {
    return '$size/s';
  }

  @override
  String dlLeft(String time) {
    return '$time left';
  }

  @override
  String get dlNoResume =>
      'This server can’t continue a stopped download, so pausing isn’t available.';

  @override
  String get dlSaveToDevice => 'Save to device';

  @override
  String get dlSavedToDevice => 'Saved to the place you chose.';

  @override
  String get dlSaveFailed => 'Couldn’t save this file to the device.';

  @override
  String get dlShare => 'Share file';

  @override
  String get dlPrivacy =>
      'Your device connects straight to the site in the link, only over HTTPS. Downloads continue when you leave Toolix. Download only what you own or have permission to save.';

  @override
  String get dlOffline =>
      'Couldn’t reach this site. Check the link and your connection.';

  @override
  String get dlInsecure =>
      'This site has no trusted HTTPS connection, so Toolix won’t download from it.';

  @override
  String get dlNotFound => 'There is nothing at this link anymore.';

  @override
  String get dlDenied =>
      'This site refused. The link may need a sign-in or may have expired.';

  @override
  String get dlServer => 'The site had a problem. Try again later.';

  @override
  String get dlWebPage =>
      'This link opens a web page, not a file. Copy the link of the file’s own download button.';

  @override
  String get dlNoVideo =>
      'No openly offered video file was found on this page.';

  @override
  String get dlStreaming =>
      'This video is only offered as a stream, which can’t be saved.';

  @override
  String get dlNotVideo => 'This link doesn’t lead to a supported video.';

  @override
  String get dlIncomplete =>
      'The file didn’t match the size the site announced, so it wasn’t saved.';

  @override
  String get dlFailed => 'This download didn’t work. Try again.';

  @override
  String get dlNoticeRunning => 'Downloading';

  @override
  String get dlNoticeComplete => 'Download finished';

  @override
  String get dlNoticeFailed => 'Download failed';

  @override
  String get dlNoticePaused => 'Download paused';

  @override
  String get categoryUtilities => 'Utilities';

  @override
  String get passwordTool => 'Password generator';

  @override
  String get toolPassword => 'Passwords';

  @override
  String get passwordHint => 'Strong random passwords';

  @override
  String get passwordWords =>
      'password generator random secure strong passcode';

  @override
  String get colorTool => 'Color picker';

  @override
  String get colorHint => 'HEX, RGB and HSL codes';

  @override
  String get colorWords => 'colour picker hex rgb hsl code css design';

  @override
  String get dateTool => 'Date calculator';

  @override
  String get dateHint => 'Time between two dates';

  @override
  String get dateWords =>
      'calculator difference days weeks between duration count calendar hijri gregorian convert';

  @override
  String get ageTool => 'Age calculator';

  @override
  String get ageHint => 'Hijri and Gregorian, with the weekday of birth';

  @override
  String get ageWords => 'calculator birthday birth born old years hijri';

  @override
  String get uuidTool => 'UUID generator';

  @override
  String get uuidHint => 'Create unique IDs';

  @override
  String get uuidWords => 'uuid guid unique identifier generator v4 v7';

  @override
  String get pwNew => 'New password';

  @override
  String get pwCopy => 'Copy password';

  @override
  String get pwCopied => 'Password copied';

  @override
  String get pwCopyFailed => 'The password couldn’t be copied. Try again.';

  @override
  String get pwYours => 'Generated password';

  @override
  String pwLength(int count) {
    return 'Length: $count';
  }

  @override
  String get pwLengthLabel => 'Length';

  @override
  String get pwUpper => 'Capital letters (A–Z)';

  @override
  String get pwLower => 'Small letters (a–z)';

  @override
  String get pwDigits => 'Numbers (0–9)';

  @override
  String get pwSymbols => 'Symbols (such as ! # %)';

  @override
  String get pwLookalikes => 'Leave out look-alikes such as l, 1, O and 0';

  @override
  String get pwWeak => 'Weak';

  @override
  String get pwFair => 'Fair';

  @override
  String get pwStrong => 'Strong';

  @override
  String get pwExcellent => 'Very strong';

  @override
  String pwStrength(String strength, int bits) {
    return '$strength · $bits bits of randomness';
  }

  @override
  String get pwLonger => 'Make it longer or add character types.';

  @override
  String get pwPrivacy =>
      'Made on your device by the system’s secure generator. Toolix doesn’t save or send passwords, so keep this one in a password manager.';

  @override
  String get uuidV4 => 'Random (v4)';

  @override
  String get uuidV7 => 'By time (v7)';

  @override
  String get uuidV4Hint => 'Fully random. The usual choice.';

  @override
  String get uuidV7Hint =>
      'Sorts by creation time, which suits database keys. Anyone with the ID can read that time.';

  @override
  String get uuidCount => 'How many';

  @override
  String get uuidUpper => 'Capital letters';

  @override
  String get uuidNew => 'Create new IDs';

  @override
  String get uuidCopyAll => 'Copy all';

  @override
  String uuidCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count IDs copied',
      one: 'ID copied',
    );
    return '$_temp0';
  }

  @override
  String get uuidLocal => 'Made on your device. Nothing is saved or sent.';

  @override
  String get colorField => 'Color code';

  @override
  String get colorFieldHelp =>
      'Type #404040, #444, rgb(64, 64, 64) or hsl(0, 0%, 25%).';

  @override
  String get colorInvalid => 'Not a HEX, RGB or HSL color.';

  @override
  String get colorHueName => 'Hue';

  @override
  String get colorSaturationName => 'Saturation';

  @override
  String get colorBrightnessName => 'Brightness';

  @override
  String colorNow(String code) {
    return 'Chosen color: $code';
  }

  @override
  String get dateFrom => 'First date';

  @override
  String get dateTo => 'Second date';

  @override
  String get dateGregorian => 'Gregorian';

  @override
  String get dateHijri => 'Hijri';

  @override
  String get dateDay => 'Day';

  @override
  String get dateMonth => 'Month';

  @override
  String get dateYear => 'Year';

  @override
  String get dateToday => 'Today';

  @override
  String dateYearRange(int first, int last) {
    return 'Enter a year from $first to $last.';
  }

  @override
  String get dateInclude => 'Count the last day too';

  @override
  String get dateSwapped =>
      'The first date is the later one. The difference is the same either way.';

  @override
  String get dateDifference => 'Difference';

  @override
  String get dateEmpty => 'Enter both dates to see the difference.';

  @override
  String dateYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years',
      one: '1 year',
    );
    return '$_temp0';
  }

  @override
  String dateMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: '1 month',
    );
    return '$_temp0';
  }

  @override
  String dateWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: '1 week',
    );
    return '$_temp0';
  }

  @override
  String dateDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String dateJoin(String first, String second) {
    return '$first, $second';
  }

  @override
  String get dateInWeeks => 'In weeks';

  @override
  String dateAh(String date) {
    return '$date AH';
  }

  @override
  String get dateHijriNote =>
      'Hijri dates follow the Umm al-Qura calendar, from 1300 to 1600 AH. A local moon sighting can differ by a day.';

  @override
  String get ageBirth => 'Date of birth';

  @override
  String get ageEmpty => 'Enter the date of birth to see the age.';

  @override
  String get ageFuture => 'This date is in the future.';

  @override
  String get ageNow => 'Age';

  @override
  String get ageGregorian => 'Gregorian age';

  @override
  String get ageHijri => 'Hijri age';

  @override
  String ageBorn(String weekday) {
    return 'Born on $weekday';
  }

  @override
  String get ageTotal => 'In total';

  @override
  String get ageNext => 'Next birthday';

  @override
  String get ageNextGregorian => 'Gregorian';

  @override
  String get ageNextHijri => 'Hijri';

  @override
  String get ageToday => 'Today is the birthday!';

  @override
  String ageIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count days',
      one: 'Tomorrow',
    );
    return '$_temp0';
  }

  @override
  String get ageLocal => 'Worked out on your device. The date isn’t saved.';

  @override
  String get hijriMonth1 => 'Muharram';

  @override
  String get hijriMonth2 => 'Safar';

  @override
  String get hijriMonth3 => 'Rabi I';

  @override
  String get hijriMonth4 => 'Rabi II';

  @override
  String get hijriMonth5 => 'Jumada I';

  @override
  String get hijriMonth6 => 'Jumada II';

  @override
  String get hijriMonth7 => 'Rajab';

  @override
  String get hijriMonth8 => 'Shaban';

  @override
  String get hijriMonth9 => 'Ramadan';

  @override
  String get hijriMonth10 => 'Shawwal';

  @override
  String get hijriMonth11 => 'Dhu al-Qadah';

  @override
  String get hijriMonth12 => 'Dhu al-Hijjah';

  @override
  String get categoryText => 'Text';

  @override
  String get imageText => 'Image to text';

  @override
  String get imageTextHint => 'Copy the words out of a photo';

  @override
  String get imageTextWords =>
      'ocr text recognition scan scanner read extract words document receipt';

  @override
  String get imageTextHelp =>
      'Choose or take a photo with printed Arabic or English text. Toolix reads it on your device.';

  @override
  String get takePhoto => 'Take a photo';

  @override
  String get imageTextRead => 'Read the text';

  @override
  String get imageTextReading => 'Reading the text…';

  @override
  String get imageTextFound => 'Text found';

  @override
  String get imageTextLabel => 'Text';

  @override
  String get imageTextCheck =>
      'Check the text against the photo. Names, numbers and small print can be misread.';

  @override
  String get imageTextCopy => 'Copy text';

  @override
  String get imageTextCopied => 'Text copied';

  @override
  String get imageTextShare => 'Share text';

  @override
  String get imageTextSave => 'Save as a text file';

  @override
  String get imageTextRecent => 'Saved text files';

  @override
  String get ocrNoText =>
      'No readable text found. Try a sharper, closer photo of printed text.';

  @override
  String get noCamera =>
      'Can’t use the camera. Allow camera access in system settings, or choose a photo instead.';

  @override
  String get speech => 'Text to speech';

  @override
  String get speechHint => 'Listen to a text or save it as audio';

  @override
  String get speechWords =>
      'tts text to speech read aloud voice speak narrate listen audio mp3';

  @override
  String get speechText => 'Text to read';

  @override
  String speechCount(int count, int limit) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return '$countString of $limitString characters';
  }

  @override
  String speechTooLong(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'This text is too long. Shorten it to $limitString characters.';
  }

  @override
  String get speechLanguage => 'Voice language';

  @override
  String get speechAutomatic => 'Automatic';

  @override
  String speechAutomaticInfo(String language) {
    return 'Follows the text: $language';
  }

  @override
  String get speechVoice => 'Voice';

  @override
  String speechVoiceNumber(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Voice $numberString';
  }

  @override
  String get speechMismatch =>
      'This voice may skip the Arabic words. Choose Automatic or an Arabic voice.';

  @override
  String get speechMissing =>
      'No voice for this language is installed on your device.';

  @override
  String get speechMissingAndroid =>
      'Open the system’s speech settings, install its voice data, then come back.';

  @override
  String get speechMissingIos =>
      'Add one in Settings → Accessibility, under the spoken content voices, then come back.';

  @override
  String get speechSettings => 'Open speech settings';

  @override
  String get speechNoSettings =>
      'Can’t open speech settings. Find text-to-speech in system settings.';

  @override
  String get speechSpeed => 'Speed';

  @override
  String speechSpeedValue(String speed) {
    return '$speed×';
  }

  @override
  String get speechPitch => 'Pitch';

  @override
  String get speechPitchLow => 'Lower';

  @override
  String get speechPitchNormal => 'Normal';

  @override
  String get speechPitchHigh => 'Higher';

  @override
  String get speechCreate => 'Listen';

  @override
  String get speechCreating => 'Creating the speech…';

  @override
  String get speechReady => 'Speech ready';

  @override
  String get speechPlay => 'Play';

  @override
  String get speechPause => 'Pause';

  @override
  String get speechPosition => 'Position';

  @override
  String get speechSave => 'Save audio';

  @override
  String get speechSaving => 'Saving the audio…';

  @override
  String get speechVoicesFailed =>
      'Can’t read the voices on this device. Try again.';

  @override
  String get speechUnreadable =>
      'This voice can’t read this text. Choose a voice in the text’s language.';

  @override
  String get speechFailed =>
      'Couldn’t create the speech. Try again or choose another voice.';

  @override
  String get speechFailedAndroid =>
      'This voice couldn’t read the text. Its data may be incomplete: download it again in the speech settings, or choose another voice.';

  @override
  String get speechPrivacy =>
      'The voices come from your device and work offline. Your text isn’t uploaded.';

  @override
  String get transcript => 'Speech to text';

  @override
  String get transcriptHint => 'Turn a recording into written words';

  @override
  String get transcriptWords =>
      'stt speech to text transcribe transcription dictation dictate voice note recording microphone audio to text';

  @override
  String get transcriptLanguage => 'Spoken language';

  @override
  String get transcriptArabic => 'Arabic';

  @override
  String get transcriptEnglish => 'English';

  @override
  String get transcriptHelp =>
      'Record yourself or choose an audio file. Toolix writes down the words on your device. The sound isn’t uploaded.';

  @override
  String get transcriptRecord => 'Record';

  @override
  String get transcriptChoose => 'Choose an audio file';

  @override
  String get transcriptRecording => 'Recording…';

  @override
  String get transcriptRecordingHint =>
      'Speak clearly, close to the microphone. Leaving the app ends the recording.';

  @override
  String get transcriptFinish => 'Stop and write it down';

  @override
  String get transcriptYourRecording => 'Your recording';

  @override
  String get transcriptListening => 'Writing down the words…';

  @override
  String get transcriptStart => 'Write it down';

  @override
  String get transcriptAnother => 'Another recording or file';

  @override
  String transcriptRetry(String language) {
    return 'Wrong language? Try $language';
  }

  @override
  String get transcriptCheck =>
      'Check the text against the sound. Names, numbers and dialects are often misheard.';

  @override
  String get transcriptCancelled => 'Cancelled. No text was saved.';

  @override
  String get transcriptNoSpeech =>
      'No clear speech was found. Check the spoken language or try a clearer recording.';

  @override
  String transcriptTooLong(int minutes) {
    return 'This sound is too long. Choose one of up to $minutes minutes, or trim it first.';
  }

  @override
  String get transcriptTooShort => 'The recording was too short. Try again.';

  @override
  String get transcriptDenied =>
      'Toolix needs the microphone to record. You can still choose an audio file.';

  @override
  String get transcriptBlocked =>
      'The microphone is turned off for Toolix. Allow it in Settings, or choose an audio file.';

  @override
  String get transcriptRecordFailed =>
      'Couldn’t record. Another app may be using the microphone.';

  @override
  String get transcriptFailed =>
      'Couldn’t write down this sound. Try again or choose another file.';

  @override
  String get navFiles => 'My files';

  @override
  String filesSummary(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files · $size',
      one: '1 file · $size',
    );
    return '$_temp0';
  }

  @override
  String get filesEmpty =>
      'Nothing saved yet. Copies you save with a tool and files you download appear here.';

  @override
  String get filesBrowse => 'Browse tools';

  @override
  String get filesAll => 'All';

  @override
  String get filesOther => 'Other';

  @override
  String get filesSort => 'Sort';

  @override
  String get filesNewest => 'Newest first';

  @override
  String get filesLargest => 'Largest first';

  @override
  String get filesSelect => 'Select files';

  @override
  String get filesSelectAll => 'Select all';

  @override
  String get filesSelectStop => 'Stop selecting';

  @override
  String filesSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
    );
    return '$_temp0';
  }

  @override
  String get filesOpen => 'Open';

  @override
  String get filesShare => 'Share';

  @override
  String get filesDelete => 'Delete';

  @override
  String filesDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count files?',
      one: 'Delete this file?',
    );
    return '$_temp0';
  }

  @override
  String get filesDeleteInfo =>
      'This can’t be undone. Originals and copies you shared or saved elsewhere stay.';

  @override
  String filesDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files deleted.',
      one: 'File deleted.',
    );
    return '$_temp0';
  }

  @override
  String filesDeleteFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files couldn’t be deleted. Try again.',
      one: 'A file couldn’t be deleted. Try again.',
    );
    return '$_temp0';
  }

  @override
  String get filesNoApp =>
      'Nothing on this device can open this file. Try sharing it.';

  @override
  String get filesOpenFailed => 'Couldn’t open this file.';

  @override
  String get filesLoadFailed => 'Couldn’t load your files.';

  @override
  String get wordCounter => 'Word counter';

  @override
  String get wordCounterHint => 'Count words, characters and lines';

  @override
  String get wordCounterWords =>
      'word count words characters letters lines counter length essay';

  @override
  String get countText => 'Your text';

  @override
  String get countWords => 'Words';

  @override
  String get countCharacters => 'Characters';

  @override
  String get countLines => 'Lines';

  @override
  String countVisible(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString without spaces';
  }

  @override
  String countFilled(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString with text';
  }

  @override
  String get countRules =>
      'A letter with its vowel marks is one character, and so is an emoji. Lines end where you press Enter, not where the screen wraps them.';

  @override
  String get countLocal =>
      'Counted on your device. The text isn’t saved or sent.';

  @override
  String get linesTool => 'Remove duplicate lines';

  @override
  String get toolLines => 'Duplicate lines';

  @override
  String get linesHint => 'Keep each line of a list once';

  @override
  String get linesWords =>
      'remove duplicate duplicates repeated lines list unique dedupe deduplicate';

  @override
  String get linesCase => 'Treat A and a as the same';

  @override
  String get linesEdges => 'Ignore spaces at the start and end';

  @override
  String get linesBlank => 'Remove blank lines';

  @override
  String get linesResult => 'Without duplicates';

  @override
  String get linesNone => 'No duplicate lines';

  @override
  String linesRepeated(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Duplicates removed: $countString';
  }

  @override
  String linesBlankRemoved(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Blank lines removed: $countString';
  }

  @override
  String linesKept(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Lines left: $countString';
  }

  @override
  String get linesRules =>
      'The first of the same lines stays as written, and the order doesn’t change. Blank lines stay unless you remove them.';

  @override
  String get linesLocal => 'Done on your device. The text isn’t saved or sent.';

  @override
  String get sortTool => 'Text sorter';

  @override
  String get sortHint => 'Put the lines of a list in order';

  @override
  String get sortWords =>
      'sort sorter order lines list alphabetical alphabetize a-z numbers length';

  @override
  String get sortLetters => 'By letters';

  @override
  String get sortNumbers => 'By numbers';

  @override
  String get sortLength => 'By length';

  @override
  String get sortLettersReverse => 'From Z to A';

  @override
  String get sortNumbersReverse => 'Largest first';

  @override
  String get sortLengthReverse => 'Longest first';

  @override
  String get sortResult => 'Sorted text';

  @override
  String sortCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Lines: $countString';
  }

  @override
  String get sortRules =>
      'By letters, numbers come first, then Latin and Arabic letters, and 2 comes before 10. By numbers uses the first number in each line, and lines without one come last. Blank lines are left out.';

  @override
  String get sortLocal =>
      'Sorted on your device. The text isn’t saved or sent.';

  @override
  String get base64Tool => 'Base64';

  @override
  String get base64Hint => 'Encode text to Base64 or decode it';

  @override
  String get base64Words =>
      'base64 b64 encode encoder encoding decode decoder decoding data url';

  @override
  String get base64Encode => 'Encode';

  @override
  String get base64Decode => 'Decode';

  @override
  String get base64Code => 'Base64';

  @override
  String get base64Decoded => 'Decoded text';

  @override
  String get base64Url => 'For links and file names';

  @override
  String get base64Character => 'This has signs that Base64 doesn’t use.';

  @override
  String get base64Damaged => 'This code is incomplete or was changed.';

  @override
  String get base64NotText =>
      'This is Base64 of a file or of text in another encoding. It can’t be shown as text.';

  @override
  String get base64Long => 'Only the start is shown. Copying takes all of it.';

  @override
  String get base64Copy => 'Copy result';

  @override
  String get base64Copied => 'Result copied.';

  @override
  String get base64ThenDecode => 'Decode this result';

  @override
  String get base64ThenEncode => 'Encode this result';

  @override
  String get base64Open =>
      'Base64 is not encryption. Anyone can decode it, so don’t use it to hide passwords.';

  @override
  String get base64Local =>
      'Converted on your device. Nothing is saved or sent.';

  @override
  String get urlTool => 'URL encoder';

  @override
  String get urlHint => 'Encode text for links or decode it';

  @override
  String get urlWords =>
      'url uri link percent encode encoder encoding decode decoder decoding %20';

  @override
  String get urlCode => 'Encoded text';

  @override
  String get urlWhole => 'Whole link';

  @override
  String get urlPlus => 'Read + as a space';

  @override
  String get urlPercent =>
      'A % must be followed by two digits or letters from A to F.';

  @override
  String get urlNotText =>
      'The escaped part isn’t text in UTF-8, or it was cut off.';

  @override
  String get urlRules =>
      'Encode a single value as it is. Turn on “Whole link” to keep signs such as / ? & that build the link.';

  @override
  String get jsonTool => 'JSON viewer & formatter';

  @override
  String get jsonHint => 'Open, read, format and check JSON files';

  @override
  String get jsonWords =>
      'json viewer file open reader read format formatter pretty print beautify minify validate validator lint';

  @override
  String get jsonTwo => '2 spaces';

  @override
  String get jsonFour => '4 spaces';

  @override
  String get jsonMinify => 'Minify';

  @override
  String get jsonValid => 'Valid JSON';

  @override
  String get jsonShow => 'Show the error';

  @override
  String get jsonRules =>
      'Only spaces and line breaks change. Names, their order, numbers and texts stay as written.';

  @override
  String get jsonEarly =>
      'It ends too early. A value or a closing bracket is missing.';

  @override
  String get jsonTrailingComma => 'Remove this comma. Nothing follows it.';

  @override
  String get jsonMissingComma => 'A comma is missing before this.';

  @override
  String get jsonMissingColon => 'A colon is missing after the name.';

  @override
  String get jsonQuotes =>
      'Names and texts need straight double quotes (\"). Only true, false and null go without.';

  @override
  String get jsonOpenText =>
      'This text isn’t closed, or holds a line break or tab. Write those as \\n and \\t.';

  @override
  String get jsonEscape =>
      'This backslash is wrong here. Write \\\\ for a backslash.';

  @override
  String get jsonNumber =>
      'This isn’t a JSON number. It can’t start with + or an extra 0, or end with a point.';

  @override
  String get jsonComment => 'JSON has no comments.';

  @override
  String get jsonBracket => 'This bracket doesn’t match the open one.';

  @override
  String get jsonExtra => 'There is more after the end. JSON holds one value.';

  @override
  String get jsonSign => 'This sign doesn’t belong here.';

  @override
  String jsonDeep(int depth) {
    return 'Nested too deeply. Toolix reads up to $depth levels.';
  }

  @override
  String jsonSizes(String before, String after) {
    return '$before before, $after now';
  }

  @override
  String jsonProblem(int line, int column, String problem) {
    return 'Line $line, column $column: $problem';
  }

  @override
  String get categoryDevice => 'Device';

  @override
  String get deviceInfo => 'Device information';

  @override
  String get toolDevice => 'Device info';

  @override
  String get deviceHint => 'Model, manufacturer and system';

  @override
  String get deviceWords =>
      'device information info phone tablet model manufacturer brand os system version android ios build api';

  @override
  String get deviceModel => 'Model';

  @override
  String get deviceCode => 'Model code';

  @override
  String get deviceMaker => 'Manufacturer';

  @override
  String get deviceSystem => 'System';

  @override
  String get deviceApi => 'API level';

  @override
  String get devicePatch => 'Security update';

  @override
  String get deviceBuild => 'Build number';

  @override
  String get deviceCopy => 'Copy details';

  @override
  String get deviceCopied => 'Details copied.';

  @override
  String get deviceReadFailed => 'Couldn’t read these details.';

  @override
  String get deviceLocal => 'Read on your device. Nothing is saved or sent.';

  @override
  String get batteryInfo => 'Battery information';

  @override
  String get toolBattery => 'Battery';

  @override
  String get batteryHint => 'Level and charging state';

  @override
  String get batteryWords =>
      'battery level percentage charge charging charger power health temperature saver';

  @override
  String get batteryLevel => 'Battery level';

  @override
  String get batteryUnknown => 'Unknown';

  @override
  String get batteryCharging => 'Charging';

  @override
  String get batteryFull => 'Fully charged';

  @override
  String get batteryUnplugged => 'Not connected to power';

  @override
  String get batteryIdle => 'Connected, not charging';

  @override
  String get batterySource => 'Power source';

  @override
  String get batteryAc => 'Charger';

  @override
  String get batteryWireless => 'Wireless';

  @override
  String get batteryDock => 'Dock';

  @override
  String get batteryUntilFull => 'Until full';

  @override
  String get batterySaver => 'Power saving';

  @override
  String get batteryOn => 'On';

  @override
  String get batteryOff => 'Off';

  @override
  String get batteryHealth => 'Condition';

  @override
  String get batteryGood => 'Good';

  @override
  String get batteryHot => 'Too hot';

  @override
  String get batteryCold => 'Too cold';

  @override
  String get batteryDead => 'Worn out';

  @override
  String get batteryVoltage => 'Voltage too high';

  @override
  String get batteryFailure => 'Unknown fault';

  @override
  String get batteryTemperature => 'Temperature';

  @override
  String get batteryRounded =>
      'iOS gives apps only an approximate level, so it can differ a little from the status bar.';

  @override
  String get batteryMissing => 'This device doesn’t report a battery level.';

  @override
  String get storageInfo => 'Storage information';

  @override
  String get toolStorage => 'Storage';

  @override
  String get storageHint => 'Total, used and available space';

  @override
  String get storageWords =>
      'storage space disk memory free used available total gb capacity';

  @override
  String get storageTotal => 'Total';

  @override
  String get storageUsed => 'Used';

  @override
  String get storageAvailable => 'Available';

  @override
  String get storageRules =>
      'The device’s own storage, without memory cards. The system counts as used. Settings may show slightly different numbers.';

  @override
  String get screenInfo => 'Screen information';

  @override
  String get toolScreen => 'Screen';

  @override
  String get screenHint => 'Resolution and pixel ratio';

  @override
  String get screenWords =>
      'screen display resolution pixel ratio density dpi ppi refresh rate hz size';

  @override
  String get screenPixels => 'Resolution in pixels';

  @override
  String get screenResolution => 'Resolution';

  @override
  String get screenDrawn => 'Drawn at';

  @override
  String get screenRatio => 'Pixel ratio';

  @override
  String get screenLogical => 'Size for apps';

  @override
  String get screenRefresh => 'Highest refresh rate';

  @override
  String get screenDensity => 'Density';

  @override
  String get screenRules =>
      'Width × height, held upright. The pixel ratio says how many pixels make one unit in apps, and follows the display size in Settings on Android.';

  @override
  String gigabytes(double size) {
    final intl.NumberFormat sizeNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String sizeString = sizeNumberFormat.format(size);

    return '$sizeString GB';
  }

  @override
  String batteryCelsius(double degrees) {
    final intl.NumberFormat degreesNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String degreesString = degreesNumberFormat.format(degrees);

    return '$degreesString °C';
  }

  @override
  String batteryMinutes(int minutes) {
    return 'About $minutes min';
  }

  @override
  String storageFree(String size) {
    return '$size available';
  }

  @override
  String storageShare(String share) {
    return '$share used';
  }

  @override
  String screenHertz(int rate) {
    return '$rate Hz';
  }

  @override
  String screenDpi(int dpi) {
    return '$dpi dpi';
  }

  @override
  String batteryHours(int hours, int minutes) {
    return 'About $hours h $minutes min';
  }

  @override
  String get sensorInfo => 'Sensor information';

  @override
  String get toolSensors => 'Sensors';

  @override
  String get sensorHint => 'Accelerometer and gyroscope, live';

  @override
  String get sensorWords =>
      'sensors sensor accelerometer gyroscope gyro acceleration rotation motion gravity tilt axes xyz';

  @override
  String get sensorAccelerometer => 'Accelerometer';

  @override
  String get sensorGyroscope => 'Gyroscope';

  @override
  String get sensorNoAccelerometer => 'This device has no accelerometer.';

  @override
  String get sensorNoGyroscope => 'This device has no gyroscope.';

  @override
  String get sensorSilent =>
      'The sensor sends no readings. Check that sensors aren’t turned off in the system.';

  @override
  String get sensorName => 'Sensor name';

  @override
  String get sensorMaker => 'Sensor maker';

  @override
  String get sensorRange => 'Range';

  @override
  String get sensorRules =>
      'With the phone upright, X points to the right, Y to the top and Z out of the screen. The large figure combines all three. The accelerometer also feels gravity, so it shows about 9.8 m/s² at rest. The gyroscope shows how fast the phone turns around each axis.';

  @override
  String get compass => 'Compass';

  @override
  String get compassHint => 'Direction from magnetic north';

  @override
  String get compassWords =>
      'compass direction heading north south east west magnetic bearing';

  @override
  String get compassMissing => 'This device has no compass.';

  @override
  String get compassN => 'N';

  @override
  String get compassE => 'E';

  @override
  String get compassS => 'S';

  @override
  String get compassW => 'W';

  @override
  String get compassNorth => 'North';

  @override
  String get compassNorthEast => 'Northeast';

  @override
  String get compassEast => 'East';

  @override
  String get compassSouthEast => 'Southeast';

  @override
  String get compassSouth => 'South';

  @override
  String get compassSouthWest => 'Southwest';

  @override
  String get compassWest => 'West';

  @override
  String get compassNorthWest => 'Northwest';

  @override
  String get compassAccuracy => 'Accuracy';

  @override
  String get compassLow => 'Low';

  @override
  String get compassMedium => 'Medium';

  @override
  String get compassHigh => 'High';

  @override
  String get compassUnknown => 'Unknown';

  @override
  String get compassField => 'Magnetic field';

  @override
  String get compassCalibrate =>
      'The compass isn’t accurate yet. Move the phone in a figure eight a few times.';

  @override
  String get compassDisturbed =>
      'Something magnetic is close. Move away from metal, magnets and magnetic cases.';

  @override
  String get compassRules =>
      'Shows magnetic north, which differs from the north on maps by a few degrees or more depending on the place. Hold the phone flat: the direction is where the top of the screen points.';

  @override
  String sensorAcceleration(String value) {
    return '$value m/s²';
  }

  @override
  String sensorRotation(String value) {
    return '$value°/s';
  }

  @override
  String compassDegrees(String value) {
    return '$value°';
  }

  @override
  String compassTesla(String value) {
    return '$value µT';
  }

  @override
  String batchPacked(int saved, int total) {
    final intl.NumberFormat savedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String savedString = savedNumberFormat.format(saved);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'ZIP saved with $savedString of $totalString images';
  }

  @override
  String get workflowTool => 'Smart workflow';

  @override
  String get workflowHint => 'Run several image steps with one tap';

  @override
  String get workflowWords =>
      'workflow automation automate steps chain recipe website zip';

  @override
  String get workflowEmpty =>
      'Put image steps together once, then run them on up to 20 images with one tap.';

  @override
  String get workflowExample => 'Start from the website example';

  @override
  String get workflowExampleName => 'Prepare images for website';

  @override
  String get workflowNew => 'New workflow';

  @override
  String get workflowEdit => 'Edit workflow';

  @override
  String get workflowImport => 'Open a shared workflow';

  @override
  String workflowMenu(String name) {
    return 'Options for $name';
  }

  @override
  String get workflowShare => 'Share as JSON';

  @override
  String get workflowDelete => 'Delete';

  @override
  String workflowDeleteTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get workflowDeleteInfo =>
      'Images you already saved with it stay in My files.';

  @override
  String get workflowLoadFailed => 'Your workflows couldn’t be opened.';

  @override
  String get workflowInvalid =>
      'This file isn’t a Toolix workflow, or some of its values aren’t supported.';

  @override
  String get workflowNewer =>
      'This workflow was made with a newer version of Toolix. Update the app to use it.';

  @override
  String workflowFull(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'You can keep up to $countString workflows. Delete one to make room.';
  }

  @override
  String get workflowReadFailed =>
      'The file couldn’t be read. Try choosing it again.';

  @override
  String get workflowSaveFailed => 'The change couldn’t be saved. Try again.';

  @override
  String get workflowName => 'Workflow name';

  @override
  String get workflowSteps => 'Steps';

  @override
  String get workflowOnce =>
      'All steps share one encoding, so an image loses quality only once. That’s why their order is fixed.';

  @override
  String get workflowSave => 'Save workflow';

  @override
  String get workflowNeedsName => 'Enter a name.';

  @override
  String get workflowNeedsStep => 'Turn on at least one step.';

  @override
  String workflowRange(int least, int most) {
    final intl.NumberFormat leastNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String leastString = leastNumberFormat.format(least);
    final intl.NumberFormat mostNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String mostString = mostNumberFormat.format(most);

    return 'Enter a number from $leastString to $mostString.';
  }

  @override
  String get stepResize => 'Resize';

  @override
  String get stepMetadata => 'Remove metadata';

  @override
  String get stepConvert => 'Convert';

  @override
  String get stepCompress => 'Limit the file size';

  @override
  String get stepZip => 'Export as ZIP';

  @override
  String get stepResizeField => 'Longest side in pixels';

  @override
  String get stepResizeInfo =>
      'Keeps the proportions. Smaller images aren’t enlarged.';

  @override
  String get stepMetadataInfo =>
      'Removes location, camera and dates. An image that is resized, converted or compressed loses them in any case.';

  @override
  String get stepCompressField => 'Largest size in KB';

  @override
  String get stepCompressInfo =>
      'Lowers the quality first and then, if needed, the dimensions. PNG and GIF can only lose dimensions.';

  @override
  String get stepZipInfo =>
      'Saves one ZIP instead of separate images. They are named image-01, image-02 and so on.';

  @override
  String stepKilobytes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString KB';
  }

  @override
  String stepResizeTo(String size) {
    return 'Resize to $size';
  }

  @override
  String stepConvertTo(String format) {
    return 'Convert to $format';
  }

  @override
  String stepCompressTo(String size) {
    return 'Compress to $size';
  }

  @override
  String get workflowRun => 'Run workflow';

  @override
  String get workflowRunHelp =>
      'Choose up to 20 images. Your originals stay unchanged.';

  @override
  String get workflowNoChange => 'Nothing to change. It will be skipped.';

  @override
  String get workflowKept => 'Goes into the ZIP as it is';

  @override
  String get workflowCleaned => 'Only its metadata is removed';

  @override
  String get workflowShareZip => 'Share ZIP';

  @override
  String get workflowTooSmall =>
      'This image can’t be made that small. Choose a larger limit.';

  @override
  String get jsonChooseFile => 'Open JSON file';

  @override
  String get jsonFileTooLarge =>
      'This file exceeds 1 MB. Choose a smaller JSON file.';

  @override
  String get jsonFileUnreadable => 'Could not read the file as UTF-8.';

  @override
  String get jsonFileUnsupported =>
      'Choose a JSON document rather than a link or other file.';

  @override
  String get jsonFileEmpty => 'This file is empty.';

  @override
  String get jsonOutputTooLarge =>
      'The formatted output is too large. View the original or choose Minify.';

  @override
  String get jsonViewOriginal => 'View full original';

  @override
  String get jsonViewFormatted => 'View full formatted JSON';
}
