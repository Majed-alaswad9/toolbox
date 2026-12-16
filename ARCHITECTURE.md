# Architecture

## Composition and state

`lib/main.dart` initializes Flutter, installs framework and asynchronous error handlers, builds a fresh GetIt container and restores preferences before rendering. SharedPreferences failures fall back to system defaults with a visible warning. Preloading avoids a wrong-theme first frame at the cost of a small startup read.

- `lib/app` owns the GoRouter lifetime and MaterialApp. The root route is preferences and links to the image tools at `/images/compress` and `/images/resize`. Only a debug build with the file service receives the nested `/gallery` route. Unknown paths offer navigation home.
- `lib/features/settings/domain` defines immutable preferences and a repository contract. The data implementation stores enum names together under one versioned key. The presentation Cubit applies changes immediately, queues saves, ignores stale failures and provides retry for the current failed write. A pending write can be lost on abrupt termination.
- `lib/features/showcase/presentation` exercises real components. Its route-scoped Cubit keeps file metadata separate from local control samples. No additional repository is needed for transient demo interactions.
- `lib/core/di` contains Injectable registrations. Services are lazy, Cubits are scoped to their owners. No widget looks up a global service locator.
- `lib/core/design` supplies shared components and cached themes. `lib/l10n` owns ARB sources and Flutter-generated delegates.

The root selects only preferences. An error-only change updates the warning without rebuilding MaterialApp. Theme and locale changes intentionally affect dependent widgets. The router survives both. Value listenables keep control edits local. The root closes the hydrated Cubit, disposes routing and resets the service container. The gallery owns its text controller and samples. BlocProvider closes the selection Cubit, which ignores late picker responses.

