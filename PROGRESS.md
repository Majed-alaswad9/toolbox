# Progress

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
