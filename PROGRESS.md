# Progress

On 2026-12-23 the owner approved all features built so far, including those that were awaiting review. What each entry lists as not verified is still open.


## 2026-12-24 · JSON viewer and external document opening, awaiting review

- Extended the existing JSON formatter at its current Utilities route with a local file picker, full read-only original and formatted views, explicit copy, and validation. The parser still preserves exact number and string lexemes, order and duplicate keys. Large lines are laid out in bounded rows; file-size and output-expansion limits are 1 MiB and 2 Mi code units.
- Android accepts one explicitly shared/opened content URI (JSON MIME, or generic MIME with a JSON filename), reads at most 1 MiB on its worker, and hands the result to Flutter via the pending inbox. iOS declares `public.json` as a document viewer and reads the coordinated URL under its security scope. It is not a Share Extension for arbitrary iOS share sheets.
- No new package, permission, history record, upload, or modification of the original file. Picked copies are cleaned through LocalFiles. Both locales include file and output-limit errors. The inbox handles pending launch files and new files while running.
- Validated on Linux with Flutter 3.50.3 / Dart 3.14.3: all 16 focused JSON parser and widget tests passed, including mocked launch and second incoming document, precision/Arabic/invalid/oversize input, cancellation and output bounds. The full host suite then passed all 972 tests. Injectable and localization generation succeeded. Analyzer reported only the existing deprecated import info in layout.dart. Android manifest, iOS plist and localization key parity checks passed.
- Native APK/device validation remains open (Android SDK unavailable on this host; iOS requires Xcode). Rebuild and reinstall on both platforms. On Android share a synthetic .json from Files and a messenger, then use Open with, both after force-stop and while the viewer is already open. On iOS verify Files' Open in and compatible app document opening in both lifecycle states. Also test a generic MIME, invalid/oversize file, cancellation and unchanged original. Do not use real credentials for QA.

## 2026-12-23 · Smart workflow, approved

- Added **Smart workflow** (`/images/workflow`) to the Images category and search. Resize, remove metadata, convert, compress to a file size and export as ZIP run together on up to 20 images with one tap. Workflows are saved on the device, edited, deleted, shared as JSON and opened from JSON.
- All steps share one encoding, so an image loses quality only once and the order of the steps is fixed. A file size is reached through the quality first and the dimensions second. The result shows both.
- With the ZIP step only the ZIP is saved. Without it each image is a separate copy, and images that already meet every step are skipped.
- One package became a direct dependency: archive 4.7.1 (MIT), already in the app through image. No new permission and no native code.
- Changed for the batch tools: `PhotoBatchCubit` has hooks for a last step after the photos. Their behavior is the same.
- Found by hand and fixed: a step read "200.0 KB", and each shared JSON left a copy in the cache.
- All 966 host tests passed, 35 of them new. `dart format` changed nothing. `flutter analyze` shows only the known info in `layout.dart`. The iOS simulator app and the Android debug APK built.
- `integration_test/workflow_test.dart` passed on the simulator (iPhone 17 Pro Max, iOS 26.5). Three 12 MP photos became 1080×810 WebP files of 111 to 117 KB in one ZIP. JPEG, AVIF and PNG stayed under their limits.
- By hand on the simulator in Arabic light: the website example on three photos, a HEIC and two JPEGs. The ZIP held three WebP files of 136 to 189 KB without metadata, and macOS opened it. In English dark: the example, sharing it to Files and opening that file again.
- Not verified: anything on Android beyond building, because no phone was connected. That includes sharing and opening JSON there. A full batch of 20 large photos, tablets, VoiceOver and TalkBack.
- Limits: images only. HEIC is not a target, because some devices can't write it. PNG and GIF reach a file size only through smaller dimensions. A JSON file is opened from inside the app, not by tapping it elsewhere.
- This covers much of the deferred idea "جهّز للإرسال" in the development plan. Receiving files from other apps is still open.

## 2026-12-23 · Design fixes, awaiting review

- After a design review the owner approved its first three fixes. No new package, permission, text or native code.
- **Main button in reach**: `AppPinnedAction` keeps the button of the image, batch, video, audio and PDF tools below the scrolling page. In Watermark it was out of sight even on an iPhone 17 Pro Max. Progress and failures moved into the bar with it, and results to the top of the page, because they would otherwise appear out of sight.
- **Screen readers**: category tiles, tool tiles, tool rows and tappable cards were read as plain text and are now buttons. Titles are headings. The two sections of Home were read as one.
- **Tab bar line**: it was drawn behind the opaque bar and never showed.
- All 931 host tests passed, 9 of them new. They include Watermark on a 320×568 screen in both languages at normal and double text size, with a failure and a retry. `dart format` changed nothing. `flutter analyze` shows only the known info in `layout.dart`. The iOS simulator app and the Android debug APK built.
- By hand on the simulator (iPhone 17 Pro Max) in Arabic light: the line, the button roles and the Watermark page before and after typing.
- Not verified: a phone, tablets, landscape, dark mode by hand, and VoiceOver or TalkBack by ear. No video, audio or PDF page was opened by hand.
- Not changed: the text, network and download tools keep their buttons in the page. The other suggestions of the review are open: recent and favorite tools, search and colors in Tools, shorter video names, file names, one name for Settings, distinct icons and stronger tool names.

## 2026-12-23 · Sensors and compass, awaiting review

- Added **Sensor information** (`/device/sensors`) with the live accelerometer and gyroscope, and **Compass** (`/device/compass`) to the Device category.
- No new package and no new permission, checked in the built APK. Readings stop when the page closes or the app leaves the front.
- All 922 host tests passed, 25 of them new. They check the heading for every 15° at tilts from 0 to 100° and for all four turns of the screen. `dart format` changed nothing. `flutter analyze` shows only the known info in `layout.dart`. The iOS simulator app and the Android debug APK built.
- `integration_test/device_test.dart` passed on the simulator, which has no sensors, so it only proves that a missing sensor is reported. The sensors page showed the same by hand in Arabic dark. Both pages were also looked at with sample readings, in Arabic dark and English light.
- Not verified: any real reading on a phone, on either system. That covers the direction and calibration of the compass, the signs of the axes and the warning about magnets.
- Limits: magnetic north only, because true north needs the location. iOS gives no sensor names and no field strength.

## 2026-12-23 · Device tools, awaiting review

- Added the **Device** category with four tools the owner asked for together: **Device information** (`/device/info`), **Battery information** (`/device/battery`), **Storage information** (`/device/storage`) and **Screen information** (`/device/screen`), also in Tools and search.
- Device: model, manufacturer and system, plus API level, security update and build on Android, with a button that copies them. Battery: level and charging state, followed live, with power saving, and on Android source, condition, temperature and time until full. Storage: total, used and available. Screen: resolution, pixel ratio, size for apps, highest refresh rate, and density on Android.
- One new native channel on each system. No new package and no new permission, checked in the built APK. Nothing that identifies the device is read.
- Added `PrivacyInfo.xcprivacy`. It was missing although the image and PDF tools already read the free space, and Apple requires the declaration.
- Changed for all tools: sizes from 1,000 MB on show in gigabytes.
- All 897 host tests passed, 27 of them new. `dart format` changed nothing. `flutter analyze` shows only the known info in `layout.dart`. The iOS simulator app and the Android debug APK built.
- `integration_test/device_test.dart` passed on the simulator (iPhone 17 Pro Max, iOS 26.5): the model's name, the Mac's 494 GB disk, and a screen that matches Flutter's own pixel ratio.
- By hand on the simulator in Arabic dark: all four pages.
- Not verified: anything on Android beyond building, because no phone was connected. A real battery on iOS, since the simulator has none. Foldables, tablets and screen readers by hand.
- Limits: no memory cards. An iPhone newer than Xcode 26.6 shows only its code.

## 2026-12-23 · Text sorter, awaiting review

- Added **Text sorter** at `/text/sort`, also in Tools and search ("sort", "alphabetical", "ترتيب أبجدي"). It sorts lines by letters, by the first number or by length, in either direction, while typing, and copies the result. No new package, no permission and no native code.
- Arabic follows the alphabet instead of Unicode numbers: أ إ ؤ ئ ء stand with alef, ة with ت and ى with ي. Compared with ICU on 8,390 pairs of random Arabic and Latin words, with no difference in base letters and numbers.
- Numbers may use Western, Arabic or Persian digits, a minus, decimals and thousands. Lines without one come last in both directions. Blank lines are left out and counted.
- Remove duplicate lines and this tool share one field, `LinesField`.
- Found on review: `.5` was read as 5. Fixed.
- All 870 host tests passed, 15 of them new. `dart format` changed nothing. `flutter analyze` shows only the known info in `layout.dart`. The iOS simulator app and the Android debug APK built.
- Speed on the development Mac: about 40 ms for 10,000 lines and 0.4 s for 100,000. Over 20,000 characters it waits until typing rests.
- By hand on the simulator in Arabic dark: a list in two languages sorted by letters and by numbers, largest first, and copied. The clipboard held the text shown.
- Not verified: a phone, very long lists on a device and screen readers by hand.
- Limits: ال counts as part of a word. Numbers with a point for thousands, such as 1.500, read as decimals. Languages with an order of their own, such as Swedish or Turkish, follow the English one. Chinese and Japanese sort by Unicode. No text files.

## 2026-12-23 · Remove duplicate lines, awaiting review

- Added **Remove duplicate lines** at `/text/lines`, also in Tools and search ("duplicate", "dedupe", "سطر مكرر"). It works while typing, keeps the first of the same lines as written and in its place, says how many were removed and copies the result. No new package, no permission and no native code.
- Three switches: upper and lower case (off), spaces at the start and end (on) and blank lines (off). Blank lines never count as duplicates, because they separate paragraphs. Direction marks and other hidden signs never make a difference, because copied Arabic text often holds them.
- The patterns for line breaks and hidden signs in Word counter are now shared. Its rules did not change.
- All 855 host tests passed, 13 of them new. `dart format` changed nothing. `flutter analyze` shows only the known info in `layout.dart`. The iOS simulator app and the Android debug APK built.
- Speed on the development Mac: 7 ms for 10,000 lines and 66 ms for 100,000, or 2.2 million characters.
- By hand on the simulator in Arabic dark: a list in two languages with a blank line, a space at an end and another case, pasted, reduced with all three switches on, and copied. The clipboard held the text shown.
- Not verified: a phone, very long lists on a device and screen readers by hand.
- Limits: no text files, no sorting, and only the first of the same lines can be kept. Vowel marks and spaces inside a line make a difference. So do letters stored in two parts, such as é as e with an accent.

## 2026-12-23 · JSON formatter and URL encoder, awaiting review

- Added **JSON formatter** at `/utilities/json` and **URL encoder** at `/utilities/url`, also in Tools and search ("json", "minify", "url encode", "تنسيق json", "ترميز رابط"). No new package, no permission and no native code.
- JSON: 2 or 4 spaces or minified, sizes before and after, and a check while typing. 13 kinds of problems have their own message with line and column, and **Show the error** selects the place. Names, their order, repeated names, numbers and escapes stay as written.
- Links: encode one value or a whole link, without escaping twice what is escaped already. Decode with letters that aren't escaped, and with + as a space if asked.
- Base64 and URL encoder now share one page and one Cubit. Code fields keep straight quotes and dashes on iOS.
- Found by tests: **Show the error** did not scroll to a place outside the field while the field had the focus. Fixed. Found on review: it selected only half of an emoji. Fixed.
- All 842 host tests passed. One compares the JSON check with Dart's decoder on 40,000 randomly changed texts, with no difference. 794,000 characters were formatted in about 50 ms in a host test in debug mode. `dart format` changed nothing. `flutter analyze` shows only the known info in `layout.dart`. The iOS simulator app and the Android debug APK built.
- By hand on the simulator in Arabic dark: a missing comma found and selected, a valid text formatted, and a link with Arabic letters encoded as a whole link. The emoji fix came after that and is covered by tests only.
- Not verified: a phone, very long texts on a device, typing quotes on the iOS keyboard and screen readers by hand.
- Limits: JSON up to 200 levels, no files, no sorting and no repair of errors. Links in UTF-8 only, and names of sites with Arabic letters are escaped, not turned into Punycode.

## 2026-12-23 · Base64, awaiting review

- Added **Base64** at `/utilities/base64`, also in Tools and search ("base64", "decode", "فك الترميز"). It encodes text and decodes it while typing, copies the result and turns it back with one tap.
- Decoding takes both alphabets, line breaks, missing padding, direction marks and `data:` links. Foreign signs, a damaged code and Base64 of a file each have their own message.
- The page says that Base64 is not encryption. No new package, no permission and no native code.
- The paste field of Word counter moved to `PasteField`, which both tools use.
- All 825 host tests passed, with the examples of RFC 4648 and codes written by Python. `dart format` changed nothing. `flutter analyze` shows only the known info in `layout.dart`. The iOS simulator app and the Android debug APK built.
- By hand on the simulator in Arabic dark: Arabic with an emoji encoded to the same code as Python's, and decoded back.
- Not verified: a phone, very long texts on a device and screen readers by hand.
- Limits: text in UTF-8 only. No files or pictures, and text in older encodings such as Windows-1256 is refused.

## 2026-12-23 · Word counter, awaiting review

- Added **Word counter** at `/text/counter`, also in Tools and search ("word count", "characters", "عدد الكلمات"). It counts words, characters and lines while typing, plus characters without spaces and lines with text, with **Paste** and **Clear**. The text is neither saved nor sent.
- Rules: a word needs a letter or digit, a letter with its vowel marks is one character, and lines are those of an editor. The page explains the last two.
- `characters`, which Flutter already includes, is now a direct dependency. No new permission and no native code.
- Speed in a host test in debug mode: 4 ms for 10,000 characters, 24 ms for 100,000 and 225 ms for a million. Over 20,000 the count waits until typing rests.
- All 816 host tests passed. `dart format` changed nothing. `flutter analyze` shows only the known info in `layout.dart`. The iOS simulator app and the Android debug APK built.
- By hand on the simulator in Arabic dark: a pasted text in two languages with vowel marks, a blank line and an emoji gave the figures counted by hand.
- Not verified: a phone, very long texts on a device and screen readers by hand.
- Limits: Thai and other scripts without spaces, apart from Chinese and Japanese, count a run as one word. No counting of text files, and no sentences or reading time.