This adapts [Flutter's architecture recommendations](https://docs.flutter.dev/app-architecture/recommendations) to Cubit. See also [performance best practices](https://docs.flutter.dev/perf/best-practices) and [ValueListenableBuilder](https://api.flutter.dev/flutter/widgets/ValueListenableBuilder-class.html).

## Image tools

`lib/features/images` holds what single-photo tools share. `image_compression`, `image_resize` and `image_convert` add only their options and rules.

- A tool turns its options into a `PhotoJob`: operation, exact size, format, quality and whether the file must shrink. `LocalPhotos` runs any job with the picker, codec, workspace and history, so tools have no data layer of their own.
- `PhotoToolCubit<T>` owns the pick, process, save and share phases. `T` is one tool's options. A subclass supplies `jobFor`, and can derive new options for each photo. A null job means the options cannot be used, which disables the action. One job runs at a time and every transition follows a direct user action, so a Bloc is not needed.
- `PhotoToolView` is the shared page. A tool passes its options and outcome widgets. The page follows phase, photo and failure, while options and progress have their own selectors. Saved copies are decoded at display size.
- **Encoding is native.** `ImageCodec` sends only paths and numbers over `com.ma.toolix/images`. Android uses ImageDecoder, or BitmapFactory below API 28, on a [background task queue](https://docs.flutter.dev/platform-integration/platform-channels#channels-and-platform-threading). iOS uses ImageIO on a serial queue. Both decode near the target size, so full-resolution pixels never cross into Dart. Sizes describe the photo after EXIF rotation. The preview call also returns the source size and kind.
- **Native limits.** Codecs refuse to enlarge, overwrite or exceed 4,096 px. Compression stays within 2,560 px and discards a copy that is not smaller. Resizing keeps PNG as PNG.
- **Format detection.** Tools limited to JPEG, PNG and HEIC use the MIME type the native decoder reports. Conversion first reads the file signature with `sniffFormat`, because it chooses a decoder before anything is decoded.
- **Transcoding.** `PhotoTranscoder` is the only caller of the codecs. System codecs handle JPEG, PNG and HEIC. The Flutter engine decodes GIF, WebP and BMP, and flutter_svg draws SVG. An isolate decodes TIFF and AVIF and writes GIF, WebP, AVIF, BMP, TIFF and intermediate PNG files. Everything meets as a `Raster` of straight RGBA frames, so each format needs one reader and one writer instead of a path for every pair. See [Isolates](https://docs.flutter.dev/perf/isolates).
- **Own encoders.** `raster.dart` writes BMP and TIFF itself. The image package writes TIFF strips described as tiles and without an alpha tag. Its GIF encoder drops transparency, so the palette reserves one entry for clear pixels.
- **Verified stills.** Flutter cannot show HEIC, AVIF, SVG and TIFF on every device. Those copies are saved with a `.preview.png` decoded from the encoded result. A copy that cannot be decoded is not saved.
- **Memory.** Sources above 64 million pixels are refused. An animation is scaled so all frames together stay within 40 million pixels.
- **Conversion.** `conversionTargets` lists every writable format except the source's own. `suggestedTarget` keeps the user's last choice unless it is unavailable or would silently drop an animation. HEIC is offered only after the device has written and reopened a sample file. The `image.convert` operation separates recent conversions from other tools.
- **Sizes.** `targetFrom` keeps the typed side exact and derives the other from the original ratio. Dimensions are shown in a left-to-right isolate, because Arabic text would otherwise put the height first.
- **Picking.** Android uses image_picker, which copies the file. On iOS that plugin decodes and re-encodes every photo: a 2.8 MB HEIC arrived as a 3.8 MB JPEG, which made the reported savings wrong. `PhotoPicker.swift` uses PHPicker over `com.ma.toolix/photos` and copies what the system delivers. iOS can still re-encode some JPEGs first. Neither path needs library permission. Conversion can also open a document through file_picker. Its iOS copy is moved into the caches directory, where the existing cleanup applies.
- **Names.** Output names are generated, so original names stay out of history and shares.
- **Cancellation** is checked before and after encoding and between saved chunks. Leaving the screen requests cancellation immediately. A commit already in progress finishes. The active job keeps its temporary picker copy until the repository returns, then releases it in [Dart's finally block](https://dart.dev/language/error-handling#finally) on both success and failure. When idle, the Cubit releases its selection on close.

## Local I/O

- `FileSelection` asks the platform for a single file. Cancellation returns null. Only the name and length are displayed. Future readers can stream bytes. The OS or provider may materialize its own copy.
- `LocalFiles.withWorkspace` admits one heavy operation per app container, rejects overlap and disposes its own temporary directory in a finally block. Future workers should call `save` inside this scope. The low-level save API itself does not schedule workers.
- `save` accepts a single safe filename, writes chunks sequentially into a new `toolix-part-` documents subdirectory, closes the handle, renames the directory to mark it complete, then inserts history. It reports cumulative bytes and checks cancellation between chunks and before registration. Ordinary errors attempt to remove only that new directory. No original file is modified.
- `HistoryStore` lazily opens `toolix.db` v1. The schema stores an operation key, relative output path, byte count and UTC creation time. Use non-sensitive operation identifiers. Recent entries are newest first. The database closes on container reset. See [Flutter SQLite guidance](https://docs.flutter.dev/cookbook/persistence/sqlite).
- File and database operations are not one atomic transaction. The first workspace of each launch removes leftover `toolix-work-` and `toolix-part-` directories. A kill between the rename and the insert can still leave one complete but unlisted file. Such files are kept, because deleting unlisted outputs would destroy user files if the database were ever lost.
- `discardTemporary` deletes a picker's copy only when its resolved path is inside the app's temporary directory.

## Errors and privacy

Application failures distinguish full storage, unsupported formats, I/O errors, busy work and cancellation. The UI shows translated messages without rendering exception text. Debug builds retain Flutter diagnostics. Profile and release handlers log only exception types locally. See [Handling errors in Flutter](https://docs.flutter.dev/testing/errors). Native OS backup policy and document-provider caching are independent of this app-level behavior.
