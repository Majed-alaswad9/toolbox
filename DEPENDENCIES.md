# Dependency register

Toolix uses Flutter 3.47.9 and Dart 3.13.7. Versions below are the resolved packages in `pubspec.lock`. The review covered SDK constraints, package manifests, repository links, change histories and direct license files from the local package cache. Both target builds exercise the native dependency graph. This is a compatibility review of the chosen versions. It does not certify every transitive library or establish that a cached version is the newest release.

## Network speed test

The speed test adds no package. It uses `dart:io` [HttpClient](https://api.dart.dev/dart-io/HttpClient-class.html) and the existing sqflite. Android now declares `android.permission.INTERNET` in the main manifest, which the system grants at install without asking. Before, only debug and profile builds had it, for Flutter tooling. iOS needs no entry for outgoing HTTPS.

The test server is Cloudflare's speed test service (`speed.cloudflare.com`: `/cdn-cgi/trace`, `/__down` and `/__up`), chosen by the owner over M-Lab NDT7. It needs no key or package and is served from a nearby edge. These endpoints are public and used by Cloudflare's own page, but they are not a documented API with a stability promise. Downloads of 100 MB or more are refused, so requests stay at 32 MiB or less. If the service changes, the test reports a failure instead of a wrong number. Cloudflare receives the device's IP address and the request timing. Toolix sends a `Toolix` user agent and random bytes, and keeps nothing from the trace answer except the airport code. M-Lab would need a WebSocket package and publishes each test with the client's IP address as open data.

## Network info

Network info adds no package. Native code uses Android's `ConnectivityManager`, `WifiManager` and `TelephonyManager`, and Apple's Network, Core Telephony, Core Location and NetworkExtension frameworks. Dart uses `NetworkInterface.list`.

- Android permissions: `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE` and `READ_BASIC_PHONE_STATE` are granted at install without a prompt. `ACCESS_FINE_LOCATION` and `ACCESS_COARSE_LOCATION` are requested only when the user taps **Show name**, because Android hides the Wi-Fi name otherwise. Telephony, Wi-Fi and location hardware are declared optional so tablets can still install.
- iOS: `NSLocationWhenInUseUsageDescription` in English and Arabic, and the `com.apple.developer.networking.wifi-info` entitlement in `Runner.entitlements`. The App ID on the Apple developer account must have **Access Wi-Fi Information** enabled before a device build or App Store upload can be signed. The simulator build doesn't need it and returns no Wi-Fi name.
- Privacy: no location is read or kept. Store listings must still declare location use for the Wi-Fi name. **Show public IP** sends one request to `speed.cloudflare.com/cdn-cgi/trace`, which sees the address like any website. Toolix shows the address and country it returns and keeps nothing.
- Platform limits: neither system lets apps read saved Wi-Fi passwords. iOS gives apps no Wi-Fi signal, band or link speed, and no carrier name since iOS 16. Android 11 and 12 hide the mobile network type without the Phone permission.

## DNS lookup

DNS lookup adds no package or permission. It uses `dart:io` `HttpClient` and its own DNS message codec, and the existing shared_preferences for recent names. Resolvers, over RFC 8484 POST: `cloudflare-dns.com/dns-query`, `dns.google/dns-query` and `unfiltered.adguard-dns.com/dns-query`. All three answered every record type in a live check. Quad9 (`dns.quad9.net`) answers HTTP/1.1 with 505 and needs HTTP/2. The owner chose AdGuard's unfiltered service over adding the http2 package. The chosen resolver receives the looked-up name and the device's IP address. Nothing else is sent.

## Image to text

No package was added. The tool runs three [PP-OCRv5](https://github.com/PaddlePaddle/PaddleOCR) models (PaddlePaddle Authors, Apache-2.0) on the ONNX Runtime already used for background removal. They are the unchanged official ONNX exports from Hugging Face:

| File in `assets/models` | Source and revision | Bytes | SHA-256 |
| --- | --- | --- | --- |
| `ppocrv5_det.onnx` | [PP-OCRv5_mobile_det_onnx](https://huggingface.co/PaddlePaddle/PP-OCRv5_mobile_det_onnx), `e6f4fa85f00e168c862bc462aebca69eef9b3d3d` | 4,826,518 | `a431985659dc921974177a95adcfbb90fd9e51989a5e04d70d0b75f597b6e61d` |
| `ppocrv5_arabic.onnx` | [arabic_PP-OCRv5_mobile_rec_onnx](https://huggingface.co/PaddlePaddle/arabic_PP-OCRv5_mobile_rec_onnx), `14aaedcd75825982689ecf5cd64ab33ee083215a` | 7,998,947 | `799113ebf267fbe742deb99eb36e8d42c9ddc5291ceacf92add41b4d52a59110` |
| `ppocrv5_latin.onnx` | [latin_PP-OCRv5_mobile_rec_onnx](https://huggingface.co/PaddlePaddle/latin_PP-OCRv5_mobile_rec_onnx), `89d3a50e2c27e2e7cceeab0e944c25c807d5db4f` | 8,042,023 | `7888113072263cb471b93f66dd5e2ad70548dc526fa1ace760d0d973dd121498` |

`ppocrv5_arabic.txt` and `ppocrv5_latin.txt` hold each model's characters, one per line, copied from `character_dict` in its `inference.yml`. A model's classes are a blank, those lines and a space, so replace a model and its list together. The license is bundled as `PADDLEOCR_LICENSE.txt` and shown under open-source licenses in Settings.

Other engines considered: [ML Kit text recognition v2](https://developers.google.com/ml-kit/vision/text-recognition/v2/languages) does not list Arabic. Apple Vision reads Arabic only in newer system versions than iOS 15, and Android would still need another engine. Tesseract has small Arabic data but would add a native library on both platforms. PaddlePaddle publishes 81.27% exact-line accuracy for the Arabic model on its own test set.

iOS declares `NSCameraUsageDescription` for this tool. Android opens the system camera app through image_picker and needs no camera permission. Nothing leaves the device unless the user shares it.

## Text to speech

No package was added. The tool uses the voices of the system through `TextToSpeech` on Android and `AVSpeechSynthesizer` on iOS. Android 11 and later need a [`<queries>` entry for `TTS_SERVICE`](https://developer.android.com/reference/android/speech/tts/TextToSpeech) to see the engines. No permission is needed.

Other choices considered: [flutter_tts](https://pub.dev/packages/flutter_tts) 4.2.5 (MIT) lists no progress for writing a file, and the native part needed here is small. [ML Kit GenAI](https://developers.google.com/ml-kit/genai) speech is an early release for some Pixel and Samsung devices. A bundled neural voice would add tens of megabytes per language.

**Unsettled: commercial use of saved speech.** The parts of the [iOS 26 license](https://www.apple.com/legal/sla/) that were read limit Personal Voice to personal, non-commercial use and don't mention the ordinary system voices. No official Apple answer about exporting them was found. Terms of the Android engines were not reviewed and differ by maker. The tool leaves Personal Voice out, and the README tells users to check. Get legal advice before advertising commercial use.

## Speech to text

No package was added. The tool runs two [Moonshine](https://github.com/moonshine-ai/moonshine) Streaming Tiny models (Moonshine AI, 27 million parameters each) on the ONNX Runtime already used for background removal. They are the makers' own int8 files, unchanged but renamed, from `https://download.moonshine.ai/model/tiny-streaming-ar/quantized_26_08_24/` and `https://download.moonshine.ai/model/tiny-streaming-en/quantized_26_11_02/`, downloaded on 2026-12-22:

| File in `assets/models` | Original name | Bytes | SHA-256 |
| --- | --- | --- | --- |
| `moonshine_ar_frontend.model.ort` | `frontend.model.ort` | 23,176 | `04c552e66efe3f7206d0a69779864f93bf3cfaf2fa595c9ce5101c8e3854a414` |
| `moonshine_ar_frontend.weights.ort` | `frontend.weights.ort` | 2,093,280 | `6cc4d70efffe757452996574d11065e7dac6a7ff0a9be3e2fec1d0266b062b0e` |
| `moonshine_ar_encoder.ort` | `encoder.ort` | 7,772,792 | `6785ca9932d59265375249a8f3bc62f8333fb4dee6ab7db8dfd6f1daef66f59e` |
| `moonshine_ar_adapter.ort` | `adapter.ort` | 1,318,472 | `9c1278a338b4ff268fc5741be01446d56ca9cba9ff5f4a75c5e1b2c2e2739361` |
| `moonshine_ar_cross_kv.ort` | `cross_kv.ort` | 1,288,120 | `e317af289233894f49da429d4561150c2f61ca86c1b9ca91c6edd3fb4fdeecb5` |
| `moonshine_ar_decoder_kv.ort` | `decoder_kv.ort` | 19,717,336 | `5c9a2bf2d9fc543fd4596b3ab4ab8d09f791aac5682eb1379fd8d59e34237db0` |
| `moonshine_ar_words.bin` | `tokenizer.bin` | 135,726 | `3acea39a89cdf44fa11f10bfdd7d05d9015d901999f8c8fa18988f19dcc6b267` |
| `moonshine_en_frontend.model.ort` | `frontend.model.ort` | 23,392 | `5662679f0e5758646d8eade3bc4b5d9ebda875feb6e696c0cc5f1a08fea2219e` |
| `moonshine_en_frontend.weights.ort` | `frontend.weights.ort` | 2,093,416 | `55c91d7efab9f7506d7d753131cba72145ff016be3447319fe414a31e13f25b4` |
| `moonshine_en_encoder.ort` | `encoder.ort` | 7,675,392 | `617e403b2aae48f2474e0b148bf835deb9510bc8692efeabfe27203959a3256e` |
| `moonshine_en_adapter.ort` | `adapter.ort` | 1,319,616 | `c5f9f7cc98c27a965d8e200816f7e5c07b892712bb30cf07444bbde4ffd38199` |
| `moonshine_en_cross_kv.ort` | `cross_kv.ort` | 1,287,504 | `5f68900da4ea20f40fbe67bbec36399f0d47faedbd7198b29abd9dc5f472ef9f` |
| `moonshine_en_decoder_kv.ort` | `decoder_kv.ort` | 32,748,720 | `6564f2c9a19de44195a53e336e07d05108f14babab57105d623bb68b79572d75` |
| `moonshine_en_words.bin` | `tokenizer.bin` | 249,974 | `6884b35fd6377d4c4d32336a0bc152f36b64d1e45b6503683cdc238250a8472d` |

The makers publish no checksums, so these only pin what was downloaded. The six Arabic graphs match the hashes that [a third-party mirror](https://huggingface.co/Drmoyassine/moonshine-streaming-tiny-ar-ort) lists. Replace a language's seven files together.

The repository's `LICENSE` puts the code and all streaming models under MIT. It is bundled as `MOONSHINE_LICENSE.txt` and shown under open-source licenses in Settings. Moonshine's older, non-streaming models for other languages have a non-commercial license: don't swap them in.

Android declares `RECORD_AUDIO`, asked for with the first recording, and marks the microphone as not required, so devices without one can still install the app. iOS declares `NSMicrophoneUsageDescription`. Recordings and texts stay on the device unless the user shares them.

Other engines considered: Apple's on-device recognition did not support Arabic on the test Mac, and Android's depends on the maker's service. Whisper small is about 250 MB, with about a third of Arabic words wrong on FLEURS. NVIDIA's Arabic FastConformer (CC-BY-4.0) would take about 130 MB and has no official ONNX export. Moonshine Base Arabic is non-commercial.

Accuracy was measured on part of [FLEURS](https://huggingface.co/datasets/google/fleurs) (Google, CC-BY-4.0). The recordings are not in the project.

## Word counter

[characters](https://pub.dev/packages/characters) 1.4.x (Dart team, BSD-3-Clause) finds what a reader sees as one character. Flutter already includes it, so the app doesn't grow. It is now listed as a direct dependency because the counter uses it outside widgets.

## Device tools

No package. [device_info_plus](https://pub.dev/packages/device_info_plus) and [battery_plus](https://pub.dev/packages/battery_plus) cover two of the four pages, and storage and screen would still need native code, so one small channel reads all four.

- The sensors use the same channel instead of [sensors_plus](https://pub.dev/packages/sensors_plus) and a compass package. Android's `SensorManager` needs a permission only above 200 readings a second, and Toolix takes about 15. iOS asks for nothing for `CMMotionManager` ([Apple](https://developer.apple.com/forums/thread/762886)) or for magnetic north.
- Privacy: no permission, and no identifier such as a serial number, Android ID or the device's own name.
- `ios/Runner/PrivacyInfo.xcprivacy` declares why the app reads disk space, which [Apple requires](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api): `85F4.1` to show it, and `E174.1` because the image and PDF tools check it before writing. Add a reason there before using another API on Apple's list.
- `apple_models.dart` comes from `device_traits.db` in Xcode 26.6. Update it with each new Xcode.

## Downloads

The file and video downloaders add three packages. Downloads must go on when the app is closed, which needs each system's own transfer service, and Flutter has none.

- [background_downloader](https://pub.dev/packages/background_downloader) 9.8.1 (BBFlight, BSD-3-Clause) runs transfers and their notifications. Android 14 and later use a [user-initiated data transfer job](https://developer.android.com/develop/background-work/background-tasks/uidt), earlier versions use WorkManager, and iOS uses a [background URLSession](https://developer.apple.com/documentation/foundation/downloading-files-in-the-background). It supports Android 6 (API 23) and iOS 14 and later. The version is pinned because it was only a few days old when added and its native storage was recently rewritten. Read the changelog and repeat the pause, restart and cancel checks before upgrading.
- [html](https://pub.dev/packages/html) 0.15.x (Dart team, MIT) parses web pages to find the videos they publish. It runs no scripts and loads nothing.
- [mime](https://pub.dev/packages/mime) 2.x (Dart team, BSD-3-Clause) matches file types and extensions. It was already included through other packages.

Android permissions: `RUN_USER_INITIATED_JOBS` is granted at install, and `POST_NOTIFICATIONS` is asked for with the first download on Android 13 and later. The package's own libraries also bring `WAKE_LOCK`, `RECEIVE_BOOT_COMPLETED` and `FOREGROUND_SERVICE`, granted at install. Toolix starts no foreground service for downloads, because Google Play asks apps to justify each type. iOS asks for notifications and needs no entry in `Info.plist`. No storage permission was added: the save dialogs grant access to one place.

Privacy: the site in the link, and any site it redirects to, sees the device's IP address. Checking a link sends a `Toolix` user agent, and the transfer itself sends the system's. No cookies are kept and nothing is uploaded. Links are stored on the device only until their download is saved, cancelled or dismissed. The package then keeps an id, a status and a time. On Android it also keeps the link with the notification until that is tapped, or until the first launch after it is gone. The history keeps the downloaded file's name, which other tools replace with a general one.

## My files

No package was added. iOS opens files with [Quick Look](https://developer.apple.com/documentation/quicklook/qlpreviewcontroller). Android uses `FileProvider` from AndroidX Core, which was already in the app. background_downloader can open files too, but its provider doesn't cover the folder of saved copies. No new permission.

## Smart workflow

The workflow tool uses [archive](https://pub.dev/packages/archive) 4.7.1 (MIT, pure Dart) to write and check ZIP files. It was already in the app through the image package and is now a direct dependency, so nothing is downloaded or linked in addition. It adds no permission and no native code. Images are stored without compressing again. The existing file_picker opens a shared JSON file and share_plus sends it.

## Images to PDF

Images to PDF adds no package or permission. Its PDF writer and JPEG header reader are Dart code in `lib/features/pdf/data`, written for this tool so pages can be streamed to disk one at a time. Packages that build the whole document in memory, such as [pdf](https://pub.dev/packages/pdf), were not needed for one image per page. Photos are encoded by the existing system codecs through `PhotoTranscoder`, saved with the existing sqflite history and shared with share_plus as `application/pdf`. Nothing leaves the device unless the user shares it.

## PDF to images

PDF to images adds no package or permission. Pages are drawn by the system: Android's [PdfRenderer](https://developer.android.com/reference/android/graphics/pdf/PdfRenderer) (API 21+) and Core Graphics' `CGPDFDocument` on iOS, through the new `com.ma.toolix/pdf` channel. Packages such as pdfx and printing wrap the same engines, so a package was not needed. The existing file_picker chooses the PDF with a `pdf` filter. Images are saved with the existing sqflite history and shared with share_plus. Android's `PdfRenderer` cannot open password-protected files before Android 15, so both platforms refuse them the same way. Nothing leaves the device unless the user shares it.

## Merge PDF

Merge PDF adds no package, permission or native code. Its PDF reader and merger are Dart code in `lib/features/pdf/data`, so both platforms merge the same way and run in a background isolate. Packages that load whole documents into an object model, such as [syncfusion_flutter_pdf](https://pub.dev/packages/syncfusion_flutter_pdf), need a commercial license for many teams, and PDFKit and Android's PDF APIs would give each platform different results. The existing file_picker chooses several PDFs with a `pdf` filter, the existing sqflite keeps history and share_plus shares the result. Nothing leaves the device unless the user shares it.

## Compress PDF

Compress PDF adds no package, permission or native code. It reuses the Dart PDF reader from Merge PDF and the existing [image](https://pub.dev/packages/image) package (MIT, pure Dart) to decode and encode pictures, so both platforms produce the same file and the work runs in a killable isolate. System codecs were not used because they apply EXIF orientation, which PDF readers ignore, and would need a round trip per picture. On the Mac, ten 12 MP JPEG pages took 8.3 s at Balanced, about 0.8 s a picture, so phones will be slower. Tools such as Ghostscript and qpdf are GPL or C++ libraries that would need native builds on both platforms. The existing file_picker chooses the PDF, sqflite keeps history and share_plus shares the result. Nothing leaves the device unless the user shares it.

## Reorder PDF

Reorder PDF adds no package, permission or native code. It reuses the Dart PDF reader, the object writer shared with Compress PDF and the existing PDF renderer channel for thumbnails, so both platforms write the same file. Flutter has no reorderable grid, so the grid uses the framework's `LongPressDraggable`, `DragTarget` and `EdgeDraggingAutoScroller` instead of a package. On the Mac, reversing a 73 MB, 10-page scan took 40 ms, because stream data is copied without decoding. The existing file_picker chooses the PDF, sqflite keeps history and share_plus shares the result. Nothing leaves the device unless the user shares it.

## Extract pages

Extract pages adds no package, permission or native code. It saves through the Reorder PDF repository and writer, and parses page ranges in Dart. The existing file_picker chooses the PDF, sqflite keeps history and share_plus shares the result. Nothing leaves the device unless the user shares it.

## Protect PDF

Protect PDF adds [pointycastle](https://pub.dev/packages/pointycastle) 4.0.0 (MIT, pure Dart, maintained by the Legion of the Bouncy Castle, released 2025-02-12) for the AES block cipher and SHA-256, SHA-384 and SHA-512. Only these primitives are used: CBC chaining, padding, the revision 6 password hash (ISO 32000-2, algorithm 2.B) and the Encrypt dictionary are Dart code in `pdf_security.dart`, so both platforms write the same file. Neither platform offers a usable writer. Android has no PDF encryption API. iOS PDFKit can write a password but uses AES-128 (revision 4) and saves the document through its own writer. The `crypto` package already in the lock file has SHA-2 but no AES. No permission or native code is added. On the Mac, encrypting a 50 MB PDF and reading it back took 2.4 s. Passwords are never stored, logged or sent, and nothing leaves the device unless the user shares the copy.

## Unlock PDF

Unlock PDF adds no package or permission. It uses pointycastle's RC4 and MD5 as well as AES and SHA-2, for the older standard security handlers (revisions 2 to 4) and AES-256 (revisions 5 and 6). Neither platform could do the job: Android's PdfRenderer can't open password-protected files before Android 15 and has no writer, and PDFKit can unlock a document but saves it through its own writer. Files protected with certificates (`Adobe.PubSec`) or a reader plug-in are refused. RC4 and 40-bit keys are weak, but they are read only to remove them. On the Mac, unlocking a 50 MB PDF and reading it back took 0.84 s. Test fixtures in `test/fixtures/pdf` were made with pypdf 6.16.1 and macOS PDFKit and Core Graphics. Passwords are never stored, logged or sent, and nothing leaves the device unless the user shares the copy.

## Connection monitor

Connection monitor adds no package or permission. It uses `dart:io` `HttpClient` against `https://speed.cloudflare.com/cdn-cgi/trace`, the existing sqflite for summaries and the existing network channel for connection changes. Cloudflare sees the device's IP address and the time of each check while monitoring runs. A measured check is about 970 bytes plus packet headers, about 2.1 MB an hour at one every 2 seconds.

## Trim audio

Trim audio adds no permission and no new library to the app. `media3-exoplayer` 1.9.0 (Apache 2.0) is now declared in `android/app/build.gradle.kts` because playback uses it directly. It was already included through Media3 Transformer. Android also uses [MediaCodec](https://developer.android.com/reference/android/media/MediaCodec), and iOS uses [AVAssetReader](https://developer.apple.com/documentation/avfoundation/avassetreader) and [AVPlayer](https://developer.apple.com/documentation/avfoundation/avplayer). MP3 is cut without an encoder.

## Convert audio

Neither Android nor iOS can encode MP3, so the owner approved adding LAME. Toolix uses [lame](https://pub.dev/packages/lame) 1.1.0 (publisher telosnex.com, first released 2026-11-07, MIT wrapper), which brings `kiln` 1.0.2 as its build helper. The package is new and has few users, so its version is pinned and its build hook, build script, C wrapper and Dart API were read before adding it. Most of `kiln` beyond its download and hook code was not read. The older `flutter_lame` and `dart_lame` have had no release since 2024 and 2022.

- `native_build: source` under `hooks` in `pubspec.yaml` makes every build compile the official [LAME 3.100](https://lame.sourceforge.io/) source instead of downloading the package's ready-made binary. The first build on a machine downloads that source from Debian's server and checks its SHA-256. It needs Xcode for iOS and Android NDK 28.2.13676358 for Android. See Dart's [build hooks](https://dart.dev/tools/hooks).
- LAME is under the GNU Library General Public License, version 2. It ships unchanged as a separate dynamic library (`liblame.so`, `lame.framework`), without its GPL-licensed MP3 decoder. The app names LAME, its website and its full license under **Settings → Open-source licenses**. The library adds about 247 KB for Android arm64 before compression.
- Before publishing, the owner should confirm the license conditions, above all for the App Store, where people cannot replace a library inside an installed app. [LAME's own license page](https://lame.sourceforge.io/license.txt) explains its terms. This register is not legal advice.
- The library has no network code. Nothing leaves the device unless the user shares a copy. No permission was added.

AAC uses the system encoders: Media3 [AudioEncoderSettings](https://developer.android.com/reference/androidx/media3/transformer/AudioEncoderSettings) and [AVAssetWriter](https://developer.apple.com/documentation/avfoundation/avassetwriter).

## Merge audio

Merge audio adds no library, permission or native method. Resampling and loudness are written in Dart. The loudness measurement follows [ITU-R BS.1770](https://www.itu.int/rec/R-REC-BS.1770) and is tested against tone levels from [EBU Tech 3341](https://tech.ebu.ch/publications/tech3341). Its work runs in a [Dart isolate](https://dart.dev/language/isolates), and the list uses Flutter's [ReorderableListView](https://api.flutter.dev/flutter/material/ReorderableListView-class.html).

## Native video processing

Android uses [AndroidX Media3 Transformer](https://developer.android.com/media/media3/transformer/getting-started) and Effect 1.9.0 (Android Open Source Project, Apache 2.0 per Maven metadata), aligned with the project's Media3 libraries. H.264 targets are 0.5, 1.2 and 2.5 Mbps with short-side limits of 360, 540 and 720 pixels and AAC audio. Device encoders can adjust these settings. Review API changes when upgrading the unstable Transformer APIs.

iOS uses Apple's [AVAssetExportSession](https://developer.apple.com/documentation/avfoundation/avassetexportsession) in the system AVFoundation framework, using low, medium and 1280×720 presets. No additional Flutter dependency, permission or remote service. The existing file_picker and share_plus handle selection and sharing.

Video resizing reuses these native frameworks and the existing video picker. Android reads rotated dimensions via [MediaMetadataRetriever](https://developer.android.com/reference/android/media/MediaMetadataRetriever) and scales with Media3 Effect. iOS uses [AVMutableVideoComposition](https://developer.apple.com/documentation/avfoundation/avmutablevideocomposition) and applies the track transform before scaling. No new dependency or permission.

Video info adds no package or permission. Android uses [MediaExtractor](https://developer.android.com/reference/android/media/MediaExtractor) and [MediaMetadataRetriever](https://developer.android.com/reference/android/media/MediaMetadataRetriever). iOS uses [AVAssetTrack](https://developer.apple.com/documentation/avfoundation/avassettrack) format descriptions and `nominalFrameRate`. Copying uses Flutter's [SelectionArea](https://api.flutter.dev/flutter/material/SelectionArea-class.html).

Merge videos adds no package or permission. Android uses `EditedMediaItemSequence` and `Presentation` from the existing Media3 Transformer and Effect 1.9.0. iOS uses [AVMutableComposition](https://developer.apple.com/documentation/avfoundation/avmutablecomposition) and [AVMutableVideoComposition](https://developer.apple.com/documentation/avfoundation/avmutablevideocomposition). Multiple selection uses the existing file_picker `pickFiles`. Reordering uses Flutter's [ReorderableListView](https://api.flutter.dev/flutter/material/ReorderableListView-class.html).

Video to audio adds no package or permission. Android uses `setRemoveVideo`, `setTransmuxAudio` and audio processors from the existing Media3 Transformer and Common 1.9.0, and [MediaExtractor](https://developer.android.com/reference/android/media/MediaExtractor) to read tracks. iOS uses [AVAssetExportSession](https://developer.apple.com/documentation/avfoundation/avassetexportsession) presets and [AVAssetReaderTrackOutput](https://developer.apple.com/documentation/avfoundation/avassetreadertrackoutput). MP3 output would need a bundled encoder such as LAME (LGPL) and needs separate approval.

Video to GIF adds no package or permission. Android uses `ByteBufferGlEffect` and `LanczosResample` from the existing Media3 Effect 1.9.0 to read scaled frames during a [Transformer](https://developer.android.com/media/media3/transformer/transformations) pass. iOS uses [AVAssetReaderVideoCompositionOutput](https://developer.apple.com/documentation/avfoundation/avassetreadervideocompositionoutput). The existing `image` package encodes the GIF in a Dart isolate. Both GIF quantizers were measured on 480×270 and 640×360 frames. Octree was about 25% faster than the neural quantizer with similar error, and the neural quantizer lost the colors of very small frames.

Video conversion explicitly links the existing Media3 Muxer 1.9.0 (AndroidX, Apache 2.0) for [WebM output](https://developer.android.com/media/media3/transformer/supported-formats). The adapter supplies the undetermined language tag for untagged tracks, ignores unsupported MP4 metadata and uses VP8 with Opus at 48 kHz. MP4 uses H.264 and AAC. AVFoundation [reports supported output types](https://developer.apple.com/documentation/avfoundation/avassetexportsession/supportedfiletypes) for the selected asset. No new Flutter package, permission or network service.

## Runtime

| Dependency | Version | License | Purpose and maintenance |
| --- | --- | --- | --- |
| Flutter, flutter_localizations | SDK | BSD-3-Clause | Flutter team, Material 3, generated translations and platform locales |
| [intl](https://pub.dev/packages/intl) | 0.20.3 | BSD-3-Clause | Dart team, localized number and percentage formatting compatible with SDK localization |
| [flutter_bloc](https://pub.dev/packages/flutter_bloc) | 9.1.2 | MIT | Bloc project, Cubit, providers and selectors |
| [equatable](https://pub.dev/packages/equatable) | 3.0.0 | MIT | Bloc maintainer, value equality for immutable state |
| [go_router](https://pub.dev/packages/go_router) | 18.2.1 | BSD-3-Clause | Flutter team, declarative routing and unknown-route handling |
| [get_it](https://pub.dev/packages/get_it) | 9.3.0 | MIT | flutter-it, isolated registration container and lifecycle |
| [injectable](https://pub.dev/packages/injectable) | 3.0.0 | MIT | Injectable project, registration annotations for GetIt 9 |
| [shared_preferences](https://pub.dev/packages/shared_preferences) | 2.5.6 | BSD-3-Clause | Flutter team, non-critical settings via SharedPreferencesAsync |
| [sqflite](https://pub.dev/packages/sqflite) | 2.4.7 | BSD-2-Clause | Tekartik, native SQLite history |
| [file_selector](https://pub.dev/packages/file_selector) | 1.1.0 | BSD-3-Clause | Flutter team, native single-document selection |
| [image_picker](https://pub.dev/packages/image_picker) | 1.2.4 | BSD-3-Clause, with Apache-2.0 parts on Android | Flutter team, Android photo picker for one or several photos, and recovery after process loss. On iOS it is called only for the camera, because it re-encodes photos from the library |
| [share_plus](https://pub.dev/packages/share_plus) | 13.3.1 | BSD-3-Clause | Flutter Community, system share sheet for saved copies |
| [file_picker](https://pub.dev/packages/file_picker) | 13.6.3 | MIT | Opens one or several images from the system file picker. file_selector returns whole files as bytes on Android, so conversion does not use it |
| [image](https://pub.dev/packages/image) | 4.13.1 | MIT | Pure Dart TIFF decoding, PNG, GIF and WebP encoding, and scaling |
| [archive](https://pub.dev/packages/archive) | 4.7.1 | MIT | Pure Dart, writes and checks the ZIP files of workflows. The image package uses it too |
| [flutter_svg](https://pub.dev/packages/flutter_svg) | 2.6.0 | MIT | Draws SVG input. It does not follow external links |
| [avif_native](https://pub.dev/packages/avif_native) | 0.2.0 | MIT, with BSD-2-Clause libavif, libaom and dav1d | AVIF decoding and encoding through FFI. See the risks below |
| [AndroidX HeifWriter](https://developer.android.com/jetpack/androidx/releases/heifwriter) | 1.2.0 | Apache-2.0 | HEIC output on Android |
| [path_provider](https://pub.dev/packages/path_provider) | 2.1.6 | BSD-3-Clause | Flutter team, application documents and temporary directories |
| [path](https://pub.dev/packages/path) | 1.9.1 | BSD-3-Clause | Dart team, safe path composition and relative paths |
| [background_downloader](https://pub.dev/packages/background_downloader) | 9.8.1, pinned | BSD-3-Clause | BBFlight, background transfers with notifications for the download tools |
| [html](https://pub.dev/packages/html) | 0.15.x | MIT | Dart team, HTML parsing for the video downloader |
| [mime](https://pub.dev/packages/mime) | 2.x | BSD-3-Clause | Dart team, file types and extensions |
| [pointycastle](https://pub.dev/packages/pointycastle) | 4.0.0 | MIT | Bouncy Castle team, pure Dart AES, RC4, MD5 and SHA-256/384/512 for Protect PDF and Unlock PDF |

The Android SDK minimum is 24. The iOS project targets 15.0. The preferences and directory plugins document Android 24 and iOS 13 minimums. File selection supports both targets. image_picker requires Android 24 and iOS 15, share_plus Android 21 and iOS 13. No broad Android storage permission was added. iOS declares an add-only photo permission for Save Image in the share sheet. The library usage text remains because the linked image_picker code references that API. The app does not request library access. File type filters must be checked separately when a feature requests them.

Format conversion adds no permission and no minimum OS change. HeifWriter declares API 29, so the manifest overrides that check and `ImageCodec` only calls it on API 29 and later. HEIC input requires a compatible decoder on Android 28+ or iOS. The small HEIC integration fixture is an original two-color image generated with Apple ImageIO and is only part of the test suite.

### Background removal

- [U²-Net](https://github.com/xuebinqin/U-2-Net) by Xuebin Qin et al., small model, Apache-2.0. The unchanged [rembg ONNX export](https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2netp.onnx) is bundled at `assets/models/u2netp.onnx`, 4,574,861 bytes, SHA-256 `309c8469258dda742793dce0ebea8e6dd393174f89934733ecc8b14c76f4ddd8`. Review accuracy, preprocessing and output order before replacing weights.
- [ONNX Runtime](https://onnxruntime.ai/docs/get-started/with-mobile.html) 1.28.0, MIT. Android uses Microsoft's Maven artifact `com.microsoft.onnxruntime:onnxruntime-android` (API 24+) and the [recommended R8 keep rule](https://onnxruntime.ai/docs/build/android.html) in `android/app/proguard-rules.pro`. iOS uses the [MASIC AI Swift package fork](https://github.com/masicai/onnxruntime-swift-package-manager/releases/tag/1.28.1) pinned to 1.28.1 for the repackaged 1.28.0 static library (iOS 15+). This introduces a third-party binary distribution dependency. SwiftPM checks the archive against the hash in the pinned manifest. Recheck provenance, release size and physical-device memory when upgrading.
- The model, runtime license and third-party notices are bundled in `assets/models`. The app registers the notices with Flutter. Native libraries increase app size beyond the model alone. The build downloads runtime binaries. Inference uses only bundled resources without uploading photos or requiring a network connection or new permissions.

### avif_native risks

- The package is young and comes from an unverified publisher. Neither platform offers AVIF encoding on every supported device, so a bundled codec is needed. `PhotoTranscoder` and `raster.dart` are the only places that depend on it.
- Its build hook downloads a prebuilt library from the author's GitHub releases. The package pins SHA-256 checksums and refuses a mismatch. A clean build therefore needs network access. One Android build failed on a download timeout and passed when repeated.
- It adds about 4.5 MB uncompressed for each Android ABI.
- Before release, add the libavif and libaom notices from the package's `LICENSES` folder to the app's LicenseRegistry, and consider building the library from source.

## Bundled font

Tajawal, copyright 2018 Boutros International, is bundled from `assets/fonts/tajawal` under the SIL Open Font License 1.1. The license ships with the app and is registered with Flutter's LicenseRegistry. Only Regular, Medium, Bold and ExtraBold are included, about 225 KB in total.

The bundled files are modified. Their line metrics (`hhea` and `OS/2` typographic ascender, descender and line gap) changed from 643, -357, 200 to 900, -300, 0. The original values place text visibly above the center of buttons, fields and app bars. Glyphs are unchanged. The license permits this because no Reserved Font Name is declared. Reapply the change when replacing the files. `test/typography_test.dart` fails if it is missing.

## Test and generation

| Dependency | Version | License | Purpose |
| --- | --- | --- | --- |
| flutter_test | SDK | BSD-3-Clause | Flutter unit and widget tests |
| [flutter_lints](https://pub.dev/packages/flutter_lints) | 6.0.0 | BSD-3-Clause | Flutter team's analyzer rules |
| [build_runner](https://pub.dev/packages/build_runner) | 2.16.2 | BSD-3-Clause | Dart build tooling with build 4.x, compatible with the selected generator |
| [injectable_generator](https://pub.dev/packages/injectable_generator) | 3.1.4 | MIT | Generates registrations. Missing dependencies fail generation |
| [shared_preferences_platform_interface](https://pub.dev/packages/shared_preferences_platform_interface) | 2.4.2 | BSD-3-Clause | Flutter team's in-memory settings backend for tests |
| [sqflite_common_ffi](https://pub.dev/packages/sqflite_common_ffi) | 2.3.7+1 | BSD-2-Clause | Tekartik's host SQLite test adapter. Pinned to the last sqlite3 v2 line for host library loading without native asset downloads |

Revisit the test-only FFI pin when adopting sqlite3 v3 native assets. Before upgrading, check upstream changes, platform minimums and licenses, regenerate, analyze, run tests and build both mobile targets. Preserve required license notices when distributing builds.