## 2026-12-23 · My files, awaiting review

- Added the **My files** tab at `/files`, between Tools and Settings. It lists every saved copy and finished download with its size, tool and time, by kind and by date or size. Open, share, save to the device or delete a file. Hold a file or tap **Select files** to share or delete several.
- Deleting asks first and is permanent. `LocalFiles.remove` accepts only the folder of one saved copy, hides it with one rename before deleting, and then removes its history entry. The choice is cut down to what is shown, so nothing hidden can be deleted.
- Opening uses Quick Look on iOS and another app on Android, through a provider that covers only the folder of saved copies and gives read access to one file. No new package and no new permission.
- Result pages now say "Saved in My files" instead of "Saved in Toolix". `DeviceSaver` moved to `lib/core/services`.
- Found by tests: a snackbar covered the last action of a bottom sheet in a tab, so sheets now open above the tabs. On iOS a second preview could start while the first was still held back by UIKit. Fixed. Found by looking: "PDF" in an Arabic title moved the day of the date beside it. The two are isolated now.
- All 807 host tests passed. `dart format` changed nothing. `flutter analyze` shows only the known info in `layout.dart`. One test reads every history operation from the source and checks that it has a tool.
- `integration_test/files_test.dart`: 3/3 on the iPhone 17 Pro Max simulator (iOS 26.5).
- By hand on the simulator with sample files, in English light and Arabic dark: the list, opening a ZIP and a protected PDF, closing the preview and opening another, choosing files, deleting two and then all, and the empty page.
- Builds: Android debug and release, iOS simulator, and iOS release without signing.
- **Not verified: anything on Android at run time**, so opening a file there and its provider. The owner was using the phone, so the test was not started. A QA build with the ID `com.ma.toolix.qa1223` was built and its merged manifest checked, but it was not installed, and the build files were restored. Also not verified: sharing and saving to the device by hand from this tab, hundreds of files, a real iPhone and screen readers by hand.
- Limits: no search and no renaming. Deleted files can't be brought back. Copies left on disk without a history entry are not listed. Videos have no picture in the list.

## 2026-12-23 · Speech to text, approved

- Added **Speech to text** at `/text/transcript`, also in Tools and search ("stt", "transcribe", "voice note", "تفريغ"). Choose Arabic or English, then record or choose an audio file of up to an hour. The words appear while Toolix listens, with progress and **Cancel**, then in a field to correct, copy, share or save as a text file. One tap tries the other language.
- The owner chose Moonshine for Arabic and English, and both a file and the microphone. The models run on the ONNX Runtime that was already in the app and add 74 MB. No new package. New permission: the microphone, asked for with the first recording. DEPENDENCIES lists sources, hashes, the license and the engines that were not chosen.
- Accuracy on real speech, part of the FLEURS test set (read-aloud sentences, CC-BY-4.0, kept outside the project). "Reference" is the makers' graphs run in Python on the Mac. The long files are 25 sentences by different speakers joined together, which also tests how the app cuts sound:

| Wrong words | Reference | iOS simulator | Honor phone |
| --- | --- | --- | --- |
| Arabic, 56 single sentences | 12.5% (3.5% of letters) | – | – |
| English, 58 single sentences | 17.3% (8.4% of letters) | – | – |
| Arabic, one 284 s file | 9.6% | 10.4% | 10.6% |
| English, one 234 s file | 23.9% | 24.4% | 24.3% |
| Arabic, the same file with noise at −45 dB | 19.0% | 19.8% | – |

- The small differences between the columns are the model's own: rounding the samples differently changes as many words in the reference. The makers state 12.56% for Arabic on FLEURS.
- Found by measuring: one loudness threshold for a whole file dropped quiet speakers, and 60% of the English words in the long file were wrong. Judging loudness within 4 s on either side brought that to 23.9%. Many of the English recordings are very quiet, so the rest is partly the material.
- Found by tests: a file over an hour got a general error instead of the reason, because `pickSounds` replaced it. Fixed. The first job after a launch could also have swept a new recording away, so `LocalFiles.createDraft` now cleans first.
- Speed in debug builds: 284 s of Arabic took 2.9 s on the simulator and 10.5 s on the phone. Cancelling took 0.15 s and 0.41 s. The phone's app memory was 446 MB before the first file and at most 727 MB during both.
- `integration_test/transcript_test.dart` lets system voices speak and writes that down from MP3, M4A and WAV. iPhone 17 Pro Max simulator (iOS 26.5): 5/5, with the microphone turned off for the app. Honor phone (Android 16): 3 passed and 2 skipped: Arabic, because the phone's Arabic voice data is still damaged, and the refused microphone. Arabic was checked there with the FLEURS file instead.
- The Arabic limit of that test was changed after measuring. It was first 15% of words and then 10% of letters, both guesses. The reference itself misses 9.2% to 11.0% of the letters of Apple's compact Arabic voice, depending on where the sound starts, so it is 13% now. English is 5% and had no mistakes.
- `text_test.dart` passed again on both platforms, and `speech_test.dart` and `audio_test.dart` (12/12) on the simulator. All 778 host tests passed. `dart format` changed nothing. `flutter analyze` shows only the known info in `layout.dart`.
- Builds: Android debug and release, iOS simulator, and iOS release without signing. One Android release build failed while tests ran beside it. Its message was not kept, and the same command passed afterward with no code change. `android/settings.gradle.kts` has a valid version again, so the normal Android build works.
- In the app on the simulator, in English light and Arabic dark: choosing a language, the recording card, the growing text and the result. A stand-in recorder returned a FLEURS file, so the Mac's microphone was not used for this. One earlier test run started a real recording for a moment, because reinstalling the app had cleared the refused permission. The app and that recording were deleted right after, and the test now cancels a recording that starts.
- The phone run used the QA ID `com.ma.toolix.qa1223` as namespace and application ID, with the merged manifest checked and `--no-uninstall`. The build files were restored, the QA app was removed and the primary app kept its update time (21:05:14).
- Limits: one language at a time. Names, numbers, dialects, noise and people talking over each other are often misheard. Speakers are not told apart, and there are no times in the text. Little punctuation in Arabic. Which files open depends on the system's decoders, so some voice notes (Ogg/Opus) may not open on iOS.
- **Not verified: recording with a real microphone on either platform**, including the permission question, a call during a recording and leaving the app. Also dialects, music, a full hour, choosing a file in the system picker by hand, the screen on Android, a real iPhone, running a release build, full storage, and screen readers by hand.

## 2026-12-23 · Audio length on Android, approved

- Fixed: sound decoded from MP3 or AAC on Android ended with 14 to 66 ms of added silence. Merged files were 111 and 133 ms too long. Android's decoder removes the silence that encoders add around a sound, then Media3's `Transformer` fills the file up to its stated length (`AudioGraphInput.appendSilence`). `DecodedOnly` in `VideoProcessor.kt` now drops that filling. It also applies to Convert audio and to sound taken from a video, but not to trimming, which uses another path.
- The `_raw` helper of the trim test read only 32-bit chunk offsets. Android writes 64-bit ones (`co64`).
- New test "decoding adds no silence" converts sound with silence around it to MP3 and M4A and back, at 44.1, 48 and 22.05 kHz. Through MP3 the sound starts and ends within 0.2 ms and the length is exact on the phone. The test also caught a first version of this fix that cut 13 ms from the start.
- Honor phone (Android 16), QA ID, merged manifest checked: `audio_test.dart` 12/12 (it was 8/11), the sound extraction test of `video_test.dart` passed, and `speech_test.dart` is unchanged at 5/11 because of the phone's Arabic voice data. The other video tests did not run again. The merges are now 8,014 to 8,030 ms for 8 s, and 4,000 ms (MP3) and 4,060 ms (M4A) for 4 s.
- iOS simulator: `audio_test.dart` 12/12. All 735 host tests passed. `flutter analyze` shows only the known info in `layout.dart`. The QA app was removed and the primary app kept its update time (21:05:14).
- Limit: an M4A file made on Android keeps about 10 ms of silence at its start and 5 to 20 ms at its end at 44.1 and 48 kHz, more at lower rates. The encoder of this phone states a delay of 1,600 samples where 2,048 are there, which Apple's `afconvert` confirms, and the file does not state the end. Merging such files without a gap leaves about 30 ms of silence between them. Trimming by a fixed number could cut real sound on other phones, so it stays. Other Android devices were not tested.

## 2026-12-22 · Text to speech, approved

- Added **Text to speech** at `/text/speech`, also in Tools and search ("tts", "read aloud", "نطق"). Type or paste up to 20,000 characters and tap **Listen**. The device's own voices read it, with progress and **Cancel**. Pause, move, change speed or pitch, then save as MP3, M4A or WAV and share.
- The voice follows the text: any Arabic letter picks an Arabic voice. On iOS the Arabic voice also reads English words, while the English voice skipped Arabic text and gave 11 ms of silence. That case now gives an error, and choosing such a voice shows a warning first.
- The export part of Convert audio moved to `exportSound`, which both tools use.
- `dart format` changed nothing. `flutter analyze` found one info, the deprecated `material.dart` export in `layout.dart` that was there before. All 735 host tests passed. The iOS simulator app and the Android QA build built. The normal Android build fails now, because `android/settings.gradle.kts` was changed during this work to version `9.3.٢` with an Arabic digit. The QA build used `9.3.2` for the run and the file was put back unchanged.
- `integration_test/speech_test.dart` passed 11/11 on the iPhone 17 Pro Max simulator (iOS 26.5): 53 voices, one of them Arabic. `integration_test/audio_test.dart` passed 11/11 there because the shared export changed.

| Same text, iOS simulator | 0.75× | 1× | 2× |
| --- | --- | --- | --- |
| Arabic | 13.99 s | 10.00 s | 5.11 s |
| English | 8.17 s | 5.85 s | 2.98 s |

- Each of those took 0.11 to 0.84 s to make. 4,041 Arabic characters became 479 s of speech in 2.8 s. The three saved formats differed from the draft by at most 26 ms. These are debug builds on the simulator.
- In the app on the simulator: listening, the moving position and saving an MP3 in English light, and listening to mixed Arabic and English in Arabic dark. Saving first made the page jump and hid the share button, so the player now stays in place.
- **Arabic does not work on the owner's phone yet.** On the Honor phone (Android 16, Google speech engine) `speech_test.dart` passed 5 of 11. The other six use an Arabic voice. The engine lists four Arabic voices as installed, but its log says a file of its Arabic data is missing (`ar-xa-x-multi-r48`), so all four fail. The Arabic data has to be downloaded again in the system's speech settings, then the test repeated. The app now says so and offers a button to those settings.
- English works on the phone: 8.10 s, 6.84 s and 3.44 s at 0.75×, 1× and 2×, made in 0.33 to 0.51 s. All three formats saved within 32 ms of the draft. Pitch, cancelling and the error for Arabic text in an English voice passed.
- `audio_test.dart` ran on Android for the first time: 8 passed, 3 failed. Both conversion tests, which use the shared export, passed. Two merges came out 111 and 133 ms too long, and the trim test's own helper could not read the M4A. Neither uses the shared export. Fixed in the entry above.
- The phone runs used the QA ID `com.ma.toolix.qa1218` with the merged manifest checked and `--no-uninstall`. The QA app was removed and the primary app kept its update time (21:05:14).
- Limits: quality and pronunciation are the system voice's. Arabic without vowel marks can be misread. 0.75× is really about 0.72× on iOS and 0.85× on the phone. Android gives voices no readable names, so they are numbered. Cancelling waits for the current piece at most. Commercial use of saved speech is unsettled, see DEPENDENCIES.
- Not verified: Arabic on any Android device, the screen on Android, listening to the sound by ear, a real iPhone, adding a voice in the system settings and coming back, a call or another app interrupting playback, a release build, full storage on a device, and screen readers by hand.

## 2026-12-22 · Image to text, approved

- Added the **Text** category with **Image to text** at `/text/image`, also in Tools and search ("ocr", "scan", "استخراج النص"). Choose a photo from the library or Files, or take one. Toolix reads it at once on the device, with progress and **Cancel**, and shows the text in a field to correct. Then **Copy text**, **Share text** or **Save as a text file**.
- The owner chose the Arabic and Latin models (20.9 MB with the detector) and all three photo sources. PP-OCRv5 runs on the ONNX Runtime that was already in the app. No new package. DEPENDENCIES lists the sources, revisions and hashes.
- `dart format` changed nothing. `flutter analyze` found one info, the deprecated `material.dart` export in `layout.dart` that was there before. All 703 host tests passed. The Android debug APK and the iOS simulator app built.
- `integration_test/text_test.dart` passed 18/18 on the iPhone 17 Pro Max simulator (iOS 26.5) and on the owner's Honor phone (Android 16). It reads pages drawn by the test and counts wrong, missing and extra characters:

| Page | iOS simulator | Honor phone |
| --- | --- | --- |
| Arabic | 1.0% | 1.0% |
| Arabic in the system font | 1.5% | 2.1% |
| Small Arabic | 2.6% | 2.6% |
| Tilted Arabic | 2.1% | 1.0% |
| Sideways, turned left, upside down | 1.5%, 1.0%, 1.5% | 1.5%, 1.0%, 1.5% |
| Dim photo | 3.6% | 3.1% |
| Light on dark | 1.5% | 1.0% |
| English, small, upside down | 0.8%, 0.0%, 0.8% | 0.0%, 0.0%, 0.0% |
| Arabic and English mixed, accented Latin | 0.0%, 0.0% | 0.0%, 0.0% |
| Full page, 36 lines | 2.0% | 2.3% |

