# Progress

## 2026-12-19 · Merge PDF, awaiting review

- Added **Merge PDF** at `/pdf/merge` to PDF, Tools and search ("merge", "combine pdf", "دمج pdf"). Choose PDFs from Files, drag or hold to reorder, remove any, and tap **Merge PDFs**. The page shows each file's size and page count, the total, progress with **Cancel**, then the saved PDF with **Share PDF** and **New merge**, and the last five merged PDFs.
- The owner chose a Dart merger that copies pages unchanged on both platforms, a 20-file limit, reordering whole files with every page included, and one bookmark per file named after it. The files' own bookmarks are dropped. Files over 100 MB are refused because each file is read whole, one at a time.
- New Dart code with no package, permission or native code. `pdf_reader.dart` reads classic and stream cross-references (with PNG predictors), object streams and incremental updates, and rebuilds a damaged table by scanning. `pdf_merger.dart` copies the objects each page reaches, renumbered and with stream data unchanged, then writes a new catalog, page tree, outline and table. The output is re-read and checked before saving. Pages are counted when added, so encrypted, damaged and empty PDFs are refused at once. The merge runs in a killable isolate. Images to PDF now shares the recent-list and share helpers.
- Formatting, analysis and 404 host tests passed. The 29 new tests cover the reader (values, inherited attributes, object streams through a predicted xref stream, incremental updates, rebuilding wrong offsets, a wrong stream length, encrypted, foreign and empty files, a looping page tree), the merger (pages in order with their objects, compressed streams copied byte for byte, links following copied pages, the old catalog and missing objects becoming null, an Arabic bookmark title, naming the failing file, never overwriting, the check catching damage), the repository (page counts, the size limit, a renamed non-PDF, encrypted files, the pick limit, releasing refused copies, the isolate merge with progress and history, a file changed after adding, cancelling, one file not being a merge) and the Cubit and page in English and Arabic with both themes, including a drag reorder.
- On the Mac, four public sample PDFs (a vector drawing, a Google Docs export with embedded fonts, a 7-page report and a Toolix Images-to-PDF output) merged into 14 pages in 25 ms. PDFKit opened it with the right sizes, bookmarks and selectable text, and the pages rendered correctly. PDFs encrypted by PDFKit, with and without an open password, were refused. A new integration test on the iPhone 17 Pro Max simulator (iOS 26.5) merged two rotated and cropped PDFs and Core Graphics opened the result with all six page sizes intact. In the app, three PDFs from Files (with an encrypted one refused with the message) were dragged into a new order and merged into an 11-page, 137.6 KB PDF whose bookmarks followed that order. The workspace and the picker's copies were gone afterwards. The page was also checked in Arabic dark. The Android debug APK and the iOS simulator app built.
- Not verified: an Android device (the phone was not connected; the feature has no native code), 20 large PDFs near the 100 MB limit for memory and time, full storage, tagged PDFs for accessibility (structure trees are not carried over), and fillable forms (fields keep their look but stop being a form).

## 2026-12-19 · PDF to images, awaiting review

- Added **PDF to images** at `/pdf/pages` to PDF, Tools and search ("pdf to png", "extract page", "استخراج صفحات"). Choose a PDF from Files and every page appears as a thumbnail, all selected. Tap pages to leave them out, or use **Select none** and **Select all**. Choose JPEG or PNG and a resolution, then **Save images**. The page shows progress with **Cancel**, then the saved images with **Share all copies**, and the last five images under Recent copies.
- The owner chose a page grid with a 50-page limit per run, a JPEG or PNG choice (JPEG by default), Screen 72, Standard 150 (default) and High 300 DPI with the long edge capped at 4,096 px, and refusing password-protected PDFs with a message, because Android's renderer cannot open them before Android 15.
- New native channel `com.ma.toolix/pdf` on a background queue: `PdfPages.kt` with Android's `PdfRenderer` and `PdfPages.swift` with Core Graphics. Pages are drawn at their crop box, upright after their own rotation, on white. Each image's pixel size is checked before saving, and each is saved as soon as it is ready, so copies made before a failure or cancellation are kept. The picker's copy of the PDF is deleted when the tool closes. That cleanup moved from the video repository into `LocalFiles.discardPicked`, which both now use. No new package or permission.
- Search matches words in any order, so "pdf to png" lists both PDF tools. The tests check that and use distinctive words for each tool.
- Formatting, analysis and 375 host tests passed. The 35 new tests cover pixel sizes per resolution and the 4,096 px cap, thumbnails, PDF and PNG detection by content, the repository against a mocked channel (page sizes, a renamed non-PDF, a locked or empty PDF releasing its copy, pages in order with generic names, exact sizes, PNG at 300 DPI, a wrong-size image, full storage keeping earlier copies, cancelling between pages, the 50-page limit, thumbnails saving nothing, discarding), the Cubit (selecting up to the limit, toggling past it, keeping the open PDF when a pick is cancelled or fails, replacing a PDF, thumbnail order and failures, saving in page order, a failed page, cancelling, closing mid-run, sharing, history) and the page in English and Arabic with both themes, including a locked PDF and a long PDF with a failed page.
- A new integration test on the iPhone 17 Pro Max simulator (iOS 26.5) passed with a hand-written PDF: a page turned 90°, a cropped page and a page turned 270° came out at the right sizes with their marks in the right corners, only the crop box drawn and white paper. JPEG at 150 DPI had the expected size, the workspace was empty afterwards, the original was unchanged and a damaged file was refused. In the app, a 7-page Letter PDF from Files showed seven thumbnails, and five selected pages saved as 1275 × 1650 JPEGs (about 650 KB each). The share sheet offered all five, and leaving the tool deleted the picker's copy. The grid was also checked in Arabic dark. The Android debug APK and the iOS simulator app built.
- Not verified: an Android device (the phone was not connected, so `PdfPages.kt` has only been compiled), a password-protected PDF on either platform (no fixture), very large or 300-page PDFs for memory and time, and full storage on a device.

