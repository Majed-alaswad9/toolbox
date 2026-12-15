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
  String get personalize => 'Make Toolix yours';

  @override
  String get settingsHint => 'Your preferences stay on this device.';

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
  String get home => 'Back to preferences';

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
  String get imageTools => 'Image tools';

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
}
