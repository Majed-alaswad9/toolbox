import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ar'),
  ];

  /// No description provided for @videoDetails.
  ///
  /// In en, this message translates to:
  /// **'Video info'**
  String get videoDetails;

  /// No description provided for @videoDetailsHint.
  ///
  /// In en, this message translates to:
  /// **'Duration, codec, frame rate and resolution'**
  String get videoDetailsHint;

  /// No description provided for @videoDetailsHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a video from your library or Files to see its duration, codec, frame rate and resolution. Nothing is changed or saved.'**
  String get videoDetailsHelp;

  /// No description provided for @detailsPicture.
  ///
  /// In en, this message translates to:
  /// **'Picture'**
  String get detailsPicture;

  /// No description provided for @detailsDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get detailsDuration;

  /// No description provided for @detailsResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get detailsResolution;

  /// No description provided for @detailsFrameRate.
  ///
  /// In en, this message translates to:
  /// **'Frame rate'**
  String get detailsFrameRate;

  /// No description provided for @detailsFps.
  ///
  /// In en, this message translates to:
  /// **'{rate} fps'**
  String detailsFps(double rate);

  /// No description provided for @detailsCodec.
  ///
  /// In en, this message translates to:
  /// **'Codec'**
  String get detailsCodec;

  /// No description provided for @detailsBitrate.
  ///
  /// In en, this message translates to:
  /// **'Average bitrate'**
  String get detailsBitrate;

  /// No description provided for @detailsMbps.
  ///
  /// In en, this message translates to:
  /// **'{rate} Mbps'**
  String detailsMbps(double rate);

  /// No description provided for @detailsKbps.
  ///
  /// In en, this message translates to:
  /// **'{rate} kbps'**
  String detailsKbps(int rate);

  /// No description provided for @detailsFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get detailsFormat;

  /// No description provided for @detailsSound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get detailsSound;

  /// No description provided for @detailsNoSound.
  ///
  /// In en, this message translates to:
  /// **'This video has no sound.'**
  String get detailsNoSound;

  /// No description provided for @detailsSampleRate.
  ///
  /// In en, this message translates to:
  /// **'Sample rate'**
  String get detailsSampleRate;

  /// No description provided for @detailsKhz.
  ///
  /// In en, this message translates to:
  /// **'{rate} kHz'**
  String detailsKhz(double rate);

  /// No description provided for @detailsChannels.
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get detailsChannels;

  /// No description provided for @detailsChannelCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Mono} =2{Stereo} other{{count} channels}}'**
  String detailsChannelCount(int count);

  /// No description provided for @detailsNotReported.
  ///
  /// In en, this message translates to:
  /// **'Not reported'**
  String get detailsNotReported;

  /// No description provided for @detailsLocal.
  ///
  /// In en, this message translates to:
  /// **'Read on this device. Nothing was changed or saved. You can select and copy any value.'**
  String get detailsLocal;

  /// No description provided for @detailsAnother.
  ///
  /// In en, this message translates to:
  /// **'Choose another video'**
  String get detailsAnother;

  /// No description provided for @videoMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge videos'**
  String get videoMerge;

  /// No description provided for @videoMergeHint.
  ///
  /// In en, this message translates to:
  /// **'Join videos in the order you choose'**
  String get videoMergeHint;

  /// No description provided for @videoMergeHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose two or more videos from your library or Files to join them into one. Your originals stay unchanged.'**
  String get videoMergeHelp;

  /// No description provided for @mergeAdd.
  ///
  /// In en, this message translates to:
  /// **'Add videos'**
  String get mergeAdd;

  /// No description provided for @mergeOrder.
  ///
  /// In en, this message translates to:
  /// **'Videos play from top to bottom. Hold a video or drag its handle to move it.'**
  String get mergeOrder;

  /// No description provided for @mergeSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 video · {length}} other{{count} videos · {length}}}'**
  String mergeSummary(int count, String length);

  /// No description provided for @mergeFrame.
  ///
  /// In en, this message translates to:
  /// **'The merged video is {size}, like the first video. Others are fitted inside it on black.'**
  String mergeFrame(String size);

  /// No description provided for @mergeSilent.
  ///
  /// In en, this message translates to:
  /// **'Videos without sound play silently.'**
  String get mergeSilent;

  /// No description provided for @mergeNeedMore.
  ///
  /// In en, this message translates to:
  /// **'Add at least one more video to merge.'**
  String get mergeNeedMore;

  /// No description provided for @mergeLimited.
  ///
  /// In en, this message translates to:
  /// **'Only {limit} videos can be merged at once.'**
  String mergeLimited(int limit);

  /// No description provided for @mergeAction.
  ///
  /// In en, this message translates to:
  /// **'Merge videos'**
  String get mergeAction;

  /// No description provided for @merging.
  ///
  /// In en, this message translates to:
  /// **'Merging videos…'**
  String get merging;

  /// No description provided for @mergeFailed.
  ///
  /// In en, this message translates to:
  /// **'These videos couldn’t be merged. Try fewer or other videos.'**
  String get mergeFailed;

  /// No description provided for @removeVideo.
  ///
  /// In en, this message translates to:
  /// **'Remove video'**
  String get removeVideo;

  /// No description provided for @videoPosition.
  ///
  /// In en, this message translates to:
  /// **'Video {index}'**
  String videoPosition(int index);

  /// No description provided for @videoAudio.
  ///
  /// In en, this message translates to:
  /// **'Video to audio'**
  String get videoAudio;

  /// No description provided for @videoAudioHint.
  ///
  /// In en, this message translates to:
  /// **'Save the sound of a video as M4A or WAV'**
  String get videoAudioHint;

  /// No description provided for @videoAudioHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a video from your library or Files to save its sound. Your original stays unchanged.'**
  String get videoAudioHelp;

  /// No description provided for @videoNoAudio.
  ///
  /// In en, this message translates to:
  /// **'This video has no sound to save. Choose another video.'**
  String get videoNoAudio;

  /// No description provided for @audioFormat.
  ///
  /// In en, this message translates to:
  /// **'Audio format'**
  String get audioFormat;

  /// No description provided for @audioCopyInfo.
  ///
  /// In en, this message translates to:
  /// **'M4A keeps the original AAC sound without re-encoding, so quality is unchanged.'**
  String get audioCopyInfo;

  /// No description provided for @audioEncodeInfo.
  ///
  /// In en, this message translates to:
  /// **'M4A encodes the sound as AAC. Quality can drop slightly.'**
  String get audioEncodeInfo;

  /// No description provided for @audioWavInfo.
  ///
  /// In en, this message translates to:
  /// **'WAV is uncompressed 16-bit sound for editing apps. About {size}.'**
  String audioWavInfo(String size);

  /// No description provided for @audioInfo.
  ///
  /// In en, this message translates to:
  /// **'Only the first sound track is saved, without the picture. Keep this screen open until saving finishes.'**
  String get audioInfo;

  /// No description provided for @audioAction.
  ///
  /// In en, this message translates to:
  /// **'Extract audio'**
  String get audioAction;

  /// No description provided for @audioExtracting.
  ///
  /// In en, this message translates to:
  /// **'Extracting audio…'**
  String get audioExtracting;

  /// No description provided for @audioFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save the sound of this video. Try the other format or another video.'**
  String get audioFailed;

  /// No description provided for @videoGif.
  ///
  /// In en, this message translates to:
  /// **'Video to GIF'**
  String get videoGif;

  /// No description provided for @videoGifHint.
  ///
  /// In en, this message translates to:
  /// **'Turn part of a video into an animated GIF'**
  String get videoGifHint;

  /// No description provided for @videoGifHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a video to make a GIF on this device. Your original stays unchanged.'**
  String get videoGifHelp;

  /// No description provided for @gifClip.
  ///
  /// In en, this message translates to:
  /// **'Part of the video'**
  String get gifClip;

  /// No description provided for @gifRange.
  ///
  /// In en, this message translates to:
  /// **'{start} to {end}'**
  String gifRange(String start, String end);

  /// No description provided for @gifStart.
  ///
  /// In en, this message translates to:
  /// **'Start: {time}'**
  String gifStart(String time);

  /// No description provided for @gifLength.
  ///
  /// In en, this message translates to:
  /// **'Length: {seconds} s'**
  String gifLength(String seconds);

  /// No description provided for @gifRate.
  ///
  /// In en, this message translates to:
  /// **'Frame rate'**
  String get gifRate;

  /// No description provided for @gifRateValue.
  ///
  /// In en, this message translates to:
  /// **'{rate} fps'**
  String gifRateValue(int rate);

  /// No description provided for @gifSize.
  ///
  /// In en, this message translates to:
  /// **'Longest side'**
  String get gifSize;

  /// No description provided for @gifFrames.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{About 1 frame} other{About {count} frames}}'**
  String gifFrames(int count);

  /// No description provided for @gifInfo.
  ///
  /// In en, this message translates to:
  /// **'No sound. Each frame has up to 256 colors, so a GIF can be larger than its video. Up to 10 seconds. Keep this screen open until saving finishes.'**
  String get gifInfo;

  /// No description provided for @gifAction.
  ///
  /// In en, this message translates to:
  /// **'Create GIF'**
  String get gifAction;

  /// No description provided for @gifReading.
  ///
  /// In en, this message translates to:
  /// **'Reading video frames…'**
  String get gifReading;

  /// No description provided for @gifMaking.
  ///
  /// In en, this message translates to:
  /// **'Creating GIF…'**
  String get gifMaking;

  /// No description provided for @gifFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t create a GIF from this video. Try a shorter part, a smaller size or another video.'**
  String get gifFailed;

  /// No description provided for @videoConvert.
  ///
  /// In en, this message translates to:
  /// **'Convert video'**
  String get videoConvert;

  /// No description provided for @videoConvertHint.
  ///
  /// In en, this message translates to:
  /// **'Save a video in another format'**
  String get videoConvertHint;

  /// No description provided for @videoConvertHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a video from your library or Files to see available formats. Your original stays unchanged.'**
  String get videoConvertHelp;

  /// No description provided for @videoConvertInfo.
  ///
  /// In en, this message translates to:
  /// **'The copy keeps the video dimensions. Quality and file size may change. Extra tracks and subtitles may be lost.'**
  String get videoConvertInfo;

  /// No description provided for @videoConverting.
  ///
  /// In en, this message translates to:
  /// **'Converting video…'**
  String get videoConverting;

  /// No description provided for @videoConvertError.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save this video in the selected format. Try another format or video.'**
  String get videoConvertError;

  /// No description provided for @videoNoFormats.
  ///
  /// In en, this message translates to:
  /// **'This device has no other output format for this video. Choose another video.'**
  String get videoNoFormats;

  /// No description provided for @videoResize.
  ///
  /// In en, this message translates to:
  /// **'Resize video'**
  String get videoResize;

  /// No description provided for @videoResizeHint.
  ///
  /// In en, this message translates to:
  /// **'Change video resolution from 360p to 1080p'**
  String get videoResizeHint;

  /// No description provided for @videoResizeHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a video to resize on this device. Your original stays unchanged.'**
  String get videoResizeHelp;

  /// No description provided for @videoResolution.
  ///
  /// In en, this message translates to:
  /// **'Video resolution'**
  String get videoResolution;

  /// No description provided for @videoResizeInfo.
  ///
  /// In en, this message translates to:
  /// **'The MP4 copy keeps the proportions and orientation. File size may change.'**
  String get videoResizeInfo;

  /// No description provided for @videoUpscale.
  ///
  /// In en, this message translates to:
  /// **'This resolution exceeds the original. It may increase file size without adding detail.'**
  String get videoUpscale;

  /// No description provided for @videoReaderMissing.
  ///
  /// In en, this message translates to:
  /// **'The video reader is missing from this build. Update and reopen the app.'**
  String get videoReaderMissing;

  /// No description provided for @videoResizeFailed.
  ///
  /// In en, this message translates to:
  /// **'This device couldn’t export the requested dimensions. Try a different size or video.'**
  String get videoResizeFailed;

  /// No description provided for @videoResizing.
  ///
  /// In en, this message translates to:
  /// **'Resizing video…'**
  String get videoResizing;

  /// No description provided for @categoryVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get categoryVideo;

  /// No description provided for @videoCompression.
  ///
  /// In en, this message translates to:
  /// **'Compress video'**
  String get videoCompression;

  /// No description provided for @videoHint.
  ///
  /// In en, this message translates to:
  /// **'Make a smaller MP4 copy'**
  String get videoHint;

  /// No description provided for @videoPick.
  ///
  /// In en, this message translates to:
  /// **'Choose video'**
  String get videoPick;

  /// No description provided for @videoHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a video to compress on this device. Your original stays unchanged.'**
  String get videoHelp;

  /// No description provided for @videoQuality.
  ///
  /// In en, this message translates to:
  /// **'Video quality'**
  String get videoQuality;

  /// No description provided for @videoBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get videoBalanced;

  /// No description provided for @videoInfo.
  ///
  /// In en, this message translates to:
  /// **'A smaller file can lose detail and resolution. Keep this screen open until saving finishes.'**
  String get videoInfo;

  /// No description provided for @videoEncoding.
  ///
  /// In en, this message translates to:
  /// **'Compressing video…'**
  String get videoEncoding;

  /// No description provided for @videoFailed.
  ///
  /// In en, this message translates to:
  /// **'This device couldn’t compress the video. Try another video or quality setting.'**
  String get videoFailed;

  /// No description provided for @videoNotSmaller.
  ///
  /// In en, this message translates to:
  /// **'No copy saved. Try a lower quality or another video to reduce the size.'**
  String get videoNotSmaller;

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Toolix'**
  String get appName;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get settings;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @arabic.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get arabic;

  /// No description provided for @development.
  ///
  /// In en, this message translates to:
  /// **'Development'**
  String get development;

  /// No description provided for @showcase.
  ///
  /// In en, this message translates to:
  /// **'Component gallery'**
  String get showcase;

  /// No description provided for @showcaseHint.
  ///
  /// In en, this message translates to:
  /// **'Explore the design system'**
  String get showcaseHint;

  /// No description provided for @readFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load your preferences. Using system defaults.'**
  String get readFailed;

  /// No description provided for @saveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save preferences on this device.'**
  String get saveFailed;

  /// No description provided for @missing.
  ///
  /// In en, this message translates to:
  /// **'Page unavailable'**
  String get missing;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Back to home'**
  String get home;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search sections'**
  String get search;

  /// No description provided for @noMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching sections'**
  String get noMatches;

  /// No description provided for @colors.
  ///
  /// In en, this message translates to:
  /// **'Color and type'**
  String get colors;

  /// No description provided for @primary.
  ///
  /// In en, this message translates to:
  /// **'Primary'**
  String get primary;

  /// No description provided for @accent.
  ///
  /// In en, this message translates to:
  /// **'Accent'**
  String get accent;

  /// No description provided for @success.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get success;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @titleSample.
  ///
  /// In en, this message translates to:
  /// **'A place for every tool'**
  String get titleSample;

  /// No description provided for @bodySample.
  ///
  /// In en, this message translates to:
  /// **'Preview text, colors and controls in both languages.'**
  String get bodySample;

  /// No description provided for @actions.
  ///
  /// In en, this message translates to:
  /// **'Actions and overlays'**
  String get actions;

  /// No description provided for @dialog.
  ///
  /// In en, this message translates to:
  /// **'Open dialog'**
  String get dialog;

  /// No description provided for @sheet.
  ///
  /// In en, this message translates to:
  /// **'Show sheet'**
  String get sheet;

  /// No description provided for @snackbar.
  ///
  /// In en, this message translates to:
  /// **'Show message'**
  String get snackbar;

  /// No description provided for @message.
  ///
  /// In en, this message translates to:
  /// **'This is a preview of a short message.'**
  String get message;

  /// No description provided for @favorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get favorite;

  /// No description provided for @inputs.
  ///
  /// In en, this message translates to:
  /// **'Form controls'**
  String get inputs;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get name;

  /// No description provided for @checked.
  ///
  /// In en, this message translates to:
  /// **'Include details'**
  String get checked;

  /// No description provided for @enabled.
  ///
  /// In en, this message translates to:
  /// **'Show preview'**
  String get enabled;

  /// No description provided for @level.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get level;

  /// No description provided for @states.
  ///
  /// In en, this message translates to:
  /// **'Loading, empty and error states'**
  String get states;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @empty.
  ///
  /// In en, this message translates to:
  /// **'No files selected'**
  String get empty;

  /// No description provided for @problem.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get problem;

  /// No description provided for @chooseState.
  ///
  /// In en, this message translates to:
  /// **'Preview state'**
  String get chooseState;

  /// No description provided for @emptyLabel.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get emptyLabel;

  /// No description provided for @busy.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get busy;

  /// No description provided for @files.
  ///
  /// In en, this message translates to:
  /// **'File selection'**
  String get files;

  /// No description provided for @chooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose a file'**
  String get chooseFile;

  /// No description provided for @fileHint.
  ///
  /// In en, this message translates to:
  /// **'Preview the file name and size locally. Nothing is uploaded.'**
  String get fileHint;

  /// No description provided for @fileFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t read this file. Choose another one.'**
  String get fileFailed;

  /// No description provided for @storageFull.
  ///
  /// In en, this message translates to:
  /// **'There isn’t enough space on this device.'**
  String get storageFull;

  /// No description provided for @unsupported.
  ///
  /// In en, this message translates to:
  /// **'This file type isn’t supported.'**
  String get unsupported;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove selection'**
  String get remove;

  /// No description provided for @bytes.
  ///
  /// In en, this message translates to:
  /// **'{count} bytes'**
  String bytes(int count);

  /// No description provided for @processing.
  ///
  /// In en, this message translates to:
  /// **'Progress and results'**
  String get processing;

  /// No description provided for @sampleOnly.
  ///
  /// In en, this message translates to:
  /// **'Component preview only. Move the slider to change the progress.'**
  String get sampleOnly;

  /// No description provided for @progress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get progress;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @result.
  ///
  /// In en, this message translates to:
  /// **'Result preview'**
  String get result;

  /// No description provided for @comparison.
  ///
  /// In en, this message translates to:
  /// **'Before and after'**
  String get comparison;

  /// No description provided for @before.
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get before;

  /// No description provided for @after.
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get after;

  /// No description provided for @reveal.
  ///
  /// In en, this message translates to:
  /// **'Reveal original'**
  String get reveal;

  /// No description provided for @kilobytes.
  ///
  /// In en, this message translates to:
  /// **'{size} KB'**
  String kilobytes(double size);

  /// No description provided for @megabytes.
  ///
  /// In en, this message translates to:
  /// **'{size} MB'**
  String megabytes(double size);

  /// No description provided for @imageCompression.
  ///
  /// In en, this message translates to:
  /// **'Compress image'**
  String get imageCompression;

  /// No description provided for @compressionHint.
  ///
  /// In en, this message translates to:
  /// **'Make a smaller JPEG copy'**
  String get compressionHint;

  /// No description provided for @imageResize.
  ///
  /// In en, this message translates to:
  /// **'Resize image'**
  String get imageResize;

  /// No description provided for @resizeHint.
  ///
  /// In en, this message translates to:
  /// **'Make a copy with smaller dimensions'**
  String get resizeHint;

  /// No description provided for @newSize.
  ///
  /// In en, this message translates to:
  /// **'New size'**
  String get newSize;

  /// No description provided for @widthPx.
  ///
  /// In en, this message translates to:
  /// **'Width (px)'**
  String get widthPx;

  /// No description provided for @heightPx.
  ///
  /// In en, this message translates to:
  /// **'Height (px)'**
  String get heightPx;

  /// No description provided for @sizeRange.
  ///
  /// In en, this message translates to:
  /// **'Enter 1 to {most}'**
  String sizeRange(int most);

  /// No description provided for @dimensions.
  ///
  /// In en, this message translates to:
  /// **'{width} × {height}'**
  String dimensions(int width, int height);

  /// No description provided for @resizeInfo.
  ///
  /// In en, this message translates to:
  /// **'The aspect ratio is kept. PNG stays PNG, and other photos are saved as JPEG. Up to 4,096 px on the longest side. Original metadata is removed.'**
  String get resizeInfo;

  /// No description provided for @resizeAction.
  ///
  /// In en, this message translates to:
  /// **'Resize and save'**
  String get resizeAction;

  /// No description provided for @resizingPhoto.
  ///
  /// In en, this message translates to:
  /// **'Resizing photo…'**
  String get resizingPhoto;

  /// No description provided for @choosePhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose a photo'**
  String get choosePhoto;

  /// No description provided for @selectedPhoto.
  ///
  /// In en, this message translates to:
  /// **'Selected photo'**
  String get selectedPhoto;

  /// No description provided for @changePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get changePhoto;

  /// No description provided for @photoHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a JPEG, PNG or a supported HEIC photo. Your original stays unchanged.'**
  String get photoHelp;

  /// No description provided for @jpegInfo.
  ///
  /// In en, this message translates to:
  /// **'JPEG · Up to 2,560 px on the longest side. Transparent areas become white. Original metadata is removed.'**
  String get jpegInfo;

  /// No description provided for @quality.
  ///
  /// In en, this message translates to:
  /// **'JPEG quality'**
  String get quality;

  /// No description provided for @percentValue.
  ///
  /// In en, this message translates to:
  /// **'{value}%'**
  String percentValue(int value);

  /// No description provided for @smaller.
  ///
  /// In en, this message translates to:
  /// **'Smaller file'**
  String get smaller;

  /// No description provided for @clearer.
  ///
  /// In en, this message translates to:
  /// **'Higher quality'**
  String get clearer;

  /// No description provided for @compressAction.
  ///
  /// In en, this message translates to:
  /// **'Compress and save'**
  String get compressAction;

  /// No description provided for @encodingPhoto.
  ///
  /// In en, this message translates to:
  /// **'Compressing photo…'**
  String get encodingPhoto;

  /// No description provided for @savingPhoto.
  ///
  /// In en, this message translates to:
  /// **'Saving copy…'**
  String get savingPhoto;

  /// No description provided for @finishingPhoto.
  ///
  /// In en, this message translates to:
  /// **'Recording result…'**
  String get finishingPhoto;

  /// No description provided for @cancellingPhoto.
  ///
  /// In en, this message translates to:
  /// **'Finishing the current step before cancelling…'**
  String get cancellingPhoto;

  /// No description provided for @cancelledPhoto.
  ///
  /// In en, this message translates to:
  /// **'Cancelled. No copy was saved.'**
  String get cancelledPhoto;

  /// No description provided for @savedInApp.
  ///
  /// In en, this message translates to:
  /// **'Saved in My files'**
  String get savedInApp;

  /// No description provided for @savedBytes.
  ///
  /// In en, this message translates to:
  /// **'Saved {size}'**
  String savedBytes(String size);

  /// No description provided for @anotherPhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose another photo'**
  String get anotherPhoto;

  /// No description provided for @shareCopy.
  ///
  /// In en, this message translates to:
  /// **'Share copy'**
  String get shareCopy;

  /// No description provided for @recentCopies.
  ///
  /// In en, this message translates to:
  /// **'Recent copies'**
  String get recentCopies;

  /// No description provided for @photoUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Choose a still JPEG, PNG or a supported HEIC photo.'**
  String get photoUnsupported;

  /// No description provided for @photoTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This photo is too large for the available memory. Choose a smaller one.'**
  String get photoTooLarge;

  /// No description provided for @photoBusy.
  ///
  /// In en, this message translates to:
  /// **'Another operation is running. Try again shortly.'**
  String get photoBusy;

  /// No description provided for @photoNotSmaller.
  ///
  /// In en, this message translates to:
  /// **'This setting didn’t reduce the file size. No copy was saved. Try a lower quality or another photo.'**
  String get photoNotSmaller;

  /// No description provided for @photoProcessFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t process this photo. Try a different one.'**
  String get photoProcessFailed;

  /// No description provided for @photoShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open this copy for sharing.'**
  String get photoShareFailed;

  /// No description provided for @photoHistoryFailed.
  ///
  /// In en, this message translates to:
  /// **'Recent copies couldn’t be loaded.'**
  String get photoHistoryFailed;

  /// No description provided for @photoPreview.
  ///
  /// In en, this message translates to:
  /// **'Photo preview'**
  String get photoPreview;

  /// No description provided for @imageConvert.
  ///
  /// In en, this message translates to:
  /// **'Convert image'**
  String get imageConvert;

  /// No description provided for @convertHint.
  ///
  /// In en, this message translates to:
  /// **'JPEG, PNG, HEIC, GIF, WebP, AVIF, SVG, BMP and TIFF'**
  String get convertHint;

  /// No description provided for @convertAction.
  ///
  /// In en, this message translates to:
  /// **'Convert and save'**
  String get convertAction;

  /// No description provided for @convertingPhoto.
  ///
  /// In en, this message translates to:
  /// **'Converting photo…'**
  String get convertingPhoto;

  /// No description provided for @jpegFormat.
  ///
  /// In en, this message translates to:
  /// **'JPEG'**
  String get jpegFormat;

  /// No description provided for @pngFormat.
  ///
  /// In en, this message translates to:
  /// **'PNG'**
  String get pngFormat;

  /// No description provided for @heifFormat.
  ///
  /// In en, this message translates to:
  /// **'HEIF / HEIC'**
  String get heifFormat;

  /// No description provided for @inputFormat.
  ///
  /// In en, this message translates to:
  /// **'Original format · {format}'**
  String inputFormat(String format);

  /// No description provided for @chooseFormat.
  ///
  /// In en, this message translates to:
  /// **'Choose the output format'**
  String get chooseFormat;

  /// No description provided for @keptDimensions.
  ///
  /// In en, this message translates to:
  /// **'Same dimensions · {size} px'**
  String keptDimensions(String size);

  /// No description provided for @limitedDimensions.
  ///
  /// In en, this message translates to:
  /// **'This large photo will be reduced to {size} px.'**
  String limitedDimensions(String size);

  /// No description provided for @convertJpegInfo.
  ///
  /// In en, this message translates to:
  /// **'JPEG quality is {quality}. Transparent areas become white.'**
  String convertJpegInfo(String quality);

  /// No description provided for @convertPngInfo.
  ///
  /// In en, this message translates to:
  /// **'PNG keeps every pixel and transparency. The file may be larger.'**
  String get convertPngInfo;

  /// No description provided for @convertHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a photo from your library, or open an SVG, TIFF or any other image from Files. Your original stays unchanged.'**
  String get convertHelp;

  /// No description provided for @chooseImageFile.
  ///
  /// In en, this message translates to:
  /// **'Choose from Files'**
  String get chooseImageFile;

  /// No description provided for @convertUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This image can’t be read. Choose a JPEG, PNG, HEIC, GIF, WebP, AVIF, SVG, BMP or TIFF file.'**
  String get convertUnsupported;

  /// No description provided for @gifFormat.
  ///
  /// In en, this message translates to:
  /// **'GIF'**
  String get gifFormat;

  /// No description provided for @webpFormat.
  ///
  /// In en, this message translates to:
  /// **'WebP'**
  String get webpFormat;

  /// No description provided for @avifFormat.
  ///
  /// In en, this message translates to:
  /// **'AVIF'**
  String get avifFormat;

  /// No description provided for @svgFormat.
  ///
  /// In en, this message translates to:
  /// **'SVG'**
  String get svgFormat;

  /// No description provided for @bmpFormat.
  ///
  /// In en, this message translates to:
  /// **'BMP'**
  String get bmpFormat;

  /// No description provided for @tiffFormat.
  ///
  /// In en, this message translates to:
  /// **'TIFF'**
  String get tiffFormat;

  /// No description provided for @convertHeicInfo.
  ///
  /// In en, this message translates to:
  /// **'HEIC quality is {quality}. Files are small, but some devices and websites can’t open them. Transparent areas become white.'**
  String convertHeicInfo(String quality);

  /// No description provided for @convertGifInfo.
  ///
  /// In en, this message translates to:
  /// **'GIF is limited to 256 colors, so photos can look grainy. Soft transparent edges become hard.'**
  String get convertGifInfo;

  /// No description provided for @convertWebpInfo.
  ///
  /// In en, this message translates to:
  /// **'WebP gives small files at high quality and keeps transparency.'**
  String get convertWebpInfo;

  /// No description provided for @convertAvifInfo.
  ///
  /// In en, this message translates to:
  /// **'AVIF gives very small files and keeps transparency. Older devices can’t open it.'**
  String get convertAvifInfo;

  /// No description provided for @convertSvgInfo.
  ///
  /// In en, this message translates to:
  /// **'The picture is placed inside an SVG file. It isn’t traced into shapes, so enlarging it still shows pixels.'**
  String get convertSvgInfo;

  /// No description provided for @convertBmpInfo.
  ///
  /// In en, this message translates to:
  /// **'BMP isn’t compressed, so the file will be large. Transparent areas become white.'**
  String get convertBmpInfo;

  /// No description provided for @convertTiffInfo.
  ///
  /// In en, this message translates to:
  /// **'TIFF is saved uncompressed for printing and archiving, so the file will be large. Transparency is kept.'**
  String get convertTiffInfo;

  /// No description provided for @convertMetadataInfo.
  ///
  /// In en, this message translates to:
  /// **'Location and other original metadata are removed.'**
  String get convertMetadataInfo;

  /// No description provided for @animationKept.
  ///
  /// In en, this message translates to:
  /// **'All {count} frames of the animation are kept.'**
  String animationKept(int count);

  /// No description provided for @animationLost.
  ///
  /// In en, this message translates to:
  /// **'This image has {count} frames. Only the first one will be saved. Choose GIF, WebP or AVIF to keep the animation.'**
  String animationLost(int count);

  /// No description provided for @pagesLost.
  ///
  /// In en, this message translates to:
  /// **'This file has {count} pages. Only the first one will be saved.'**
  String pagesLost(int count);

  /// No description provided for @heicUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This device can’t save HEIC files.'**
  String get heicUnavailable;

  /// No description provided for @drawingDimensions.
  ///
  /// In en, this message translates to:
  /// **'This drawing will be saved at {size} px.'**
  String drawingDimensions(String size);

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Everything you need.'**
  String get tagline;

  /// No description provided for @searchTools.
  ///
  /// In en, this message translates to:
  /// **'Search for a tool…'**
  String get searchTools;

  /// No description provided for @categories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categories;

  /// No description provided for @viewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get viewAll;

  /// No description provided for @quickTools.
  ///
  /// In en, this message translates to:
  /// **'Quick tools'**
  String get quickTools;

  /// No description provided for @categoryImages.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get categoryImages;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get navTools;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @noToolsFound.
  ///
  /// In en, this message translates to:
  /// **'No tools match “{query}”.'**
  String noToolsFound(String query);

  /// No description provided for @switchToDark.
  ///
  /// In en, this message translates to:
  /// **'Switch to dark mode'**
  String get switchToDark;

  /// No description provided for @switchToLight.
  ///
  /// In en, this message translates to:
  /// **'Switch to light mode'**
  String get switchToLight;

  /// No description provided for @toolCrop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get toolCrop;

  /// No description provided for @toolCompress.
  ///
  /// In en, this message translates to:
  /// **'Compress'**
  String get toolCompress;

  /// No description provided for @toolResize.
  ///
  /// In en, this message translates to:
  /// **'Resize'**
  String get toolResize;

  /// No description provided for @toolConvert.
  ///
  /// In en, this message translates to:
  /// **'Convert'**
  String get toolConvert;

  /// No description provided for @convertShortHint.
  ///
  /// In en, this message translates to:
  /// **'Change the image format'**
  String get convertShortHint;

  /// No description provided for @imageCrop.
  ///
  /// In en, this message translates to:
  /// **'Crop image'**
  String get imageCrop;

  /// No description provided for @cropHint.
  ///
  /// In en, this message translates to:
  /// **'Keep only the part you need'**
  String get cropHint;

  /// No description provided for @cropAction.
  ///
  /// In en, this message translates to:
  /// **'Crop and save'**
  String get cropAction;

  /// No description provided for @croppingPhoto.
  ///
  /// In en, this message translates to:
  /// **'Cropping photo…'**
  String get croppingPhoto;

  /// No description provided for @cropShape.
  ///
  /// In en, this message translates to:
  /// **'Shape'**
  String get cropShape;

  /// No description provided for @aspectFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get aspectFree;

  /// No description provided for @aspectOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get aspectOriginal;

  /// No description provided for @cropSize.
  ///
  /// In en, this message translates to:
  /// **'Crop area · {size} px'**
  String cropSize(String size);

  /// No description provided for @resetCrop.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetCrop;

  /// No description provided for @cropInfo.
  ///
  /// In en, this message translates to:
  /// **'Drag inside the frame to move it, or drag a corner to resize it. PNG stays PNG, and other photos are saved as JPEG. Original metadata is removed.'**
  String get cropInfo;

  /// No description provided for @cropEditorLabel.
  ///
  /// In en, this message translates to:
  /// **'Crop frame. Drag inside to move it, or drag a corner to resize it.'**
  String get cropEditorLabel;

  /// No description provided for @imageRotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate and flip image'**
  String get imageRotate;

  /// No description provided for @toolRotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate & flip'**
  String get toolRotate;

  /// No description provided for @rotateHint.
  ///
  /// In en, this message translates to:
  /// **'Rotate, straighten or mirror a photo'**
  String get rotateHint;

  /// No description provided for @rotateAction.
  ///
  /// In en, this message translates to:
  /// **'Save copy'**
  String get rotateAction;

  /// No description provided for @rotatingPhoto.
  ///
  /// In en, this message translates to:
  /// **'Applying changes…'**
  String get rotatingPhoto;

  /// No description provided for @flipHorizontal.
  ///
  /// In en, this message translates to:
  /// **'Flip horizontal'**
  String get flipHorizontal;

  /// No description provided for @flipVertical.
  ///
  /// In en, this message translates to:
  /// **'Flip vertical'**
  String get flipVertical;

  /// No description provided for @rotationAngle.
  ///
  /// In en, this message translates to:
  /// **'Fine rotation'**
  String get rotationAngle;

  /// No description provided for @quarterTurn.
  ///
  /// In en, this message translates to:
  /// **'Rotate 90° clockwise'**
  String get quarterTurn;

  /// No description provided for @resetRotation.
  ///
  /// In en, this message translates to:
  /// **'Reset rotation and flips'**
  String get resetRotation;

  /// No description provided for @rotateHelp.
  ///
  /// In en, this message translates to:
  /// **'Drag the scale or tap either side of the marker to adjust by 0.1°. The edges are cropped automatically to fill the frame.'**
  String get rotateHelp;

  /// No description provided for @rotateInfo.
  ///
  /// In en, this message translates to:
  /// **'PNG stays PNG. Other photos are saved as JPEG. Original metadata is removed.'**
  String get rotateInfo;

  /// No description provided for @imageWatermark.
  ///
  /// In en, this message translates to:
  /// **'Watermark image'**
  String get imageWatermark;

  /// No description provided for @toolWatermark.
  ///
  /// In en, this message translates to:
  /// **'Watermark'**
  String get toolWatermark;

  /// No description provided for @watermarkHint.
  ///
  /// In en, this message translates to:
  /// **'Add text or a logo to a photo'**
  String get watermarkHint;

  /// No description provided for @watermarkAction.
  ///
  /// In en, this message translates to:
  /// **'Save watermarked copy'**
  String get watermarkAction;

  /// No description provided for @watermarkWorking.
  ///
  /// In en, this message translates to:
  /// **'Adding watermark…'**
  String get watermarkWorking;

  /// No description provided for @markText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get markText;

  /// No description provided for @markLogo.
  ///
  /// In en, this message translates to:
  /// **'Logo'**
  String get markLogo;

  /// No description provided for @logoPick.
  ///
  /// In en, this message translates to:
  /// **'Choose a logo'**
  String get logoPick;

  /// No description provided for @logoChange.
  ///
  /// In en, this message translates to:
  /// **'Change logo'**
  String get logoChange;

  /// No description provided for @markInput.
  ///
  /// In en, this message translates to:
  /// **'Watermark text'**
  String get markInput;

  /// No description provided for @markSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get markSize;

  /// No description provided for @markOpacity.
  ///
  /// In en, this message translates to:
  /// **'Opacity'**
  String get markOpacity;

  /// No description provided for @markPosition.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get markPosition;

  /// No description provided for @markWhite.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get markWhite;

  /// No description provided for @markBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get markBlack;

  /// No description provided for @markHelp.
  ///
  /// In en, this message translates to:
  /// **'PNG keeps transparency. Other photos become JPEG. Original metadata is removed.'**
  String get markHelp;

  /// No description provided for @markTopLeft.
  ///
  /// In en, this message translates to:
  /// **'Top left'**
  String get markTopLeft;

  /// No description provided for @markTop.
  ///
  /// In en, this message translates to:
  /// **'Top center'**
  String get markTop;

  /// No description provided for @markTopRight.
  ///
  /// In en, this message translates to:
  /// **'Top right'**
  String get markTopRight;

  /// No description provided for @markLeft.
  ///
  /// In en, this message translates to:
  /// **'Middle left'**
  String get markLeft;

  /// No description provided for @markCenter.
  ///
  /// In en, this message translates to:
  /// **'Center'**
  String get markCenter;

  /// No description provided for @markRight.
  ///
  /// In en, this message translates to:
  /// **'Middle right'**
  String get markRight;

  /// No description provided for @markBottomLeft.
  ///
  /// In en, this message translates to:
  /// **'Bottom left'**
  String get markBottomLeft;

  /// No description provided for @markBottom.
  ///
  /// In en, this message translates to:
  /// **'Bottom center'**
  String get markBottom;

  /// No description provided for @markBottomRight.
  ///
  /// In en, this message translates to:
  /// **'Bottom right'**
  String get markBottomRight;

  /// No description provided for @imageBackground.
  ///
  /// In en, this message translates to:
  /// **'Remove background'**
  String get imageBackground;

  /// No description provided for @toolBackground.
  ///
  /// In en, this message translates to:
  /// **'Remove background'**
  String get toolBackground;

  /// No description provided for @backgroundHint.
  ///
  /// In en, this message translates to:
  /// **'Isolate the main subject as a transparent PNG'**
  String get backgroundHint;

  /// No description provided for @backgroundAction.
  ///
  /// In en, this message translates to:
  /// **'Remove background and save'**
  String get backgroundAction;

  /// No description provided for @backgroundWorking.
  ///
  /// In en, this message translates to:
  /// **'Separating the subject…'**
  String get backgroundWorking;

  /// No description provided for @backgroundOutput.
  ///
  /// In en, this message translates to:
  /// **'Transparent PNG · {size} px'**
  String backgroundOutput(String size);

  /// No description provided for @backgroundHelp.
  ///
  /// In en, this message translates to:
  /// **'Works offline. Choose a photo with a clear subject. Fine hair and overlapping objects may lose detail. The longest side is limited to 2,560 px.'**
  String get backgroundHelp;

  /// No description provided for @backgroundResult.
  ///
  /// In en, this message translates to:
  /// **'The checkerboard shows transparency. It is not part of the saved PNG.'**
  String get backgroundResult;

  /// No description provided for @noSubject.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t separate the subject. Try a photo with a clearer background.'**
  String get noSubject;

  /// No description provided for @severalPhotos.
  ///
  /// In en, this message translates to:
  /// **'Process several photos at once'**
  String get severalPhotos;

  /// No description provided for @batchWords.
  ///
  /// In en, this message translates to:
  /// **'batch several multiple photos bulk'**
  String get batchWords;

  /// No description provided for @batchPhotoHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose up to 20 JPEG, PNG or supported HEIC photos. Each one gets its own copy. Your originals stay unchanged.'**
  String get batchPhotoHelp;

  /// No description provided for @choosePhotos.
  ///
  /// In en, this message translates to:
  /// **'Choose photos'**
  String get choosePhotos;

  /// No description provided for @addPhotos.
  ///
  /// In en, this message translates to:
  /// **'Add photos'**
  String get addPhotos;

  /// No description provided for @addImageFiles.
  ///
  /// In en, this message translates to:
  /// **'Add from Files'**
  String get addImageFiles;

  /// No description provided for @removePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove this photo'**
  String get removePhoto;

  /// No description provided for @numberedPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo {number}'**
  String numberedPhoto(int number);

  /// No description provided for @batchCount.
  ///
  /// In en, this message translates to:
  /// **'{count} of {limit} photos'**
  String batchCount(int count, int limit);

  /// No description provided for @batchFull.
  ///
  /// In en, this message translates to:
  /// **'A batch holds up to {limit} photos.'**
  String batchFull(int limit);

  /// No description provided for @batchNotAdded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file wasn’t added.} other{{count} files weren’t added.}}'**
  String batchNotAdded(int count);

  /// No description provided for @batchLimited.
  ///
  /// In en, this message translates to:
  /// **'Only the first {limit} photos were added.'**
  String batchLimited(int limit);

  /// No description provided for @clearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get clearAll;

  /// No description provided for @batchWorking.
  ///
  /// In en, this message translates to:
  /// **'Photo {index} of {total}…'**
  String batchWorking(int index, int total);

  /// No description provided for @batchProcessing.
  ///
  /// In en, this message translates to:
  /// **'Working on this photo…'**
  String get batchProcessing;

  /// No description provided for @batchWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get batchWaiting;

  /// No description provided for @batchNotProcessed.
  ///
  /// In en, this message translates to:
  /// **'Not processed'**
  String get batchNotProcessed;

  /// No description provided for @batchSaved.
  ///
  /// In en, this message translates to:
  /// **'{saved} of {total} copies saved'**
  String batchSaved(int saved, int total);

  /// No description provided for @batchNoneSaved.
  ///
  /// In en, this message translates to:
  /// **'No copies were saved.'**
  String get batchNoneSaved;

  /// No description provided for @shareAll.
  ///
  /// In en, this message translates to:
  /// **'Share all copies'**
  String get shareAll;

  /// No description provided for @newBatch.
  ///
  /// In en, this message translates to:
  /// **'Start a new batch'**
  String get newBatch;

  /// No description provided for @sizeChange.
  ///
  /// In en, this message translates to:
  /// **'{before} to {after}'**
  String sizeChange(String before, String after);

  /// No description provided for @compressBatchAction.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Compress 1 photo} other{Compress {count} photos}}'**
  String compressBatchAction(int count);

  /// No description provided for @resizeBatchAction.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Resize 1 photo} other{Resize {count} photos}}'**
  String resizeBatchAction(int count);

  /// No description provided for @scaleBy.
  ///
  /// In en, this message translates to:
  /// **'Scale by'**
  String get scaleBy;

  /// No description provided for @longestSide.
  ///
  /// In en, this message translates to:
  /// **'Or limit the longest side to'**
  String get longestSide;

  /// No description provided for @pixels.
  ///
  /// In en, this message translates to:
  /// **'{count} px'**
  String pixels(int count);

  /// No description provided for @resizeTo.
  ///
  /// In en, this message translates to:
  /// **'Becomes {size} px'**
  String resizeTo(String size);

  /// No description provided for @alreadySmaller.
  ///
  /// In en, this message translates to:
  /// **'Already this small. It will be skipped.'**
  String get alreadySmaller;

  /// No description provided for @resizeBatchInfo.
  ///
  /// In en, this message translates to:
  /// **'Proportions are kept and photos are never enlarged. PNG stays PNG and other photos become JPEG at quality 92. Original metadata is removed.'**
  String get resizeBatchInfo;

  /// No description provided for @convertBatchHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose up to 20 photos from your library, or images such as SVG and TIFF from Files. Your originals stay unchanged.'**
  String get convertBatchHelp;

  /// No description provided for @convertBatchAction.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Convert 1 image} other{Convert {count} images}}'**
  String convertBatchAction(int count);

  /// No description provided for @alreadyFormat.
  ///
  /// In en, this message translates to:
  /// **'Already {format}. It will be skipped.'**
  String alreadyFormat(String format);

  /// No description provided for @convertBatchInfo.
  ///
  /// In en, this message translates to:
  /// **'Images already in this format are skipped. Location and other original metadata are removed.'**
  String get convertBatchInfo;

  /// No description provided for @imageMetadata.
  ///
  /// In en, this message translates to:
  /// **'Remove metadata'**
  String get imageMetadata;

  /// No description provided for @toolMetadata.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get toolMetadata;

  /// No description provided for @metadataHint.
  ///
  /// In en, this message translates to:
  /// **'Remove location and camera details before sharing'**
  String get metadataHint;

  /// No description provided for @metadataWords.
  ///
  /// In en, this message translates to:
  /// **'privacy EXIF GPS location XMP IPTC'**
  String get metadataWords;

  /// No description provided for @metadataHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose up to 20 images. Toolix shows what each one carries, such as its location, then saves copies without it. Your originals stay unchanged.'**
  String get metadataHelp;

  /// No description provided for @metadataAction.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Remove from 1 image} other{Remove from {count} images}}'**
  String metadataAction(int count);

  /// No description provided for @metadataInfo.
  ///
  /// In en, this message translates to:
  /// **'The picture, its dimensions, format and quality stay exactly the same because it isn’t re-encoded. Toolix keeps only the orientation and color profile. Anything visible in the picture itself stays.'**
  String get metadataInfo;

  /// No description provided for @metadataFound.
  ///
  /// In en, this message translates to:
  /// **'Contains {kinds}'**
  String metadataFound(String kinds);

  /// No description provided for @metadataRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed {kinds}'**
  String metadataRemoved(String kinds);

  /// No description provided for @metadataNone.
  ///
  /// In en, this message translates to:
  /// **'No metadata to remove'**
  String get metadataNone;

  /// No description provided for @metadataUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t read this file’s metadata'**
  String get metadataUnreadable;

  /// No description provided for @metadataLocation.
  ///
  /// In en, this message translates to:
  /// **'location'**
  String get metadataLocation;

  /// No description provided for @metadataDevice.
  ///
  /// In en, this message translates to:
  /// **'device and camera'**
  String get metadataDevice;

  /// No description provided for @metadataDate.
  ///
  /// In en, this message translates to:
  /// **'dates'**
  String get metadataDate;

  /// No description provided for @metadataAuthor.
  ///
  /// In en, this message translates to:
  /// **'author and descriptions'**
  String get metadataAuthor;

  /// No description provided for @metadataSoftware.
  ///
  /// In en, this message translates to:
  /// **'software'**
  String get metadataSoftware;

  /// No description provided for @metadataOther.
  ///
  /// In en, this message translates to:
  /// **'other details'**
  String get metadataOther;

  /// No description provided for @listSeparator.
  ///
  /// In en, this message translates to:
  /// **', '**
  String get listSeparator;

  /// No description provided for @categoryNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get categoryNetwork;

  /// No description provided for @speedTest.
  ///
  /// In en, this message translates to:
  /// **'Internet speed test'**
  String get speedTest;

  /// No description provided for @toolSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed test'**
  String get toolSpeed;

  /// No description provided for @speedHint.
  ///
  /// In en, this message translates to:
  /// **'Download, upload, ping and jitter'**
  String get speedHint;

  /// No description provided for @speedWords.
  ///
  /// In en, this message translates to:
  /// **'internet wifi wi-fi bandwidth connection ping jitter latency download upload mbps network'**
  String get speedWords;

  /// No description provided for @speedStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get speedStart;

  /// No description provided for @speedStartLabel.
  ///
  /// In en, this message translates to:
  /// **'Start speed test'**
  String get speedStartLabel;

  /// No description provided for @speedAgain.
  ///
  /// In en, this message translates to:
  /// **'Test again'**
  String get speedAgain;

  /// No description provided for @speedStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get speedStop;

  /// No description provided for @speedDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get speedDownload;

  /// No description provided for @speedUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get speedUpload;

  /// No description provided for @speedPing.
  ///
  /// In en, this message translates to:
  /// **'Ping'**
  String get speedPing;

  /// No description provided for @speedJitter.
  ///
  /// In en, this message translates to:
  /// **'Jitter'**
  String get speedJitter;

  /// No description provided for @speedMbps.
  ///
  /// In en, this message translates to:
  /// **'Mbps'**
  String get speedMbps;

  /// No description provided for @speedMs.
  ///
  /// In en, this message translates to:
  /// **'ms'**
  String get speedMs;

  /// No description provided for @speedIdle.
  ///
  /// In en, this message translates to:
  /// **'Tap Start to measure your connection.'**
  String get speedIdle;

  /// No description provided for @speedMeasuringPing.
  ///
  /// In en, this message translates to:
  /// **'Measuring ping…'**
  String get speedMeasuringPing;

  /// No description provided for @speedMeasuringDownload.
  ///
  /// In en, this message translates to:
  /// **'Testing download…'**
  String get speedMeasuringDownload;

  /// No description provided for @speedMeasuringUpload.
  ///
  /// In en, this message translates to:
  /// **'Testing upload…'**
  String get speedMeasuringUpload;

  /// No description provided for @speedFinished.
  ///
  /// In en, this message translates to:
  /// **'Test finished'**
  String get speedFinished;

  /// No description provided for @speedServer.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare · {location}'**
  String speedServer(String location);

  /// No description provided for @speedServerUnknown.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare'**
  String get speedServerUnknown;

  /// No description provided for @speedReading.
  ///
  /// In en, this message translates to:
  /// **'{label}: {value} {unit}'**
  String speedReading(String label, String value, String unit);

  /// No description provided for @speedUses.
  ///
  /// In en, this message translates to:
  /// **'What this connection handles'**
  String get speedUses;

  /// No description provided for @speedUsesNote.
  ///
  /// In en, this message translates to:
  /// **'A guide based on common requirements, not a promise.'**
  String get speedUsesNote;

  /// No description provided for @useBrowsing.
  ///
  /// In en, this message translates to:
  /// **'Browsing and email'**
  String get useBrowsing;

  /// No description provided for @useHdVideo.
  ///
  /// In en, this message translates to:
  /// **'HD video'**
  String get useHdVideo;

  /// No description provided for @useUhdVideo.
  ///
  /// In en, this message translates to:
  /// **'4K video'**
  String get useUhdVideo;

  /// No description provided for @useVideoCalls.
  ///
  /// In en, this message translates to:
  /// **'Video calls'**
  String get useVideoCalls;

  /// No description provided for @useGaming.
  ///
  /// In en, this message translates to:
  /// **'Online gaming'**
  String get useGaming;

  /// No description provided for @speedFits.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get speedFits;

  /// No description provided for @speedStruggles.
  ///
  /// In en, this message translates to:
  /// **'May struggle'**
  String get speedStruggles;

  /// No description provided for @speedDataUsed.
  ///
  /// In en, this message translates to:
  /// **'Data used: {size}'**
  String speedDataUsed(String size);

  /// No description provided for @speedRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent tests'**
  String get speedRecent;

  /// No description provided for @speedPrivacy.
  ///
  /// In en, this message translates to:
  /// **'The test runs over the internet with Cloudflare. Only random test data is sent, and results stay on this device. One test can use up to {size} on a fast connection.'**
  String speedPrivacy(String size);

  /// No description provided for @speedOffline.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the test server. Check your internet connection and try again.'**
  String get speedOffline;

  /// No description provided for @speedInterrupted.
  ///
  /// In en, this message translates to:
  /// **'The test couldn\'t finish. The connection dropped or the server stopped answering.'**
  String get speedInterrupted;

  /// No description provided for @networkInfo.
  ///
  /// In en, this message translates to:
  /// **'Network info'**
  String get networkInfo;

  /// No description provided for @toolNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network info'**
  String get toolNetwork;

  /// No description provided for @networkHint.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi, mobile data and IP addresses'**
  String get networkHint;

  /// No description provided for @networkWords.
  ///
  /// In en, this message translates to:
  /// **'network information details wifi wi-fi wlan ssid router mobile data cellular sim carrier operator 4g 5g lte ip address local public ipv4 ipv6 gateway dns signal strength connection type vpn'**
  String get networkWords;

  /// No description provided for @netConnection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get netConnection;

  /// No description provided for @netWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi'**
  String get netWifi;

  /// No description provided for @netCellular.
  ///
  /// In en, this message translates to:
  /// **'Mobile data'**
  String get netCellular;

  /// No description provided for @netEthernet.
  ///
  /// In en, this message translates to:
  /// **'Ethernet'**
  String get netEthernet;

  /// No description provided for @netOther.
  ///
  /// In en, this message translates to:
  /// **'Other connection'**
  String get netOther;

  /// No description provided for @netNone.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get netNone;

  /// No description provided for @netChecking.
  ///
  /// In en, this message translates to:
  /// **'Reading connection…'**
  String get netChecking;

  /// No description provided for @netOnline.
  ///
  /// In en, this message translates to:
  /// **'Internet works'**
  String get netOnline;

  /// No description provided for @netNoInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet access'**
  String get netNoInternet;

  /// No description provided for @netVpn.
  ///
  /// In en, this message translates to:
  /// **'VPN on'**
  String get netVpn;

  /// No description provided for @netMetered.
  ///
  /// In en, this message translates to:
  /// **'Metered'**
  String get netMetered;

  /// No description provided for @netLowData.
  ///
  /// In en, this message translates to:
  /// **'Data saving on'**
  String get netLowData;

  /// No description provided for @netAddresses.
  ///
  /// In en, this message translates to:
  /// **'IP addresses'**
  String get netAddresses;

  /// No description provided for @netLocalIp.
  ///
  /// In en, this message translates to:
  /// **'Local IP'**
  String get netLocalIp;

  /// No description provided for @netLocalIpv6.
  ///
  /// In en, this message translates to:
  /// **'Local IPv6'**
  String get netLocalIpv6;

  /// No description provided for @netVpnIp.
  ///
  /// In en, this message translates to:
  /// **'VPN address'**
  String get netVpnIp;

  /// No description provided for @netPublicIp.
  ///
  /// In en, this message translates to:
  /// **'Public IP'**
  String get netPublicIp;

  /// No description provided for @netShowPublic.
  ///
  /// In en, this message translates to:
  /// **'Show public IP'**
  String get netShowPublic;

  /// No description provided for @netPublicNote.
  ///
  /// In en, this message translates to:
  /// **'Asks Cloudflare which address it sees. Nothing else is sent.'**
  String get netPublicNote;

  /// No description provided for @netCountry.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get netCountry;

  /// No description provided for @netLookingUp.
  ///
  /// In en, this message translates to:
  /// **'Looking up public IP…'**
  String get netLookingUp;

  /// No description provided for @netPublicOffline.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach Cloudflare. Check your internet connection and try again.'**
  String get netPublicOffline;

  /// No description provided for @netPublicFailed.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare didn\'t return an address. Try again.'**
  String get netPublicFailed;

  /// No description provided for @netCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy {label}'**
  String netCopy(Object label);

  /// No description provided for @netCopied.
  ///
  /// In en, this message translates to:
  /// **'{label} copied'**
  String netCopied(Object label);

  /// No description provided for @netWifiName.
  ///
  /// In en, this message translates to:
  /// **'Network name'**
  String get netWifiName;

  /// No description provided for @netShowName.
  ///
  /// In en, this message translates to:
  /// **'Show name'**
  String get netShowName;

  /// No description provided for @netNameWhy.
  ///
  /// In en, this message translates to:
  /// **'Android and iOS share the Wi-Fi name only with apps allowed to use location. Toolix doesn\'t read or keep your location.'**
  String get netNameWhy;

  /// No description provided for @netNameDenied.
  ///
  /// In en, this message translates to:
  /// **'Location wasn\'t allowed, so the name stays hidden.'**
  String get netNameDenied;

  /// No description provided for @netNameBlocked.
  ///
  /// In en, this message translates to:
  /// **'Location is off for Toolix. Allow it in Settings to show the name.'**
  String get netNameBlocked;

  /// No description provided for @netNameImprecise.
  ///
  /// In en, this message translates to:
  /// **'The name needs precise location. Turn on Precise Location for Toolix in Settings.'**
  String get netNameImprecise;

  /// No description provided for @netNameLocationOff.
  ///
  /// In en, this message translates to:
  /// **'Location services are off. Turn them on to show the name.'**
  String get netNameLocationOff;

  /// No description provided for @netNameUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The system didn\'t share the network name.'**
  String get netNameUnavailable;

  /// No description provided for @netOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get netOpenSettings;

  /// No description provided for @netSignal.
  ///
  /// In en, this message translates to:
  /// **'Signal'**
  String get netSignal;

  /// No description provided for @netExcellent.
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get netExcellent;

  /// No description provided for @netGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get netGood;

  /// No description provided for @netFair.
  ///
  /// In en, this message translates to:
  /// **'Fair'**
  String get netFair;

  /// No description provided for @netWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get netWeak;

  /// No description provided for @netDbm.
  ///
  /// In en, this message translates to:
  /// **'{value} dBm'**
  String netDbm(Object value);

  /// No description provided for @netBars.
  ///
  /// In en, this message translates to:
  /// **'{count} of 4 bars'**
  String netBars(Object count);

  /// No description provided for @netBand.
  ///
  /// In en, this message translates to:
  /// **'Band'**
  String get netBand;

  /// No description provided for @netGhz.
  ///
  /// In en, this message translates to:
  /// **'{value} GHz'**
  String netGhz(Object value);

  /// No description provided for @netChannel.
  ///
  /// In en, this message translates to:
  /// **'Channel {channel}'**
  String netChannel(Object channel);

  /// No description provided for @netLinkSpeed.
  ///
  /// In en, this message translates to:
  /// **'Link speed'**
  String get netLinkSpeed;

  /// No description provided for @netLinkNote.
  ///
  /// In en, this message translates to:
  /// **'Between this device and the router, not the internet speed.'**
  String get netLinkNote;

  /// No description provided for @netStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get netStandard;

  /// No description provided for @netGateway.
  ///
  /// In en, this message translates to:
  /// **'Router'**
  String get netGateway;

  /// No description provided for @netDns.
  ///
  /// In en, this message translates to:
  /// **'DNS'**
  String get netDns;

  /// No description provided for @netNoWifi.
  ///
  /// In en, this message translates to:
  /// **'Not connected to Wi-Fi.'**
  String get netNoWifi;

  /// No description provided for @netCarrier.
  ///
  /// In en, this message translates to:
  /// **'Carrier'**
  String get netCarrier;

  /// No description provided for @netTechnology.
  ///
  /// In en, this message translates to:
  /// **'Network type'**
  String get netTechnology;

  /// No description provided for @netDataSwitch.
  ///
  /// In en, this message translates to:
  /// **'Mobile data switch'**
  String get netDataSwitch;

  /// No description provided for @netOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get netOn;

  /// No description provided for @netOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get netOff;

  /// No description provided for @netRoaming.
  ///
  /// In en, this message translates to:
  /// **'Roaming'**
  String get netRoaming;

  /// No description provided for @netYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get netYes;

  /// No description provided for @netNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get netNo;

  /// No description provided for @netNoSim.
  ///
  /// In en, this message translates to:
  /// **'No SIM card.'**
  String get netNoSim;

  /// No description provided for @netNoCellular.
  ///
  /// In en, this message translates to:
  /// **'This device has no mobile network.'**
  String get netNoCellular;

  /// No description provided for @netLimited.
  ///
  /// In en, this message translates to:
  /// **'Some details aren\'t shared with apps on this system.'**
  String get netLimited;

  /// No description provided for @netReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the network details.'**
  String get netReadFailed;

  /// No description provided for @netRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get netRefresh;

  /// No description provided for @netPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Everything here is read on this device and nothing is saved. The public IP is looked up only when you tap.'**
  String get netPrivacy;

  /// No description provided for @dnsLookup.
  ///
  /// In en, this message translates to:
  /// **'DNS lookup'**
  String get dnsLookup;

  /// No description provided for @toolDns.
  ///
  /// In en, this message translates to:
  /// **'DNS lookup'**
  String get toolDns;

  /// No description provided for @dnsHint.
  ///
  /// In en, this message translates to:
  /// **'A, AAAA, MX, TXT and other records'**
  String get dnsHint;

  /// No description provided for @dnsWords.
  ///
  /// In en, this message translates to:
  /// **'dns lookup nslookup dig domain name records a aaaa mx mail txt spf ns nameserver soa cname alias caa srv ptr reverse resolver doh'**
  String get dnsWords;

  /// No description provided for @dnsField.
  ///
  /// In en, this message translates to:
  /// **'Domain or IP address'**
  String get dnsField;

  /// No description provided for @dnsType.
  ///
  /// In en, this message translates to:
  /// **'Record type'**
  String get dnsType;

  /// No description provided for @dnsResolver.
  ///
  /// In en, this message translates to:
  /// **'Resolver'**
  String get dnsResolver;

  /// No description provided for @dnsLookUp.
  ///
  /// In en, this message translates to:
  /// **'Look up'**
  String get dnsLookUp;

  /// No description provided for @dnsLooking.
  ///
  /// In en, this message translates to:
  /// **'Looking up…'**
  String get dnsLooking;

  /// No description provided for @dnsIdle.
  ///
  /// In en, this message translates to:
  /// **'Enter a domain to see its records. An IP address is looked up in reverse.'**
  String get dnsIdle;

  /// No description provided for @dnsEmptyName.
  ///
  /// In en, this message translates to:
  /// **'Enter a domain such as example.com, or an IP address.'**
  String get dnsEmptyName;

  /// No description provided for @dnsInvalidName.
  ///
  /// In en, this message translates to:
  /// **'That isn\'t a valid domain name.'**
  String get dnsInvalidName;

  /// No description provided for @dnsLongName.
  ///
  /// In en, this message translates to:
  /// **'That name is too long for DNS.'**
  String get dnsLongName;

  /// No description provided for @dnsRecords.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 record} other{{count} records}}'**
  String dnsRecords(int count);

  /// No description provided for @dnsDnssec.
  ///
  /// In en, this message translates to:
  /// **'DNSSEC validated'**
  String get dnsDnssec;

  /// No description provided for @dnsMissing.
  ///
  /// In en, this message translates to:
  /// **'{name} doesn\'t exist.'**
  String dnsMissing(Object name);

  /// No description provided for @dnsEmpty.
  ///
  /// In en, this message translates to:
  /// **'{name} has no {type} records.'**
  String dnsEmpty(Object name, Object type);

  /// No description provided for @dnsFailed.
  ///
  /// In en, this message translates to:
  /// **'{resolver} couldn\'t answer this lookup. Try another resolver.'**
  String dnsFailed(Object resolver);

  /// No description provided for @dnsRefused.
  ///
  /// In en, this message translates to:
  /// **'{resolver} refused this lookup.'**
  String dnsRefused(Object resolver);

  /// No description provided for @dnsOffline.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach {resolver}. Check your internet connection and try again.'**
  String dnsOffline(Object resolver);

  /// No description provided for @dnsServerError.
  ///
  /// In en, this message translates to:
  /// **'Toolix couldn\'t read the answer from {resolver}. Try another resolver.'**
  String dnsServerError(Object resolver);

  /// No description provided for @dnsTtl.
  ///
  /// In en, this message translates to:
  /// **'TTL {value}'**
  String dnsTtl(Object value);

  /// No description provided for @dnsSeconds.
  ///
  /// In en, this message translates to:
  /// **'{value} s'**
  String dnsSeconds(Object value);

  /// No description provided for @dnsMinutes.
  ///
  /// In en, this message translates to:
  /// **'{value} min'**
  String dnsMinutes(Object value);

  /// No description provided for @dnsHours.
  ///
  /// In en, this message translates to:
  /// **'{value} h'**
  String dnsHours(Object value);

  /// No description provided for @dnsDays.
  ///
  /// In en, this message translates to:
  /// **'{value} d'**
  String dnsDays(Object value);

  /// No description provided for @dnsRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get dnsRecent;

  /// No description provided for @dnsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get dnsClear;

  /// No description provided for @dnsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Lookups go over encrypted HTTPS to the resolver you choose, which sees the name and your IP address. Recent names stay on this device.'**
  String get dnsPrivacy;

  /// No description provided for @connectionMonitor.
  ///
  /// In en, this message translates to:
  /// **'Connection monitor'**
  String get connectionMonitor;

  /// No description provided for @toolMonitor.
  ///
  /// In en, this message translates to:
  /// **'Connection monitor'**
  String get toolMonitor;

  /// No description provided for @monitorHint.
  ///
  /// In en, this message translates to:
  /// **'Outages, latency and missed checks over time'**
  String get monitorHint;

  /// No description provided for @monitorWords.
  ///
  /// In en, this message translates to:
  /// **'connection monitor uptime downtime outage drop disconnect stability stable latency packet loss watch log internet'**
  String get monitorWords;

  /// No description provided for @monStart.
  ///
  /// In en, this message translates to:
  /// **'Start monitoring'**
  String get monStart;

  /// No description provided for @monStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get monStop;

  /// No description provided for @monIdle.
  ///
  /// In en, this message translates to:
  /// **'Checks the internet every 2 seconds while this screen is open, and records every outage.'**
  String get monIdle;

  /// No description provided for @monOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get monOnline;

  /// No description provided for @monDown.
  ///
  /// In en, this message translates to:
  /// **'No internet'**
  String get monDown;

  /// No description provided for @monChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get monChecking;

  /// No description provided for @monPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused while Toolix is in the background'**
  String get monPaused;

  /// No description provided for @monStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get monStopped;

  /// No description provided for @monFor.
  ///
  /// In en, this message translates to:
  /// **'Monitored for {time}'**
  String monFor(Object time);

  /// No description provided for @monLatency.
  ///
  /// In en, this message translates to:
  /// **'Latency'**
  String get monLatency;

  /// No description provided for @monChart.
  ///
  /// In en, this message translates to:
  /// **'Last 5 minutes'**
  String get monChart;

  /// No description provided for @monChartLabel.
  ///
  /// In en, this message translates to:
  /// **'Latency over the last checks: {answered} answered, {missed} missed'**
  String monChartLabel(Object answered, Object missed);

  /// No description provided for @monUptime.
  ///
  /// In en, this message translates to:
  /// **'Uptime'**
  String get monUptime;

  /// No description provided for @monLoss.
  ///
  /// In en, this message translates to:
  /// **'Missed checks'**
  String get monLoss;

  /// No description provided for @monAverage.
  ///
  /// In en, this message translates to:
  /// **'Average latency'**
  String get monAverage;

  /// No description provided for @monOutages.
  ///
  /// In en, this message translates to:
  /// **'Outages'**
  String get monOutages;

  /// No description provided for @monLongest.
  ///
  /// In en, this message translates to:
  /// **'Longest outage'**
  String get monLongest;

  /// No description provided for @monTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get monTimeline;

  /// No description provided for @monEventStarted.
  ///
  /// In en, this message translates to:
  /// **'Started on {connection}'**
  String monEventStarted(Object connection);

  /// No description provided for @monEventConnection.
  ///
  /// In en, this message translates to:
  /// **'Switched to {connection}'**
  String monEventConnection(Object connection);

  /// No description provided for @monEventLost.
  ///
  /// In en, this message translates to:
  /// **'Internet lost'**
  String get monEventLost;

  /// No description provided for @monEventLostReason.
  ///
  /// In en, this message translates to:
  /// **'Internet lost: {reason}'**
  String monEventLostReason(Object reason);

  /// No description provided for @monReasonOffline.
  ///
  /// In en, this message translates to:
  /// **'no connection'**
  String get monReasonOffline;

  /// No description provided for @monReasonTimeout.
  ///
  /// In en, this message translates to:
  /// **'no answer'**
  String get monReasonTimeout;

  /// No description provided for @monReasonBlocked.
  ///
  /// In en, this message translates to:
  /// **'blocked or a login page'**
  String get monReasonBlocked;

  /// No description provided for @monEventRestored.
  ///
  /// In en, this message translates to:
  /// **'Internet back after {duration}'**
  String monEventRestored(Object duration);

  /// No description provided for @monEventPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get monEventPaused;

  /// No description provided for @monEventResumed.
  ///
  /// In en, this message translates to:
  /// **'Resumed'**
  String get monEventResumed;

  /// No description provided for @monSessions.
  ///
  /// In en, this message translates to:
  /// **'Previous sessions'**
  String get monSessions;

  /// No description provided for @monOutageCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No outages} =1{1 outage} other{{count} outages}}'**
  String monOutageCount(int count);

  /// No description provided for @monUptimeShort.
  ///
  /// In en, this message translates to:
  /// **'{value} uptime'**
  String monUptimeShort(Object value);

  /// No description provided for @monClear.
  ///
  /// In en, this message translates to:
  /// **'Delete all'**
  String get monClear;

  /// No description provided for @monPrivacy.
  ///
  /// In en, this message translates to:
  /// **'While monitoring, Toolix fetches Cloudflare\'s small trace page about every 2 seconds, about {size} an hour. Monitoring pauses when Toolix is in the background. Only session summaries are kept on this device.'**
  String monPrivacy(Object size);

  /// No description provided for @categoryPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get categoryPdf;

  /// No description provided for @imagesToPdf.
  ///
  /// In en, this message translates to:
  /// **'Images to PDF'**
  String get imagesToPdf;

  /// No description provided for @toolImagesToPdf.
  ///
  /// In en, this message translates to:
  /// **'Images to PDF'**
  String get toolImagesToPdf;

  /// No description provided for @imagesToPdfHint.
  ///
  /// In en, this message translates to:
  /// **'Turn several photos into one PDF'**
  String get imagesToPdfHint;

  /// No description provided for @imagesToPdfHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose up to {limit} photos from your library or Files. Each photo becomes one page, in the order you set. Your originals stay unchanged.'**
  String imagesToPdfHelp(int limit);

  /// No description provided for @pdfWords.
  ///
  /// In en, this message translates to:
  /// **'pdf jpg to pdf png to pdf photo to pdf image to pdf picture document scan convert combine'**
  String get pdfWords;

  /// No description provided for @pdfSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String pdfSummary(int count);

  /// No description provided for @pdfOrder.
  ///
  /// In en, this message translates to:
  /// **'Pages follow this order. Hold a photo or drag its handle to move it.'**
  String get pdfOrder;

  /// No description provided for @pdfPage.
  ///
  /// In en, this message translates to:
  /// **'Page {number}'**
  String pdfPage(int number);

  /// No description provided for @pdfPageSize.
  ///
  /// In en, this message translates to:
  /// **'Page size'**
  String get pdfPageSize;

  /// No description provided for @pdfFit.
  ///
  /// In en, this message translates to:
  /// **'Fit to photo'**
  String get pdfFit;

  /// No description provided for @pdfA4.
  ///
  /// In en, this message translates to:
  /// **'A4'**
  String get pdfA4;

  /// No description provided for @pdfLetter.
  ///
  /// In en, this message translates to:
  /// **'Letter'**
  String get pdfLetter;

  /// No description provided for @pdfMargin.
  ///
  /// In en, this message translates to:
  /// **'White margin'**
  String get pdfMargin;

  /// No description provided for @pdfFitHint.
  ///
  /// In en, this message translates to:
  /// **'Each page is the size of its photo, without a margin.'**
  String get pdfFitHint;

  /// No description provided for @pdfPaperHint.
  ///
  /// In en, this message translates to:
  /// **'Each photo is centered and scaled to fill its page, which turns to match the photo.'**
  String get pdfPaperHint;

  /// No description provided for @pdfQuality.
  ///
  /// In en, this message translates to:
  /// **'Photo quality'**
  String get pdfQuality;

  /// No description provided for @pdfQualityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get pdfQualityHigh;

  /// No description provided for @pdfQualityBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get pdfQualityBalanced;

  /// No description provided for @pdfQualitySmall.
  ///
  /// In en, this message translates to:
  /// **'Smaller file'**
  String get pdfQualitySmall;

  /// No description provided for @pdfCreate.
  ///
  /// In en, this message translates to:
  /// **'Create PDF'**
  String get pdfCreate;

  /// No description provided for @pdfCreating.
  ///
  /// In en, this message translates to:
  /// **'Creating PDF…'**
  String get pdfCreating;

  /// No description provided for @pdfShare.
  ///
  /// In en, this message translates to:
  /// **'Share PDF'**
  String get pdfShare;

  /// No description provided for @pdfNew.
  ///
  /// In en, this message translates to:
  /// **'New PDF'**
  String get pdfNew;

  /// No description provided for @pdfRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent PDFs'**
  String get pdfRecent;

  /// No description provided for @pdfPageFailed.
  ///
  /// In en, this message translates to:
  /// **'Page {number} couldn’t be added.'**
  String pdfPageFailed(int number);

  /// No description provided for @pdfFailed.
  ///
  /// In en, this message translates to:
  /// **'The PDF couldn’t be created. Try again.'**
  String get pdfFailed;

  /// No description provided for @pdfToImages.
  ///
  /// In en, this message translates to:
  /// **'PDF to images'**
  String get pdfToImages;

  /// No description provided for @toolPdfToImages.
  ///
  /// In en, this message translates to:
  /// **'PDF to images'**
  String get toolPdfToImages;

  /// No description provided for @pdfToImagesHint.
  ///
  /// In en, this message translates to:
  /// **'Save PDF pages as JPEG or PNG images'**
  String get pdfToImagesHint;

  /// No description provided for @pdfToImagesHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a PDF from Files, pick the pages you want and save each one as an image. The PDF stays unchanged.'**
  String get pdfToImagesHelp;

  /// No description provided for @pdfToImagesWords.
  ///
  /// In en, this message translates to:
  /// **'pdf to jpg pdf to png pdf to image convert pages export extract page picture'**
  String get pdfToImagesWords;

  /// No description provided for @pdfChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose PDF'**
  String get pdfChoose;

  /// No description provided for @pdfChooseAnother.
  ///
  /// In en, this message translates to:
  /// **'Choose another PDF'**
  String get pdfChooseAnother;

  /// No description provided for @pdfImageFormat.
  ///
  /// In en, this message translates to:
  /// **'Image format'**
  String get pdfImageFormat;

  /// No description provided for @pdfJpegOption.
  ///
  /// In en, this message translates to:
  /// **'JPEG · smaller files'**
  String get pdfJpegOption;

  /// No description provided for @pdfPngOption.
  ///
  /// In en, this message translates to:
  /// **'PNG · sharpest text'**
  String get pdfPngOption;

  /// No description provided for @pdfResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get pdfResolution;

  /// No description provided for @pdfResScreen.
  ///
  /// In en, this message translates to:
  /// **'Screen · 72 DPI'**
  String get pdfResScreen;

  /// No description provided for @pdfResStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard · 150 DPI'**
  String get pdfResStandard;

  /// No description provided for @pdfResHigh.
  ///
  /// In en, this message translates to:
  /// **'High · 300 DPI'**
  String get pdfResHigh;

  /// No description provided for @pdfPixelHint.
  ///
  /// In en, this message translates to:
  /// **'Page {number} becomes {size}.'**
  String pdfPixelHint(int number, String size);

  /// No description provided for @pdfSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} of {total} pages selected'**
  String pdfSelected(int count, int total);

  /// No description provided for @pdfSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get pdfSelectAll;

  /// No description provided for @pdfSelectNone.
  ///
  /// In en, this message translates to:
  /// **'Select none'**
  String get pdfSelectNone;

  /// No description provided for @pdfPageLimit.
  ///
  /// In en, this message translates to:
  /// **'Up to {limit} pages at a time.'**
  String pdfPageLimit(int limit);

  /// No description provided for @pdfSaveImages.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Save 1 image} other{Save {count} images}}'**
  String pdfSaveImages(int count);

  /// No description provided for @pdfRendering.
  ///
  /// In en, this message translates to:
  /// **'Page {index} of {total}…'**
  String pdfRendering(int index, int total);

  /// No description provided for @pdfImagesSaved.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 image saved in Toolix} other{{count} images saved in Toolix}}'**
  String pdfImagesSaved(int count);

  /// No description provided for @pdfImagesPartial.
  ///
  /// In en, this message translates to:
  /// **'{saved} of {total} images saved in Toolix'**
  String pdfImagesPartial(int saved, int total);

  /// No description provided for @pdfLocked.
  ///
  /// In en, this message translates to:
  /// **'This PDF is protected with a password. Remove the password in another app, then try again.'**
  String get pdfLocked;

  /// No description provided for @pdfUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This file can’t be opened as a PDF. It may be damaged.'**
  String get pdfUnsupported;

  /// No description provided for @pdfEmpty.
  ///
  /// In en, this message translates to:
  /// **'This PDF has no pages.'**
  String get pdfEmpty;

  /// No description provided for @pdfRenderFailed.
  ///
  /// In en, this message translates to:
  /// **'Page {number} couldn’t be saved as an image.'**
  String pdfRenderFailed(int number);

  /// No description provided for @pdfPageFallback.
  ///
  /// In en, this message translates to:
  /// **'Page preview unavailable'**
  String get pdfPageFallback;

  /// No description provided for @pdfTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This page is too large for the available memory. Choose a lower resolution.'**
  String get pdfTooLarge;

  /// No description provided for @pdfCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled. Images saved before cancelling are kept.'**
  String get pdfCancelled;

  /// No description provided for @mergePdf.
  ///
  /// In en, this message translates to:
  /// **'Merge PDFs'**
  String get mergePdf;

  /// No description provided for @toolMergePdf.
  ///
  /// In en, this message translates to:
  /// **'Merge PDF'**
  String get toolMergePdf;

  /// No description provided for @mergePdfHint.
  ///
  /// In en, this message translates to:
  /// **'Combine several PDFs into one'**
  String get mergePdfHint;

  /// No description provided for @mergePdfHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose up to {limit} PDFs from Files and put them in order. Every page is copied as it is, so text stays sharp and selectable. The originals stay unchanged.'**
  String mergePdfHelp(int limit);

  /// No description provided for @mergePdfWords.
  ///
  /// In en, this message translates to:
  /// **'merge combine join pdfs documents files append bookmark'**
  String get mergePdfWords;

  /// No description provided for @pdfChooseFiles.
  ///
  /// In en, this message translates to:
  /// **'Choose PDFs'**
  String get pdfChooseFiles;

  /// No description provided for @pdfAddFiles.
  ///
  /// In en, this message translates to:
  /// **'Add PDFs'**
  String get pdfAddFiles;

  /// No description provided for @pdfFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String pdfFiles(int count);

  /// No description provided for @pdfMergeOrder.
  ///
  /// In en, this message translates to:
  /// **'Drag to change the order. Each file gets a bookmark in the merged PDF.'**
  String get pdfMergeOrder;

  /// No description provided for @pdfMergeNeedsTwo.
  ///
  /// In en, this message translates to:
  /// **'Add at least two PDFs to merge.'**
  String get pdfMergeNeedsTwo;

  /// No description provided for @pdfMergeFull.
  ///
  /// In en, this message translates to:
  /// **'You’ve added the most PDFs for one merge ({limit}).'**
  String pdfMergeFull(int limit);

  /// No description provided for @pdfMergeLimited.
  ///
  /// In en, this message translates to:
  /// **'Only the first {limit} PDFs were added.'**
  String pdfMergeLimited(int limit);

  /// No description provided for @removePdf.
  ///
  /// In en, this message translates to:
  /// **'Remove this PDF'**
  String get removePdf;

  /// No description provided for @pdfMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge PDFs'**
  String get pdfMerge;

  /// No description provided for @pdfMerging.
  ///
  /// In en, this message translates to:
  /// **'Merging…'**
  String get pdfMerging;

  /// No description provided for @pdfMergeNew.
  ///
  /// In en, this message translates to:
  /// **'New merge'**
  String get pdfMergeNew;

  /// No description provided for @pdfMergeFileFailed.
  ///
  /// In en, this message translates to:
  /// **'File {number} couldn’t be merged.'**
  String pdfMergeFileFailed(int number);

  /// No description provided for @pdfMergeLocked.
  ///
  /// In en, this message translates to:
  /// **'Encrypted PDFs can’t be merged. Save an unprotected copy in another app, then try again.'**
  String get pdfMergeLocked;

  /// No description provided for @pdfMergeTooBig.
  ///
  /// In en, this message translates to:
  /// **'PDFs larger than {size} can’t be merged.'**
  String pdfMergeTooBig(String size);

  /// No description provided for @pdfMergeTooLarge.
  ///
  /// In en, this message translates to:
  /// **'These PDFs need more memory than is available. Try fewer or smaller files.'**
  String get pdfMergeTooLarge;

  /// No description provided for @pdfMergeFailed.
  ///
  /// In en, this message translates to:
  /// **'The PDFs couldn’t be merged.'**
  String get pdfMergeFailed;

  /// No description provided for @compressPdf.
  ///
  /// In en, this message translates to:
  /// **'Compress PDF'**
  String get compressPdf;

  /// No description provided for @toolCompressPdf.
  ///
  /// In en, this message translates to:
  /// **'Compress PDF'**
  String get toolCompressPdf;

  /// No description provided for @compressPdfHint.
  ///
  /// In en, this message translates to:
  /// **'Make a PDF smaller based on what’s inside'**
  String get compressPdfHint;

  /// No description provided for @compressPdfHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a PDF from Files. Toolix measures its pictures, fonts and structure, recommends a level and saves a smaller copy. Text stays sharp and selectable, and the original stays unchanged.'**
  String get compressPdfHelp;

  /// No description provided for @compressPdfWords.
  ///
  /// In en, this message translates to:
  /// **'compress shrink reduce smaller size optimize optimise email upload limit mb'**
  String get compressPdfWords;

  /// No description provided for @pdfInside.
  ///
  /// In en, this message translates to:
  /// **'What’s inside'**
  String get pdfInside;

  /// No description provided for @pdfPartImages.
  ///
  /// In en, this message translates to:
  /// **'Pictures'**
  String get pdfPartImages;

  /// No description provided for @pdfPartFonts.
  ///
  /// In en, this message translates to:
  /// **'Fonts'**
  String get pdfPartFonts;

  /// No description provided for @pdfPartOther.
  ///
  /// In en, this message translates to:
  /// **'Text and structure'**
  String get pdfPartOther;

  /// No description provided for @pdfImageCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No pictures} =1{1 picture} other{{count} pictures}}'**
  String pdfImageCount(int count);

  /// No description provided for @pdfSharpImages.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 picture is sharper than {dpi} DPI where it appears.} other{{count} pictures are sharper than {dpi} DPI where they appear.}}'**
  String pdfSharpImages(int count, int dpi);

  /// No description provided for @pdfSigned.
  ///
  /// In en, this message translates to:
  /// **'This PDF is signed. The compressed copy won’t keep a valid signature.'**
  String get pdfSigned;

  /// No description provided for @pdfLevel.
  ///
  /// In en, this message translates to:
  /// **'Compression level'**
  String get pdfLevel;

  /// No description provided for @pdfLevelLossless.
  ///
  /// In en, this message translates to:
  /// **'Lossless'**
  String get pdfLevelLossless;

  /// No description provided for @pdfLevelBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get pdfLevelBalanced;

  /// No description provided for @pdfLevelStrong.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get pdfLevelStrong;

  /// No description provided for @pdfLosslessInfo.
  ///
  /// In en, this message translates to:
  /// **'Every picture keeps every pixel. Data is packed tighter, and unused objects, page thumbnails and private editor data are removed.'**
  String get pdfLosslessInfo;

  /// No description provided for @pdfBalancedInfo.
  ///
  /// In en, this message translates to:
  /// **'Pictures keep up to {dpi} DPI where they appear and are saved as JPEG. Good for screens and everyday printing. Text and drawings stay sharp.'**
  String pdfBalancedInfo(int dpi);

  /// No description provided for @pdfStrongInfo.
  ///
  /// In en, this message translates to:
  /// **'Pictures keep up to {dpi} DPI with stronger JPEG compression. The smallest file, for sharing and reading on screens. Text and drawings stay sharp.'**
  String pdfStrongInfo(int dpi);

  /// No description provided for @pdfRecommended.
  ///
  /// In en, this message translates to:
  /// **'Recommended for this file: {level}'**
  String pdfRecommended(String level);

  /// No description provided for @pdfCompress.
  ///
  /// In en, this message translates to:
  /// **'Compress PDF'**
  String get pdfCompress;

  /// No description provided for @pdfCompressing.
  ///
  /// In en, this message translates to:
  /// **'Compressing…'**
  String get pdfCompressing;

  /// No description provided for @pdfCompressSaved.
  ///
  /// In en, this message translates to:
  /// **'{percent} smaller than the original ({size})'**
  String pdfCompressSaved(String percent, String size);

  /// No description provided for @pdfCompressNew.
  ///
  /// In en, this message translates to:
  /// **'Compress another PDF'**
  String get pdfCompressNew;

  /// No description provided for @pdfCompressNotSmaller.
  ///
  /// In en, this message translates to:
  /// **'This PDF is already compact at this level, so no copy was saved.'**
  String get pdfCompressNotSmaller;

  /// No description provided for @pdfTryStronger.
  ///
  /// In en, this message translates to:
  /// **'Try a stronger level.'**
  String get pdfTryStronger;

  /// No description provided for @pdfCompressLocked.
  ///
  /// In en, this message translates to:
  /// **'Encrypted PDFs can’t be compressed. Save an unprotected copy in another app, then try again.'**
  String get pdfCompressLocked;

  /// No description provided for @pdfCompressTooBig.
  ///
  /// In en, this message translates to:
  /// **'PDFs larger than {size} can’t be compressed.'**
  String pdfCompressTooBig(String size);

  /// No description provided for @pdfCompressTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This PDF needs more memory than is available.'**
  String get pdfCompressTooLarge;

  /// No description provided for @pdfCompressFailed.
  ///
  /// In en, this message translates to:
  /// **'The PDF couldn’t be compressed.'**
  String get pdfCompressFailed;

  /// No description provided for @reorderPdf.
  ///
  /// In en, this message translates to:
  /// **'Reorder PDF'**
  String get reorderPdf;

  /// No description provided for @toolReorderPdf.
  ///
  /// In en, this message translates to:
  /// **'Reorder PDF'**
  String get toolReorderPdf;

  /// No description provided for @reorderPdfHint.
  ///
  /// In en, this message translates to:
  /// **'Move, turn and delete pages'**
  String get reorderPdfHint;

  /// No description provided for @reorderPdfHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a PDF from Files. Drag pages into a new order, turn them or delete them, then save a new copy. Text, links and bookmarks stay, and the original stays unchanged.'**
  String get reorderPdfHelp;

  /// No description provided for @reorderPdfWords.
  ///
  /// In en, this message translates to:
  /// **'reorder rearrange organize organise sort order move pages rotate turn delete remove page arrange'**
  String get reorderPdfWords;

  /// No description provided for @pdfReorderKept.
  ///
  /// In en, this message translates to:
  /// **'{count} of {total} pages'**
  String pdfReorderKept(int count, int total);

  /// No description provided for @pdfReverse.
  ///
  /// In en, this message translates to:
  /// **'Reverse'**
  String get pdfReverse;

  /// No description provided for @pdfReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get pdfReset;

  /// No description provided for @pdfReorderTip.
  ///
  /// In en, this message translates to:
  /// **'Hold a page and drag it to move it. Tap a page to turn, move or delete it.'**
  String get pdfReorderTip;

  /// No description provided for @pdfTurnLeft.
  ///
  /// In en, this message translates to:
  /// **'Turn left'**
  String get pdfTurnLeft;

  /// No description provided for @pdfTurnRight.
  ///
  /// In en, this message translates to:
  /// **'Turn right'**
  String get pdfTurnRight;

  /// No description provided for @pdfMoveFirst.
  ///
  /// In en, this message translates to:
  /// **'Move to start'**
  String get pdfMoveFirst;

  /// No description provided for @pdfMoveEarlier.
  ///
  /// In en, this message translates to:
  /// **'Move back one'**
  String get pdfMoveEarlier;

  /// No description provided for @pdfMoveLater.
  ///
  /// In en, this message translates to:
  /// **'Move forward one'**
  String get pdfMoveLater;

  /// No description provided for @pdfMoveLast.
  ///
  /// In en, this message translates to:
  /// **'Move to end'**
  String get pdfMoveLast;

  /// No description provided for @pdfDeletePage.
  ///
  /// In en, this message translates to:
  /// **'Delete page'**
  String get pdfDeletePage;

  /// No description provided for @pdfLastPage.
  ///
  /// In en, this message translates to:
  /// **'The last page can’t be deleted'**
  String get pdfLastPage;

  /// No description provided for @pdfPageWas.
  ///
  /// In en, this message translates to:
  /// **'originally page {number}'**
  String pdfPageWas(int number);

  /// No description provided for @pdfPageTurned.
  ///
  /// In en, this message translates to:
  /// **'turned {degrees}°'**
  String pdfPageTurned(int degrees);

  /// No description provided for @pdfPageMoved.
  ///
  /// In en, this message translates to:
  /// **'{position} · was {page}'**
  String pdfPageMoved(int position, int page);

  /// No description provided for @pdfReorderSave.
  ///
  /// In en, this message translates to:
  /// **'Save new PDF'**
  String get pdfReorderSave;

  /// No description provided for @pdfReorderSaving.
  ///
  /// In en, this message translates to:
  /// **'Writing pages…'**
  String get pdfReorderSaving;

  /// No description provided for @pdfReorderUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Move, turn or delete a page to save a new copy.'**
  String get pdfReorderUnchanged;

  /// No description provided for @pdfReorderNew.
  ///
  /// In en, this message translates to:
  /// **'Reorder another PDF'**
  String get pdfReorderNew;

  /// No description provided for @pdfReorderSigned.
  ///
  /// In en, this message translates to:
  /// **'This PDF is signed. The new copy won’t keep a valid signature.'**
  String get pdfReorderSigned;

  /// No description provided for @pdfReorderLocked.
  ///
  /// In en, this message translates to:
  /// **'Encrypted PDFs can’t be reordered. Save an unprotected copy in another app, then try again.'**
  String get pdfReorderLocked;

  /// No description provided for @pdfReorderTooBig.
  ///
  /// In en, this message translates to:
  /// **'PDFs larger than {size} can’t be reordered.'**
  String pdfReorderTooBig(String size);

  /// No description provided for @pdfReorderTooMany.
  ///
  /// In en, this message translates to:
  /// **'PDFs with more than {count} pages can’t be reordered.'**
  String pdfReorderTooMany(int count);

  /// No description provided for @pdfReorderTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This PDF needs more memory than is available.'**
  String get pdfReorderTooLarge;

  /// No description provided for @pdfReorderFailed.
  ///
  /// In en, this message translates to:
  /// **'The new PDF couldn’t be saved.'**
  String get pdfReorderFailed;

  /// No description provided for @extractPdf.
  ///
  /// In en, this message translates to:
  /// **'Extract pages'**
  String get extractPdf;

  /// No description provided for @toolExtractPdf.
  ///
  /// In en, this message translates to:
  /// **'Extract pages'**
  String get toolExtractPdf;

  /// No description provided for @extractPdfHint.
  ///
  /// In en, this message translates to:
  /// **'Save chosen pages as a new PDF'**
  String get extractPdfHint;

  /// No description provided for @extractPdfHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a PDF from Files. Tap the pages you want, or type them, such as 1-3, 7. Then save them as a new PDF. Text, links and bookmarks to those pages stay, and the original stays unchanged.'**
  String get extractPdfHelp;

  /// No description provided for @extractPdfWords.
  ///
  /// In en, this message translates to:
  /// **'extract split pages select chosen specific some part range take out separate keep save'**
  String get extractPdfWords;

  /// No description provided for @pdfExtractRanges.
  ///
  /// In en, this message translates to:
  /// **'Pages, such as 1-3, 7'**
  String get pdfExtractRanges;

  /// No description provided for @pdfExtractTip.
  ///
  /// In en, this message translates to:
  /// **'Tap pages to choose them, or type page numbers and ranges.'**
  String get pdfExtractTip;

  /// No description provided for @pdfExtractInvalid.
  ///
  /// In en, this message translates to:
  /// **'Type page numbers and ranges, such as 1-3, 7.'**
  String get pdfExtractInvalid;

  /// No description provided for @pdfExtractOutOfRange.
  ///
  /// In en, this message translates to:
  /// **'This PDF has pages 1 to {count}.'**
  String pdfExtractOutOfRange(int count);

  /// No description provided for @pdfExtractNone.
  ///
  /// In en, this message translates to:
  /// **'Choose the pages to keep.'**
  String get pdfExtractNone;

  /// No description provided for @pdfExtractEvery.
  ///
  /// In en, this message translates to:
  /// **'Every page is chosen. Leave some out to extract the rest.'**
  String get pdfExtractEvery;

  /// No description provided for @pdfExtractSave.
  ///
  /// In en, this message translates to:
  /// **'Extract pages'**
  String get pdfExtractSave;

  /// No description provided for @pdfExtractNew.
  ///
  /// In en, this message translates to:
  /// **'Extract from another PDF'**
  String get pdfExtractNew;

  /// No description provided for @pdfExtractLocked.
  ///
  /// In en, this message translates to:
  /// **'Pages can’t be extracted from encrypted PDFs. Save an unprotected copy in another app, then try again.'**
  String get pdfExtractLocked;

  /// No description provided for @pdfExtractTooBig.
  ///
  /// In en, this message translates to:
  /// **'Pages can’t be extracted from PDFs larger than {size}.'**
  String pdfExtractTooBig(String size);

  /// No description provided for @pdfExtractTooMany.
  ///
  /// In en, this message translates to:
  /// **'Pages can’t be extracted from PDFs with more than {count} pages.'**
  String pdfExtractTooMany(int count);

  /// No description provided for @protectPdf.
  ///
  /// In en, this message translates to:
  /// **'Protect PDF'**
  String get protectPdf;

  /// No description provided for @toolProtectPdf.
  ///
  /// In en, this message translates to:
  /// **'Protect PDF'**
  String get toolProtectPdf;

  /// No description provided for @protectPdfHint.
  ///
  /// In en, this message translates to:
  /// **'Add a password to open a PDF'**
  String get protectPdfHint;

  /// No description provided for @protectPdfHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a PDF from Files and set a password. Toolix saves a copy encrypted with AES-256 that opens only with that password. Pages, text, links and bookmarks stay, and the original stays unchanged.'**
  String get protectPdfHelp;

  /// No description provided for @protectPdfWords.
  ///
  /// In en, this message translates to:
  /// **'protect password lock encrypt encryption secure aes secret private add password'**
  String get protectPdfWords;

  /// No description provided for @pdfPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get pdfPassword;

  /// No description provided for @pdfPasswordConfirm.
  ///
  /// In en, this message translates to:
  /// **'Type the password again'**
  String get pdfPasswordConfirm;

  /// No description provided for @pdfPasswordShow.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get pdfPasswordShow;

  /// No description provided for @pdfPasswordHide.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get pdfPasswordHide;

  /// No description provided for @pdfPasswordRules.
  ///
  /// In en, this message translates to:
  /// **'At least {count} characters. Letters in any language, digits, symbols and spaces all count.'**
  String pdfPasswordRules(int count);

  /// No description provided for @pdfPasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least {count} characters.'**
  String pdfPasswordTooShort(int count);

  /// No description provided for @pdfPasswordTooLong.
  ///
  /// In en, this message translates to:
  /// **'This password is too long. Use fewer characters.'**
  String get pdfPasswordTooLong;

  /// No description provided for @pdfPasswordInvisible.
  ///
  /// In en, this message translates to:
  /// **'Remove line breaks and tabs from the password.'**
  String get pdfPasswordInvisible;

  /// No description provided for @pdfPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'The passwords don’t match.'**
  String get pdfPasswordMismatch;

  /// No description provided for @pdfPasswordWarning.
  ///
  /// In en, this message translates to:
  /// **'Keep this password safe. Without it the protected copy can’t be opened, and Toolix can’t recover it.'**
  String get pdfPasswordWarning;

  /// No description provided for @pdfProtectSigned.
  ///
  /// In en, this message translates to:
  /// **'This PDF is signed. The protected copy won’t keep a valid signature.'**
  String get pdfProtectSigned;

  /// No description provided for @pdfProtectSave.
  ///
  /// In en, this message translates to:
  /// **'Protect PDF'**
  String get pdfProtectSave;

  /// No description provided for @pdfProtectSaving.
  ///
  /// In en, this message translates to:
  /// **'Encrypting the PDF…'**
  String get pdfProtectSaving;

  /// No description provided for @pdfProtectDone.
  ///
  /// In en, this message translates to:
  /// **'Encrypted with AES-256. It opens only with the password.'**
  String get pdfProtectDone;

  /// No description provided for @pdfProtectNew.
  ///
  /// In en, this message translates to:
  /// **'Protect another PDF'**
  String get pdfProtectNew;

  /// No description provided for @pdfProtectLocked.
  ///
  /// In en, this message translates to:
  /// **'This PDF is already protected or encrypted.'**
  String get pdfProtectLocked;

  /// No description provided for @pdfProtectTooBig.
  ///
  /// In en, this message translates to:
  /// **'PDFs larger than {size} can’t be protected.'**
  String pdfProtectTooBig(String size);

  /// No description provided for @pdfProtectFailed.
  ///
  /// In en, this message translates to:
  /// **'The protected PDF couldn’t be saved.'**
  String get pdfProtectFailed;

  /// No description provided for @unlockPdf.
  ///
  /// In en, this message translates to:
  /// **'Unlock PDF'**
  String get unlockPdf;

  /// No description provided for @toolUnlockPdf.
  ///
  /// In en, this message translates to:
  /// **'Unlock PDF'**
  String get toolUnlockPdf;

  /// No description provided for @unlockPdfHint.
  ///
  /// In en, this message translates to:
  /// **'Remove a PDF\'s password'**
  String get unlockPdfHint;

  /// No description provided for @unlockPdfHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a protected PDF from Files and type its password. Toolix saves a copy that opens without a password and without printing or copying restrictions. Pages, text, links and bookmarks stay, and the original stays unchanged.'**
  String get unlockPdfHelp;

  /// No description provided for @unlockPdfWords.
  ///
  /// In en, this message translates to:
  /// **'unlock remove password decrypt decryption unprotect open restrictions permissions print copy owner password'**
  String get unlockPdfWords;

  /// No description provided for @pdfUnlockNeedsPassword.
  ///
  /// In en, this message translates to:
  /// **'Opens only with a password · {cipher}'**
  String pdfUnlockNeedsPassword(String cipher);

  /// No description provided for @pdfUnlockRestricted.
  ///
  /// In en, this message translates to:
  /// **'Opens without a password, with restrictions on printing, copying or editing · {cipher}'**
  String pdfUnlockRestricted(String cipher);

  /// No description provided for @pdfUnlockRc4.
  ///
  /// In en, this message translates to:
  /// **'RC4 {bits}-bit'**
  String pdfUnlockRc4(int bits);

  /// No description provided for @pdfUnlockNoPassword.
  ///
  /// In en, this message translates to:
  /// **'No password is needed. The copy will open anywhere without printing, copying or editing restrictions.'**
  String get pdfUnlockNoPassword;

  /// No description provided for @pdfUnlockPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Type the password that opens this PDF. Its owner password also works.'**
  String get pdfUnlockPasswordHint;

  /// No description provided for @pdfUnlockWrong.
  ///
  /// In en, this message translates to:
  /// **'That password doesn’t open this PDF.'**
  String get pdfUnlockWrong;

  /// No description provided for @pdfUnlockSigned.
  ///
  /// In en, this message translates to:
  /// **'This PDF is signed. The unlocked copy won’t keep a valid signature.'**
  String get pdfUnlockSigned;

  /// No description provided for @pdfUnlockSave.
  ///
  /// In en, this message translates to:
  /// **'Remove password'**
  String get pdfUnlockSave;

  /// No description provided for @pdfUnlockSaveRestricted.
  ///
  /// In en, this message translates to:
  /// **'Remove restrictions'**
  String get pdfUnlockSaveRestricted;

  /// No description provided for @pdfUnlockSaving.
  ///
  /// In en, this message translates to:
  /// **'Decrypting the PDF…'**
  String get pdfUnlockSaving;

  /// No description provided for @pdfUnlockDone.
  ///
  /// In en, this message translates to:
  /// **'Saved without a password or restrictions.'**
  String get pdfUnlockDone;

  /// No description provided for @pdfUnlockNew.
  ///
  /// In en, this message translates to:
  /// **'Unlock another PDF'**
  String get pdfUnlockNew;

  /// No description provided for @pdfUnlockNotProtected.
  ///
  /// In en, this message translates to:
  /// **'This PDF isn’t protected, so there’s nothing to remove.'**
  String get pdfUnlockNotProtected;

  /// No description provided for @pdfUnlockUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This PDF is damaged or protected in a way Toolix can’t open, such as with a certificate.'**
  String get pdfUnlockUnsupported;

  /// No description provided for @pdfUnlockTooBig.
  ///
  /// In en, this message translates to:
  /// **'PDFs larger than {size} can’t be unlocked.'**
  String pdfUnlockTooBig(String size);

  /// No description provided for @pdfUnlockFailed.
  ///
  /// In en, this message translates to:
  /// **'The unlocked PDF couldn’t be saved.'**
  String get pdfUnlockFailed;

  /// No description provided for @categoryAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get categoryAudio;

  /// No description provided for @audioTrim.
  ///
  /// In en, this message translates to:
  /// **'Trim audio'**
  String get audioTrim;

  /// No description provided for @audioTrimHint.
  ///
  /// In en, this message translates to:
  /// **'Keep one part of a song or recording'**
  String get audioTrimHint;

  /// No description provided for @audioTrimWords.
  ///
  /// In en, this message translates to:
  /// **'trim cut shorten split ringtone song music voice recording mp3 m4a wav aac'**
  String get audioTrimWords;

  /// No description provided for @audioTrimHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a sound file from Files, then pick the part to keep. Your original stays unchanged.'**
  String get audioTrimHelp;

  /// No description provided for @audioPick.
  ///
  /// In en, this message translates to:
  /// **'Choose audio file'**
  String get audioPick;

  /// No description provided for @audioPickAnother.
  ///
  /// In en, this message translates to:
  /// **'Choose another file'**
  String get audioPickAnother;

  /// No description provided for @audioReading.
  ///
  /// In en, this message translates to:
  /// **'Reading the sound…'**
  String get audioReading;

  /// No description provided for @audioPart.
  ///
  /// In en, this message translates to:
  /// **'Part to keep'**
  String get audioPart;

  /// No description provided for @audioStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get audioStart;

  /// No description provided for @audioEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get audioEnd;

  /// No description provided for @audioLength.
  ///
  /// In en, this message translates to:
  /// **'Length: {time}'**
  String audioLength(String time);

  /// No description provided for @audioStartEarlier.
  ///
  /// In en, this message translates to:
  /// **'Start 0.1 s earlier'**
  String get audioStartEarlier;

  /// No description provided for @audioStartLater.
  ///
  /// In en, this message translates to:
  /// **'Start 0.1 s later'**
  String get audioStartLater;

  /// No description provided for @audioEndEarlier.
  ///
  /// In en, this message translates to:
  /// **'End 0.1 s earlier'**
  String get audioEndEarlier;

  /// No description provided for @audioEndLater.
  ///
  /// In en, this message translates to:
  /// **'End 0.1 s later'**
  String get audioEndLater;

  /// No description provided for @audioPlay.
  ///
  /// In en, this message translates to:
  /// **'Play this part'**
  String get audioPlay;

  /// No description provided for @audioStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get audioStop;

  /// No description provided for @audioZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get audioZoomIn;

  /// No description provided for @audioZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get audioZoomOut;

  /// No description provided for @audioWhole.
  ///
  /// In en, this message translates to:
  /// **'Drag the start or end to choose a part.'**
  String get audioWhole;

  /// No description provided for @audioTrimMp3Info.
  ///
  /// In en, this message translates to:
  /// **'The MP3 is cut without re-encoding, so quality is unchanged. The cut can be up to 0.1 s off.'**
  String get audioTrimMp3Info;

  /// No description provided for @audioTrimInfo.
  ///
  /// In en, this message translates to:
  /// **'Title, artist and cover aren’t copied. Keep this screen open until saving finishes.'**
  String get audioTrimInfo;

  /// No description provided for @audioTrimAction.
  ///
  /// In en, this message translates to:
  /// **'Save this part'**
  String get audioTrimAction;

  /// No description provided for @audioTrimming.
  ///
  /// In en, this message translates to:
  /// **'Trimming audio…'**
  String get audioTrimming;

  /// No description provided for @audioTrimNew.
  ///
  /// In en, this message translates to:
  /// **'Trim another file'**
  String get audioTrimNew;

  /// No description provided for @audioShare.
  ///
  /// In en, this message translates to:
  /// **'Share audio'**
  String get audioShare;

  /// No description provided for @audioRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent audio'**
  String get audioRecent;

  /// No description provided for @audioTrimFailed.
  ///
  /// In en, this message translates to:
  /// **'This part couldn’t be saved. Try another format or file.'**
  String get audioTrimFailed;

  /// No description provided for @audioNoSound.
  ///
  /// In en, this message translates to:
  /// **'This file has no sound. Choose another one.'**
  String get audioNoSound;

  /// No description provided for @audioTooShort.
  ///
  /// In en, this message translates to:
  /// **'This file is too short to trim.'**
  String get audioTooShort;

  /// No description provided for @audioUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This sound can’t be read. It may be damaged, protected or in a format this device doesn’t support.'**
  String get audioUnsupported;

  /// No description provided for @audioPlayFailed.
  ///
  /// In en, this message translates to:
  /// **'This part couldn’t be played.'**
  String get audioPlayFailed;

  /// No description provided for @audioReaderMissing.
  ///
  /// In en, this message translates to:
  /// **'The audio reader is missing from this build. Update and reopen the app.'**
  String get audioReaderMissing;

  /// No description provided for @audioConvert.
  ///
  /// In en, this message translates to:
  /// **'Convert audio'**
  String get audioConvert;

  /// No description provided for @audioConvertHint.
  ///
  /// In en, this message translates to:
  /// **'Change songs and recordings to MP3, M4A or WAV'**
  String get audioConvertHint;

  /// No description provided for @audioConvertWords.
  ///
  /// In en, this message translates to:
  /// **'audio converter convert change format mp3 aac m4a wav flac ogg song music voice recording bitrate several files'**
  String get audioConvertWords;

  /// No description provided for @audioConvertHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose up to {limit} sound files from Files. Each one gets its own copy, and your originals stay unchanged.'**
  String audioConvertHelp(int limit);

  /// No description provided for @audioPickMany.
  ///
  /// In en, this message translates to:
  /// **'Choose audio files'**
  String get audioPickMany;

  /// No description provided for @audioAddMore.
  ///
  /// In en, this message translates to:
  /// **'Add files'**
  String get audioAddMore;

  /// No description provided for @audioRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove this file'**
  String get audioRemove;

  /// No description provided for @audioCount.
  ///
  /// In en, this message translates to:
  /// **'{count} of {limit} files'**
  String audioCount(int count, int limit);

  /// No description provided for @audioFull.
  ///
  /// In en, this message translates to:
  /// **'You can convert up to {limit} files at a time.'**
  String audioFull(int limit);

  /// No description provided for @audioLimited.
  ///
  /// In en, this message translates to:
  /// **'Only the first {limit} files were added.'**
  String audioLimited(int limit);

  /// No description provided for @audioConvertSize.
  ///
  /// In en, this message translates to:
  /// **'{format}, about {size}'**
  String audioConvertSize(String format, String size);

  /// No description provided for @audioConvertMp3Info.
  ///
  /// In en, this message translates to:
  /// **'MP3 plays almost everywhere. The sound is encoded again, so quality can drop slightly.'**
  String get audioConvertMp3Info;

  /// No description provided for @audioConvertM4aInfo.
  ///
  /// In en, this message translates to:
  /// **'M4A holds AAC sound, which sounds better than MP3 at the same size.'**
  String get audioConvertM4aInfo;

  /// No description provided for @audioConvertWavInfo.
  ///
  /// In en, this message translates to:
  /// **'WAV is uncompressed 16-bit sound for editing apps. Files are large, and quality doesn’t improve.'**
  String get audioConvertWavInfo;

  /// No description provided for @audioKeepAac.
  ///
  /// In en, this message translates to:
  /// **'Copy AAC sound without re-encoding'**
  String get audioKeepAac;

  /// No description provided for @audioQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get audioQuality;

  /// No description provided for @audioQualitySmall.
  ///
  /// In en, this message translates to:
  /// **'Small file'**
  String get audioQualitySmall;

  /// No description provided for @audioQualityBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get audioQualityBalanced;

  /// No description provided for @audioQualityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get audioQualityHigh;

  /// No description provided for @audioQualityInfo.
  ///
  /// In en, this message translates to:
  /// **'{rate} kbps for stereo and half that for mono. Sound with a low sample rate gets less.'**
  String audioQualityInfo(int rate);

  /// No description provided for @audioConvertInfo.
  ///
  /// In en, this message translates to:
  /// **'Title, artist and cover aren’t copied. Keep this screen open until all files are done.'**
  String get audioConvertInfo;

  /// No description provided for @audioConvertAction.
  ///
  /// In en, this message translates to:
  /// **'Convert and save'**
  String get audioConvertAction;

  /// No description provided for @audioConverting.
  ///
  /// In en, this message translates to:
  /// **'File {index} of {total}…'**
  String audioConverting(int index, int total);

  /// No description provided for @audioConvertingThis.
  ///
  /// In en, this message translates to:
  /// **'Converting…'**
  String get audioConvertingThis;

  /// No description provided for @audioNotConverted.
  ///
  /// In en, this message translates to:
  /// **'Not converted'**
  String get audioNotConverted;

  /// No description provided for @audioConvertStopped.
  ///
  /// In en, this message translates to:
  /// **'Cancelled. The copies that finished were saved.'**
  String get audioConvertStopped;

  /// No description provided for @audioConvertNew.
  ///
  /// In en, this message translates to:
  /// **'Convert other files'**
  String get audioConvertNew;

  /// No description provided for @audioConvertFailed.
  ///
  /// In en, this message translates to:
  /// **'This file couldn’t be converted. Try another format.'**
  String get audioConvertFailed;

  /// No description provided for @audioConvertTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This sound is too long for this format. Choose M4A.'**
  String get audioConvertTooLarge;

  /// No description provided for @audioConvertChannels.
  ///
  /// In en, this message translates to:
  /// **'MP3 holds mono or stereo only. Choose M4A or WAV for this file.'**
  String get audioConvertChannels;

  /// No description provided for @licenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get licenses;

  /// No description provided for @licensesHint.
  ///
  /// In en, this message translates to:
  /// **'The libraries inside Toolix, including the LAME MP3 encoder'**
  String get licensesHint;

  /// No description provided for @audioConvertSurround.
  ///
  /// In en, this message translates to:
  /// **'Surround sound may be saved as stereo.'**
  String get audioConvertSurround;

  /// No description provided for @audioMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge audio'**
  String get audioMerge;

  /// No description provided for @audioMergeHint.
  ///
  /// In en, this message translates to:
  /// **'Join songs and recordings in the order you choose'**
  String get audioMergeHint;

  /// No description provided for @audioMergeWords.
  ///
  /// In en, this message translates to:
  /// **'audio merger merge join combine stitch concatenate songs music voice recordings mp3 aac m4a wav'**
  String get audioMergeWords;

  /// No description provided for @audioMergeHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose 2 to {limit} sound files from Files to join them into one. They can have different formats. Your originals stay unchanged.'**
  String audioMergeHelp(int limit);

  /// No description provided for @audioMergeSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file · {length}} other{{count} files · {length}}}'**
  String audioMergeSummary(int count, String length);

  /// No description provided for @audioMergeOrder.
  ///
  /// In en, this message translates to:
  /// **'Files play from top to bottom. Hold a file or drag its handle to move it.'**
  String get audioMergeOrder;

  /// No description provided for @audioPosition.
  ///
  /// In en, this message translates to:
  /// **'File {index}'**
  String audioPosition(int index);

  /// No description provided for @audioMergeFull.
  ///
  /// In en, this message translates to:
  /// **'You can merge up to {limit} files at a time.'**
  String audioMergeFull(int limit);

  /// No description provided for @audioMergeNeedMore.
  ///
  /// In en, this message translates to:
  /// **'Add at least one more file to merge.'**
  String get audioMergeNeedMore;

  /// No description provided for @audioGap.
  ///
  /// In en, this message translates to:
  /// **'Silence between files'**
  String get audioGap;

  /// No description provided for @audioGapNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get audioGapNone;

  /// No description provided for @audioGapSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String audioGapSeconds(num seconds);

  /// No description provided for @audioLevel.
  ///
  /// In en, this message translates to:
  /// **'Even out the volume'**
  String get audioLevel;

  /// No description provided for @audioLevelInfo.
  ///
  /// In en, this message translates to:
  /// **'Brings quiet and loud files closer together without distortion. Merging takes longer.'**
  String get audioLevelInfo;

  /// No description provided for @audioMergeInfo.
  ///
  /// In en, this message translates to:
  /// **'The sound is encoded again. Titles, artists and covers aren’t copied. Keep this screen open until saving finishes.'**
  String get audioMergeInfo;

  /// No description provided for @audioMergeSize.
  ///
  /// In en, this message translates to:
  /// **'The merged file will be about {size}.'**
  String audioMergeSize(String size);

  /// No description provided for @audioMergeAction.
  ///
  /// In en, this message translates to:
  /// **'Merge and save'**
  String get audioMergeAction;

  /// No description provided for @audioMerging.
  ///
  /// In en, this message translates to:
  /// **'Merging audio…'**
  String get audioMerging;

  /// No description provided for @audioMergeNew.
  ///
  /// In en, this message translates to:
  /// **'Merge other files'**
  String get audioMergeNew;

  /// No description provided for @audioMergeFailed.
  ///
  /// In en, this message translates to:
  /// **'These files couldn’t be merged. Try another format or fewer files.'**
  String get audioMergeFailed;

  /// No description provided for @audioMergeFileFailed.
  ///
  /// In en, this message translates to:
  /// **'“{name}” couldn’t be read to the end. Remove it and try again.'**
  String audioMergeFileFailed(String name);

  /// No description provided for @audioMergeTooLong.
  ///
  /// In en, this message translates to:
  /// **'The merged sound would be too long. Remove some files.'**
  String get audioMergeTooLong;

  /// No description provided for @audioMergeSurround.
  ///
  /// In en, this message translates to:
  /// **'Surround sound can’t be merged. Choose mono or stereo files.'**
  String get audioMergeSurround;

  /// No description provided for @categoryDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get categoryDownloads;

  /// No description provided for @fileDownloader.
  ///
  /// In en, this message translates to:
  /// **'File downloader'**
  String get fileDownloader;

  /// No description provided for @toolFileDownloader.
  ///
  /// In en, this message translates to:
  /// **'Download file'**
  String get toolFileDownloader;

  /// No description provided for @fileDownloaderHint.
  ///
  /// In en, this message translates to:
  /// **'Save a file from its direct link'**
  String get fileDownloaderHint;

  /// No description provided for @fileDownloaderWords.
  ///
  /// In en, this message translates to:
  /// **'downloader save link url web zip'**
  String get fileDownloaderWords;

  /// No description provided for @videoDownloader.
  ///
  /// In en, this message translates to:
  /// **'Video downloader'**
  String get videoDownloader;

  /// No description provided for @toolVideoDownloader.
  ///
  /// In en, this message translates to:
  /// **'Download video'**
  String get toolVideoDownloader;

  /// No description provided for @videoDownloaderHint.
  ///
  /// In en, this message translates to:
  /// **'Save videos you have permission to keep'**
  String get videoDownloaderHint;

  /// No description provided for @videoDownloaderWords.
  ///
  /// In en, this message translates to:
  /// **'downloader save clip movie link url web page mp4 webm'**
  String get videoDownloaderWords;

  /// No description provided for @dlLink.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get dlLink;

  /// No description provided for @dlPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get dlPaste;

  /// No description provided for @dlPasteEmpty.
  ///
  /// In en, this message translates to:
  /// **'There is no text to paste.'**
  String get dlPasteEmpty;

  /// No description provided for @dlCheckFile.
  ///
  /// In en, this message translates to:
  /// **'Check link'**
  String get dlCheckFile;

  /// No description provided for @dlCheckVideo.
  ///
  /// In en, this message translates to:
  /// **'Find videos'**
  String get dlCheckVideo;

  /// No description provided for @dlCheckingFile.
  ///
  /// In en, this message translates to:
  /// **'Checking the link…'**
  String get dlCheckingFile;

  /// No description provided for @dlCheckingVideo.
  ///
  /// In en, this message translates to:
  /// **'Looking for videos…'**
  String get dlCheckingVideo;

  /// No description provided for @dlHelpFile.
  ///
  /// In en, this message translates to:
  /// **'Paste a direct link to a file. You see its name and size before anything is saved.'**
  String get dlHelpFile;

  /// No description provided for @dlHelpVideo.
  ///
  /// In en, this message translates to:
  /// **'Paste a link to a video file, or to a page that openly offers one. Protected and streaming-only videos can’t be saved.'**
  String get dlHelpVideo;

  /// No description provided for @dlEmptyLink.
  ///
  /// In en, this message translates to:
  /// **'Enter or paste a link.'**
  String get dlEmptyLink;

  /// No description provided for @dlInvalidLink.
  ///
  /// In en, this message translates to:
  /// **'This doesn’t look like a web link.'**
  String get dlInvalidLink;

  /// No description provided for @dlRestricted.
  ///
  /// In en, this message translates to:
  /// **'This site doesn’t allow saving its content, so Toolix won’t download from it.'**
  String get dlRestricted;

  /// No description provided for @dlPermission.
  ///
  /// In en, this message translates to:
  /// **'I own these videos or have permission to save them'**
  String get dlPermission;

  /// No description provided for @dlDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get dlDownload;

  /// No description provided for @dlFound.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 video found} other{{count} videos found}}'**
  String dlFound(int count);

  /// No description provided for @dlDownloadNamed.
  ///
  /// In en, this message translates to:
  /// **'Download {name}'**
  String dlDownloadNamed(String name);

  /// No description provided for @dlUnknownSize.
  ///
  /// In en, this message translates to:
  /// **'Size unknown'**
  String get dlUnknownSize;

  /// No description provided for @dlActive.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get dlActive;

  /// No description provided for @dlRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent downloads'**
  String get dlRecent;

  /// No description provided for @dlWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting to start…'**
  String get dlWaiting;

  /// No description provided for @dlRunning.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get dlRunning;

  /// No description provided for @dlPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get dlPaused;

  /// No description provided for @dlRetrying.
  ///
  /// In en, this message translates to:
  /// **'Connection lost. Trying again soon…'**
  String get dlRetrying;

  /// No description provided for @dlSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get dlSaving;

  /// No description provided for @dlPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get dlPause;

  /// No description provided for @dlResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get dlResume;

  /// No description provided for @dlDismiss.
  ///
  /// In en, this message translates to:
  /// **'Remove from list'**
  String get dlDismiss;

  /// No description provided for @dlOf.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String dlOf(String done, String total);

  /// No description provided for @dlSpeed.
  ///
  /// In en, this message translates to:
  /// **'{size}/s'**
  String dlSpeed(String size);

  /// No description provided for @dlLeft.
  ///
  /// In en, this message translates to:
  /// **'{time} left'**
  String dlLeft(String time);

  /// No description provided for @dlNoResume.
  ///
  /// In en, this message translates to:
  /// **'This server can’t continue a stopped download, so pausing isn’t available.'**
  String get dlNoResume;

  /// No description provided for @dlSaveToDevice.
  ///
  /// In en, this message translates to:
  /// **'Save to device'**
  String get dlSaveToDevice;

  /// No description provided for @dlSavedToDevice.
  ///
  /// In en, this message translates to:
  /// **'Saved to the place you chose.'**
  String get dlSavedToDevice;

  /// No description provided for @dlSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save this file to the device.'**
  String get dlSaveFailed;

  /// No description provided for @dlShare.
  ///
  /// In en, this message translates to:
  /// **'Share file'**
  String get dlShare;

  /// No description provided for @dlPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Your device connects straight to the site in the link, only over HTTPS. Downloads continue when you leave Toolix. Download only what you own or have permission to save.'**
  String get dlPrivacy;

  /// No description provided for @dlOffline.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reach this site. Check the link and your connection.'**
  String get dlOffline;

  /// No description provided for @dlInsecure.
  ///
  /// In en, this message translates to:
  /// **'This site has no trusted HTTPS connection, so Toolix won’t download from it.'**
  String get dlInsecure;

  /// No description provided for @dlNotFound.
  ///
  /// In en, this message translates to:
  /// **'There is nothing at this link anymore.'**
  String get dlNotFound;

  /// No description provided for @dlDenied.
  ///
  /// In en, this message translates to:
  /// **'This site refused. The link may need a sign-in or may have expired.'**
  String get dlDenied;

  /// No description provided for @dlServer.
  ///
  /// In en, this message translates to:
  /// **'The site had a problem. Try again later.'**
  String get dlServer;

  /// No description provided for @dlWebPage.
  ///
  /// In en, this message translates to:
  /// **'This link opens a web page, not a file. Copy the link of the file’s own download button.'**
  String get dlWebPage;

  /// No description provided for @dlNoVideo.
  ///
  /// In en, this message translates to:
  /// **'No openly offered video file was found on this page.'**
  String get dlNoVideo;

  /// No description provided for @dlStreaming.
  ///
  /// In en, this message translates to:
  /// **'This video is only offered as a stream, which can’t be saved.'**
  String get dlStreaming;

  /// No description provided for @dlNotVideo.
  ///
  /// In en, this message translates to:
  /// **'This link doesn’t lead to a supported video.'**
  String get dlNotVideo;

  /// No description provided for @dlIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The file didn’t match the size the site announced, so it wasn’t saved.'**
  String get dlIncomplete;

  /// No description provided for @dlFailed.
  ///
  /// In en, this message translates to:
  /// **'This download didn’t work. Try again.'**
  String get dlFailed;

  /// No description provided for @dlNoticeRunning.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get dlNoticeRunning;

  /// No description provided for @dlNoticeComplete.
  ///
  /// In en, this message translates to:
  /// **'Download finished'**
  String get dlNoticeComplete;

  /// No description provided for @dlNoticeFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed'**
  String get dlNoticeFailed;

  /// No description provided for @dlNoticePaused.
  ///
  /// In en, this message translates to:
  /// **'Download paused'**
  String get dlNoticePaused;

  /// No description provided for @categoryUtilities.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get categoryUtilities;

  /// No description provided for @passwordTool.
  ///
  /// In en, this message translates to:
  /// **'Password generator'**
  String get passwordTool;

  /// No description provided for @toolPassword.
  ///
  /// In en, this message translates to:
  /// **'Passwords'**
  String get toolPassword;

  /// No description provided for @passwordHint.
  ///
  /// In en, this message translates to:
  /// **'Strong random passwords'**
  String get passwordHint;

  /// No description provided for @passwordWords.
  ///
  /// In en, this message translates to:
  /// **'password generator random secure strong passcode'**
  String get passwordWords;

  /// No description provided for @colorTool.
  ///
  /// In en, this message translates to:
  /// **'Color picker'**
  String get colorTool;

  /// No description provided for @colorHint.
  ///
  /// In en, this message translates to:
  /// **'HEX, RGB and HSL codes'**
  String get colorHint;

  /// No description provided for @colorWords.
  ///
  /// In en, this message translates to:
  /// **'colour picker hex rgb hsl code css design'**
  String get colorWords;

  /// No description provided for @dateTool.
  ///
  /// In en, this message translates to:
  /// **'Date calculator'**
  String get dateTool;

  /// No description provided for @dateHint.
  ///
  /// In en, this message translates to:
  /// **'Time between two dates'**
  String get dateHint;

  /// No description provided for @dateWords.
  ///
  /// In en, this message translates to:
  /// **'calculator difference days weeks between duration count calendar hijri gregorian convert'**
  String get dateWords;

  /// No description provided for @ageTool.
  ///
  /// In en, this message translates to:
  /// **'Age calculator'**
  String get ageTool;

  /// No description provided for @ageHint.
  ///
  /// In en, this message translates to:
  /// **'Hijri and Gregorian, with the weekday of birth'**
  String get ageHint;

  /// No description provided for @ageWords.
  ///
  /// In en, this message translates to:
  /// **'calculator birthday birth born old years hijri'**
  String get ageWords;

  /// No description provided for @uuidTool.
  ///
  /// In en, this message translates to:
  /// **'UUID generator'**
  String get uuidTool;

  /// No description provided for @uuidHint.
  ///
  /// In en, this message translates to:
  /// **'Create unique IDs'**
  String get uuidHint;

  /// No description provided for @uuidWords.
  ///
  /// In en, this message translates to:
  /// **'uuid guid unique identifier generator v4 v7'**
  String get uuidWords;

  /// No description provided for @pwNew.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get pwNew;

  /// No description provided for @pwCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy password'**
  String get pwCopy;

  /// No description provided for @pwCopied.
  ///
  /// In en, this message translates to:
  /// **'Password copied'**
  String get pwCopied;

  /// No description provided for @pwCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'The password couldn’t be copied. Try again.'**
  String get pwCopyFailed;

  /// No description provided for @pwYours.
  ///
  /// In en, this message translates to:
  /// **'Generated password'**
  String get pwYours;

  /// No description provided for @pwLength.
  ///
  /// In en, this message translates to:
  /// **'Length: {count}'**
  String pwLength(int count);

  /// No description provided for @pwLengthLabel.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get pwLengthLabel;

  /// No description provided for @pwUpper.
  ///
  /// In en, this message translates to:
  /// **'Capital letters (A–Z)'**
  String get pwUpper;

  /// No description provided for @pwLower.
  ///
  /// In en, this message translates to:
  /// **'Small letters (a–z)'**
  String get pwLower;

  /// No description provided for @pwDigits.
  ///
  /// In en, this message translates to:
  /// **'Numbers (0–9)'**
  String get pwDigits;

  /// No description provided for @pwSymbols.
  ///
  /// In en, this message translates to:
  /// **'Symbols (such as ! # %)'**
  String get pwSymbols;

  /// No description provided for @pwLookalikes.
  ///
  /// In en, this message translates to:
  /// **'Leave out look-alikes such as l, 1, O and 0'**
  String get pwLookalikes;

  /// No description provided for @pwWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get pwWeak;

  /// No description provided for @pwFair.
  ///
  /// In en, this message translates to:
  /// **'Fair'**
  String get pwFair;

  /// No description provided for @pwStrong.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get pwStrong;

  /// No description provided for @pwExcellent.
  ///
  /// In en, this message translates to:
  /// **'Very strong'**
  String get pwExcellent;

  /// No description provided for @pwStrength.
  ///
  /// In en, this message translates to:
  /// **'{strength} · {bits} bits of randomness'**
  String pwStrength(String strength, int bits);

  /// No description provided for @pwLonger.
  ///
  /// In en, this message translates to:
  /// **'Make it longer or add character types.'**
  String get pwLonger;

  /// No description provided for @pwPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Made on your device by the system’s secure generator. Toolix doesn’t save or send passwords, so keep this one in a password manager.'**
  String get pwPrivacy;

  /// No description provided for @uuidV4.
  ///
  /// In en, this message translates to:
  /// **'Random (v4)'**
  String get uuidV4;

  /// No description provided for @uuidV7.
  ///
  /// In en, this message translates to:
  /// **'By time (v7)'**
  String get uuidV7;

  /// No description provided for @uuidV4Hint.
  ///
  /// In en, this message translates to:
  /// **'Fully random. The usual choice.'**
  String get uuidV4Hint;

  /// No description provided for @uuidV7Hint.
  ///
  /// In en, this message translates to:
  /// **'Sorts by creation time, which suits database keys. Anyone with the ID can read that time.'**
  String get uuidV7Hint;

  /// No description provided for @uuidCount.
  ///
  /// In en, this message translates to:
  /// **'How many'**
  String get uuidCount;

  /// No description provided for @uuidUpper.
  ///
  /// In en, this message translates to:
  /// **'Capital letters'**
  String get uuidUpper;

  /// No description provided for @uuidNew.
  ///
  /// In en, this message translates to:
  /// **'Create new IDs'**
  String get uuidNew;

  /// No description provided for @uuidCopyAll.
  ///
  /// In en, this message translates to:
  /// **'Copy all'**
  String get uuidCopyAll;

  /// No description provided for @uuidCopied.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{ID copied} other{{count} IDs copied}}'**
  String uuidCopied(int count);

  /// No description provided for @uuidLocal.
  ///
  /// In en, this message translates to:
  /// **'Made on your device. Nothing is saved or sent.'**
  String get uuidLocal;

  /// No description provided for @colorField.
  ///
  /// In en, this message translates to:
  /// **'Color code'**
  String get colorField;

  /// No description provided for @colorFieldHelp.
  ///
  /// In en, this message translates to:
  /// **'Type #404040, #444, rgb(64, 64, 64) or hsl(0, 0%, 25%).'**
  String get colorFieldHelp;

  /// No description provided for @colorInvalid.
  ///
  /// In en, this message translates to:
  /// **'Not a HEX, RGB or HSL color.'**
  String get colorInvalid;

  /// No description provided for @colorHueName.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get colorHueName;

  /// No description provided for @colorSaturationName.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get colorSaturationName;

  /// No description provided for @colorBrightnessName.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get colorBrightnessName;

  /// No description provided for @colorNow.
  ///
  /// In en, this message translates to:
  /// **'Chosen color: {code}'**
  String colorNow(String code);

  /// No description provided for @dateFrom.
  ///
  /// In en, this message translates to:
  /// **'First date'**
  String get dateFrom;

  /// No description provided for @dateTo.
  ///
  /// In en, this message translates to:
  /// **'Second date'**
  String get dateTo;

  /// No description provided for @dateGregorian.
  ///
  /// In en, this message translates to:
  /// **'Gregorian'**
  String get dateGregorian;

  /// No description provided for @dateHijri.
  ///
  /// In en, this message translates to:
  /// **'Hijri'**
  String get dateHijri;

  /// No description provided for @dateDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get dateDay;

  /// No description provided for @dateMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get dateMonth;

  /// No description provided for @dateYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get dateYear;

  /// No description provided for @dateToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get dateToday;

  /// No description provided for @dateYearRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a year from {first} to {last}.'**
  String dateYearRange(int first, int last);

  /// No description provided for @dateInclude.
  ///
  /// In en, this message translates to:
  /// **'Count the last day too'**
  String get dateInclude;

  /// No description provided for @dateSwapped.
  ///
  /// In en, this message translates to:
  /// **'The first date is the later one. The difference is the same either way.'**
  String get dateSwapped;

  /// No description provided for @dateDifference.
  ///
  /// In en, this message translates to:
  /// **'Difference'**
  String get dateDifference;

  /// No description provided for @dateEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter both dates to see the difference.'**
  String get dateEmpty;

  /// No description provided for @dateYears.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 year} other{{count} years}}'**
  String dateYears(int count);

  /// No description provided for @dateMonths.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 month} other{{count} months}}'**
  String dateMonths(int count);

  /// No description provided for @dateWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 week} other{{count} weeks}}'**
  String dateWeeks(int count);

  /// No description provided for @dateDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String dateDays(int count);

  /// No description provided for @dateJoin.
  ///
  /// In en, this message translates to:
  /// **'{first}, {second}'**
  String dateJoin(String first, String second);

  /// No description provided for @dateInWeeks.
  ///
  /// In en, this message translates to:
  /// **'In weeks'**
  String get dateInWeeks;

  /// No description provided for @dateAh.
  ///
  /// In en, this message translates to:
  /// **'{date} AH'**
  String dateAh(String date);

  /// No description provided for @dateHijriNote.
  ///
  /// In en, this message translates to:
  /// **'Hijri dates follow the Umm al-Qura calendar, from 1300 to 1600 AH. A local moon sighting can differ by a day.'**
  String get dateHijriNote;

  /// No description provided for @ageBirth.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get ageBirth;

  /// No description provided for @ageEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter the date of birth to see the age.'**
  String get ageEmpty;

  /// No description provided for @ageFuture.
  ///
  /// In en, this message translates to:
  /// **'This date is in the future.'**
  String get ageFuture;

  /// No description provided for @ageNow.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get ageNow;

  /// No description provided for @ageGregorian.
  ///
  /// In en, this message translates to:
  /// **'Gregorian age'**
  String get ageGregorian;

  /// No description provided for @ageHijri.
  ///
  /// In en, this message translates to:
  /// **'Hijri age'**
  String get ageHijri;

  /// No description provided for @ageBorn.
  ///
  /// In en, this message translates to:
  /// **'Born on {weekday}'**
  String ageBorn(String weekday);

  /// No description provided for @ageTotal.
  ///
  /// In en, this message translates to:
  /// **'In total'**
  String get ageTotal;

  /// No description provided for @ageNext.
  ///
  /// In en, this message translates to:
  /// **'Next birthday'**
  String get ageNext;

  /// No description provided for @ageNextGregorian.
  ///
  /// In en, this message translates to:
  /// **'Gregorian'**
  String get ageNextGregorian;

  /// No description provided for @ageNextHijri.
  ///
  /// In en, this message translates to:
  /// **'Hijri'**
  String get ageNextHijri;

  /// No description provided for @ageToday.
  ///
  /// In en, this message translates to:
  /// **'Today is the birthday!'**
  String get ageToday;

  /// No description provided for @ageIn.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Tomorrow} other{In {count} days}}'**
  String ageIn(int count);

  /// No description provided for @ageLocal.
  ///
  /// In en, this message translates to:
  /// **'Worked out on your device. The date isn’t saved.'**
  String get ageLocal;

  /// No description provided for @hijriMonth1.
  ///
  /// In en, this message translates to:
  /// **'Muharram'**
  String get hijriMonth1;

  /// No description provided for @hijriMonth2.
  ///
  /// In en, this message translates to:
  /// **'Safar'**
  String get hijriMonth2;

  /// No description provided for @hijriMonth3.
  ///
  /// In en, this message translates to:
  /// **'Rabi I'**
  String get hijriMonth3;

  /// No description provided for @hijriMonth4.
  ///
  /// In en, this message translates to:
  /// **'Rabi II'**
  String get hijriMonth4;

  /// No description provided for @hijriMonth5.
  ///
  /// In en, this message translates to:
  /// **'Jumada I'**
  String get hijriMonth5;

  /// No description provided for @hijriMonth6.
  ///
  /// In en, this message translates to:
  /// **'Jumada II'**
  String get hijriMonth6;

  /// No description provided for @hijriMonth7.
  ///
  /// In en, this message translates to:
  /// **'Rajab'**
  String get hijriMonth7;

  /// No description provided for @hijriMonth8.
  ///
  /// In en, this message translates to:
  /// **'Shaban'**
  String get hijriMonth8;

  /// No description provided for @hijriMonth9.
  ///
  /// In en, this message translates to:
  /// **'Ramadan'**
  String get hijriMonth9;

  /// No description provided for @hijriMonth10.
  ///
  /// In en, this message translates to:
  /// **'Shawwal'**
  String get hijriMonth10;

  /// No description provided for @hijriMonth11.
  ///
  /// In en, this message translates to:
  /// **'Dhu al-Qadah'**
  String get hijriMonth11;

  /// No description provided for @hijriMonth12.
  ///
  /// In en, this message translates to:
  /// **'Dhu al-Hijjah'**
  String get hijriMonth12;

  /// No description provided for @categoryText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get categoryText;

  /// No description provided for @imageText.
  ///
  /// In en, this message translates to:
  /// **'Image to text'**
  String get imageText;

  /// No description provided for @imageTextHint.
  ///
  /// In en, this message translates to:
  /// **'Copy the words out of a photo'**
  String get imageTextHint;

  /// No description provided for @imageTextWords.
  ///
  /// In en, this message translates to:
  /// **'ocr text recognition scan scanner read extract words document receipt'**
  String get imageTextWords;

  /// No description provided for @imageTextHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose or take a photo with printed Arabic or English text. Toolix reads it on your device.'**
  String get imageTextHelp;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get takePhoto;

  /// No description provided for @imageTextRead.
  ///
  /// In en, this message translates to:
  /// **'Read the text'**
  String get imageTextRead;

  /// No description provided for @imageTextReading.
  ///
  /// In en, this message translates to:
  /// **'Reading the text…'**
  String get imageTextReading;

  /// No description provided for @imageTextFound.
  ///
  /// In en, this message translates to:
  /// **'Text found'**
  String get imageTextFound;

  /// No description provided for @imageTextLabel.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get imageTextLabel;

  /// No description provided for @imageTextCheck.
  ///
  /// In en, this message translates to:
  /// **'Check the text against the photo. Names, numbers and small print can be misread.'**
  String get imageTextCheck;

  /// No description provided for @imageTextCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy text'**
  String get imageTextCopy;

  /// No description provided for @imageTextCopied.
  ///
  /// In en, this message translates to:
  /// **'Text copied'**
  String get imageTextCopied;

  /// No description provided for @imageTextShare.
  ///
  /// In en, this message translates to:
  /// **'Share text'**
  String get imageTextShare;

  /// No description provided for @imageTextSave.
  ///
  /// In en, this message translates to:
  /// **'Save as a text file'**
  String get imageTextSave;

  /// No description provided for @imageTextRecent.
  ///
  /// In en, this message translates to:
  /// **'Saved text files'**
  String get imageTextRecent;

  /// No description provided for @ocrNoText.
  ///
  /// In en, this message translates to:
  /// **'No readable text found. Try a sharper, closer photo of printed text.'**
  String get ocrNoText;

  /// No description provided for @noCamera.
  ///
  /// In en, this message translates to:
  /// **'Can’t use the camera. Allow camera access in system settings, or choose a photo instead.'**
  String get noCamera;

  /// No description provided for @speech.
  ///
  /// In en, this message translates to:
  /// **'Text to speech'**
  String get speech;

  /// No description provided for @speechHint.
  ///
  /// In en, this message translates to:
  /// **'Listen to a text or save it as audio'**
  String get speechHint;

  /// No description provided for @speechWords.
  ///
  /// In en, this message translates to:
  /// **'tts text to speech read aloud voice speak narrate listen audio mp3'**
  String get speechWords;

  /// No description provided for @speechText.
  ///
  /// In en, this message translates to:
  /// **'Text to read'**
  String get speechText;

  /// No description provided for @speechCount.
  ///
  /// In en, this message translates to:
  /// **'{count} of {limit} characters'**
  String speechCount(int count, int limit);

  /// No description provided for @speechTooLong.
  ///
  /// In en, this message translates to:
  /// **'This text is too long. Shorten it to {limit} characters.'**
  String speechTooLong(int limit);

  /// No description provided for @speechLanguage.
  ///
  /// In en, this message translates to:
  /// **'Voice language'**
  String get speechLanguage;

  /// No description provided for @speechAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get speechAutomatic;

  /// No description provided for @speechAutomaticInfo.
  ///
  /// In en, this message translates to:
  /// **'Follows the text: {language}'**
  String speechAutomaticInfo(String language);

  /// No description provided for @speechVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get speechVoice;

  /// No description provided for @speechVoiceNumber.
  ///
  /// In en, this message translates to:
  /// **'Voice {number}'**
  String speechVoiceNumber(int number);

  /// No description provided for @speechMismatch.
  ///
  /// In en, this message translates to:
  /// **'This voice may skip the Arabic words. Choose Automatic or an Arabic voice.'**
  String get speechMismatch;

  /// No description provided for @speechMissing.
  ///
  /// In en, this message translates to:
  /// **'No voice for this language is installed on your device.'**
  String get speechMissing;

  /// No description provided for @speechMissingAndroid.
  ///
  /// In en, this message translates to:
  /// **'Open the system’s speech settings, install its voice data, then come back.'**
  String get speechMissingAndroid;

  /// No description provided for @speechMissingIos.
  ///
  /// In en, this message translates to:
  /// **'Add one in Settings → Accessibility, under the spoken content voices, then come back.'**
  String get speechMissingIos;

  /// No description provided for @speechSettings.
  ///
  /// In en, this message translates to:
  /// **'Open speech settings'**
  String get speechSettings;

  /// No description provided for @speechNoSettings.
  ///
  /// In en, this message translates to:
  /// **'Can’t open speech settings. Find text-to-speech in system settings.'**
  String get speechNoSettings;

  /// No description provided for @speechSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get speechSpeed;

  /// No description provided for @speechSpeedValue.
  ///
  /// In en, this message translates to:
  /// **'{speed}×'**
  String speechSpeedValue(String speed);

  /// No description provided for @speechPitch.
  ///
  /// In en, this message translates to:
  /// **'Pitch'**
  String get speechPitch;

  /// No description provided for @speechPitchLow.
  ///
  /// In en, this message translates to:
  /// **'Lower'**
  String get speechPitchLow;

  /// No description provided for @speechPitchNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get speechPitchNormal;

  /// No description provided for @speechPitchHigh.
  ///
  /// In en, this message translates to:
  /// **'Higher'**
  String get speechPitchHigh;

  /// No description provided for @speechCreate.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get speechCreate;

  /// No description provided for @speechCreating.
  ///
  /// In en, this message translates to:
  /// **'Creating the speech…'**
  String get speechCreating;

  /// No description provided for @speechReady.
  ///
  /// In en, this message translates to:
  /// **'Speech ready'**
  String get speechReady;

  /// No description provided for @speechPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get speechPlay;

  /// No description provided for @speechPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get speechPause;

  /// No description provided for @speechPosition.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get speechPosition;

  /// No description provided for @speechSave.
  ///
  /// In en, this message translates to:
  /// **'Save audio'**
  String get speechSave;

  /// No description provided for @speechSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving the audio…'**
  String get speechSaving;

  /// No description provided for @speechVoicesFailed.
  ///
  /// In en, this message translates to:
  /// **'Can’t read the voices on this device. Try again.'**
  String get speechVoicesFailed;

  /// No description provided for @speechUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This voice can’t read this text. Choose a voice in the text’s language.'**
  String get speechUnreadable;

  /// No description provided for @speechFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t create the speech. Try again or choose another voice.'**
  String get speechFailed;

  /// No description provided for @speechFailedAndroid.
  ///
  /// In en, this message translates to:
  /// **'This voice couldn’t read the text. Its data may be incomplete: download it again in the speech settings, or choose another voice.'**
  String get speechFailedAndroid;

  /// No description provided for @speechPrivacy.
  ///
  /// In en, this message translates to:
  /// **'The voices come from your device and work offline. Your text isn’t uploaded.'**
  String get speechPrivacy;

  /// No description provided for @transcript.
  ///
  /// In en, this message translates to:
  /// **'Speech to text'**
  String get transcript;

  /// No description provided for @transcriptHint.
  ///
  /// In en, this message translates to:
  /// **'Turn a recording into written words'**
  String get transcriptHint;

  /// No description provided for @transcriptWords.
  ///
  /// In en, this message translates to:
  /// **'stt speech to text transcribe transcription dictation dictate voice note recording microphone audio to text'**
  String get transcriptWords;

  /// No description provided for @transcriptLanguage.
  ///
  /// In en, this message translates to:
  /// **'Spoken language'**
  String get transcriptLanguage;

  /// No description provided for @transcriptArabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get transcriptArabic;

  /// No description provided for @transcriptEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get transcriptEnglish;

  /// No description provided for @transcriptHelp.
  ///
  /// In en, this message translates to:
  /// **'Record yourself or choose an audio file. Toolix writes down the words on your device. The sound isn’t uploaded.'**
  String get transcriptHelp;

  /// No description provided for @transcriptRecord.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get transcriptRecord;

  /// No description provided for @transcriptChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose an audio file'**
  String get transcriptChoose;

  /// No description provided for @transcriptRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording…'**
  String get transcriptRecording;

  /// No description provided for @transcriptRecordingHint.
  ///
  /// In en, this message translates to:
  /// **'Speak clearly, close to the microphone. Leaving the app ends the recording.'**
  String get transcriptRecordingHint;

  /// No description provided for @transcriptFinish.
  ///
  /// In en, this message translates to:
  /// **'Stop and write it down'**
  String get transcriptFinish;

  /// No description provided for @transcriptYourRecording.
  ///
  /// In en, this message translates to:
  /// **'Your recording'**
  String get transcriptYourRecording;

  /// No description provided for @transcriptListening.
  ///
  /// In en, this message translates to:
  /// **'Writing down the words…'**
  String get transcriptListening;

  /// No description provided for @transcriptStart.
  ///
  /// In en, this message translates to:
  /// **'Write it down'**
  String get transcriptStart;

  /// No description provided for @transcriptAnother.
  ///
  /// In en, this message translates to:
  /// **'Another recording or file'**
  String get transcriptAnother;

  /// No description provided for @transcriptRetry.
  ///
  /// In en, this message translates to:
  /// **'Wrong language? Try {language}'**
  String transcriptRetry(String language);

  /// No description provided for @transcriptCheck.
  ///
  /// In en, this message translates to:
  /// **'Check the text against the sound. Names, numbers and dialects are often misheard.'**
  String get transcriptCheck;

  /// No description provided for @transcriptCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled. No text was saved.'**
  String get transcriptCancelled;

  /// No description provided for @transcriptNoSpeech.
  ///
  /// In en, this message translates to:
  /// **'No clear speech was found. Check the spoken language or try a clearer recording.'**
  String get transcriptNoSpeech;

  /// No description provided for @transcriptTooLong.
  ///
  /// In en, this message translates to:
  /// **'This sound is too long. Choose one of up to {minutes} minutes, or trim it first.'**
  String transcriptTooLong(int minutes);

  /// No description provided for @transcriptTooShort.
  ///
  /// In en, this message translates to:
  /// **'The recording was too short. Try again.'**
  String get transcriptTooShort;

  /// No description provided for @transcriptDenied.
  ///
  /// In en, this message translates to:
  /// **'Toolix needs the microphone to record. You can still choose an audio file.'**
  String get transcriptDenied;

  /// No description provided for @transcriptBlocked.
  ///
  /// In en, this message translates to:
  /// **'The microphone is turned off for Toolix. Allow it in Settings, or choose an audio file.'**
  String get transcriptBlocked;

  /// No description provided for @transcriptRecordFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t record. Another app may be using the microphone.'**
  String get transcriptRecordFailed;

  /// No description provided for @transcriptFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t write down this sound. Try again or choose another file.'**
  String get transcriptFailed;

  /// No description provided for @navFiles.
  ///
  /// In en, this message translates to:
  /// **'My files'**
  String get navFiles;

  /// No description provided for @filesSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file · {size}} other{{count} files · {size}}}'**
  String filesSummary(int count, String size);

  /// No description provided for @filesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing saved yet. Copies you save with a tool and files you download appear here.'**
  String get filesEmpty;

  /// No description provided for @filesBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse tools'**
  String get filesBrowse;

  /// No description provided for @filesAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filesAll;

  /// No description provided for @filesOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get filesOther;

  /// No description provided for @filesSort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get filesSort;

  /// No description provided for @filesNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get filesNewest;

  /// No description provided for @filesLargest.
  ///
  /// In en, this message translates to:
  /// **'Largest first'**
  String get filesLargest;

  /// No description provided for @filesSelect.
  ///
  /// In en, this message translates to:
  /// **'Select files'**
  String get filesSelect;

  /// No description provided for @filesSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get filesSelectAll;

  /// No description provided for @filesSelectStop.
  ///
  /// In en, this message translates to:
  /// **'Stop selecting'**
  String get filesSelectStop;

  /// No description provided for @filesSelected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{{count} selected}}'**
  String filesSelected(int count);

  /// No description provided for @filesOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get filesOpen;

  /// No description provided for @filesShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get filesShare;

  /// No description provided for @filesDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get filesDelete;

  /// No description provided for @filesDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete this file?} other{Delete {count} files?}}'**
  String filesDeleteTitle(int count);

  /// No description provided for @filesDeleteInfo.
  ///
  /// In en, this message translates to:
  /// **'This can’t be undone. Originals and copies you shared or saved elsewhere stay.'**
  String get filesDeleteInfo;

  /// No description provided for @filesDeleted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{File deleted.} other{{count} files deleted.}}'**
  String filesDeleted(int count);

  /// No description provided for @filesDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{A file couldn’t be deleted. Try again.} other{{count} files couldn’t be deleted. Try again.}}'**
  String filesDeleteFailed(int count);

  /// No description provided for @filesNoApp.
  ///
  /// In en, this message translates to:
  /// **'Nothing on this device can open this file. Try sharing it.'**
  String get filesNoApp;

  /// No description provided for @filesOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open this file.'**
  String get filesOpenFailed;

  /// No description provided for @filesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load your files.'**
  String get filesLoadFailed;

  /// No description provided for @wordCounter.
  ///
  /// In en, this message translates to:
  /// **'Word counter'**
  String get wordCounter;

  /// No description provided for @wordCounterHint.
  ///
  /// In en, this message translates to:
  /// **'Count words, characters and lines'**
  String get wordCounterHint;

  /// No description provided for @wordCounterWords.
  ///
  /// In en, this message translates to:
  /// **'word count words characters letters lines counter length essay'**
  String get wordCounterWords;

  /// No description provided for @countText.
  ///
  /// In en, this message translates to:
  /// **'Your text'**
  String get countText;

  /// No description provided for @countWords.
  ///
  /// In en, this message translates to:
  /// **'Words'**
  String get countWords;

  /// No description provided for @countCharacters.
  ///
  /// In en, this message translates to:
  /// **'Characters'**
  String get countCharacters;

  /// No description provided for @countLines.
  ///
  /// In en, this message translates to:
  /// **'Lines'**
  String get countLines;

  /// No description provided for @countVisible.
  ///
  /// In en, this message translates to:
  /// **'{count} without spaces'**
  String countVisible(int count);

  /// No description provided for @countFilled.
  ///
  /// In en, this message translates to:
  /// **'{count} with text'**
  String countFilled(int count);

  /// No description provided for @countRules.
  ///
  /// In en, this message translates to:
  /// **'A letter with its vowel marks is one character, and so is an emoji. Lines end where you press Enter, not where the screen wraps them.'**
  String get countRules;

  /// No description provided for @countLocal.
  ///
  /// In en, this message translates to:
  /// **'Counted on your device. The text isn’t saved or sent.'**
  String get countLocal;

  /// No description provided for @linesTool.
  ///
  /// In en, this message translates to:
  /// **'Remove duplicate lines'**
  String get linesTool;

  /// No description provided for @toolLines.
  ///
  /// In en, this message translates to:
  /// **'Duplicate lines'**
  String get toolLines;

  /// No description provided for @linesHint.
  ///
  /// In en, this message translates to:
  /// **'Keep each line of a list once'**
  String get linesHint;

  /// No description provided for @linesWords.
  ///
  /// In en, this message translates to:
  /// **'remove duplicate duplicates repeated lines list unique dedupe deduplicate'**
  String get linesWords;

  /// No description provided for @linesCase.
  ///
  /// In en, this message translates to:
  /// **'Treat A and a as the same'**
  String get linesCase;

  /// No description provided for @linesEdges.
  ///
  /// In en, this message translates to:
  /// **'Ignore spaces at the start and end'**
  String get linesEdges;

  /// No description provided for @linesBlank.
  ///
  /// In en, this message translates to:
  /// **'Remove blank lines'**
  String get linesBlank;

  /// No description provided for @linesResult.
  ///
  /// In en, this message translates to:
  /// **'Without duplicates'**
  String get linesResult;

  /// No description provided for @linesNone.
  ///
  /// In en, this message translates to:
  /// **'No duplicate lines'**
  String get linesNone;

  /// No description provided for @linesRepeated.
  ///
  /// In en, this message translates to:
  /// **'Duplicates removed: {count}'**
  String linesRepeated(int count);

  /// No description provided for @linesBlankRemoved.
  ///
  /// In en, this message translates to:
  /// **'Blank lines removed: {count}'**
  String linesBlankRemoved(int count);

  /// No description provided for @linesKept.
  ///
  /// In en, this message translates to:
  /// **'Lines left: {count}'**
  String linesKept(int count);

  /// No description provided for @linesRules.
  ///
  /// In en, this message translates to:
  /// **'The first of the same lines stays as written, and the order doesn’t change. Blank lines stay unless you remove them.'**
  String get linesRules;

  /// No description provided for @linesLocal.
  ///
  /// In en, this message translates to:
  /// **'Done on your device. The text isn’t saved or sent.'**
  String get linesLocal;

  /// No description provided for @sortTool.
  ///
  /// In en, this message translates to:
  /// **'Text sorter'**
  String get sortTool;

  /// No description provided for @sortHint.
  ///
  /// In en, this message translates to:
  /// **'Put the lines of a list in order'**
  String get sortHint;

  /// No description provided for @sortWords.
  ///
  /// In en, this message translates to:
  /// **'sort sorter order lines list alphabetical alphabetize a-z numbers length'**
  String get sortWords;

  /// No description provided for @sortLetters.
  ///
  /// In en, this message translates to:
  /// **'By letters'**
  String get sortLetters;

  /// No description provided for @sortNumbers.
  ///
  /// In en, this message translates to:
  /// **'By numbers'**
  String get sortNumbers;

  /// No description provided for @sortLength.
  ///
  /// In en, this message translates to:
  /// **'By length'**
  String get sortLength;

  /// No description provided for @sortLettersReverse.
  ///
  /// In en, this message translates to:
  /// **'From Z to A'**
  String get sortLettersReverse;

  /// No description provided for @sortNumbersReverse.
  ///
  /// In en, this message translates to:
  /// **'Largest first'**
  String get sortNumbersReverse;

  /// No description provided for @sortLengthReverse.
  ///
  /// In en, this message translates to:
  /// **'Longest first'**
  String get sortLengthReverse;

  /// No description provided for @sortResult.
  ///
  /// In en, this message translates to:
  /// **'Sorted text'**
  String get sortResult;

  /// No description provided for @sortCount.
  ///
  /// In en, this message translates to:
  /// **'Lines: {count}'**
  String sortCount(int count);

  /// No description provided for @sortRules.
  ///
  /// In en, this message translates to:
  /// **'By letters, numbers come first, then Latin and Arabic letters, and 2 comes before 10. By numbers uses the first number in each line, and lines without one come last. Blank lines are left out.'**
  String get sortRules;

  /// No description provided for @sortLocal.
  ///
  /// In en, this message translates to:
  /// **'Sorted on your device. The text isn’t saved or sent.'**
  String get sortLocal;

  /// No description provided for @base64Tool.
  ///
  /// In en, this message translates to:
  /// **'Base64'**
  String get base64Tool;

  /// No description provided for @base64Hint.
  ///
  /// In en, this message translates to:
  /// **'Encode text to Base64 or decode it'**
  String get base64Hint;

  /// No description provided for @base64Words.
  ///
  /// In en, this message translates to:
  /// **'base64 b64 encode encoder encoding decode decoder decoding data url'**
  String get base64Words;

  /// No description provided for @base64Encode.
  ///
  /// In en, this message translates to:
  /// **'Encode'**
  String get base64Encode;

  /// No description provided for @base64Decode.
  ///
  /// In en, this message translates to:
  /// **'Decode'**
  String get base64Decode;

  /// No description provided for @base64Code.
  ///
  /// In en, this message translates to:
  /// **'Base64'**
  String get base64Code;

  /// No description provided for @base64Decoded.
  ///
  /// In en, this message translates to:
  /// **'Decoded text'**
  String get base64Decoded;

  /// No description provided for @base64Url.
  ///
  /// In en, this message translates to:
  /// **'For links and file names'**
  String get base64Url;

  /// No description provided for @base64Character.
  ///
  /// In en, this message translates to:
  /// **'This has signs that Base64 doesn’t use.'**
  String get base64Character;

  /// No description provided for @base64Damaged.
  ///
  /// In en, this message translates to:
  /// **'This code is incomplete or was changed.'**
  String get base64Damaged;

  /// No description provided for @base64NotText.
  ///
  /// In en, this message translates to:
  /// **'This is Base64 of a file or of text in another encoding. It can’t be shown as text.'**
  String get base64NotText;

  /// No description provided for @base64Long.
  ///
  /// In en, this message translates to:
  /// **'Only the start is shown. Copying takes all of it.'**
  String get base64Long;

  /// No description provided for @base64Copy.
  ///
  /// In en, this message translates to:
  /// **'Copy result'**
  String get base64Copy;

  /// No description provided for @base64Copied.
  ///
  /// In en, this message translates to:
  /// **'Result copied.'**
  String get base64Copied;

  /// No description provided for @base64ThenDecode.
  ///
  /// In en, this message translates to:
  /// **'Decode this result'**
  String get base64ThenDecode;

  /// No description provided for @base64ThenEncode.
  ///
  /// In en, this message translates to:
  /// **'Encode this result'**
  String get base64ThenEncode;

  /// No description provided for @base64Open.
  ///
  /// In en, this message translates to:
  /// **'Base64 is not encryption. Anyone can decode it, so don’t use it to hide passwords.'**
  String get base64Open;

  /// No description provided for @base64Local.
  ///
  /// In en, this message translates to:
  /// **'Converted on your device. Nothing is saved or sent.'**
  String get base64Local;

  /// No description provided for @urlTool.
  ///
  /// In en, this message translates to:
  /// **'URL encoder'**
  String get urlTool;

  /// No description provided for @urlHint.
  ///
  /// In en, this message translates to:
  /// **'Encode text for links or decode it'**
  String get urlHint;

  /// No description provided for @urlWords.
  ///
  /// In en, this message translates to:
  /// **'url uri link percent encode encoder encoding decode decoder decoding %20'**
  String get urlWords;

  /// No description provided for @urlCode.
  ///
  /// In en, this message translates to:
  /// **'Encoded text'**
  String get urlCode;

  /// No description provided for @urlWhole.
  ///
  /// In en, this message translates to:
  /// **'Whole link'**
  String get urlWhole;

  /// No description provided for @urlPlus.
  ///
  /// In en, this message translates to:
  /// **'Read + as a space'**
  String get urlPlus;

  /// No description provided for @urlPercent.
  ///
  /// In en, this message translates to:
  /// **'A % must be followed by two digits or letters from A to F.'**
  String get urlPercent;

  /// No description provided for @urlNotText.
  ///
  /// In en, this message translates to:
  /// **'The escaped part isn’t text in UTF-8, or it was cut off.'**
  String get urlNotText;

  /// No description provided for @urlRules.
  ///
  /// In en, this message translates to:
  /// **'Encode a single value as it is. Turn on “Whole link” to keep signs such as / ? & that build the link.'**
  String get urlRules;

  /// No description provided for @jsonTool.
  ///
  /// In en, this message translates to:
  /// **'JSON viewer & formatter'**
  String get jsonTool;

  /// No description provided for @jsonHint.
  ///
  /// In en, this message translates to:
  /// **'Open, read, format and check JSON files'**
  String get jsonHint;

  /// No description provided for @jsonWords.
  ///
  /// In en, this message translates to:
  /// **'json viewer file open reader read format formatter pretty print beautify minify validate validator lint'**
  String get jsonWords;

  /// No description provided for @jsonTwo.
  ///
  /// In en, this message translates to:
  /// **'2 spaces'**
  String get jsonTwo;

  /// No description provided for @jsonFour.
  ///
  /// In en, this message translates to:
  /// **'4 spaces'**
  String get jsonFour;

  /// No description provided for @jsonMinify.
  ///
  /// In en, this message translates to:
  /// **'Minify'**
  String get jsonMinify;

  /// No description provided for @jsonValid.
  ///
  /// In en, this message translates to:
  /// **'Valid JSON'**
  String get jsonValid;

  /// No description provided for @jsonShow.
  ///
  /// In en, this message translates to:
  /// **'Show the error'**
  String get jsonShow;

  /// No description provided for @jsonRules.
  ///
  /// In en, this message translates to:
  /// **'Only spaces and line breaks change. Names, their order, numbers and texts stay as written.'**
  String get jsonRules;

  /// No description provided for @jsonEarly.
  ///
  /// In en, this message translates to:
  /// **'It ends too early. A value or a closing bracket is missing.'**
  String get jsonEarly;

  /// No description provided for @jsonTrailingComma.
  ///
  /// In en, this message translates to:
  /// **'Remove this comma. Nothing follows it.'**
  String get jsonTrailingComma;

  /// No description provided for @jsonMissingComma.
  ///
  /// In en, this message translates to:
  /// **'A comma is missing before this.'**
  String get jsonMissingComma;

  /// No description provided for @jsonMissingColon.
  ///
  /// In en, this message translates to:
  /// **'A colon is missing after the name.'**
  String get jsonMissingColon;

  /// No description provided for @jsonQuotes.
  ///
  /// In en, this message translates to:
  /// **'Names and texts need straight double quotes (\"). Only true, false and null go without.'**
  String get jsonQuotes;

  /// No description provided for @jsonOpenText.
  ///
  /// In en, this message translates to:
  /// **'This text isn’t closed, or holds a line break or tab. Write those as \\n and \\t.'**
  String get jsonOpenText;

  /// No description provided for @jsonEscape.
  ///
  /// In en, this message translates to:
  /// **'This backslash is wrong here. Write \\\\ for a backslash.'**
  String get jsonEscape;

  /// No description provided for @jsonNumber.
  ///
  /// In en, this message translates to:
  /// **'This isn’t a JSON number. It can’t start with + or an extra 0, or end with a point.'**
  String get jsonNumber;

  /// No description provided for @jsonComment.
  ///
  /// In en, this message translates to:
  /// **'JSON has no comments.'**
  String get jsonComment;

  /// No description provided for @jsonBracket.
  ///
  /// In en, this message translates to:
  /// **'This bracket doesn’t match the open one.'**
  String get jsonBracket;

  /// No description provided for @jsonExtra.
  ///
  /// In en, this message translates to:
  /// **'There is more after the end. JSON holds one value.'**
  String get jsonExtra;

  /// No description provided for @jsonSign.
  ///
  /// In en, this message translates to:
  /// **'This sign doesn’t belong here.'**
  String get jsonSign;

  /// No description provided for @jsonDeep.
  ///
  /// In en, this message translates to:
  /// **'Nested too deeply. Toolix reads up to {depth} levels.'**
  String jsonDeep(int depth);

  /// No description provided for @jsonSizes.
  ///
  /// In en, this message translates to:
  /// **'{before} before, {after} now'**
  String jsonSizes(String before, String after);

  /// No description provided for @jsonProblem.
  ///
  /// In en, this message translates to:
  /// **'Line {line}, column {column}: {problem}'**
  String jsonProblem(int line, int column, String problem);

  /// No description provided for @categoryDevice.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get categoryDevice;

  /// No description provided for @deviceInfo.
  ///
  /// In en, this message translates to:
  /// **'Device information'**
  String get deviceInfo;

  /// No description provided for @toolDevice.
  ///
  /// In en, this message translates to:
  /// **'Device info'**
  String get toolDevice;

  /// No description provided for @deviceHint.
  ///
  /// In en, this message translates to:
  /// **'Model, manufacturer and system'**
  String get deviceHint;

  /// No description provided for @deviceWords.
  ///
  /// In en, this message translates to:
  /// **'device information info phone tablet model manufacturer brand os system version android ios build api'**
  String get deviceWords;

  /// No description provided for @deviceModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get deviceModel;

  /// No description provided for @deviceCode.
  ///
  /// In en, this message translates to:
  /// **'Model code'**
  String get deviceCode;

  /// No description provided for @deviceMaker.
  ///
  /// In en, this message translates to:
  /// **'Manufacturer'**
  String get deviceMaker;

  /// No description provided for @deviceSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get deviceSystem;

  /// No description provided for @deviceApi.
  ///
  /// In en, this message translates to:
  /// **'API level'**
  String get deviceApi;

  /// No description provided for @devicePatch.
  ///
  /// In en, this message translates to:
  /// **'Security update'**
  String get devicePatch;

  /// No description provided for @deviceBuild.
  ///
  /// In en, this message translates to:
  /// **'Build number'**
  String get deviceBuild;

  /// No description provided for @deviceCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy details'**
  String get deviceCopy;

  /// No description provided for @deviceCopied.
  ///
  /// In en, this message translates to:
  /// **'Details copied.'**
  String get deviceCopied;

  /// No description provided for @deviceReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t read these details.'**
  String get deviceReadFailed;

  /// No description provided for @deviceLocal.
  ///
  /// In en, this message translates to:
  /// **'Read on your device. Nothing is saved or sent.'**
  String get deviceLocal;

  /// No description provided for @batteryInfo.
  ///
  /// In en, this message translates to:
  /// **'Battery information'**
  String get batteryInfo;

  /// No description provided for @toolBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get toolBattery;

  /// No description provided for @batteryHint.
  ///
  /// In en, this message translates to:
  /// **'Level and charging state'**
  String get batteryHint;

  /// No description provided for @batteryWords.
  ///
  /// In en, this message translates to:
  /// **'battery level percentage charge charging charger power health temperature saver'**
  String get batteryWords;

  /// No description provided for @batteryLevel.
  ///
  /// In en, this message translates to:
  /// **'Battery level'**
  String get batteryLevel;

  /// No description provided for @batteryUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get batteryUnknown;

  /// No description provided for @batteryCharging.
  ///
  /// In en, this message translates to:
  /// **'Charging'**
  String get batteryCharging;

  /// No description provided for @batteryFull.
  ///
  /// In en, this message translates to:
  /// **'Fully charged'**
  String get batteryFull;

  /// No description provided for @batteryUnplugged.
  ///
  /// In en, this message translates to:
  /// **'Not connected to power'**
  String get batteryUnplugged;

  /// No description provided for @batteryIdle.
  ///
  /// In en, this message translates to:
  /// **'Connected, not charging'**
  String get batteryIdle;

  /// No description provided for @batterySource.
  ///
  /// In en, this message translates to:
  /// **'Power source'**
  String get batterySource;

  /// No description provided for @batteryAc.
  ///
  /// In en, this message translates to:
  /// **'Charger'**
  String get batteryAc;

  /// No description provided for @batteryWireless.
  ///
  /// In en, this message translates to:
  /// **'Wireless'**
  String get batteryWireless;

  /// No description provided for @batteryDock.
  ///
  /// In en, this message translates to:
  /// **'Dock'**
  String get batteryDock;

  /// No description provided for @batteryUntilFull.
  ///
  /// In en, this message translates to:
  /// **'Until full'**
  String get batteryUntilFull;

  /// No description provided for @batterySaver.
  ///
  /// In en, this message translates to:
  /// **'Power saving'**
  String get batterySaver;

  /// No description provided for @batteryOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get batteryOn;

  /// No description provided for @batteryOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get batteryOff;

  /// No description provided for @batteryHealth.
  ///
  /// In en, this message translates to:
  /// **'Condition'**
  String get batteryHealth;

  /// No description provided for @batteryGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get batteryGood;

  /// No description provided for @batteryHot.
  ///
  /// In en, this message translates to:
  /// **'Too hot'**
  String get batteryHot;

  /// No description provided for @batteryCold.
  ///
  /// In en, this message translates to:
  /// **'Too cold'**
  String get batteryCold;

  /// No description provided for @batteryDead.
  ///
  /// In en, this message translates to:
  /// **'Worn out'**
  String get batteryDead;

  /// No description provided for @batteryVoltage.
  ///
  /// In en, this message translates to:
  /// **'Voltage too high'**
  String get batteryVoltage;

  /// No description provided for @batteryFailure.
  ///
  /// In en, this message translates to:
  /// **'Unknown fault'**
  String get batteryFailure;

  /// No description provided for @batteryTemperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get batteryTemperature;

  /// No description provided for @batteryRounded.
  ///
  /// In en, this message translates to:
  /// **'iOS gives apps only an approximate level, so it can differ a little from the status bar.'**
  String get batteryRounded;

  /// No description provided for @batteryMissing.
  ///
  /// In en, this message translates to:
  /// **'This device doesn’t report a battery level.'**
  String get batteryMissing;

  /// No description provided for @storageInfo.
  ///
  /// In en, this message translates to:
  /// **'Storage information'**
  String get storageInfo;

  /// No description provided for @toolStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get toolStorage;

  /// No description provided for @storageHint.
  ///
  /// In en, this message translates to:
  /// **'Total, used and available space'**
  String get storageHint;

  /// No description provided for @storageWords.
  ///
  /// In en, this message translates to:
  /// **'storage space disk memory free used available total gb capacity'**
  String get storageWords;

  /// No description provided for @storageTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get storageTotal;

  /// No description provided for @storageUsed.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get storageUsed;

  /// No description provided for @storageAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get storageAvailable;

  /// No description provided for @storageRules.
  ///
  /// In en, this message translates to:
  /// **'The device’s own storage, without memory cards. The system counts as used. Settings may show slightly different numbers.'**
  String get storageRules;

  /// No description provided for @screenInfo.
  ///
  /// In en, this message translates to:
  /// **'Screen information'**
  String get screenInfo;

  /// No description provided for @toolScreen.
  ///
  /// In en, this message translates to:
  /// **'Screen'**
  String get toolScreen;

  /// No description provided for @screenHint.
  ///
  /// In en, this message translates to:
  /// **'Resolution and pixel ratio'**
  String get screenHint;

  /// No description provided for @screenWords.
  ///
  /// In en, this message translates to:
  /// **'screen display resolution pixel ratio density dpi ppi refresh rate hz size'**
  String get screenWords;

  /// No description provided for @screenPixels.
  ///
  /// In en, this message translates to:
  /// **'Resolution in pixels'**
  String get screenPixels;

  /// No description provided for @screenResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get screenResolution;

  /// No description provided for @screenDrawn.
  ///
  /// In en, this message translates to:
  /// **'Drawn at'**
  String get screenDrawn;

  /// No description provided for @screenRatio.
  ///
  /// In en, this message translates to:
  /// **'Pixel ratio'**
  String get screenRatio;

  /// No description provided for @screenLogical.
  ///
  /// In en, this message translates to:
  /// **'Size for apps'**
  String get screenLogical;

  /// No description provided for @screenRefresh.
  ///
  /// In en, this message translates to:
  /// **'Highest refresh rate'**
  String get screenRefresh;

  /// No description provided for @screenDensity.
  ///
  /// In en, this message translates to:
  /// **'Density'**
  String get screenDensity;

  /// No description provided for @screenRules.
  ///
  /// In en, this message translates to:
  /// **'Width × height, held upright. The pixel ratio says how many pixels make one unit in apps, and follows the display size in Settings on Android.'**
  String get screenRules;

  /// No description provided for @gigabytes.
  ///
  /// In en, this message translates to:
  /// **'{size} GB'**
  String gigabytes(double size);

  /// No description provided for @batteryCelsius.
  ///
  /// In en, this message translates to:
  /// **'{degrees} °C'**
  String batteryCelsius(double degrees);

  /// No description provided for @batteryMinutes.
  ///
  /// In en, this message translates to:
  /// **'About {minutes} min'**
  String batteryMinutes(int minutes);

  /// No description provided for @storageFree.
  ///
  /// In en, this message translates to:
  /// **'{size} available'**
  String storageFree(String size);

  /// No description provided for @storageShare.
  ///
  /// In en, this message translates to:
  /// **'{share} used'**
  String storageShare(String share);

  /// No description provided for @screenHertz.
  ///
  /// In en, this message translates to:
  /// **'{rate} Hz'**
  String screenHertz(int rate);

  /// No description provided for @screenDpi.
  ///
  /// In en, this message translates to:
  /// **'{dpi} dpi'**
  String screenDpi(int dpi);

  /// No description provided for @batteryHours.
  ///
  /// In en, this message translates to:
  /// **'About {hours} h {minutes} min'**
  String batteryHours(int hours, int minutes);

  /// No description provided for @sensorInfo.
  ///
  /// In en, this message translates to:
  /// **'Sensor information'**
  String get sensorInfo;

  /// No description provided for @toolSensors.
  ///
  /// In en, this message translates to:
  /// **'Sensors'**
  String get toolSensors;

  /// No description provided for @sensorHint.
  ///
  /// In en, this message translates to:
  /// **'Accelerometer and gyroscope, live'**
  String get sensorHint;

  /// No description provided for @sensorWords.
  ///
  /// In en, this message translates to:
  /// **'sensors sensor accelerometer gyroscope gyro acceleration rotation motion gravity tilt axes xyz'**
  String get sensorWords;

  /// No description provided for @sensorAccelerometer.
  ///
  /// In en, this message translates to:
  /// **'Accelerometer'**
  String get sensorAccelerometer;

  /// No description provided for @sensorGyroscope.
  ///
  /// In en, this message translates to:
  /// **'Gyroscope'**
  String get sensorGyroscope;

  /// No description provided for @sensorNoAccelerometer.
  ///
  /// In en, this message translates to:
  /// **'This device has no accelerometer.'**
  String get sensorNoAccelerometer;

  /// No description provided for @sensorNoGyroscope.
  ///
  /// In en, this message translates to:
  /// **'This device has no gyroscope.'**
  String get sensorNoGyroscope;

  /// No description provided for @sensorSilent.
  ///
  /// In en, this message translates to:
  /// **'The sensor sends no readings. Check that sensors aren’t turned off in the system.'**
  String get sensorSilent;

  /// No description provided for @sensorName.
  ///
  /// In en, this message translates to:
  /// **'Sensor name'**
  String get sensorName;

  /// No description provided for @sensorMaker.
  ///
  /// In en, this message translates to:
  /// **'Sensor maker'**
  String get sensorMaker;

  /// No description provided for @sensorRange.
  ///
  /// In en, this message translates to:
  /// **'Range'**
  String get sensorRange;

  /// No description provided for @sensorRules.
  ///
  /// In en, this message translates to:
  /// **'With the phone upright, X points to the right, Y to the top and Z out of the screen. The large figure combines all three. The accelerometer also feels gravity, so it shows about 9.8 m/s² at rest. The gyroscope shows how fast the phone turns around each axis.'**
  String get sensorRules;

  /// No description provided for @compass.
  ///
  /// In en, this message translates to:
  /// **'Compass'**
  String get compass;

  /// No description provided for @compassHint.
  ///
  /// In en, this message translates to:
  /// **'Direction from magnetic north'**
  String get compassHint;

  /// No description provided for @compassWords.
  ///
  /// In en, this message translates to:
  /// **'compass direction heading north south east west magnetic bearing'**
  String get compassWords;

  /// No description provided for @compassMissing.
  ///
  /// In en, this message translates to:
  /// **'This device has no compass.'**
  String get compassMissing;

  /// No description provided for @compassN.
  ///
  /// In en, this message translates to:
  /// **'N'**
  String get compassN;

  /// No description provided for @compassE.
  ///
  /// In en, this message translates to:
  /// **'E'**
  String get compassE;

  /// No description provided for @compassS.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get compassS;

  /// No description provided for @compassW.
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get compassW;

  /// No description provided for @compassNorth.
  ///
  /// In en, this message translates to:
  /// **'North'**
  String get compassNorth;

  /// No description provided for @compassNorthEast.
  ///
  /// In en, this message translates to:
  /// **'Northeast'**
  String get compassNorthEast;

  /// No description provided for @compassEast.
  ///
  /// In en, this message translates to:
  /// **'East'**
  String get compassEast;

  /// No description provided for @compassSouthEast.
  ///
  /// In en, this message translates to:
  /// **'Southeast'**
  String get compassSouthEast;

  /// No description provided for @compassSouth.
  ///
  /// In en, this message translates to:
  /// **'South'**
  String get compassSouth;

  /// No description provided for @compassSouthWest.
  ///
  /// In en, this message translates to:
  /// **'Southwest'**
  String get compassSouthWest;

  /// No description provided for @compassWest.
  ///
  /// In en, this message translates to:
  /// **'West'**
  String get compassWest;

  /// No description provided for @compassNorthWest.
  ///
  /// In en, this message translates to:
  /// **'Northwest'**
  String get compassNorthWest;

  /// No description provided for @compassAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Accuracy'**
  String get compassAccuracy;

  /// No description provided for @compassLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get compassLow;

  /// No description provided for @compassMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get compassMedium;

  /// No description provided for @compassHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get compassHigh;

  /// No description provided for @compassUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get compassUnknown;

  /// No description provided for @compassField.
  ///
  /// In en, this message translates to:
  /// **'Magnetic field'**
  String get compassField;

  /// No description provided for @compassCalibrate.
  ///
  /// In en, this message translates to:
  /// **'The compass isn’t accurate yet. Move the phone in a figure eight a few times.'**
  String get compassCalibrate;

  /// No description provided for @compassDisturbed.
  ///
  /// In en, this message translates to:
  /// **'Something magnetic is close. Move away from metal, magnets and magnetic cases.'**
  String get compassDisturbed;

  /// No description provided for @compassRules.
  ///
  /// In en, this message translates to:
  /// **'Shows magnetic north, which differs from the north on maps by a few degrees or more depending on the place. Hold the phone flat: the direction is where the top of the screen points.'**
  String get compassRules;

  /// No description provided for @sensorAcceleration.
  ///
  /// In en, this message translates to:
  /// **'{value} m/s²'**
  String sensorAcceleration(String value);

  /// No description provided for @sensorRotation.
  ///
  /// In en, this message translates to:
  /// **'{value}°/s'**
  String sensorRotation(String value);

  /// No description provided for @compassDegrees.
  ///
  /// In en, this message translates to:
  /// **'{value}°'**
  String compassDegrees(String value);

  /// No description provided for @compassTesla.
  ///
  /// In en, this message translates to:
  /// **'{value} µT'**
  String compassTesla(String value);

  /// No description provided for @batchPacked.
  ///
  /// In en, this message translates to:
  /// **'ZIP saved with {saved} of {total} images'**
  String batchPacked(int saved, int total);

  /// No description provided for @workflowTool.
  ///
  /// In en, this message translates to:
  /// **'Smart workflow'**
  String get workflowTool;

  /// No description provided for @workflowHint.
  ///
  /// In en, this message translates to:
  /// **'Run several image steps with one tap'**
  String get workflowHint;

  /// No description provided for @workflowWords.
  ///
  /// In en, this message translates to:
  /// **'workflow automation automate steps chain recipe website zip'**
  String get workflowWords;

  /// No description provided for @workflowEmpty.
  ///
  /// In en, this message translates to:
  /// **'Put image steps together once, then run them on up to 20 images with one tap.'**
  String get workflowEmpty;

  /// No description provided for @workflowExample.
  ///
  /// In en, this message translates to:
  /// **'Start from the website example'**
  String get workflowExample;

  /// No description provided for @workflowExampleName.
  ///
  /// In en, this message translates to:
  /// **'Prepare images for website'**
  String get workflowExampleName;

  /// No description provided for @workflowNew.
  ///
  /// In en, this message translates to:
  /// **'New workflow'**
  String get workflowNew;

  /// No description provided for @workflowEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit workflow'**
  String get workflowEdit;

  /// No description provided for @workflowImport.
  ///
  /// In en, this message translates to:
  /// **'Open a shared workflow'**
  String get workflowImport;

  /// No description provided for @workflowMenu.
  ///
  /// In en, this message translates to:
  /// **'Options for {name}'**
  String workflowMenu(String name);

  /// No description provided for @workflowShare.
  ///
  /// In en, this message translates to:
  /// **'Share as JSON'**
  String get workflowShare;

  /// No description provided for @workflowDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get workflowDelete;

  /// No description provided for @workflowDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String workflowDeleteTitle(String name);

  /// No description provided for @workflowDeleteInfo.
  ///
  /// In en, this message translates to:
  /// **'Images you already saved with it stay in My files.'**
  String get workflowDeleteInfo;

  /// No description provided for @workflowLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Your workflows couldn’t be opened.'**
  String get workflowLoadFailed;

  /// No description provided for @workflowInvalid.
  ///
  /// In en, this message translates to:
  /// **'This file isn’t a Toolix workflow, or some of its values aren’t supported.'**
  String get workflowInvalid;

  /// No description provided for @workflowNewer.
  ///
  /// In en, this message translates to:
  /// **'This workflow was made with a newer version of Toolix. Update the app to use it.'**
  String get workflowNewer;

  /// No description provided for @workflowFull.
  ///
  /// In en, this message translates to:
  /// **'You can keep up to {count} workflows. Delete one to make room.'**
  String workflowFull(int count);

  /// No description provided for @workflowReadFailed.
  ///
  /// In en, this message translates to:
  /// **'The file couldn’t be read. Try choosing it again.'**
  String get workflowReadFailed;

  /// No description provided for @workflowSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'The change couldn’t be saved. Try again.'**
  String get workflowSaveFailed;

  /// No description provided for @workflowName.
  ///
  /// In en, this message translates to:
  /// **'Workflow name'**
  String get workflowName;

  /// No description provided for @workflowSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get workflowSteps;

  /// No description provided for @workflowOnce.
  ///
  /// In en, this message translates to:
  /// **'All steps share one encoding, so an image loses quality only once. That’s why their order is fixed.'**
  String get workflowOnce;

  /// No description provided for @workflowSave.
  ///
  /// In en, this message translates to:
  /// **'Save workflow'**
  String get workflowSave;

  /// No description provided for @workflowNeedsName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get workflowNeedsName;

  /// No description provided for @workflowNeedsStep.
  ///
  /// In en, this message translates to:
  /// **'Turn on at least one step.'**
  String get workflowNeedsStep;

  /// No description provided for @workflowRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from {least} to {most}.'**
  String workflowRange(int least, int most);

  /// No description provided for @stepResize.
  ///
  /// In en, this message translates to:
  /// **'Resize'**
  String get stepResize;

  /// No description provided for @stepMetadata.
  ///
  /// In en, this message translates to:
  /// **'Remove metadata'**
  String get stepMetadata;

  /// No description provided for @stepConvert.
  ///
  /// In en, this message translates to:
  /// **'Convert'**
  String get stepConvert;

  /// No description provided for @stepCompress.
  ///
  /// In en, this message translates to:
  /// **'Limit the file size'**
  String get stepCompress;

  /// No description provided for @stepZip.
  ///
  /// In en, this message translates to:
  /// **'Export as ZIP'**
  String get stepZip;

  /// No description provided for @stepResizeField.
  ///
  /// In en, this message translates to:
  /// **'Longest side in pixels'**
  String get stepResizeField;

  /// No description provided for @stepResizeInfo.
  ///
  /// In en, this message translates to:
  /// **'Keeps the proportions. Smaller images aren’t enlarged.'**
  String get stepResizeInfo;

  /// No description provided for @stepMetadataInfo.
  ///
  /// In en, this message translates to:
  /// **'Removes location, camera and dates. An image that is resized, converted or compressed loses them in any case.'**
  String get stepMetadataInfo;

  /// No description provided for @stepCompressField.
  ///
  /// In en, this message translates to:
  /// **'Largest size in KB'**
  String get stepCompressField;

  /// No description provided for @stepCompressInfo.
  ///
  /// In en, this message translates to:
  /// **'Lowers the quality first and then, if needed, the dimensions. PNG and GIF can only lose dimensions.'**
  String get stepCompressInfo;

  /// No description provided for @stepZipInfo.
  ///
  /// In en, this message translates to:
  /// **'Saves one ZIP instead of separate images. They are named image-01, image-02 and so on.'**
  String get stepZipInfo;

  /// No description provided for @stepKilobytes.
  ///
  /// In en, this message translates to:
  /// **'{count} KB'**
  String stepKilobytes(int count);

  /// No description provided for @stepResizeTo.
  ///
  /// In en, this message translates to:
  /// **'Resize to {size}'**
  String stepResizeTo(String size);

  /// No description provided for @stepConvertTo.
  ///
  /// In en, this message translates to:
  /// **'Convert to {format}'**
  String stepConvertTo(String format);

  /// No description provided for @stepCompressTo.
  ///
  /// In en, this message translates to:
  /// **'Compress to {size}'**
  String stepCompressTo(String size);

  /// No description provided for @workflowRun.
  ///
  /// In en, this message translates to:
  /// **'Run workflow'**
  String get workflowRun;

  /// No description provided for @workflowRunHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose up to 20 images. Your originals stay unchanged.'**
  String get workflowRunHelp;

  /// No description provided for @workflowNoChange.
  ///
  /// In en, this message translates to:
  /// **'Nothing to change. It will be skipped.'**
  String get workflowNoChange;

  /// No description provided for @workflowKept.
  ///
  /// In en, this message translates to:
  /// **'Goes into the ZIP as it is'**
  String get workflowKept;

  /// No description provided for @workflowCleaned.
  ///
  /// In en, this message translates to:
  /// **'Only its metadata is removed'**
  String get workflowCleaned;

  /// No description provided for @workflowShareZip.
  ///
  /// In en, this message translates to:
  /// **'Share ZIP'**
  String get workflowShareZip;

  /// No description provided for @workflowTooSmall.
  ///
  /// In en, this message translates to:
  /// **'This image can’t be made that small. Choose a larger limit.'**
  String get workflowTooSmall;

  /// No description provided for @jsonChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Open JSON file'**
  String get jsonChooseFile;

  /// No description provided for @jsonFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This file exceeds 1 MB. Choose a smaller JSON file.'**
  String get jsonFileTooLarge;

  /// No description provided for @jsonFileUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Could not read the file as UTF-8.'**
  String get jsonFileUnreadable;

  /// No description provided for @jsonFileUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Choose a JSON document rather than a link or other file.'**
  String get jsonFileUnsupported;

  /// No description provided for @jsonFileEmpty.
  ///
  /// In en, this message translates to:
  /// **'This file is empty.'**
  String get jsonFileEmpty;

  /// No description provided for @jsonOutputTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The formatted output is too large. View the original or choose Minify.'**
  String get jsonOutputTooLarge;

  /// No description provided for @jsonViewOriginal.
  ///
  /// In en, this message translates to:
  /// **'View full original'**
  String get jsonViewOriginal;

  /// No description provided for @jsonViewFormatted.
  ///
  /// In en, this message translates to:
  /// **'View full formatted JSON'**
  String get jsonViewFormatted;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