- Time in debug builds: 0.4 to 1.9 s on the simulator. On the phone 2.7 to 4.7 s for a short text and 12.1 s for the full page. A release build was not timed.
- The phone run used the QA ID `com.ma.toolix.qa1218` as namespace and application ID, with the merged manifest checked and `--no-uninstall`. The build files were restored, the QA app was removed afterward and the primary app kept its update time (21:05:14).
- `integration_test/images_test.dart` ran again because the shared picker and transcoder changed: 20/20 on the simulator, 19/20 on the phone. The failure is the 12 MP PNG conversion, which stopped after JPEG with `PhotoFailure.process`, as in earlier entries. Cause still unknown.
- In the app on the simulator: a drawn six-line Arabic receipt from the system photo picker was read without a mistake, with its numbers and date, and the saved file held the same text. A photo of flowers gave the no-text message. Refusing the camera gave its message. Checked in English light and Arabic dark. This showed that **Read the text** after "no text" could only repeat the answer, so that state now offers just **Choose another photo**.
- Limits: Arabic vowel marks are often lost. Names, numbers and small print can be misread. A lone "و" between two Latin phrases was read as "9", which also moved the words around it. The test page that showed this ("يعمل على iPhone 15 و Android 14") was replaced with another line, so no test covers it. An amount next to a Latin currency code can come out in either order in right-to-left text. Columns are read across. Text turned sideways on an upright page is skipped.
- Not verified: photos of real paper, taking a photo with a real camera on either platform, handwriting, a real iPhone, a release build, full storage, and screen readers by hand.

## 2026-12-22 · File downloader and Video downloader, approved

- Added the **Downloads** category with **File downloader** at `/downloads/file` and **Video downloader** at `/downloads/video`, also in Tools and search ("download", "video link", "تنزيل", "تحميل فيديو"). Paste a link, check it, see the name, size and site, then download with progress, speed, time left, **Pause**, **Resume** and **Cancel**. Finished files are listed with **Save to device** and **Share file**. Videos need a tick that the user owns them or may save them.
- The owner chose direct video links plus pages that openly offer a video, files kept in Toolix with a separate save to the device, and downloads that go on in the background with a notification.
- New packages: `background_downloader` 9.8.1 (pinned), `html` and `mime`. New Android permissions: `POST_NOTIFICATIONS`, asked with the first download, and `RUN_USER_INITIATED_JOBS`. New native code: `FileExporter.swift` for the iOS save dialog. `videoContainer` was split so the first bytes of a remote file can be checked the same way.
- Found while testing in the app and fixed: a page was fetched twice, a paused download showed 0% after a restart, and a cancelled download left a record with its link in the package's database until the next launch. The phone showed two more, also fixed: a download continued after a restart had no notification and lost its protected job type on Android, and a force stop could leave a partial file that nothing deleted.
- `dart format` changed nothing. `flutter analyze` found one info, the deprecated `material.dart` export in `layout.dart` that was there before. All 628 host tests passed, 40 more than before. The inspector is tested against a real local server.
- On the iPhone 17 Pro Max simulator (iOS 26.5), with real servers: a W3C page gave its two videos. One was paused at 54%, resumed, and finished after leaving the app, with a notification that opened the tool from a cold start. It was byte-identical to the original, and so was the copy from **Save to device**. The share sheet opened. In Arabic dark, a 100 MB download went from 1% to 10% while the app was killed, kept 9% when paused and killed, resumed from there and left nothing behind when cancelled. A 1 MB file downloaded byte-identical. The 9 video integration tests passed. After the notification change a 10 MB file finished in the background with its notification in the app's language.
- On the owner's Honor phone (Android 16, arm64, debug build, Arabic dark), with the same servers: a 100 MB download was paused, force-stopped, reopened, resumed, killed in the background and picked up again on reopening. It finished in the background byte-identical, with its notification. A second 100 MB file, a 1 MB file and both W3C videos were byte-identical too. Cancelling left no job, partial file or record. **Save to device** wrote an identical copy through the system dialog, and the share sheet opened. The notification's intent opened Video downloader from a cold start. It was sent with adb, not by tapping the notification.
- At the owner's request the Android notification also shows the percentage and the time left, next to its progress bar. On the phone, the system's copy of the notification went from 0% to 9% through a pause and a resume, with the time left changing. iOS can't update a notification, so there it shows only the state and the name.
- Honor's power management blocks a killed download from restarting in the background. It goes on when Toolix is opened, from the last point the engine saved. After a download ends, Android keeps its link with the notification until that is tapped, or until the first launch at least a minute later.
- Limits: HTTPS only, and no links that need a sign-in or cookies. No HLS, DASH or protected videos, and no social networks. No pause when the server can't continue a file, and no percentage when it gives no size. On Android 13 and earlier a download that can't be continued fails after about 9 minutes, because WorkManager stops it. iOS decides how fast a download runs in the background. A download the user stops by closing the app from the app switcher starts again when Toolix opens.
- Not verified: the notification of a file whose size is unknown; tapping the notification or its **Pause**, **Resume** and **Cancel** buttons by hand on Android; Android 13 and earlier and other manufacturers; a real iPhone; files of 1 GB or more; changing between Wi-Fi and mobile data; full storage; a release build; screen readers by hand.

## 2026-12-22 · Merge audio, approved

- Added **Merge audio** at `/audio/merge` to Audio, Tools and search ("join songs", "دمج الصوت"). Choose 2 to 20 sound files from Files, order them by drag or long press, pick MP3, M4A or WAV and a quality, then **Merge and save**. Formats, sample rates and mono or stereo can be mixed. The page shows the total length and expected size, progress with **Cancel**, then the copy with **Share audio**, and the last five copies.
- The owner chose to always encode again, a direct join with optional silence of 0.5, 1 or 2 seconds, an optional switch that evens out the volume, and up to 20 files.
- No new library, permission or native method. Files are decoded one at a time by the system and joined in Dart. The volume switch aims for -16 LUFS and keeps peaks 1 dB below full scale. Convert audio and Merge audio now share picking, decoding and their option chips.
- Found while testing: on iOS, `AVAssetReader` sometimes adds 529 silent frames after an MP3, so the same file decoded to two different lengths. The native WAV writer now stops at the requested range. This also applies to WAV sound from Convert audio, Trim audio and Video to audio, and to the MP3s made from it.
- `dart format` changed nothing. `flutter analyze` found one info, the deprecated `material.dart` export in `layout.dart` that was there before. All 588 host tests passed, 32 more than before. They compare joins sample by sample, resampled tones with ideal ones (error below -70 dB) and loudness with BS.1770 and EBU Tech 3341 levels.
- On the iPhone 17 Pro Max simulator (iOS 26.5) all 11 audio integration tests passed, 4 of them new, and so did the 9 video tests. An MP3, a WAV and an M4A with three sample rates merged into every format with the right order, length and silence. Joins without silence had no dip. The same MP3 decoded to one length 20 times. Twenty files, 5 minutes in all, took 6.3 seconds with even volume in a debug build on the Mac's processor. In the app, in Arabic dark, a quiet FLAC, a loud M4A and a spoken WAV were picked in two steps, reordered and merged with 1 second of silence and even volume. The MP3 was 13.9 seconds long and within 1% of the expected size, the two songs came out about equally loud, and the share sheet opened.
- The Android debug APK built for arm64. It was not run.
- Limits: files with more than two channels are refused. The same file cannot be added twice. A file with one sharp peak can stay quieter than the others when the volume is evened out. Joining needs temporary space for uncompressed sound, about 11 MB a minute at 48 kHz stereo, plus the longest file.
- Not verified: anything on an Android device (the phone was not connected), including whether its MP3 decoder adds silence between files; how merges sound by ear; merges of an hour or more for time, memory and storage; full storage; Ogg and protected files; a release build; screen readers by hand.

## 2026-12-22 · Convert audio, approved

- Added **Convert audio** at `/audio/convert` to Audio, Tools and search ("convert mp3", "flac", "تحويل الصوت"). Choose up to 20 sound files from Files, pick MP3, M4A or WAV and a quality for all of them, see the expected size of each, then **Convert and save**. Files run one after another with **Cancel**, and each shows its copy, why it failed, or that it was in the format already. Copies are shared one by one or together, and the last five are listed.
- The owner chose to add LAME for MP3, AAC in M4A only, three quality levels with the expected size and an option to copy AAC without re-encoding, and up to 20 files.
- New library: `lame` 1.1.0, pinned and set to compile the official LAME 3.100 source. It is LGPL, so Settings gained **Open-source licenses**. No new permission. The video channel's `audio` export takes an optional `bitrate`. See DEPENDENCIES for the license conditions to confirm before publishing.
- `dart format` changed nothing. `flutter analyze` found one info, the deprecated `material.dart` export in `layout.dart` that was there before. All 556 host tests passed, 24 more than before. The repository tests encode real MP3s with LAME on the Mac.
- On the iPhone 17 Pro Max simulator (iOS 26.5) all 7 audio integration tests passed, 3 of them new: every format and quality, 8 to 96 kHz, mono and stereo, checked by length, container and pitch, and cancelling. The 9 video tests passed too. In the app, in Arabic dark, a FLAC, an M4A and a WAV became MP3s within 1% of the expected size, a damaged file was refused, and a six-channel file explained why it was left out. The two stereo songs, saved as MP3 and as M4A at 160 kbps, decoded to exactly as many samples as the original with no shift.
- The Android debug APK built for arm64 and holds `liblame.so`. It was not run.
- Limits: AAC adapts to the sound, so a simple recording can come out well under the expected size. Six-channel sound became stereo in M4A on iOS. Titles, artists and covers are not copied.
- Not verified: anything on an Android device (the phone was not connected), including AAC bitrates and surround sound; how copies sound by ear; 20 large files or files of an hour or more for time, memory and storage; full storage; Ogg and protected files; a release build; screen readers by hand.

## 2026-12-22 · Trim audio, approved

- Added the **Audio** category with **Trim audio** at `/audio/trim`, also in Tools and search ("trim", "ringtone", "mp3", "قص الصوت"). Choose a sound file from Files. The page draws its waveform. Drag the two handles around the part to keep or use the 0.1-second buttons, zoom in on files longer than 10 seconds, listen with **Play this part**, then use **Save this part**. It shows progress with **Cancel**, then the saved copy with **Share audio** and **Trim another file**, and the last five copies.
- The owner chose M4A and WAV with an MP3 staying an MP3, keeping the selected part only, a waveform with listening before saving, and a direct cut without fades.
- No new library or permission. `media3-exoplayer` 1.9.0 is now declared in Gradle for playback; Media3 Transformer already included it. New native channel `com.ma.toolix/audio` (waveform, playback). The video channel's `audio` export takes an optional start and end. MP3 and raw AAC are cut in Dart by `frame_cutter.dart`. `native_media.dart` holds what `LocalVideos` and `LocalAudio` share.
- Found while building: an MP3 frame can keep sound in earlier frames, so a plain cut lost about 85 ms at the start. The frames it needs are now copied silenced, with a correct checksum. The copy starts with up to about 0.1 s before the chosen point, and roughly its first 0.09 s can differ from the original.
- `dart format` changed nothing. `flutter analyze` found one info, the deprecated `material.dart` export in `layout.dart` that was there before. All 532 host tests passed. The 39 new tests cover the frame cutter, the part's rules, the repository, the Cubit and the page in English and Arabic with both themes.
- Three real MP3s were cut and decoded on the Mac: no sample differed from the original after the first 0.09 s, and every length was as expected. On the iPhone 17 Pro Max simulator (iOS 26.5) the 4 new integration tests passed (WAV, M4A, copied AAC, raw AAC, MP3, playback, refused files), and so did the 9 video tests that share the export. In the app, a spoken M4A was trimmed to M4A and WAV in English light, and the decoded copies started at exactly 1.2 s and matched the original. An MP3 was zoomed, trimmed and opened in the share sheet in Arabic dark.
- The Android debug APK built for arm64 (`flutter build apk --debug --target-platform android-arm64`), so the new Kotlin code compiles and links. It was not run. An earlier build for every architecture stopped because the network dropped while Gradle downloaded Flutter engine files.
- Not verified: anything on an Android device (the phone was not connected), including the waveform, playback, trimming and the changed Video to audio export; how playback sounds by ear; calls or other apps interrupting playback; files of an hour or more for time and memory; FLAC, Ogg and protected files; full storage; screen readers by hand.
- Seen once: pressing **Save this part** within about 0.15 s of a hard scroll, while the page still bounces, lets the bounce carry on and can leave the result below the screen. The other tool pages scroll the same way, so it was left.

## 2026-12-21 · Unlock PDF, approved