## 2026-12-19 · Images to PDF, awaiting review

- Added the **PDF** category and **Images to PDF** at `/pdf/images`, on Home, Tools and search ("pdf", "jpg to pdf", "scan", "مستند"). Choose up to 20 photos from the library or Files in any of the nine readable formats, reorder them by dragging or holding, remove any, choose a page size and quality, and tap **Create PDF**. The page shows progress with **Cancel**, then the saved PDF with its size and page count, **Share PDF** and **New PDF**. The last five PDFs are listed. A photo that can't be added is named by page number and nothing is saved.
- The owner chose a page size choice in the tool (A4 by default, Letter, or fit to photo), a white margin switch (10 mm, on by default), a quality choice (High 4,096 px at 90, Balanced 2,480 px at 80, Smaller file 1,600 px at 70) and the 20-photo batch limit. Paper turns to match each photo, which is centered and scaled to fill the printable area. Photos are never enlarged in the file.
- Each photo goes through the existing `PhotoTranscoder` as an upright JPEG, then into a PDF written by new Dart code that streams one page at a time and copies the JPEG bytes unchanged. Each page's JPEG header is checked for the exact size before it is added, and the finished file's cross-reference table, catalog and pages are checked before saving. No new package, permission or native code.
- Formatting, analysis and 340 host tests passed. The 31 new tests cover page layout (paper turning, margins, Letter without a margin, fitted pages at PDF's size limits, quality caps), the JPEG header reader (segments and fill bytes, progressive, and refusing PNG, lossless, 12-bit, empty, frameless and cut files), the writer (bytes embedded unchanged, page sizes, the check catching a moved object or a cut file), the repository with real JPEGs (generic name, history, progress, a failing page, a page at the wrong size, full storage, cancellation, deleted files in recent), the Cubit (adding, a repeated cached copy, the limit, moving, removing, options clearing the copy, locking while creating, cancelling, closing mid-run, clearing, sharing, history, recovering lost picks) and the page in English and Arabic with both themes, including a drag reorder and a failed page.
- The Mac's PDFKit opened sample A4, Letter and fitted PDFs with the expected page sizes, and the pages rendered upright and centered. A new integration test on the iPhone 17 Pro Max simulator (iOS 26.5) passed: a PNG with transparent columns, an EXIF-rotated JPEG and a BMP became three JPEG pages with the right page sizes, white behind transparency and the rotation applied. In the app, three library photos (one HEIC) made a 3.5 MB, 3-page PDF in about a second that PDFKit opened and rendered, and the share sheet offered it as a PDF. Leaving the tool deleted the picked copies. The page was also checked in Arabic dark. The Android debug APK and the iOS simulator app built.
- Not verified: an Android device (the phone was not connected; the feature has no new native code, but Android's codecs encode the pages), 20 large photos at High quality for memory and time, full storage, and printing.

## 2026-12-19 · Connection monitor, awaiting review

- Added **Connection monitor** at `/network/monitor` to Network, Tools and search ("uptime", "outage", "انقطاع"). **Start monitoring** checks the internet about every 2 seconds and shows the state (online, no internet, checking, paused, stopped), the latest latency, a 5-minute chart with missed checks marked, uptime, missed checks, average latency, jitter, outages and the longest one, and a timeline of connection switches, outages with their cause and length, pauses and resumes.
- The owner chose monitoring only while the screen is open, a small HTTPS check every 2 seconds, and keeping the last 10 session summaries. Monitoring pauses in the background and that time does not count. Two missed checks in a row, or the system reporting no connection, make an outage. A redirect or a page without the trace fields counts as blocked, which catches Wi-Fi login pages. **Stop** or leaving the screen saves a summary to `connection_monitor.db`. Individual checks are not saved. No new package or permission.
- Found while testing: the first check took about 400 ms against about 85 ms afterwards, because it included opening the TLS connection, and that pushed the average and jitter up. The probe now opens a cold connection with one fetch and measures the next. "ping" matched "dropping" in the search words, so that word was removed. The timeline showed Arabic-Indic digits in Arabic while every other figure used Western digits, so it now uses Western digits. The latency row overflowed in Arabic on a narrow screen and now puts the label above the number.
- Measured from the Mac: 151 kept-alive checks moved about 127 KB in and 20 KB out, about 970 bytes each before packet headers. With headers that is about 2.1 MB an hour at one every 2 seconds. Warm checks took 78–170 ms through the development VPN.
- Formatting, analysis and 309 host tests passed. The 19 new tests cover the session (loss, jitter breaking at a miss, outages from two misses, a system-reported outage, restore length, uptime, pausing and resuming, sample and event limits, the summary), the probe against a local server (one kept-alive connection with warm-up, redirects and login pages, a closed port, a timeout and recovery on a new connection, identity encoding), the summary store (limit, reopening, nulls, clearing), the Cubit (2-second checks, stopping and saving, background pause and resume, settled connection changes, failing history) and the screen in English and Arabic with both themes.
- On the iPhone 17 Pro Max simulator in Arabic dark, monitoring showed online at about 85–105 ms with 0% missed. After 20 seconds in the background the monitored time had not counted them, and the timeline showed the pause and resume. **Stop** saved the session to Previous sessions.
- Not verified: an Android device (the phone was not connected; this feature has no native code), a real outage, a Wi-Fi login page or a switch between Wi-Fi and mobile on a device, and long sessions. Uptime in widget tests follows the real clock, so those tests check missed checks exactly and uptime only by label.

## 2026-12-18 · DNS lookup, awaiting review

- Added **DNS lookup** at `/network/dns` to Network, Tools and search ("nslookup", "mx record", "استعلام dns"). Enter a domain, link or IP address, choose A, AAAA, CNAME, MX, TXT, NS, SOA, CAA, SRV or PTR, and a resolver. The answer shows the record count, time, resolver and DNSSEC status. Each record shows its value, owner name in a CNAME chain, TTL and a copy button. MX and SRV records are sorted by priority. Missing names, names without records of that type, resolver failures and refusals each have their own message. Changing the type or resolver repeats the lookup. IP addresses switch to PTR.
- The owner chose encrypted public resolvers and keeping the last 10 names. Queries are RFC 8484 POSTs with a codec written for this tool, so there is no new package or permission. Quad9 turned out to need HTTP/2, and the owner chose AdGuard Unfiltered in its place. The resolver choice is remembered.
- Found in testing: the field's semantics merged "Record type" and "Resolver" into its accessible name. `AppTextField` is now a semantics container, and the screen reader on the simulator reads them separately.
- Formatting, analysis and 290 host tests passed. The 27 new tests cover parsing (links, ports, trailing dots, SRV names, punycode vectors including Arabic, reverse names, invalid and long names), the query bytes, decoding every type with compression, UTF-8 text, a null MX, CNAME chains, priority order, statuses and broken messages (truncated, not a response, pointer loop), the transport against a local server (method, headers, body, HTTP errors, garbage, closed port, timeout), the Cubit (history, PTR switch, repeats, failures, superseded lookups) and the screen in English and Arabic with both themes.
- A live check from the Mac decoded A, AAAA, CNAME, MX, TXT, NS, SOA, CAA, SRV, both PTR forms, NXDOMAIN, null MX and `münchen.de` with all three resolvers, in about 0.3–0.5 s. On the iPhone 17 Pro Max simulator in Arabic dark, gmail.com MX came back sorted by priority from Cloudflare, and the recent name survived a relaunch. The debug APK built.
- Not verified: an Android device (not connected), networks that block these resolvers, and very large TXT answers.

## 2026-12-18 · Network info, awaiting review

- Added **Network info** at `/network/info` to Network, Tools and search ("network", "public ip", "5g", "عنوان ip"). It shows the connection type with internet access, VPN, metered and data-saving badges; local IPv4 and IPv6, router and DNS; Wi-Fi signal (quality, dBm and bars), band, channel, link speed and standard; and mobile carrier, network type with generation, signal, data switch and roaming. It updates on connection changes, on return to the app and when pulled down. Addresses can be copied.
- The owner chose to show the Wi-Fi name on a tap, with the location prompt. **Show public IP** asks Cloudflare's trace on a tap. Nothing is saved. A refused or approximate location, location services being off, or a name the system won't give each have their own message. A permanent refusal or approximate location offers **Open Settings**.
- New native channel on both platforms (`NetworkInfo.kt`, `NetworkInfo.swift`). No new package. Android adds install-time network, Wi-Fi and basic phone state, plus runtime location. iOS adds the location text and the Access Wi-Fi Information entitlement, which the developer account's App ID must enable before device signing.
- Found on the simulator: with a VPN, iOS lists only the tunnel on the default path, and the Wi-Fi path reports unsatisfied while still listing `en0`, with the VPN's gateway. The iOS code now checks Wi-Fi and cellular through their own monitors, counts interfaces by presence, and hides gateways under a VPN. When only a tunnel is visible, its address is labelled as the VPN address.
- Formatting, analysis and 263 host tests passed. The 27 new tests cover band, channel and signal mapping, generations from both platforms, address grouping, channel parsing and the name failures, the public lookup against a local server (identity encoding, IPv6, errors, offline), the Cubit (quiet and asked name checks, Settings return, leaving Wi-Fi, settled change events, public lookup and failures, retry), and the screen in English and Arabic with both themes, including copying and a device without Wi-Fi or SIM.
- The debug APK and the iOS simulator app built. The merged Android manifest lists the new permissions. On the iPhone 17 Pro Max simulator in Arabic dark, the page showed the host's VPN tunnel, internet access and no mobile network, and the public IP lookup returned the VPN exit address in NL.
- Not verified: an Android device (the phone was not connected), real Wi-Fi details, the location prompt and Wi-Fi name on either platform (the simulator has no Wi-Fi name), mobile data and 5G, Android 11–12 without the network type, and signing with the new iOS entitlement.

## 2026-12-18 · Internet speed test, awaiting review

- Added the **Network** category and **Speed test** at `/network/speed`, on Home, Tools and search ("ping", "jitter", "internet speed", "network", "سرعة الإنترنت"). Tap **Start** to measure ping and jitter, then download, then upload, against Cloudflare's speed test service. The dial, the tiles and a speed line for each direction update five times a second. **Stop** cancels and closes every connection. The result shows the data used and five everyday uses the connection suits or may struggle with. The last 10 results are kept in `speed_tests.db`.
- The owner chose Cloudflare over M-Lab NDT7. No new package. Android now declares INTERNET in the main manifest, which the merged release manifest confirms. iOS needs nothing for outgoing HTTPS.
- Measurement: the server's own processing time is taken off each warm round trip, the first 30% of each direction is left out, and uploads count only bytes the server has confirmed. Counting what the socket accepted overstated upload, at 17.8 Mbps against 9.5 Mbps from curl on the same link. Confirmed counting gave 9.37 Mbps. Every request asks for uncompressed answers. Without that, Dart's default gzip broke the location lookup and the test reported "offline".
- Formatting, analysis and 236 host tests passed. 18 new tests cover the median, jitter, steady and live rates, the dial scale and connection uses, and the tester against a local server: every phase, subtracting server time, the data budget, an unreachable server, a failing server and stopping. That server compresses whenever allowed, and the tests fail if the identity header is removed. They also cover history pruning after reopening, the Cubit (running, failure with retry, stopping and unreadable history) and the screen in English and Arabic with both themes.
- Debug and release APKs and the iOS simulator app built. On the iPhone 17 Pro Max simulator, live tests against Cloudflare (AMS) ran in English light and Arabic dark: about 2–5 Mbps down, 9–17 Mbps up, ping 78–98 ms, about 17 MB used, with results kept across launches. The owner ran it on their Android phone and got a result, before the final change to upload counting.
- Not verified: speeds above about 20 Mbps (the development link is slow and goes through Amsterdam), cellular data, switching networks mid-test, sending the app to the background mid-test, and the dial on a small phone. The 30% warm-up, four connections and use thresholds are reasoned defaults, not tuned against a reference test.

## 2026-12-18 · Video info, awaiting review

- Added **Video info** at `/video/info` to Video, Tools and search ("metadata", "codec", "fps", "resolution", "معدل الإطارات"). Choose a video from the library or Files to see:
  - the file's name, size and container;
  - the picture: duration, display resolution with a name (360p to 8K), average frame rate, codec with HDR, and average bitrate;
  - the sound: codec, sample rate and channels, or "no sound".
- Unknown codecs are shown as the device reports them. Values the file doesn't report read "Not reported". Values can be selected and copied. Nothing is saved, and the picker's private copy is deleted after every read, including after a failure.
- Android reads with `MediaExtractor` and `MediaMetadataRetriever`, using frame count over length when there is no frame rate. HDR means PQ or HLG transfer, or Dolby Vision. iOS reads format descriptions, `nominalFrameRate` and `containsHDRVideo`. Dart detects the container from content. No new package or permission.
- Formatting, analysis and 218 host tests passed. New tests cover codec names from both platforms, unknown codecs, resolution names, bitrate, the repository's parsing and refusals, deleting the copy after reading and after a failure, keeping the details when the picker is cancelled, search, and the screen in Arabic and English with both themes, including a video with no sound.
- Integration on the iOS simulator (9/9) and on the Honor phone under `com.ma.toolix.qa1218` (8/8) read the fixture and its rotated and silent copies. Both platforms gave MP4, 640×360 (360×640 when rotated), 2.5 s, H.264, 24 fps, SDR and AAC 44.1 kHz mono, and no sound for the silent copy. The input files were unchanged. The build files were restored. The primary app was not reinstalled.
- Not verified: HDR, HEVC, VP9 and AV1 files, variable frame rate phone recordings, slow-motion videos, the live pickers, and how the screen looks on a device.

## 2026-12-18 · Merge videos, awaiting review

- Added **Merge videos** at `/video/merge` to Video, Tools and search ("merge", "join", "combine", "دمج"). Add 2 to 10 videos from the library or Files. Drag a handle, or hold a card, to reorder them, and remove any. The page shows the clip count, total length, the merged frame and whether some clips are silent. Merging shows progress and can be cancelled. The copy is recorded as `video.merge` and shared as MP4. Unreadable files are counted and skipped. A cached path that is already listed is not added twice, because removing one entry would delete the other's file.
- The first video sets the frame: its orientation and proportions in even pixels, with the short side capped at 1080. Other videos are fitted inside it on black. The copy keeps sound when any clip has it, and silent clips play silently. Android uses one Media3 sequence with a scale-to-fit `Presentation` per item and HDR tone-mapped to SDR. iOS uses one composition with a fit transform per clip. Dart checks the dimensions, the total length (within 3% or 1 s), the sound and the MP4 container. No new package or permission.
- Found while testing this feature on Android: Video to audio's M4A was 401 KB for 2.5 s of sound, because Media3's in-app MP4 muxer reserves about 398 KB after the header. Android M4A now uses MediaMuxer and came to 4,283 bytes. The device test now fails on M4A files over 20 KB. Other Android MP4 exports still use the in-app muxer and carry the same reserved space.
- Formatting, analysis and 213 host tests passed. New tests cover the frame rule, adding with skipped and repeated files, the 10-video limit, moving, removing, cleanup on close and after a running merge, locking during a merge, cancellation, the repository's verification (wrong size, short, missing sound, native failure), search, and the screen in Arabic and English with both themes, including a drag reorder.
- Integration on the iOS simulator (iPhone 17 Pro Max, iOS 26.5): all 8 video tests passed. Integration on the Honor phone (Android 16), under the QA ID `com.ma.toolix.qa1218`: all 7 passed. Each merged a landscape, a rotated and a silent copy of the fixture into one 640×360 MP4, 7.50 s long on iOS and 7.51 s on Android. Frames read back from the copy showed black bars only around the rotated clip. The merged manifest was verified. The build files were restored. The primary app was not reinstalled (last updated 22:16:17).
- Not verified: the live multi-select pickers and share sheet, mixed frame rates, sample rates and HDR sources, very long or 4K merges, and low storage.

## 2026-12-18 · Video to audio, awaiting review

- Added **Video to audio** at `/video/audio` to Video, Tools and search ("audio", "wav", "m4a", "استخراج الصوت"). Choose a video from the library or Files and save its first sound track as M4A or 16-bit WAV. Videos without sound are refused at selection. The panel says whether M4A copies the AAC as it is or encodes it, and the expected WAV size. WAV is hidden above the 4 GB RIFF limit. Copies are recorded as `video.audio` and shared as `audio/mp4` or `audio/wav`. MP3 is not offered: neither platform has an MP3 encoder, and LAME (LGPL) would need approval.
- Android: Media3 Transformer with the video removed, AAC copied with `setTransmuxAudio`, other sound encoded to AAC. WAV is captured from the decoded PCM by a pass-through audio processor after `ToInt16PcmAudioProcessor`. iOS: a sound-only composition exported with the passthrough preset for AAC or Apple M4A otherwise. WAV is read with `AVAssetReaderTrackOutput`. Dart checks the result has sound, no picture and the same length (within 5% or 0.5 s), and walks the WAV chunks. No new package or permission.
- Formatting, analysis and 200 host tests passed. New tests cover the WAV limit, WAV chunk parsing (padding, extra chunks, truncation), track reading, refusing silent videos, verification failures for both formats, search, and the screen in Arabic and English with both themes. The iOS simulator app built and the Android Kotlin compiled.
- iOS simulator (iPhone 17 Pro Max, iOS 26.5): all 7 video integration tests passed. From the fixture's AAC sound (44.1 kHz mono, 2.45 s), M4A was copied to 2,372 bytes with a sound track and no picture. WAV measured RMS 316 and peak 2,134, the same as macOS `afconvert` decoding the original.
- Not run on Android at first: the phone disconnected and the owner chose to skip it. It later passed on the phone during the Merge videos run (WAV RMS 316, peak 2,134). The M4A size fix is recorded there. The Kotlin compiled, the build files were restored and the primary app was not touched. Also untested: live pickers and share sheets for this tool, non-AAC sound (AMR, Opus, AC-3), multichannel, very long videos and low storage.

## 2026-12-18 · Video to GIF, awaiting review

- Added **Video to GIF** at `/video/gif` to Video, Tools and search ("gif", "animated", "متحركة"). Pick one video, then a start and a length from 0.5 to 10 s in 0.1 s steps, 5, 10, 15 or 20 fps and a longest side of 240, 320, 480 or 640 px. Sides larger than the video are not offered. Defaults: first 5 s, 10 fps, 480 px. A live line shows GIF dimensions and the expected frame count. The result plays in the app, is recorded as `video.gif` and shares as `image/gif`.
- Android runs one Media3 Transformer pass: clipping, `LanczosResample` and a `ByteBufferGlEffect` reader that writes upright RGB frames and keeps the first frame at or after each 1/fps slot. The default Media3 frame dropper produced 18 frames instead of 15 on the phone, so it was replaced. HDR is tone-mapped to SDR. iOS reads frames through `AVAssetReaderVideoCompositionOutput` with a fixed frame duration. Dart encodes in a spawned isolate with the existing `image` package: per-frame octree palette, no dithering, delays from real timestamps, endless loop. Cancelling kills the isolate and waits for exit before cleanup. No new package or permission.
- Formatting, analysis and 189 host tests passed. New tests cover range clamping, sizes, delays, the real GIF writer (frames, delays, row order, colors), isolate progress, cancellation and failure, the repository contract and history, search, and the screen in Arabic and English with both themes.
- The video integration suite passed on iPhone 17 Pro Max simulator (iOS 26.5, 6/6) and on the owner's BRP NX1 (Android 16, 5/5) under the QA ID `com.ma.toolix.qa1218`. Namespace and application ID both used it, the merged manifest named the activity in full and the run used `--no-uninstall`. Build files were restored and the primary `com.ma.toolix` kept its update time. The QA app is still installed. From the 640×360 fixture and its rotated variant, 1.5 s at 10 fps and 320 px gave 15 frames on both platforms (1.50 s iOS, 1.52 s Android) at 320×180 and 180×320. The rotated frame matched the landscape frame turned 90° (mean error 0.0 iOS, 0.04 Android, against 37–39 if squeezed). The original stayed byte-identical.
- A manual simulator run picked the fixture from Photos, showed the options and played the saved 480×270 GIF. Not tested: live Android picker and share sheets for this tool, long, 4K, HDR or variable-frame-rate sources, 640 px at 20 fps for 10 s on slower phones, and low storage. A separate Android APK was not built, per the owner's preference. The integration run built and installed the debug app.

## 2026-12-18 · Video conversion, awaiting review

- Added **Convert video** at `/video/convert` to Video, Tools and search. Pick one video from the library or Files. A bounded header read identifies common containers independently of the filename. Available exports exclude the input container. Output verification checks container, display dimensions and audio presence before saving under `video.convert`. Existing progress, cancellation and sharing are reused.
- Android exports MP4 or WebM depending on the VP8 and Opus encoders. Media3 1.9.0 needs an explicit language for untagged WebM tracks. The adapter supplies the undetermined language code and resamples to 48 kHz. A trial Android 3GP muxer wrote an MP4 header, so 3GP export was removed. iOS offers supported MP4, MOV and M4V types using AVFoundation.
- Formatting, localization generation, analysis and 174 Flutter tests passed. Android debug APK and iOS simulator app built. All four Android and five iOS video integration tests passed on emulators/simulators. An original H.264/AAC MP4 went to WebM and back on Android and to MOV and M4V and back on iOS. Tests checked size in pixels, audio presence, unchanged original and SQLite history. No new permissions.
- Untested on physical devices, live picker and sharing flows for this tool, long or HDR clips, exact audio sync, subtitles, additional tracks and other input combinations. Native changes require an updated app build on the device.

## 2026-12-18 · Video resizing, awaiting review

- Corrected the requested interaction at `/video/resize`. The user chooses 360p, 480p, 720p or 1080p. The short display side determines the resolution. The long side is rounded to even pixels. The original resolution is disabled and enlargement shows a warning. A separate MP4 is recorded as `video.resize` only after a dimension check.
- The connected Android installation contained the earlier VideoCompressor class and lacked VideoProcessor with its inspect method. A missing method reproduced the misleading unreadable-file failure. It now has a distinct localized error. After approval, the normal debug APK was updated in place without uninstalling. The original installation timestamp stayed intact, cold launch succeeded and SHA-256 matched the new build. No personal videos were accessed.
- Regenerated l10n, formatted Dart and passed analysis and 166 host tests. Coverage includes all four resolutions, both orientations, square video, localization, disabled current resolution, file size independence, wrong output dimensions and missing native reader.
- A temporary gallery test on the Android emulator selected an original 640×360 H.264/AAC fixture through the real picker and read its dimensions. All three video integration tests passed on Android API 36.1 and iOS 26.5 simulators. The clip and its rotated variant exported at 854×480 and 480×854 and back to 640×360 and 360×640. Tests checked audio markers, history, source bytes and the three compression settings.
- Remaining checks include the specific video that failed on the phone, 720p and 1080p exports on hardware, live iOS picker, share sheets, long recordings, HDR, visual orientation and audio sync.

## 2026-12-18 · Video compression, awaiting review

- Added Video → Compress video at `/video/compress` to the catalog, search and both locales. One video is exported locally to MP4 with Smaller file, Balanced or Higher quality. The page shows progress, cancellation, input and output sizes, savings and sharing. No upload or added permission. Only a smaller result is committed to history.
- Android uses Media3 Transformer and iOS uses AVFoundation. Quality and supported inputs vary by encoder. Keep the tool open until completion. Back cancels before commit. The user must share a copy from the result page to keep it outside Toolix.
- Regenerated localization and Injectable. Formatting, analysis, 160 host tests, Android debug APK and iOS simulator builds passed. Tests include Arabic and English UI, retry, duplicate starts, cancellation and late cleanup, full storage and unchanged size.
- The video integration test passed on an Android API 36.1 emulator in read-only mode and iPhone 17 Pro Max simulator (iOS 26.5). The original 1,090,303-byte synthetic H.264/AAC clip stayed byte-identical. Small, balanced and clear outputs measured 452,904 / 466,547 / 493,865 bytes on Android and 39,110 / 103,495 / 78,034 bytes on iOS. The test checked MP4 audio/video markers, file size and SQLite history. No general reduction ratio is implied. A very short low-bitrate Android sample previously hit the no-reduction guard.
- Unverified on physical devices, live pickers and share sheets, long recordings, HDR, actual playback and audio sync, real low disk and cancellation during a live native encode. Only the video integration suite was run for this change.

## 2026-12-16 · Metadata removal and batches, awaiting review

- The owner widened the scope: batches for existing tools now, and metadata removal for all nine formats. Added **Remove metadata** at `/images/metadata` in Images, Tools and search, including "EXIF" and "GPS". It accepts up to 20 images from the library or Files and lists what each carries: location, device and camera, dates, author and descriptions, software, other. Images without metadata are skipped.
- Removal is lossless. JPEG scans, PNG and WebP image chunks, GIF frames, TIFF strips and HEIC/AVIF picture data are copied byte for byte. HEIC/AVIF EXIF and XMP items are overwritten in place with same-length empty equivalents. Only orientation and color profiles remain. Each copy is reopened and must keep dimensions, format and frames with nothing left to remove. One walk per format both scans and writes, so the preview list matches what is removed.
- Compression, resizing and conversion gained `/batch` pages for up to 20 photos with one setting: quality, a percentage or longest side, or a format. Photos are processed one at a time with progress and cancellation. Failures are reported per photo. Full storage stops the batch and cancelling keeps finished copies. Unchanged sizes and formats are skipped. Copies can be shared together. Crop, rotate, watermark and background removal stay single-photo.
- The iOS PHPicker now returns several photos in the order chosen. Android uses image_picker's `pickMultiImage`, and Files uses file_picker. No new dependency or permission. Regenerated Injectable and 267 messages per locale, with Arabic plurals.
- Formatting, analysis and 153 host tests passed. Unit tests cover every format, including fixtures built by hand, orientation, CRCs, flags, offsets, damaged input and existing output. Batch tests cover adding, the limit, removing, clearing, failure, full storage, cancelling, closing mid-run, recovery and sharing. Widget tests cover both languages and themes and the entry from the single tools.
- On macOS, Apple ImageIO wrote HEIC, AVIF, JPEG, PNG, TIFF and GIF files with fake GPS, camera, author and date. After removal ImageIO decoded identical pixel checksums and found no GPS, TIFF, EXIF or IPTC data, with orientation 6 kept.
- All 19 integration tests passed on the iPhone 17 Pro Max simulator (iOS 26.5). The new one sends those Apple files plus Dart-made JPEG, SVG and BMP through the real services and file-picker path, and compares the system decoder's previews before and after.
- On the owner's BRP NX1 (Android 16), 18 of 19 integration tests passed under the separate QA ID `com.ma.toolix.qa1216`. During the run both the namespace and the application ID used it, and the manifest named the activity in full. The merged manifest was checked and the run used `--no-uninstall`. The metadata test passed there with the same nine files. Android decoded Apple's HEIC and AVIF and showed identical previews before and after. The only failure was the known 12 MP PNG to HEIC step, which returned PhotoFailure.process as before. Cause still unknown, and this feature does not touch that path. The primary `com.ma.toolix` stayed installed with an unchanged update time. The build files were restored afterward.
- Untested: the live multi-photo pickers on both platforms, real camera photos, whether the Android photo picker already removes location before Toolix receives the file, manual share sheets, and visual review on a device. WebP was tested with a hand-built file only, because macOS cannot write WebP.

## 2026-12-16 · Background removal, awaiting review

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

## 2026-12-16 · Fine rotation, awaiting review

- Replaced presets with a ruler, fixed marker, drag grid, reset and clockwise 90° button. Start at 0°. Drag from −45° to +45° or tap either side for one tenth. Save is disabled at the original angle. The preview and native outputs use the same centered zoom, which trims edges at non-right angles.
- No new package, permission or DI registration. Regenerated both language catalogs. Formatting, analysis, 110 host tests and Android debug and iOS simulator builds passed. Widget tests exercise drags, taps, reset, combined angles, retry and sharing in both languages and themes.
- Integration tests passed 15/15 on iPhone 17 Pro Max simulator and 14/15 on BRP NX1 Android 16. The known 12 MP conversion failure recurred on Android. All rotation tests passed, including checking gradient samples and opaque corners for fine angles with each quarter turn. No manual screen or real picker walkthrough.
- Android test cleanup warning. The QA APK manifest used `com.ma.toolix.qa1216` but the Gradle namespace remained `com.ma.toolix`. Flutter attempted to uninstall the primary package on teardown. The last attempt failed. Only the QA package was found afterward for user 0. The primary package was present before the earlier rotation tests. The exact removal time and status of private data are unknown. See AGENTS.md for future test isolation.

## 2026-12-16 · Image rotation, awaiting review

- Added **Rotate image** at `/images/rotate` under Images, Tools and search. Choose 90°, 180° or 270° clockwise from the displayed original. The default is 90°. The preview and output dimensions update before saving. Copies have their own history.
- JPEG, PNG and supported HEIC photos from the library. One photo at a time, longest side up to 4,096 px. PNG keeps transparency. Other photos become JPEG at quality 92. No new dependencies or permissions.
- Regenerated Injectable and both localization catalogs (176 messages each). Formatting, analysis, 109 host tests and debug builds for Android and the iOS simulator passed. Widget tests cover both languages, both themes, storage failure, retry and sharing with a fake repository.
- All 14 integration tests passed on the iPhone 17 Pro Max simulator (iOS 26.5). On a physical BRP NX1 (Android 16, API 36), 13 of 14 passed under a separate test application ID. Both platforms passed the crop tests and the two rotation tests, including pixel comparisons for every angle on an odd-sized transparent PNG, history, scaling and EXIF correction.
- Android follow-up for conversion: the 12 MP conversion test failed on this phone before the rotation changes and again afterwards. The HEIC step returned PhotoFailure.process. A separate HEIC-only run with a longer writer timeout also failed. Cause unresolved. Production timeout unchanged.
- Device tests used generated files and a substitute picker. The live picker and share sheet, physical iOS and older Android rendering were not exercised for rotation.

## 2026-12-16 · Image cropping and new home, awaiting review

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
