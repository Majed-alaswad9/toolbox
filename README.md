# Toolix

An offline-first Flutter app for Android and iOS. It currently offers image compression, resizing and format conversion, preferences, a development gallery and local services. Other utility tools are planned.

## Run locally

Validated with Flutter 3.47.9 and Dart 3.13.7. The existing Android project targets API 24+ with Java 17. The iOS deployment target is 15.0. Use a configured Android SDK or Xcode with a simulator.

```sh
flutter pub get
flutter gen-l10n
dart run build_runner build
flutter run
```

The generated localization and injection sources belong with the app. Regenerate after changing ARB files or registration annotations. Use the versions in `pubspec.lock`. An already populated package cache also supports `flutter pub get --offline`.

## Compress an image

1. Open **Compress image** and choose a JPEG, PNG or HEIC photo. HEIC support depends on the device.
2. Set JPEG quality from 10 to 100 (default 80), then tap **Compress and save**. The copy keeps the aspect ratio, caps the longest side at 2,560 px and turns transparency white. The original stays unchanged.
3. Toolix keeps only smaller copies. If the file did not shrink, try a lower quality. Compare the result, then share it or save it from the share sheet. The five latest copies appear in the tool.

Cancelling while the encoder is busy takes effect after the native step returns. Once Toolix starts recording the finished copy, the save completes even if you leave the screen. On iOS, the displayed input size is the size delivered by the photo picker.

## Resize an image

1. Open **Resize image** and choose a photo. Its original dimensions appear under its name.
2. Pick 25, 50 or 75%, or type a width or height. The other side follows. Enlarging is not offered.
3. Tap **Resize and save**, then compare and share the copy. PNG photos keep their transparency.

## Convert an image

1. Open **Convert image**. Pick from the photo library, or tap **Choose from Files** to open SVG, TIFF, BMP or any other supported image.
2. Choose the output format. JPEG, PNG, HEIC, GIF, WebP, AVIF, SVG, BMP and TIFF can each be converted to any of the others. HEIC output appears only on devices that can write it. The screen shows the output size and what the chosen format changes before you save.
3. Tap **Convert and save**. Compare the formats and file sizes, share the copy or pick another photo. The five latest conversions have their own history.

The original is left alone and no output carries its metadata. Animations keep their frames, timing and looping between GIF, WebP and AVIF. Other outputs save the first frame, and TIFF files save the first page. JPEG, HEIC and BMP get a white background. SVG output embeds the picture and does not trace it into shapes. SVG input is redrawn at 1,024 px or more on its longest side. Everything else over 4,096 px is scaled down proportionally, and long animations are reduced further to fit in memory. The system picker may deliver a different format than the photo library stores.

## Try the foundation

1. Open Toolix. Change appearance and language, then restart to check persistence. System mode follows the device. Unsupported locales fall back to English.
2. In debug mode, tap **Component gallery** under **Development**. The tune button opens the same preferences controls without losing the route. Changes here also persist.
3. Search by localized section heading. Try the overlays and form controls, switch between empty, loading and error states, or select a file to see its name and size.
4. Drag the two sliders to inspect progress and compare the two color treatments. These are UI samples. They produce no output files or history records.

The gallery entry and route are omitted from profile and release builds. The platform file chooser can present cloud providers at the user's discretion. Toolix has no upload service or analytics SDK.

## Check a change

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter test integration_test -d <device-id>
flutter build apk --debug
flutter build ios --simulator --debug
```

The integration tests need a running simulator, emulator or device because they call the native encoders. The host tests use the shared preferences in-memory backend and SQLite FFI. On Linux, provide the system SQLite shared library. Native provider behavior and distributor signing need separate device and release checks.

## Project guide

- [Architecture and ownership](ARCHITECTURE.md)
- [Design tokens and components](DESIGN_SYSTEM.md)
- [Dependency decisions](DEPENDENCIES.md)
- [Development plan](DEVELOPMENT_PLAN.md) and [current progress](PROGRESS.md)
- [Changelog](CHANGELOG.md) and [engineering instructions](AGENTS.md)