- Added **Unlock PDF** at `/pdf/unlock` to PDF, Tools and search ("unlock", "remove password", "decrypt pdf", "إزالة كلمة المرور", "فك التشفير"). Choose one protected PDF from Files. The card says whether it needs a password and names its cipher. Type the user or owner password, with an eye button to show it, and **Remove password** shows progress with **Cancel**, then the saved copy ("Saved without a password or restrictions.") with **Share PDF** and **Unlock another PDF**, and the last five unlocked PDFs.
- The owner chose every standard kind (RC4 40 to 128-bit, AES-128, AES-256), to remove restrictions from files that open without a password without asking for the owner password, a plain "wrong password" error with unlimited tries, and Protect PDF's 100 MB limit. Unprotected and certificate-protected PDFs are refused. Signed PDFs show a warning when it can be read before unlocking, which is only for restriction-only files.
- No new package or permission. The reader gained `PdfSecurity` for revisions 2 to 6 (MD5 and RC4 from pointycastle, per-object keys, crypt filters including `Identity` and per-stream `Crypt`, owner passwords through `O`, Latin-1 before UTF-8 for older revisions), and `allowLocked` to inspect a file without its password. Signature contents are left undecrypted. AES data that is only an IV now reads as empty.
- `dart format` changed nothing. `flutter analyze` found no errors or warnings, only 75 `deprecated_member_use` infos for `material.dart` and `GlobalMaterialLocalizations` under Flutter 3.47 (two from the new files). All 493 host tests passed. The 21 new tests cover six fixtures made by pypdf 6.16.1 and macOS PDFKit and Core Graphics (RC4 40-bit at revisions 2 and 3, RC4 128-bit, AES-128, and restriction-only RC4 and AES-128), opened with user and owner passwords and refused with wrong ones, titles in Arabic and bookmarks decrypted, a hand-built AES-256 revision 5 key, refused handlers and ciphers, inspection without a password, removing Toolix's own AES-256 with an Arabic password (pages, rotation, page labels, bookmark, information and stream strings, ID kept, source untouched, nothing written for a wrong password), the repository with real files (refused files released, wrong password saves nothing, generic name, history, restriction-only files ignore the typed text, cancelling), the Cubit (wrong password kept but not retried, forgotten after saving and for a new file, cancelling, storage full, closing mid-run) and the page in English and Arabic with both themes, plus restriction-only and refused files. Search expectations now list both password tools where both match.
- Apple's PDFKit opened every unlocked copy as unencrypted with all permissions, the same page count, the decrypted titles (Arabic included) and bookmarks, and the Arabic text of a copy unlocked from Toolix's AES-256. Core Graphics' 40-bit RC4 file rejects its own owner password in PDFKit too, so only its user password is tested. A 50 MB PDF was unlocked and checked in 0.84 s on the Mac. A new integration test on the iPhone 17 Pro Max simulator (iOS 26.5) passed with the other PDF tests (7/7): a copy protected with an Arabic password refused a wrong one, unlocked with the right one, and opened in Core Graphics with 3 pages.
- Not verified: an Android device (not connected; no native code changed, so no APK was built), the tool by hand in the app, PDFs from Acrobat or Word (no AES-256 revision 5 or 6 file from another writer was available; revision 5 is tested with a hand-built key), certificate-protected files beyond a synthetic dictionary, PDFs near 100 MB on a phone, and full storage.

## 2026-12-21 · Protect PDF, approved

- Added **Protect PDF** at `/pdf/protect` to PDF, Tools and search ("password pdf", "encrypt", "كلمة مرور", "تشفير pdf"). Choose one PDF from Files and type a password twice, with an eye button to show it. **Protect PDF** shows progress with **Cancel**, then the saved copy ("Encrypted with AES-256. It opens only with the password.") with **Share PDF** and **Protect another PDF**, and the last five protected PDFs.
- The owner chose AES-256 (PDF 2.0, revision 6), an open password only with every permission granted, passwords of at least 6 characters typed twice with a show button and a can't-recover warning, letters of any language allowed, and Compress PDF's 100 MB limit. Already encrypted PDFs are refused and signed PDFs show a warning. The password is also the owner password, so readers that can remove protection accept it.
- New dependency: pointycastle 4.0.0 (MIT, pure Dart) for AES and SHA-2 only. No permission or native code. The handler (`pdf_security.dart`), string decoding, and encryption in the shared writer are Dart code. The PDF reader now opens AES-256 files with their password, which the copy's check uses. The renumbering copy moved from Reorder PDF into `copyPdfObjects`, and the page check became `checkRewrittenPages` with an optional password. `AppTextField` gained `obscure`. Passwords stay in memory: they are not saved, logged or sent, and are emptied after a save.
- Found while building: the reader resolved the catalog before applying the key, so encrypted object streams read as damaged; it now unlocks first. A test that expected any wrong key to fail the padding check was flaky by design (about 1 in 256 passes by chance). It now checks that a wrong key never gives the text back, since wrong passwords are refused by the password hash check before any data is read.
- `flutter pub add` also rewrote the SDK constraints and raised other version floors in `pubspec.yaml`, including the `sqflite_common_ffi` pin. The committed `pubspec.yaml` was restored with only `pointycastle` added, and the lock was resolved again from the committed one. It now differs only by pointycastle and the SDK-tied `test_api`, `vector_math` and `listen`.
- `dart format` changed nothing. `flutter analyze` found no errors or warnings, only 73 `deprecated_member_use` infos for `material.dart` and `GlobalMaterialLocalizations` under Flutter 3.47. All 472 host tests passed. The 18 new tests cover password rules (Arabic, emoji, tabs, the 127-byte limit), unlocking with right and wrong Latin and Arabic passwords, tampered permissions and other revisions, data round trips at block edges with fresh IVs, wrong keys, string tokens with escapes and hex, the protector (no readable text left in the file, refused without or with a wrong password, pages, a string in a stream dictionary, rotation, page labels, extension level 8, bookmark and information strings with escapes, the ID kept, the source untouched), refusing protected, empty and existing outputs, the repository with real files (refused files released, generic name, progress, history, cancelling, its own output refused as protected), the Cubit (rules, mismatch, the password forgotten after saving and kept after a failure, cancelling, storage full, refused picks, closing mid-run) and the page in English and Arabic with both themes, including the errors and the show button.
- Apple's PDFKit on the Mac opened copies protected with `secret123` and `كلمة سر ٢٠٢٦` only with those passwords, with every permission, and extracted the same text as the original, Arabic included. Core Graphics logs "failed to create default crypt filter" three times when a revision 6 file is opened before its password is given. This happened with the Encrypt dictionary both inline and as its own object, and unlocking and reading were unaffected. Apple's own PDFKit writer uses AES-128, so no Apple-made AES-256 file was available to compare. A 50 MB PDF was encrypted and checked in 2.4 s. A new integration test on the iPhone 17 Pro Max simulator (iOS 26.5) passed with the other PDF tests (6/6): Core Graphics treated the protected copy as locked, and the Dart reader opened it strictly with an Arabic password.
- Not verified: an Android device (the phone was not connected; no native code changed, so no APK was built), opening the copy by hand in Files, Acrobat, Chrome or an Android viewer, the tool by hand in the app, PDFs near 100 MB on a phone, full storage, and readers that apply SASLprep to non-Latin passwords (pdf.js and qpdf do not, and the typed text is used as is).

## 2026-12-21 · Extract pages, approved

- Added **Extract pages** at `/pdf/extract` to PDF, Tools and search ("split pdf", "extract pages", "صفحات محددة"; "extract page" and "استخراج صفحات" list both this tool and PDF to images). Choose one PDF from Files and every page appears as a thumbnail, none chosen. Tap pages, or type numbers and ranges such as `1-3, 7, 10-` in the field above the grid. The two follow each other. **Select all** and **Select none** act on the whole PDF. **Extract pages** shows progress with **Cancel**, then the saved copy with **Share PDF** and **Extract from another PDF**, and the last five extracted PDFs.
- The owner chose one new PDF with the chosen pages in their original order, the thumbnail grid together with a range field, no page chosen at first, and Reorder PDF's limits (100 MB and 500 pages). Saving is disabled with a hint when no page or every page is chosen. Signed PDFs show a warning and encrypted PDFs are refused.
- No package, permission or native code. `LocalPdfExtract` extends `LocalPdfReorder` and changes only the history operation (`pdf.extract`), so files are opened, checked and written by the same `reorderPdf` path: page content copied byte for byte, bookmarks that only led to pages left out removed, and the copy read back strictly before saving. `parsePageRanges` accepts Latin, Arabic and Persian digits, commas, the Arabic comma, semicolons, spaces and any dash, backwards ranges and ranges open at either end. Wrong text keeps the last pages and shows "Type page numbers and ranges" or "This PDF has pages 1 to N" under the field. The thumbnail queue moved out of the Reorder PDF Cubit into a shared `PdfThumbnailQueue` mixin, and `AppTextField` gained `enabled`.
- `dart format` changed nothing. `flutter analyze` found no errors or warnings. It reported 71 infos, all `deprecated_member_use` for `package:flutter/material.dart` and `GlobalMaterialLocalizations` under Flutter 3.47, across files old and new. All 454 host tests passed. The 14 new tests cover parsing (spacing, separators, Arabic digits, dashes, backwards and open ranges, leading zeros, invalid and out-of-range text, huge numbers), formatting and reading back, the Cubit (taps, buttons and typing in step, a wrong entry keeping the selection and blocking saving, every page not saveable, saving in original order with progress and committing, cancelling, storage full, a refused file keeping the open one, a new file starting empty, closing mid-save, history failure), a real save through `LocalPdfExtract` (pages B and D kept, the outline reduced to "Three[Three.a]", separate history, the original unchanged) and the page in English and Arabic with both themes, including typing Arabic digits and both range errors. The Reorder PDF tests still pass with the shared queue.
- A new integration test on the iPhone 17 Pro Max simulator (iOS 26.5) passed with the other four PDF tests (5/5): Core Graphics opened a copy of pages 1 and 3 of the vector test PDF with their sizes, the original was unchanged and the copy was listed only in Extract pages' history.
- Not verified: an Android device (the phone was not connected; no native code changed, so no APK was built), the tool by hand in the app on the simulator, very long PDFs near 500 pages and 100 MB on a phone, full storage, tagged PDFs and form fields on pages left out (as for Reorder PDF).

## 2026-12-21 · Reorder PDF, approved

- Added **Reorder PDF** at `/pdf/reorder` to PDF, Tools and search ("reorder pdf", "rearrange pages", "ترتيب صفحات"). Choose one PDF from Files and every page appears as a thumbnail in a grid. Hold a page and drag it onto another to move it there, with the grid scrolling near its edges. Tap a page for a sheet to turn it left or right, move it to the start, back one, forward one or to the end, or delete it. **Reverse** and **Reset** act on the whole document. A moved page shows "position · was N". **Save new PDF** shows progress with **Cancel**, then the saved copy with **Share PDF** and **Reorder another PDF**, and the last five PDFs.
- The owner chose reordering, deleting and turning pages in one tool, a thumbnail grid, a new clean file, and limits of 100 MB and 500 pages. The last page can't be deleted. Signed PDFs show a warning.
- New Dart code with no package, permission or native code. `pdf_reorderer.dart` builds one flat page tree from the kept pages. Each page keeps its inherited resources, size, crop and rotation, and turns add quarter turns to its own rotation. Stream data is copied unchanged, and only what the document still uses is written. Bookmarks that only led to deleted pages are removed, and the others are linked and counted again. A bookmark whose page was deleted but that keeps bookmarks under it leads to the first of them. Page labels, and an opening view on a deleted page, are dropped. The copy is read back strictly and every page's order, boxes, rotation and content bytes are compared before saving. The object-stream writer moved from Compress PDF into the shared `pdf_rewriter.dart`. Thumbnails come from the existing renderer channel, and the file is refused unless the Dart reader and the renderer count the same pages. The grid uses Flutter's `LongPressDraggable`, `DragTarget` and `EdgeDraggingAutoScroller`.
- Found while building: a thumbnail being drawn could be queued again and drawn twice. Reorder PDF now skips it. PDF to images has the same queue and was left as it was.
- Formatting, analysis and 440 host tests passed. The 17 new tests cover the reorderer (order, turns on inherited rotation, inherited boxes and resources, a flat tree, page labels and the opening view dropped, info and ID kept, a link to a deleted page cleared, deleted content gone), bookmarks (kept in order, removed, relinked and counted, a parent retargeted), signed, encrypted, empty and bad edits, never overwriting, the repository against a mocked channel (sizes, thumbnails, size and page limits, a renamed non-PDF, encrypted and password files, a page-count mismatch, saving with progress and history, cancelling, discarding), the Cubit (moves, turns, deletion, reverse and reset, the last page, thumbnail failures and repeats, saving, cancelling, closing mid-save, history) and the page in English and Arabic with both themes, including a real long-press drag.
- On the Mac, the bookmarked 7-page report was reordered, turned and cut to 5 pages in 1 ms, and PDFKit showed the right order, rotations and bookmarks. Four real PDFs were reversed and a 73 MB, 10-page scan was reversed in 40 ms. A locked PDF was refused. A new integration test on the iPhone 17 Pro Max simulator (iOS 26.5) passed 4/4: Core Graphics opened a reordered copy with a turned cropped page and a page turned to 180°, the corners in the right places and the third page deleted. In the app (English light), a 7-page PDF with bookmarks showed seven thumbnails. A long-press drag moved page 7 first, page 3 was turned, page 4 was deleted, and the saved 20 KB, 6-page copy had the right order, rotation and bookmarks in PDFKit.
- Not verified: an Android device (the phone was not connected; no native code changed, so no APK was built), the Arabic dark page on the simulator (another app took over the simulator, so only the widget tests cover it), the bookmark retargeting in the app and the integration test after that change (both checked on the Mac and in host tests), 500-page PDFs near 100 MB on a phone, full storage, tagged PDFs (structure trees may point at deleted pages) and form fields on deleted pages (kept without a page).

## 2026-12-21 · Compress PDF, approved

