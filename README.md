# Toolix

An offline-first Flutter app for Android and iOS. It currently offers image compression and resizing, preferences, a development gallery and local services. Other utility tools are planned.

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
2. Set the JPEG quality, then tap **Compress and save**. The original stays unchanged.
3. Compare the copy with the original, then share it or save it to your photos from the share sheet. Recent copies stay listed in the tool.

## Resize an image

1. Open **Resize image** and choose a photo. Its original dimensions appear under its name.
2. Pick 25, 50 or 75%, or type a width or height. The other side follows. Enlarging is not offered.
3. Tap **Resize and save**, then compare and share the copy. PNG photos keep their transparency.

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