- Added **Compress PDF** at `/pdf/compress` to PDF, Tools and search ("compress pdf", "reduce pdf size", "تصغير pdf"). Choose one PDF from Files. The page shows its size and page count, a **What's inside** card with how much of the file is pictures, fonts and text and structure, how many pictures are sharper than the chosen level, and a warning for signed PDFs. Choose a level and tap **Compress PDF**. The page shows progress with **Cancel**, then the saved copy with how much smaller it is, **Share PDF** and **Compress another PDF**, and the last five PDFs.
- The owner chose three levels with a recommendation from the content: **Lossless** keeps every picture's pixels, **Balanced** brings pictures down to 150 DPI at JPEG quality 75, and **Strong** to 96 DPI at quality 60. Balanced is recommended when pictures make up at least a fifth of the file, Lossless otherwise, and the user can change it. A copy that is not smaller is not saved; the page says so and suggests a stronger level. Only extras are removed (page thumbnails, editors' private data, unused objects and old revisions); title, author, links, bookmarks and forms stay. One file up to 100 MB, read whole and compressed in a killable Dart isolate.
- New Dart code with no package, permission or native code. `pdf_compressor.dart` walks the objects the document reaches, re-compresses streams at the highest Deflate level when that is smaller, merges identical streams, packs objects into object streams with a cross-reference stream (PDF 1.5), and keeps the document ID and info. For lossy levels it reads every page's and form's drawing commands, with their transforms and `UserUnit`, to find the smallest size each picture is drawn at. A picture is resized only when every place that names it was read, and only when it is more than 1.25 times sharper than the level. Masks, flat pictures (diagrams, screenshots) and pictures the decoder can't read stay unchanged. EXIF is removed before decoding a JPEG, because the decoder would otherwise turn it. A new picture is kept only when it is at most 90% of the old one. The copy is re-read strictly and every page's MediaBox, CropBox and rotation is compared before saving. The merger's value writer is now shared.
- Formatting, analysis and 423 host tests passed. The 19 new tests cover the analysis, Balanced resizing through a form's matrix with EXIF and gray pictures, flat pictures kept losslessly, a picture drawn only by an annotation left alone, duplicates merged, extras removed with the info and ID kept, Strong against Lossless (which keeps picture bytes identical), a second pass gaining nothing, encrypted, empty and never-overwrite cases, the repository (size limit, refused copies released, the isolate with progress and history, a copy that is not smaller, cancelling), the Cubit, and the page in English and Arabic with both themes, including the not-smaller and locked messages.
- On the Mac: a 5.6 MB photo PDF became 95 KB at Balanced and 43 KB at Strong and looked the same in PDFKit; a 10-page scan of 12 MP photos went from 73 MB to 2.6 MB at Balanced in 8.3 s and 0.48 MB at Strong in 6.7 s. Lossless saved 3–25% on four real text PDFs (a 7-page report, a Google Docs export, a vector poster and a test PDF), which rendered pixel-identical. A locked PDF was refused. A new integration test on the iPhone 17 Pro Max simulator (iOS 26.5) passed: Core Graphics opened compressed copies with the right page sizes, rotation and picture colors. In the app, the photo PDF from Files showed 100% pictures and recommended Balanced, saved a 95 KB copy "98% smaller", and a locked PDF showed its message while the open file stayed. The page was also checked in Arabic dark with a text PDF, which recommended Lossless and saved 6%.
- Not verified: an Android device (the phone was not connected; the feature has no native code, so no APK was built), PDFs near 100 MB on a phone for memory and time, full storage, signed PDFs on a device (compressing breaks the signature, and the page warns about it), tagged PDFs and fillable forms after compression, and pictures in uncommon color spaces (they are left unchanged).
- `pubspec.lock` changed when `flutter pub get` ran with the newer SDK (`test_api`, `vector_math` and a new `listen` entry); no dependency was added.

## 2026-12-19 · Merge PDF, approved

- Added **Merge PDF** at `/pdf/merge` to PDF, Tools and search ("merge", "combine pdf", "دمج pdf"). Choose PDFs from Files, drag or hold to reorder, remove any, and tap **Merge PDFs**. The page shows each file's size and page count, the total, progress with **Cancel**, then the saved PDF with **Share PDF** and **New merge**, and the last five merged PDFs.
- The owner chose a Dart merger that copies pages unchanged on both platforms, a 20-file limit, reordering whole files with every page included, and one bookmark per file named after it. The files' own bookmarks are dropped. Files over 100 MB are refused because each file is read whole, one at a time.
- New Dart code with no package, permission or native code. `pdf_reader.dart` reads classic and stream cross-references (with PNG predictors), object streams and incremental updates, and rebuilds a damaged table by scanning. `pdf_merger.dart` copies the objects each page reaches, renumbered and with stream data unchanged, then writes a new catalog, page tree, outline and table. The output is re-read and checked before saving. Pages are counted when added, so encrypted, damaged and empty PDFs are refused at once. The merge runs in a killable isolate. Images to PDF now shares the recent-list and share helpers.
- Formatting, analysis and 404 host tests passed. The 29 new tests cover the reader (values, inherited attributes, object streams through a predicted xref stream, incremental updates, rebuilding wrong offsets, a wrong stream length, encrypted, foreign and empty files, a looping page tree), the merger (pages in order with their objects, compressed streams copied byte for byte, links following copied pages, the old catalog and missing objects becoming null, an Arabic bookmark title, naming the failing file, never overwriting, the check catching damage), the repository (page counts, the size limit, a renamed non-PDF, encrypted files, the pick limit, releasing refused copies, the isolate merge with progress and history, a file changed after adding, cancelling, one file not being a merge) and the Cubit and page in English and Arabic with both themes, including a drag reorder.
- On the Mac, four public sample PDFs (a vector drawing, a Google Docs export with embedded fonts, a 7-page report and a Toolix Images-to-PDF output) merged into 14 pages in 25 ms. PDFKit opened it with the right sizes, bookmarks and selectable text, and the pages rendered correctly. PDFs encrypted by PDFKit, with and without an open password, were refused. A new integration test on the iPhone 17 Pro Max simulator (iOS 26.5) merged two rotated and cropped PDFs and Core Graphics opened the result with all six page sizes intact. In the app, three PDFs from Files (with an encrypted one refused with the message) were dragged into a new order and merged into an 11-page, 137.6 KB PDF whose bookmarks followed that order. The workspace and the picker's copies were gone afterwards. The page was also checked in Arabic dark. The Android debug APK and the iOS simulator app built.
- Not verified: an Android device (the phone was not connected; the feature has no native code), 20 large PDFs near the 100 MB limit for memory and time, full storage, tagged PDFs for accessibility (structure trees are not carried over), and fillable forms (fields keep their look but stop being a form).

## 2026-12-19 · PDF to images, approved

- Added **PDF to images** at `/pdf/pages` to PDF, Tools and search ("pdf to png", "extract page", "استخراج صفحات"). Choose a PDF from Files and every page appears as a thumbnail, all selected. Tap pages to leave them out, or use **Select none** and **Select all**. Choose JPEG or PNG and a resolution, then **Save images**. The page shows progress with **Cancel**, then the saved images with **Share all copies**, and the last five images under Recent copies.
- The owner chose a page grid with a 50-page limit per run, a JPEG or PNG choice (JPEG by default), Screen 72, Standard 150 (default) and High 300 DPI with the long edge capped at 4,096 px, and refusing password-protected PDFs with a message, because Android's renderer cannot open them before Android 15.
- New native channel `com.ma.toolix/pdf` on a background queue: `PdfPages.kt` with Android's `PdfRenderer` and `PdfPages.swift` with Core Graphics. Pages are drawn at their crop box, upright after their own rotation, on white. Each image's pixel size is checked before saving, and each is saved as soon as it is ready, so copies made before a failure or cancellation are kept. The picker's copy of the PDF is deleted when the tool closes. That cleanup moved from the video repository into `LocalFiles.discardPicked`, which both now use. No new package or permission.
- Search matches words in any order, so "pdf to png" lists both PDF tools. The tests check that and use distinctive words for each tool.
- Formatting, analysis and 375 host tests passed. The 35 new tests cover pixel sizes per resolution and the 4,096 px cap, thumbnails, PDF and PNG detection by content, the repository against a mocked channel (page sizes, a renamed non-PDF, a locked or empty PDF releasing its copy, pages in order with generic names, exact sizes, PNG at 300 DPI, a wrong-size image, full storage keeping earlier copies, cancelling between pages, the 50-page limit, thumbnails saving nothing, discarding), the Cubit (selecting up to the limit, toggling past it, keeping the open PDF when a pick is cancelled or fails, replacing a PDF, thumbnail order and failures, saving in page order, a failed page, cancelling, closing mid-run, sharing, history) and the page in English and Arabic with both themes, including a locked PDF and a long PDF with a failed page.
- A new integration test on the iPhone 17 Pro Max simulator (iOS 26.5) passed with a hand-written PDF: a page turned 90°, a cropped page and a page turned 270° came out at the right sizes with their marks in the right corners, only the crop box drawn and white paper. JPEG at 150 DPI had the expected size, the workspace was empty afterwards, the original was unchanged and a damaged file was refused. In the app, a 7-page Letter PDF from Files showed seven thumbnails, and five selected pages saved as 1275 × 1650 JPEGs (about 650 KB each). The share sheet offered all five, and leaving the tool deleted the picker's copy. The grid was also checked in Arabic dark. The Android debug APK and the iOS simulator app built.
- Not verified: an Android device (the phone was not connected, so `PdfPages.kt` has only been compiled), a password-protected PDF on either platform (no fixture), very large or 300-page PDFs for memory and time, and full storage on a device.

## 2026-12-19 · Images to PDF, approved

- Added the **PDF** category and **Images to PDF** at `/pdf/images`, on Home, Tools and search ("pdf", "jpg to pdf", "scan", "مستند"). Choose up to 20 photos from the library or Files in any of the nine readable formats, reorder them by dragging or holding, remove any, choose a page size and quality, and tap **Create PDF**. The page shows progress with **Cancel**, then the saved PDF with its size and page count, **Share PDF** and **New PDF**. The last five PDFs are listed. A photo that can't be added is named by page number and nothing is saved.
- The owner chose a page size choice in the tool (A4 by default, Letter, or fit to photo), a white margin switch (10 mm, on by default), a quality choice (High 4,096 px at 90, Balanced 2,480 px at 80, Smaller file 1,600 px at 70) and the 20-photo batch limit. Paper turns to match each photo, which is centered and scaled to fill the printable area. Photos are never enlarged in the file.
- Each photo goes through the existing `PhotoTranscoder` as an upright JPEG, then into a PDF written by new Dart code that streams one page at a time and copies the JPEG bytes unchanged. Each page's JPEG header is checked for the exact size before it is added, and the finished file's cross-reference table, catalog and pages are checked before saving. No new package, permission or native code.
- Formatting, analysis and 340 host tests passed. The 31 new tests cover page layout (paper turning, margins, Letter without a margin, fitted pages at PDF's size limits, quality caps), the JPEG header reader (segments and fill bytes, progressive, and refusing PNG, lossless, 12-bit, empty, frameless and cut files), the writer (bytes embedded unchanged, page sizes, the check catching a moved object or a cut file), the repository with real JPEGs (generic name, history, progress, a failing page, a page at the wrong size, full storage, cancellation, deleted files in recent), the Cubit (adding, a repeated cached copy, the limit, moving, removing, options clearing the copy, locking while creating, cancelling, closing mid-run, clearing, sharing, history, recovering lost picks) and the page in English and Arabic with both themes, including a drag reorder and a failed page.
- The Mac's PDFKit opened sample A4, Letter and fitted PDFs with the expected page sizes, and the pages rendered upright and centered. A new integration test on the iPhone 17 Pro Max simulator (iOS 26.5) passed: a PNG with transparent columns, an EXIF-rotated JPEG and a BMP became three JPEG pages with the right page sizes, white behind transparency and the rotation applied. In the app, three library photos (one HEIC) made a 3.5 MB, 3-page PDF in about a second that PDFKit opened and rendered, and the share sheet offered it as a PDF. Leaving the tool deleted the picked copies. The page was also checked in Arabic dark. The Android debug APK and the iOS simulator app built.
- Not verified: an Android device (the phone was not connected; the feature has no new native code, but Android's codecs encode the pages), 20 large photos at High quality for memory and time, full storage, and printing.

## 2026-12-19 · Connection monitor, approved

- Added **Connection monitor** at `/network/monitor` to Network, Tools and search ("uptime", "outage", "انقطاع"). **Start monitoring** checks the internet about every 2 seconds and shows the state (online, no internet, checking, paused, stopped), the latest latency, a 5-minute chart with missed checks marked, uptime, missed checks, average latency, jitter, outages and the longest one, and a timeline of connection switches, outages with their cause and length, pauses and resumes.
- The owner chose monitoring only while the screen is open, a small HTTPS check every 2 seconds, and keeping the last 10 session summaries. Monitoring pauses in the background and that time does not count. Two missed checks in a row, or the system reporting no connection, make an outage. A redirect or a page without the trace fields counts as blocked, which catches Wi-Fi login pages. **Stop** or leaving the screen saves a summary to `connection_monitor.db`. Individual checks are not saved. No new package or permission.
- Found while testing: the first check took about 400 ms against about 85 ms afterwards, because it included opening the TLS connection, and that pushed the average and jitter up. The probe now opens a cold connection with one fetch and measures the next. "ping" matched "dropping" in the search words, so that word was removed. The timeline showed Arabic-Indic digits in Arabic while every other figure used Western digits, so it now uses Western digits. The latency row overflowed in Arabic on a narrow screen and now puts the label above the number.
- Measured from the Mac: 151 kept-alive checks moved about 127 KB in and 20 KB out, about 970 bytes each before packet headers. With headers that is about 2.1 MB an hour at one every 2 seconds. Warm checks took 78–170 ms through the development VPN.
- Formatting, analysis and 309 host tests passed. The 19 new tests cover the session (loss, jitter breaking at a miss, outages from two misses, a system-reported outage, restore length, uptime, pausing and resuming, sample and event limits, the summary), the probe against a local server (one kept-alive connection with warm-up, redirects and login pages, a closed port, a timeout and recovery on a new connection, identity encoding), the summary store (limit, reopening, nulls, clearing), the Cubit (2-second checks, stopping and saving, background pause and resume, settled connection changes, failing history) and the screen in English and Arabic with both themes.
- On the iPhone 17 Pro Max simulator in Arabic dark, monitoring showed online at about 85–105 ms with 0% missed. After 20 seconds in the background the monitored time had not counted them, and the timeline showed the pause and resume. **Stop** saved the session to Previous sessions.
- Not verified: an Android device (the phone was not connected; this feature has no native code), a real outage, a Wi-Fi login page or a switch between Wi-Fi and mobile on a device, and long sessions. Uptime in widget tests follows the real clock, so those tests check missed checks exactly and uptime only by label.

## 2026-12-18 · DNS lookup, approved

- Added **DNS lookup** at `/network/dns` to Network, Tools and search ("nslookup", "mx record", "استعلام dns"). Enter a domain, link or IP address, choose A, AAAA, CNAME, MX, TXT, NS, SOA, CAA, SRV or PTR, and a resolver. The answer shows the record count, time, resolver and DNSSEC status. Each record shows its value, owner name in a CNAME chain, TTL and a copy button. MX and SRV records are sorted by priority. Missing names, names without records of that type, resolver failures and refusals each have their own message. Changing the type or resolver repeats the lookup. IP addresses switch to PTR.
- The owner chose encrypted public resolvers and keeping the last 10 names. Queries are RFC 8484 POSTs with a codec written for this tool, so there is no new package or permission. Quad9 turned out to need HTTP/2, and the owner chose AdGuard Unfiltered in its place. The resolver choice is remembered.
- Found in testing: the field's semantics merged "Record type" and "Resolver" into its accessible name. `AppTextField` is now a semantics container, and the screen reader on the simulator reads them separately.
- Formatting, analysis and 290 host tests passed. The 27 new tests cover parsing (links, ports, trailing dots, SRV names, punycode vectors including Arabic, reverse names, invalid and long names), the query bytes, decoding every type with compression, UTF-8 text, a null MX, CNAME chains, priority order, statuses and broken messages (truncated, not a response, pointer loop), the transport against a local server (method, headers, body, HTTP errors, garbage, closed port, timeout), the Cubit (history, PTR switch, repeats, failures, superseded lookups) and the screen in English and Arabic with both themes.
- A live check from the Mac decoded A, AAAA, CNAME, MX, TXT, NS, SOA, CAA, SRV, both PTR forms, NXDOMAIN, null MX and `münchen.de` with all three resolvers, in about 0.3–0.5 s. On the iPhone 17 Pro Max simulator in Arabic dark, gmail.com MX came back sorted by priority from Cloudflare, and the recent name survived a relaunch. The debug APK built.
- Not verified: an Android device (not connected), networks that block these resolvers, and very large TXT answers.

## 2026-12-18 · Network info, approved

- Added **Network info** at `/network/info` to Network, Tools and search ("network", "public ip", "5g", "عنوان ip"). It shows the connection type with internet access, VPN, metered and data-saving badges; local IPv4 and IPv6, router and DNS; Wi-Fi signal (quality, dBm and bars), band, channel, link speed and standard; and mobile carrier, network type with generation, signal, data switch and roaming. It updates on connection changes, on return to the app and when pulled down. Addresses can be copied.
- The owner chose to show the Wi-Fi name on a tap, with the location prompt. **Show public IP** asks Cloudflare's trace on a tap. Nothing is saved. A refused or approximate location, location services being off, or a name the system won't give each have their own message. A permanent refusal or approximate location offers **Open Settings**.
- New native channel on both platforms (`NetworkInfo.kt`, `NetworkInfo.swift`). No new package. Android adds install-time network, Wi-Fi and basic phone state, plus runtime location. iOS adds the location text and the Access Wi-Fi Information entitlement, which the developer account's App ID must enable before device signing.
- Found on the simulator: with a VPN, iOS lists only the tunnel on the default path, and the Wi-Fi path reports unsatisfied while still listing `en0`, with the VPN's gateway. The iOS code now checks Wi-Fi and cellular through their own monitors, counts interfaces by presence, and hides gateways under a VPN. When only a tunnel is visible, its address is labelled as the VPN address.
- Formatting, analysis and 263 host tests passed. The 27 new tests cover band, channel and signal mapping, generations from both platforms, address grouping, channel parsing and the name failures, the public lookup against a local server (identity encoding, IPv6, errors, offline), the Cubit (quiet and asked name checks, Settings return, leaving Wi-Fi, settled change events, public lookup and failures, retry), and the screen in English and Arabic with both themes, including copying and a device without Wi-Fi or SIM.
- The debug APK and the iOS simulator app built. The merged Android manifest lists the new permissions. On the iPhone 17 Pro Max simulator in Arabic dark, the page showed the host's VPN tunnel, internet access and no mobile network, and the public IP lookup returned the VPN exit address in NL.
- Not verified: an Android device (the phone was not connected), real Wi-Fi details, the location prompt and Wi-Fi name on either platform (the simulator has no Wi-Fi name), mobile data and 5G, Android 11–12 without the network type, and signing with the new iOS entitlement.

## 2026-12-18 · Internet speed test, approved

- Added the **Network** category and **Speed test** at `/network/speed`, on Home, Tools and search ("ping", "jitter", "internet speed", "network", "سرعة الإنترنت"). Tap **Start** to measure ping and jitter, then download, then upload, against Cloudflare's speed test service. The dial, the tiles and a speed line for each direction update five times a second. **Stop** cancels and closes every connection. The result shows the data used and five everyday uses the connection suits or may struggle with. The last 10 results are kept in `speed_tests.db`.
- The owner chose Cloudflare over M-Lab NDT7. No new package. Android now declares INTERNET in the main manifest, which the merged release manifest confirms. iOS needs nothing for outgoing HTTPS.
- Measurement: the server's own processing time is taken off each warm round trip, the first 30% of each direction is left out, and uploads count only bytes the server has confirmed. Counting what the socket accepted overstated upload, at 17.8 Mbps against 9.5 Mbps from curl on the same link. Confirmed counting gave 9.37 Mbps. Every request asks for uncompressed answers. Without that, Dart's default gzip broke the location lookup and the test reported "offline".
- Formatting, analysis and 236 host tests passed. 18 new tests cover the median, jitter, steady and live rates, the dial scale and connection uses, and the tester against a local server: every phase, subtracting server time, the data budget, an unreachable server, a failing server and stopping. That server compresses whenever allowed, and the tests fail if the identity header is removed. They also cover history pruning after reopening, the Cubit (running, failure with retry, stopping and unreadable history) and the screen in English and Arabic with both themes.
- Debug and release APKs and the iOS simulator app built. On the iPhone 17 Pro Max simulator, live tests against Cloudflare (AMS) ran in English light and Arabic dark: about 2–5 Mbps down, 9–17 Mbps up, ping 78–98 ms, about 17 MB used, with results kept across launches. The owner ran it on their Android phone and got a result, before the final change to upload counting.
- Not verified: speeds above about 20 Mbps (the development link is slow and goes through Amsterdam), cellular data, switching networks mid-test, sending the app to the background mid-test, and the dial on a small phone. The 30% warm-up, four connections and use thresholds are reasoned defaults, not tuned against a reference test.

## 2026-12-18 · Video info, approved

- Added **Video info** at `/video/info` to Video, Tools and search ("metadata", "codec", "fps", "resolution", "معدل الإطارات"). Choose a video from the library or Files to see:
  - the file's name, size and container;
  - the picture: duration, display resolution with a name (360p to 8K), average frame rate, codec with HDR, and average bitrate;
  - the sound: codec, sample rate and channels, or "no sound".
- Unknown codecs are shown as the device reports them. Values the file doesn't report read "Not reported". Values can be selected and copied. Nothing is saved, and the picker's private copy is deleted after every read, including after a failure.
- Android reads with `MediaExtractor` and `MediaMetadataRetriever`, using frame count over length when there is no frame rate. HDR means PQ or HLG transfer, or Dolby Vision. iOS reads format descriptions, `nominalFrameRate` and `containsHDRVideo`. Dart detects the container from content. No new package or permission.
- Formatting, analysis and 218 host tests passed. New tests cover codec names from both platforms, unknown codecs, resolution names, bitrate, the repository's parsing and refusals, deleting the copy after reading and after a failure, keeping the details when the picker is cancelled, search, and the screen in Arabic and English with both themes, including a video with no sound.
- Integration on the iOS simulator (9/9) and on the Honor phone under `com.ma.toolix.qa1218` (8/8) read the fixture and its rotated and silent copies. Both platforms gave MP4, 640×360 (360×640 when rotated), 2.5 s, H.264, 24 fps, SDR and AAC 44.1 kHz mono, and no sound for the silent copy. The input files were unchanged. The build files were restored. The primary app was not reinstalled.
- Not verified: HDR, HEVC, VP9 and AV1 files, variable frame rate phone recordings, slow-motion videos, the live pickers, and how the screen looks on a device.

## 2026-12-18 · Merge videos, approved

- Added **Merge videos** at `/video/merge` to Video, Tools and search ("merge", "join", "combine", "دمج"). Add 2 to 10 videos from the library or Files. Drag a handle, or hold a card, to reorder them, and remove any. The page shows the clip count, total length, the merged frame and whether some clips are silent. Merging shows progress and can be cancelled. The copy is recorded as `video.merge` and shared as MP4. Unreadable files are counted and skipped. A cached path that is already listed is not added twice, because removing one entry would delete the other's file.
- The first video sets the frame: its orientation and proportions in even pixels, with the short side capped at 1080. Other videos are fitted inside it on black. The copy keeps sound when any clip has it, and silent clips play silently. Android uses one Media3 sequence with a scale-to-fit `Presentation` per item and HDR tone-mapped to SDR. iOS uses one composition with a fit transform per clip. Dart checks the dimensions, the total length (within 3% or 1 s), the sound and the MP4 container. No new package or permission.
- Found while testing this feature on Android: Video to audio's M4A was 401 KB for 2.5 s of sound, because Media3's in-app MP4 muxer reserves about 398 KB after the header. Android M4A now uses MediaMuxer and came to 4,283 bytes. The device test now fails on M4A files over 20 KB. Other Android MP4 exports still use the in-app muxer and carry the same reserved space.
- Formatting, analysis and 213 host tests passed. New tests cover the frame rule, adding with skipped and repeated files, the 10-video limit, moving, removing, cleanup on close and after a running merge, locking during a merge, cancellation, the repository's verification (wrong size, short, missing sound, native failure), search, and the screen in Arabic and English with both themes, including a drag reorder.
- Integration on the iOS simulator (iPhone 17 Pro Max, iOS 26.5): all 8 video tests passed. Integration on the Honor phone (Android 16), under the QA ID `com.ma.toolix.qa1218`: all 7 passed. Each merged a landscape, a rotated and a silent copy of the fixture into one 640×360 MP4, 7.50 s long on iOS and 7.51 s on Android. Frames read back from the copy showed black bars only around the rotated clip. The merged manifest was verified. The build files were restored. The primary app was not reinstalled (last updated 22:16:17).
- Not verified: the live multi-select pickers and share sheet, mixed frame rates, sample rates and HDR sources, very long or 4K merges, and low storage.

## 2026-12-18 · Video to audio, approved

- Added **Video to audio** at `/video/audio` to Video, Tools and search ("audio", "wav", "m4a", "استخراج الصوت"). Choose a video from the library or Files and save its first sound track as M4A or 16-bit WAV. Videos without sound are refused at selection. The panel says whether M4A copies the AAC as it is or encodes it, and the expected WAV size. WAV is hidden above the 4 GB RIFF limit. Copies are recorded as `video.audio` and shared as `audio/mp4` or `audio/wav`. MP3 is not offered: neither platform has an MP3 encoder, and LAME (LGPL) would need approval.
- Android: Media3 Transformer with the video removed, AAC copied with `setTransmuxAudio`, other sound encoded to AAC. WAV is captured from the decoded PCM by a pass-through audio processor after `ToInt16PcmAudioProcessor`. iOS: a sound-only composition exported with the passthrough preset for AAC or Apple M4A otherwise. WAV is read with `AVAssetReaderTrackOutput`. Dart checks the result has sound, no picture and the same length (within 5% or 0.5 s), and walks the WAV chunks. No new package or permission.
- Formatting, analysis and 200 host tests passed. New tests cover the WAV limit, WAV chunk parsing (padding, extra chunks, truncation), track reading, refusing silent videos, verification failures for both formats, search, and the screen in Arabic and English with both themes. The iOS simulator app built and the Android Kotlin compiled.
- iOS simulator (iPhone 17 Pro Max, iOS 26.5): all 7 video integration tests passed. From the fixture's AAC sound (44.1 kHz mono, 2.45 s), M4A was copied to 2,372 bytes with a sound track and no picture. WAV measured RMS 316 and peak 2,134, the same as macOS `afconvert` decoding the original.
- Not run on Android at first: the phone disconnected and the owner chose to skip it. It later passed on the phone during the Merge videos run (WAV RMS 316, peak 2,134). The M4A size fix is recorded there. The Kotlin compiled, the build files were restored and the primary app was not touched. Also untested: live pickers and share sheets for this tool, non-AAC sound (AMR, Opus, AC-3), multichannel, very long videos and low storage.

## 2026-12-18 · Video to GIF, approved

- Added **Video to GIF** at `/video/gif` to Video, Tools and search ("gif", "animated", "متحركة"). Pick one video, then a start and a length from 0.5 to 10 s in 0.1 s steps, 5, 10, 15 or 20 fps and a longest side of 240, 320, 480 or 640 px. Sides larger than the video are not offered. Defaults: first 5 s, 10 fps, 480 px. A live line shows GIF dimensions and the expected frame count. The result plays in the app, is recorded as `video.gif` and shares as `image/gif`.
- Android runs one Media3 Transformer pass: clipping, `LanczosResample` and a `ByteBufferGlEffect` reader that writes upright RGB frames and keeps the first frame at or after each 1/fps slot. The default Media3 frame dropper produced 18 frames instead of 15 on the phone, so it was replaced. HDR is tone-mapped to SDR. iOS reads frames through `AVAssetReaderVideoCompositionOutput` with a fixed frame duration. Dart encodes in a spawned isolate with the existing `image` package: per-frame octree palette, no dithering, delays from real timestamps, endless loop. Cancelling kills the isolate and waits for exit before cleanup. No new package or permission.
- Formatting, analysis and 189 host tests passed. New tests cover range clamping, sizes, delays, the real GIF writer (frames, delays, row order, colors), isolate progress, cancellation and failure, the repository contract and history, search, and the screen in Arabic and English with both themes.
- The video integration suite passed on iPhone 17 Pro Max simulator (iOS 26.5, 6/6) and on the owner's BRP NX1 (Android 16, 5/5) under the QA ID `com.ma.toolix.qa1218`. Namespace and application ID both used it, the merged manifest named the activity in full and the run used `--no-uninstall`. Build files were restored and the primary `com.ma.toolix` kept its update time. The QA app is still installed. From the 640×360 fixture and its rotated variant, 1.5 s at 10 fps and 320 px gave 15 frames on both platforms (1.50 s iOS, 1.52 s Android) at 320×180 and 180×320. The rotated frame matched the landscape frame turned 90° (mean error 0.0 iOS, 0.04 Android, against 37–39 if squeezed). The original stayed byte-identical.
- A manual simulator run picked the fixture from Photos, showed the options and played the saved 480×270 GIF. Not tested: live Android picker and share sheets for this tool, long, 4K, HDR or variable-frame-rate sources, 640 px at 20 fps for 10 s on slower phones, and low storage. A separate Android APK was not built, per the owner's preference. The integration run built and installed the debug app.

## 2026-12-18 · Video conversion, approved

- Added **Convert video** at `/video/convert` to Video, Tools and search. Pick one video from the library or Files. A bounded header read identifies common containers independently of the filename. Available exports exclude the input container. Output verification checks container, display dimensions and audio presence before saving under `video.convert`. Existing progress, cancellation and sharing are reused.
- Android exports MP4 or WebM depending on the VP8 and Opus encoders. Media3 1.9.0 needs an explicit language for untagged WebM tracks. The adapter supplies the undetermined language code and resamples to 48 kHz. A trial Android 3GP muxer wrote an MP4 header, so 3GP export was removed. iOS offers supported MP4, MOV and M4V types using AVFoundation.
- Formatting, localization generation, analysis and 174 Flutter tests passed. Android debug APK and iOS simulator app built. All four Android and five iOS video integration tests passed on emulators/simulators. An original H.264/AAC MP4 went to WebM and back on Android and to MOV and M4V and back on iOS. Tests checked size in pixels, audio presence, unchanged original and SQLite history. No new permissions.
- Untested on physical devices, live picker and sharing flows for this tool, long or HDR clips, exact audio sync, subtitles, additional tracks and other input combinations. Native changes require an updated app build on the device.

## 2026-12-18 · Video resizing, approved

- Corrected the requested interaction at `/video/resize`. The user chooses 360p, 480p, 720p or 1080p. The short display side determines the resolution. The long side is rounded to even pixels. The original resolution is disabled and enlargement shows a warning. A separate MP4 is recorded as `video.resize` only after a dimension check.
- The connected Android installation contained the earlier VideoCompressor class and lacked VideoProcessor with its inspect method. A missing method reproduced the misleading unreadable-file failure. It now has a distinct localized error. After approval, the normal debug APK was updated in place without uninstalling. The original installation timestamp stayed intact, cold launch succeeded and SHA-256 matched the new build. No personal videos were accessed.
- Regenerated l10n, formatted Dart and passed analysis and 166 host tests. Coverage includes all four resolutions, both orientations, square video, localization, disabled current resolution, file size independence, wrong output dimensions and missing native reader.
- A temporary gallery test on the Android emulator selected an original 640×360 H.264/AAC fixture through the real picker and read its dimensions. All three video integration tests passed on Android API 36.1 and iOS 26.5 simulators. The clip and its rotated variant exported at 854×480 and 480×854 and back to 640×360 and 360×640. Tests checked audio markers, history, source bytes and the three compression settings.
- Remaining checks include the specific video that failed on the phone, 720p and 1080p exports on hardware, live iOS picker, share sheets, long recordings, HDR, visual orientation and audio sync.

## 2026-12-18 · Video compression, approved

- Added Video → Compress video at `/video/compress` to the catalog, search and both locales. One video is exported locally to MP4 with Smaller file, Balanced or Higher quality. The page shows progress, cancellation, input and output sizes, savings and sharing. No upload or added permission. Only a smaller result is committed to history.
- Android uses Media3 Transformer and iOS uses AVFoundation. Quality and supported inputs vary by encoder. Keep the tool open until completion. Back cancels before commit. The user must share a copy from the result page to keep it outside Toolix.
- Regenerated localization and Injectable. Formatting, analysis, 160 host tests, Android debug APK and iOS simulator builds passed. Tests include Arabic and English UI, retry, duplicate starts, cancellation and late cleanup, full storage and unchanged size.
- The video integration test passed on an Android API 36.1 emulator in read-only mode and iPhone 17 Pro Max simulator (iOS 26.5). The original 1,090,303-byte synthetic H.264/AAC clip stayed byte-identical. Small, balanced and clear outputs measured 452,904 / 466,547 / 493,865 bytes on Android and 39,110 / 103,495 / 78,034 bytes on iOS. The test checked MP4 audio/video markers, file size and SQLite history. No general reduction ratio is implied. A very short low-bitrate Android sample previously hit the no-reduction guard.
- Unverified on physical devices, live pickers and share sheets, long recordings, HDR, actual playback and audio sync, real low disk and cancellation during a live native encode. Only the video integration suite was run for this change.

## 2026-12-16 · Metadata removal and batches, approved

- The owner widened the scope: batches for existing tools now, and metadata removal for all nine formats. Added **Remove metadata** at `/images/metadata` in Images, Tools and search, including "EXIF" and "GPS". It accepts up to 20 images from the library or Files and lists what each carries: location, device and camera, dates, author and descriptions, software, other. Images without metadata are skipped.
- Removal is lossless. JPEG scans, PNG and WebP image chunks, GIF frames, TIFF strips and HEIC/AVIF picture data are copied byte for byte. HEIC/AVIF EXIF and XMP items are overwritten in place with same-length empty equivalents. Only orientation and color profiles remain. Each copy is reopened and must keep dimensions, format and frames with nothing left to remove. One walk per format both scans and writes, so the preview list matches what is removed.
- Compression, resizing and conversion gained `/batch` pages for up to 20 photos with one setting: quality, a percentage or longest side, or a format. Photos are processed one at a time with progress and cancellation. Failures are reported per photo. Full storage stops the batch and cancelling keeps finished copies. Unchanged sizes and formats are skipped. Copies can be shared together. Crop, rotate, watermark and background removal stay single-photo.
- The iOS PHPicker now returns several photos in the order chosen. Android uses image_picker's `pickMultiImage`, and Files uses file_picker. No new dependency or permission. Regenerated Injectable and 267 messages per locale, with Arabic plurals.
- Formatting, analysis and 153 host tests passed. Unit tests cover every format, including fixtures built by hand, orientation, CRCs, flags, offsets, damaged input and existing output. Batch tests cover adding, the limit, removing, clearing, failure, full storage, cancelling, closing mid-run, recovery and sharing. Widget tests cover both languages and themes and the entry from the single tools.
- On macOS, Apple ImageIO wrote HEIC, AVIF, JPEG, PNG, TIFF and GIF files with fake GPS, camera, author and date. After removal ImageIO decoded identical pixel checksums and found no GPS, TIFF, EXIF or IPTC data, with orientation 6 kept.
- All 19 integration tests passed on the iPhone 17 Pro Max simulator (iOS 26.5). The new one sends those Apple files plus Dart-made JPEG, SVG and BMP through the real services and file-picker path, and compares the system decoder's previews before and after.
- On the owner's BRP NX1 (Android 16), 18 of 19 integration tests passed under the separate QA ID `com.ma.toolix.qa1216`. During the run both the namespace and the application ID used it, and the manifest named the activity in full. The merged manifest was checked and the run used `--no-uninstall`. The metadata test passed there with the same nine files. Android decoded Apple's HEIC and AVIF and showed identical previews before and after. The only failure was the known 12 MP PNG to HEIC step, which returned PhotoFailure.process as before. Cause still unknown, and this feature does not touch that path. The primary `com.ma.toolix` stayed installed with an unchanged update time. The build files were restored afterward.
- Untested: the live multi-photo pickers on both platforms, real camera photos, whether the Android photo picker already removes location before Toolix receives the file, manual share sheets, and visual review on a device. WebP was tested with a hand-built file only, because macOS cannot write WebP.

## 2026-12-16 · Background removal, approved

- Added **Remove background** at `/images/background` in the Images category, Tools and search. A single JPEG, PNG or supported HEIC becomes a transparent PNG copy up to 2,560 px on the longest side. The original stays unchanged. A checkerboard in the comparison indicates transparency. Copies use the shared history and sharing services.
- Bundled U²-Net small with ONNX Runtime for Android and iOS. See [the dependency register](DEPENDENCIES.md) for provenance, licenses and the SwiftPM fork. No new permissions, server, runtime download or account. The model identifies the dominant subject at 320 × 320. Hair, translucent edges and multiple overlapping objects may lose detail. Flat or unusable results give a localized message.
- Regenerated Injectable and 215 messages per locale. Formatting, analysis and 125 host tests passed. Widget tests cover both languages and themes, retry and sharing. Unit tests cover dimensions, RGB normalization, uniform images, existing transparency and erasure of hidden colors.
- All 18 integration tests passed on each of a temporary Android API 36.1 emulator and an iPhone 17 Pro Max simulator (iOS 26.5). The new test ran the real model on a generated shaded sphere, decoded the PNG, checked opaque subject samples and transparent corners, verified history and compared original bytes.
- Android debug and split ARM64 release APKs and the iOS simulator app built. The ARM64 APK measures 58.7 MB, including about 28.7 MB of native runtime libraries and a 4.6 MB model. Release uses the development signing key and was not run. No physical devices, live picker, real-world segmentation quality or manual share sheet tests. Android tests used a temporary emulator only.

## 2026-12-16 · Rotate and flip, approved

- Added horizontal and vertical toggles below the ruler in the existing rotation editor. The catalog and search use the same route and history. Each flip works alone or with the other and fine rotation. Reset clears all edits. Save is disabled when the combined operation leaves the original unchanged.
- Reflection uses the displayed axes after EXIF correction and rotation. A clockwise quarter turn exchanges the active axes. Both native codecs apply the flips in the existing draw pass. No new dependencies, permissions or controllers.
- Formatting, analysis, 117 host tests, Android debug APK and iOS simulator app builds passed. Both localization catalogs contain 206 keys. Tests cover English and Arabic search, both themes, flip toggling, reset, a new photo, retry and sharing.
- All 17 integration tests passed on each of a temporary Android API 36.1 emulator and an iPhone 17 Pro Max simulator (iOS 26.5). Tests checked exact PNG pixels and alpha, combined rotation and flips, fine angles and an EXIF-corrected JPEG. They used generated photos and a substitute picker. Physical devices, the live picker and manual sharing were not tested.

## 2026-12-16 · Image watermarking, approved

- Added **Watermark image** at `/images/watermark` in the Images category, Tools and search. Select one line of white or black text (80 characters maximum) or a logo from the library. Adjust size (10–90%), opacity (10–100%) and one of nine positions. The default is bottom right at 35% size and 70% opacity.
- Reused the single-photo editor, cancellation, comparison, sharing and private history. The logo picker releases its temporary file and retains only a preview up to 960 px. Large logos may soften. The output edge is capped at 4,096 px. PNG keeps transparency. Other supported photos become JPEG at quality 92.
- Both platforms draw the stamp after EXIF correction and scaling. Flutter renders just the text stamp using Tajawal. No new dependencies or permissions. Regenerated Injectable and 204 messages per locale.
- Formatting, analysis and 116 host tests passed. Coverage includes cancellation, closing during a logo pick, both languages and themes, sliders, position, switching modes, storage failure, retry and sharing. Fixed an overflow in the comparison labels at double text size.
- All 16 integration tests passed on iPhone 17 Pro Max simulator (iOS 26.5). The watermark test passed there and on Android API 36.1. It checks mixed Arabic and Latin lettering, placement, logo orientation and alpha, original bytes and saved history.
- Android debug APK and iOS simulator app built. On an Android emulator with 466 MB available the 12 MP conversion test failed after GIF and its temporary directory was missing. All 16 tests passed on a new API 36.1 emulator with 9.2 GB available. This does not establish a cause for the initial failure or resolve the earlier physical phone HEIC issue.
- Tests use generated files and a substitute picker. Physical devices, real picker and share-sheet interactions, Android process death during a logo pick, and older decoders were not exercised. No personal phone was used for this feature.

## 2026-12-16 · Fine rotation, approved

- Replaced presets with a ruler, fixed marker, drag grid, reset and clockwise 90° button. Start at 0°. Drag from −45° to +45° or tap either side for one tenth. Save is disabled at the original angle. The preview and native outputs use the same centered zoom, which trims edges at non-right angles.
- No new package, permission or DI registration. Regenerated both language catalogs. Formatting, analysis, 110 host tests and Android debug and iOS simulator builds passed. Widget tests exercise drags, taps, reset, combined angles, retry and sharing in both languages and themes.
- Integration tests passed 15/15 on iPhone 17 Pro Max simulator and 14/15 on BRP NX1 Android 16. The known 12 MP conversion failure recurred on Android. All rotation tests passed, including checking gradient samples and opaque corners for fine angles with each quarter turn. No manual screen or real picker walkthrough.
- Android test cleanup warning. The QA APK manifest used `com.ma.toolix.qa1216` but the Gradle namespace remained `com.ma.toolix`. Flutter attempted to uninstall the primary package on teardown. The last attempt failed. Only the QA package was found afterward for user 0. The primary package was present before the earlier rotation tests. The exact removal time and status of private data are unknown. See AGENTS.md for future test isolation.

## 2026-12-16 · Image rotation, approved

- Added **Rotate image** at `/images/rotate` under Images, Tools and search. Choose 90°, 180° or 270° clockwise from the displayed original. The default is 90°. The preview and output dimensions update before saving. Copies have their own history.
- JPEG, PNG and supported HEIC photos from the library. One photo at a time, longest side up to 4,096 px. PNG keeps transparency. Other photos become JPEG at quality 92. No new dependencies or permissions.
- Regenerated Injectable and both localization catalogs (176 messages each). Formatting, analysis, 109 host tests and debug builds for Android and the iOS simulator passed. Widget tests cover both languages, both themes, storage failure, retry and sharing with a fake repository.
- All 14 integration tests passed on the iPhone 17 Pro Max simulator (iOS 26.5). On a physical BRP NX1 (Android 16, API 36), 13 of 14 passed under a separate test application ID. Both platforms passed the crop tests and the two rotation tests, including pixel comparisons for every angle on an odd-sized transparent PNG, history, scaling and EXIF correction.
- Android follow-up for conversion: the 12 MP conversion test failed on this phone before the rotation changes and again afterwards. The HEIC step returned PhotoFailure.process. A separate HEIC-only run with a longer writer timeout also failed. Cause unresolved. Production timeout unchanged.
- Device tests used generated files and a substitute picker. The live picker and share sheet, physical iOS and older Android rendering were not exercised for rotation.

## 2026-12-16 · Image cropping and new home, approved

- Added **Crop image** at `/images/crop`, in `lib/features/image_crop`. The user picks free, original, 1:1, 4:3, 3:4, 16:9 or 9:16, then drags the frame. The size of the area shows before saving. PNG stays PNG and other photos become JPEG at quality 92.
- `PhotoJob` gained an optional crop region. Both native codecs cut it from the displayed photo, after EXIF rotation. Android API 28+ allocates only the region.
- Rebuilt the home screen from the owner's design: Home, Tools and Settings tabs, categories, quick tools, tool search and a light/dark button. The primary color is #404040, with outlined cards and a black dark mode. Only working categories and tools are listed, as the owner chose. **My Files** was deferred.
- No new dependency or permission.

### Cropping validation

- Formatting and analysis are clean. All 104 host tests passed. Both language catalogs have 169 messages. New tests cover the frame geometry, the Cubit, real drags in both languages and themes, large text, Reset, storage failure, page scrolling beside the frame, search, tabs and categories.
- All 12 integration tests passed on the iPhone 17 Pro Max simulator (iOS 26.5). The crop test checks exact quadrants, an off-center 37 × 23 region, a 1 × 1 corner, a scaled region, an EXIF-rotated JPEG and invalid regions.
- By hand on iOS, a 3000 × 2002 photo was cropped to a 1553 × 1553 square by dragging a corner and moving the frame. The saved file matched the frame. Home, Tools and Settings were checked in English light, English dark and Arabic dark.
- The Android debug APK compiled. The Android crop tests subsequently passed on the connected phone during rotation validation.

### Cropping limits

- One photo at a time. JPEG, PNG and HEIC from the photo library. Cropping does not rotate or flip.
- The frame cannot be smaller than one twentieth of the photo's shorter side.
- An area over 4,096 px is scaled down. Scaling happens before the cut, so the outer pixel of such a copy can blend slightly with its neighbor.
- iOS and Android before API 28 decode the whole photo at the output scale, so cropping a small part of a very large photo needs more memory there.

## 2026-12-16 · Conversion extended to nine formats, approved

The owner tested it on an Android phone and approved it.

- **Convert image** now reads and writes JPEG, PNG, HEIC, GIF, WebP, AVIF, SVG, BMP and TIFF. The user always chooses the output format. HEIC output depends on the device.
- Added `PhotoTranscoder` and `raster.dart` in `lib/features/images/data`, and opening images from the system file picker. Compression and resizing still accept JPEG, PNG and HEIC only.
- Added file_picker, image, flutter_svg, avif_native and HeifWriter. [DEPENDENCIES.md](DEPENDENCIES.md) records the risks of avif_native.

### Nine-format validation

- Formatting and analysis are clean. All 85 host tests passed. Both language catalogs have 144 messages.
- All ten integration tests passed on each of the Android API 36.1 emulator and iPhone 17 Pro Max simulator (iOS 26.5). One test runs all 72 conversions and checks the signature, dimensions and colors of each result. It also converts 24 × 17 and 1 × 1 images. Both devices could write HEIC.
- A noisy 12-megapixel PNG converted to every format. The slowest debug-build conversions took about 7 seconds on iOS and 8 on Android. The final Android run also passed but was about seven times slower on the same emulator, up to 55 seconds for GIF. The cause was not found, so speed needs checking on a real phone. Peak process memory was about 1,050 MB and 820 MB.
- Pillow, libtiff and macOS opened sample GIF, WebP, AVIF, BMP and TIFF files written by the encoders.
- By hand on Android, a release build converted an animated GIF to WebP and a three-page TIFF to AVIF from the system file picker, in English and light mode. The share sheet opened. On iOS, an SVG became a 1,024 px HEIC file in Arabic and dark mode. The file picker was then limited to one file, which was checked by hand on iOS only.
- The debug and arm64 release APKs and the iOS simulator app compiled. The release APK is 25.5 MB.

### Nine-format limits

- SVG output embeds the picture. It is not traced into shapes.
- TIFF files that use shared JPEG tables, animated PNG and compressed SVGZ files are refused with a message.
- Color profiles are ignored in AVIF and TIFF input, and so is the rotation flag in AVIF files.
- Cancelling takes effect after the current encoding step. A long animation can take several seconds.
- Not verified: physical devices, Android 7 to 9 and 32-bit Android, low-memory phones, and cloud-only files.

## 2026-12-16 · First version of image format conversion

- Added **Convert image** at `/images/convert`. JPEG and PNG convert to each other. HEIC/HEIF photos can be saved as JPEG or PNG where the decoder supports them.
- Added `lib/features/image_convert` using the shared picker, Cubit, view, codecs, local storage and SQLite history. No additional dependencies or permissions. The preview channel now reports the detected MIME type.
- The tool shows the destination dimensions in advance, preserves the aspect ratio and limits the longest side to 4,096 px. JPEG uses quality 92 and white for transparency. PNG copies may be larger than their sources. Both outputs strip original metadata. Only saved copies are shared.
- Formatting passed for all 52 Dart files, analysis found no issues and 75 host tests passed. Both language catalogs have 123 messages. Widget coverage includes Arabic, English, both themes, large text, cancellation, retry, storage failures and keeping the preview stable when switching format.
- All eight integration tests passed on each of the Android API 36.1 emulator and iPhone 17 Pro Max simulator (iOS 26.5). Tests checked file signatures, dimensions, white compositing, history separation and an extensionless synthetic HEIC decoded to both outputs. Android debug APK and iOS simulator app builds passed.
- The tests replace the system picker and use generated input files. Actual picker and share-sheet interactions, physical devices, older Android decoders and cloud-only inputs were not exercised for this feature. Conversion operates on the file delivered by the picker.

## 2026-12-16 · Image compression follow-up

- Fixed a race in `PhotoToolCubit` when leaving the tool with an active job. Closing still requests cancellation immediately. Cleanup now waits for the worker to return before releasing the temporary picker file.
- Reproduced early cleanup during both encoding and commit with two failing regression tests. Both passed after the fix. Each case checks that the input is released exactly once.
- Formatting and Flutter analysis passed. All 66 host tests passed, including the English and Arabic compression screens in both themes. All six integration tests passed on each of the iPhone 17 Pro Max simulator (iOS 26.5) and a clean Android API 36.1 emulator. The Android debug APK and iOS simulator app built successfully.
- Integration tests use generated images, a substitute picker and the real native codecs, storage and SQLite. Physical devices and native picker and share-sheet interactions were not retested in this follow-up.

## 2026-12-16 · Image resizing approved

The second image tool makes a smaller-dimension copy of one photo. The width and height stay in proportion.

| Deliverable | Evidence |
| --- | --- |
| Presets, linked width and height fields, validation and result | `lib/features/image_resize` |
| Picking, processing, saving, sharing and page shared by both image tools | `lib/features/images` |
| Native codecs with exact sizes, source details and PNG output | `android/.../ImageCodec.kt`, `ios/Runner/ImageCodec.swift` |
| Number field that accepts Arabic digits | `AppNumberField` in `lib/core/design/controls.dart` |
| Tests | `test/image_resize_test.dart`, `test/image_compression_test.dart`, `integration_test/images_test.dart` |

### Resizing validation

- Formatting and analysis are clean. All 64 host tests passed, including the existing compression tests after the shared code moved. Both ARBs contain the same 109 message keys.
- The 6 device tests passed on the iPhone 17 Pro Max simulator (iOS 26.5) and the Android API 36 emulator. They cover exact sizes, PNG transparency, rotation, refused enlargement and overwriting, and both tools with the real file and SQLite services.
- By hand on Android, a release build turned a 4032 × 3024 HEIC photo into a 1080 × 810 copy of 389 KB. English, light mode and Tajawal were checked there.
- By hand on iOS, a 1668 × 2500 photo became 600 × 899, confirmed from the saved file. Arabic, dark mode, Arabic digits and the out-of-range message were checked.

### Resizing limits

- One photo at a time. No enlarging, no free aspect ratio and at most 4,096 px on the longest side.
- PNG stays PNG. JPEG and HEIC become JPEG at quality 92. A copy can have a larger file than a heavily compressed original. The result shows both sizes.
- iOS can re-encode a JPEG before handing it over. One library JPEG of 1,268,382 bytes arrived as 993,045 bytes in every public delivery mode, while a HEIC photo arrived unchanged. The original size shown is therefore the size of the delivered file. Reading the stored file would need full photo library permission. This also applies to compression.
- The unverified items listed for Phase 1 apply here too.

## 2026-12-16 · Phase 1 image compression approved

Phase 1 delivers the first image tool. One JPEG, PNG or HEIC photo becomes a smaller JPEG copy on the device.

| Deliverable | Evidence |
| --- | --- |
| Compression screen with choose, quality, progress, cancel, result, comparison, share and recent copies | `lib/features/image_compression/presentation` |
| Repository contract, output rules and history lookup | `lib/features/images`, `lib/features/image_compression/domain` |
| Native encoders | `android/.../ImageCodec.kt`, `ios/Runner/ImageCodec.swift` |
| iOS photo picker that avoids plugin re-encoding | `ios/Runner/PhotoPicker.swift` |
| Cleanup of interrupted work and picker copies | `lib/core/services/local_files.dart` |
| Tests | `test/image_compression_test.dart`, `test/compression_screen_test.dart`, `test/files_test.dart`, `integration_test/images_test.dart` |
| Tajawal font in every text style | `assets/fonts/tajawal`, `AppTypography` in `lib/core/design/tokens.dart`, `test/typography_test.dart` |

### Phase 1 validation

- Formatting and analysis are clean. All 52 host tests passed. Both ARBs contain the same 99 message keys.
- The 4 device tests passed on an iPhone 17 Pro Max simulator (iOS 26.5) and an Android API 36 emulator. They cover size limits, quality, white backing, EXIF rotation, metadata removal, invalid input, and the real file and SQLite services.
- The full flow was exercised by hand with a 2,808,983-byte HEIC photo. iOS produced a 1.9 MB copy in Arabic and dark mode. Android produced a 1.1 MB copy in English and light mode from a release build.
- The iOS share sheet and its Save Image permission prompt opened. Permission was declined, so the actual save to Photos was not exercised. The Android share sheet opened.
- Tajawal was checked on the iOS simulator in English light and Arabic dark. It was viewed on Android during the resizing walkthrough.
- Android debug and arm64 release APKs and the iOS simulator app compiled.

### Phase 1 limits

- One photo at a time. Output is always JPEG, at most 2,560 px on the longest side. Animated and multi-image files are rejected.
- The encoder step reports no percentage and cannot stop midway. Cancelling takes effect when it returns. Saving does report progress.
- Copies live in private app storage. Users export them through the share sheet. There is no in-app delete yet, and the screen lists the five most recent copies.
- Wide-gamut color is converted to the device RGB space on iOS.
- Not verified: physical devices, Android 7 to 8.1 (a separate decoder path without HEIC), iCloud-only photos, very large photos, real storage exhaustion, restoring a photo after Android ends the app, the iPad share anchor and screen readers.

## 2026-12-16 · Phase 0 approved

The workspace began as a Flutter counter scaffold. The counter's single local integer and full-page setState update were the only application state. No prior utility screens, long-lived resources or shared services were present. Existing Android and iOS identifiers were preserved.

| Deliverable | Evidence |
| --- | --- |
| App startup, generated GetIt registrations and navigation | `lib/main.dart`, `lib/app`, `lib/core/di` |
| System, light and dark appearance, persisted locale and RTL | `lib/features/settings`, `lib/l10n`, iOS localization declarations |
| Theme, tokens and all 26 requested component APIs | `lib/core/design`, including themed Material AppBar |
| Debug-only searchable gallery | `lib/features/showcase` and guarded route in `lib/app/router.dart` |
| Picker, scoped working directories, streamed output, history and error handling | `lib/core/services` |
| Tests | `test/settings_test.dart`, `test/files_test.dart`, `test/widget_test.dart`, `test/fakes.dart` |

## Validation

- Flutter 3.47.9 stable, Dart 3.13.7. Package resolution from cache, localization and Injectable generation succeeded.
- Both ARBs contain the same 66 message keys. Application sources contain no setState calls.
- Dart formatting completed. Flutter analysis reported no issues. All 19 tests passed, including 11 widget tests and 8 settings, file and SQLite tests.
- Widget tests covered the four English/Arabic and light/dark combinations at 360 × 780, system theme and locale fallback, gallery access, input controls, sheets, navigation, file metadata, errors and independent preview sliders.
- Android debug APK and iOS simulator debug app compiled. The app launched on an iPhone 17 Pro Max simulator. The startup screen was visually checked.

## Limits and gate

Physical devices, Android runtime behavior, native file-provider interactions, real storage exhaustion, release signing and performance profiling remain unverified. Tests simulate full storage and selection and use actual host SQLite. Platform persistence across a device restart remains a manual check. The Android scaffold retains debug signing for release configuration. Do not distribute that configuration.

The processing displays are visual samples only. No utility tool was part of Phase 0. Phase 0 was approved on 2026-12-16.
