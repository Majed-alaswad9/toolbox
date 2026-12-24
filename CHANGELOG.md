# Changelog

## Unreleased · 2026-12-24

### JSON viewer

- Open JSON documents within the existing formatter and view the full original or formatted text. File contents stay local and are not added to history.
- Receive single JSON files on Android via Share and Open with, and register Toolix as an alternative JSON document viewer on iOS. No new dependency or storage permission. UTF-8, up to 1 MiB per file.

### Smart workflow

- Added **Smart workflow** to the **Images** category: resize, remove metadata, convert, compress to a file size and export as ZIP, on up to 20 images with one tap. Workflows are saved on the device and can be shared and opened as JSON.

### Design fixes

- The main button of the image, video, audio and PDF tools now stays at the bottom of the screen, with progress and errors in the same place. Finished files show at the top of the page.
- Screen readers announce categories, tools and cards as buttons, and section titles as headings.
- Restored the line above the tab bar.

### Device tools

- Added the **Device** category with **Device information**, **Battery information**, **Storage information** and **Screen information**. They need no permission, work offline and save nothing.
- Added **Sensor information** with the live accelerometer and gyroscope, and **Compass**.
- File sizes from 1,000 MB on now show in gigabytes.
- Added the iOS privacy manifest for reading disk space.

### Text sorter

- Added **Text sorter** to the **Text** category: sort lines by letters, by numbers or by length, in either direction, with a proper Arabic alphabet. Works offline and saves nothing.

### Remove duplicate lines

- Added **Remove duplicate lines** to the **Text** category: keep each line of a list once, in its order, with switches for upper and lower case, spaces at the ends and blank lines. Works offline and saves nothing.

### JSON formatter and URL encoder

- Added **JSON formatter** to the **Utilities** category: indent by 2 or 4 spaces, minify, and check as you type, with the line and column of a problem. Values stay as written.
- Added **URL encoder** to the same category: encode a value or a whole link, and decode links, also with Arabic letters in them. Both work offline and save nothing.
- Fields for codes no longer turn straight quotes and dashes into curly ones on iOS.

### Base64

- Added **Base64** to the **Utilities** category: encode text or decode it as you type, with the alphabet for links, and the reason when a code can't be read. Works offline and saves nothing.

### Word counter

- Added **Word counter** to the **Text** category: words, characters and lines as you type or paste, with characters without spaces and lines with text. Works offline and saves nothing.

### My files

- Added the **My files** tab: every saved copy and finished download in one list, by kind and by date or size. Open, share, save to the device or delete a file, or share and delete several at once.
- Saved copies can now be deleted in the app. It asks first and never touches originals.
- Result pages now say "Saved in My files".
- Fixed: bottom sheets opened below the tab bar's messages, which could cover their last action.
- No new package and no new permission.

### Speech to text

- Added **Speech to text** to the **Text** category: record yourself or choose an audio file of up to an hour, and get the words in Arabic or English in a field to correct. Then copy, share or save them as a text file. Works offline.
- Added two Moonshine models, one per language (74 MB). No new package. New permission: the microphone, asked for with the first recording.
- Fixed: a file that a tool refused for being too long got a general error instead of the reason.

### Text to speech

- Added **Text to speech** to the **Text** category: listen to up to 20,000 characters with the voices installed on the device, then save the speech as MP3, M4A or WAV and share it. Works offline.
- The voice follows the text's language. Language, voice, speed and pitch can be changed.
- No new package and no new permission. Android declares that it looks for speech engines.

### Audio on Android

- Fixed: merged and converted sound from MP3 and AAC files ended with a short added silence, so merged files were too long.

### Image to text

- Added the **Text** category with **Image to text**: read printed Arabic, English and other Latin-script text from a photo on the device, correct it, then copy it, share it or save it as a text file.
- Photos come from the library, Files or the camera. Sideways, upside-down and tilted photos are read.
- Added three PP-OCRv5 models (20.9 MB) and the iOS camera usage text. No new package and no new Android permission.

### Downloads

- Added the **Downloads** category with **File downloader**: paste a direct HTTPS link, see the file's name and size, then download it with pause, resume and cancel.
- Added **Video downloader**: paste a link to a video file or to a page that openly offers one, confirm you may save it, and pick the videos to download. Streaming-only, protected and social-network videos are refused with the reason.
- Downloads go on in the background with a notification (with the percentage and time left on Android), survive closing the app, keep their notification after a restart, and are checked before they are saved. Finished files can be shared or saved to the device.
- Added background_downloader 9.8.1, html and mime, and the Android notification and user-initiated job permissions.

### Merge audio

- Added **Merge audio**: choose 2 to 20 sound files from Files, put them in order and save them as one MP3, M4A (AAC) or WAV. Formats, sample rates and mono or stereo can be mixed. Silence between files and even volume are optional.
- Fixed on iOS: sound decoded from an MP3 to WAV sometimes ended with about 12 to 24 ms of added silence.

### Convert audio

- Added **Convert audio**: choose up to 20 sound files from Files and save each as MP3, M4A (AAC) or WAV. Three quality levels show the expected size first. AAC can be copied into M4A without re-encoding. Each file gets its own result, and all copies can be shared together.
- MP3 is encoded on the device with LAME 3.100, compiled from its official source as a separate library.
- Added **Open-source licenses** to Settings.

### Trim audio

- Added the **Audio** category with **Trim audio**: choose a sound file from Files, pick the part to keep on its waveform with handles, 0.1-second buttons and zoom, listen to it, then save it as M4A or WAV. An MP3 can stay an MP3, cut without re-encoding.
- The native sound export can save a part of a file. `LocalVideos` and `LocalAudio` share `native_media.dart`.

### Unlock PDF

- Added **Unlock PDF**: choose a protected PDF from Files, type its user or owner password, and save a copy without a password or restrictions. PDFs that only restrict printing, copying or editing are unlocked without a password. RC4, AES-128 and AES-256 files are supported. Certificate-protected and unprotected PDFs are refused, and signed PDFs show a warning.
- The PDF reader opens every standard security handler from revision 2 to 6, with crypt filters, and can inspect a locked file. Added encrypted test fixtures made by pypdf and macOS.

### Protect PDF

- Added **Protect PDF**: choose a PDF from Files, type a password of at least 6 characters twice, and save a copy encrypted with AES-256 that opens only with that password. Arabic and other letters are allowed. Pages, links, bookmarks and forms are kept, and the copy is checked with the password before saving. Already protected PDFs are refused and signed PDFs show a warning.
- The PDF reader can open AES-256 files with their password, and the shared writer can encrypt. `AppTextField` can hide its text. Added pointycastle 4.0.0 for AES and SHA-2.

### Extract pages

- Added **Extract pages**: choose a PDF from Files, tap the pages to keep or type them as ranges such as `1-3, 7`, and save them in their original order as a new PDF. The grid and the field stay in step, Arabic digits are accepted, and wrong or missing pages are explained under the field. Pages are copied unchanged through the Reorder PDF writer, with the same 100 MB and 500-page limits, and bookmarks to pages left out are removed.
- Reorder PDF and Extract pages share one thumbnail queue, and `AppTextField` can be disabled.

### Reorder PDF

- Added **Reorder PDF**: choose a PDF from Files, drag its pages into a new order in a thumbnail grid, turn pages a quarter at a time or delete them, then save a new copy. Pages are copied unchanged, and bookmarks, links and forms are kept. Bookmarks to deleted pages are removed. Encrypted PDFs and PDFs over 100 MB or 500 pages are refused, and signed PDFs show a warning.
- Compress PDF now writes through the shared `pdf_rewriter.dart`, and page thumbnails that are being drawn are no longer queued twice.

### Compress PDF

- Added **Compress PDF**: choose a PDF from Files and Toolix measures its pictures, fonts and structure, recommends a level and saves a smaller copy. **Lossless** packs the file tighter and removes unused data, page thumbnails and private editor data. **Balanced** and **Strong** also save photos as JPEG at 150 or 96 DPI where they appear. Text and drawings stay sharp and selectable. A copy that would not be smaller is not saved. Encrypted PDFs are refused, and signed PDFs show a warning.

### Merge PDF

- Added **Merge PDF**: choose up to 20 PDFs from Files, drag them into order and merge every page into one PDF with a bookmark per file. Pages are copied unchanged. Password-protected and damaged PDFs are refused with a message. The merged PDF is saved in the app and can be shared.

### PDF to images

- Added **PDF to images**: choose a PDF from Files, pick pages from a thumbnail grid (up to 50 at a time) and save each as a JPEG or PNG at 72, 150 or 300 DPI. Images are kept in the app and can be shared together. Password-protected PDFs are refused with a message.

### Images to PDF

- Added the **PDF** category with **Images to PDF**: turn up to 20 photos of any supported format into one PDF, one page each, in the order you choose. Pages can be A4 or Letter, with or without a white margin, or the size of each photo. Photo quality is High, Balanced or Smaller file. The PDF is saved in the app and can be shared.

### Connection monitor

- Added **Connection monitor**: checks the internet every 2 seconds while its screen is open, with live latency, a 5-minute chart, uptime, missed checks, jitter, outages with their cause and length, and Wi-Fi or mobile switches. It pauses in the background. The last 10 session summaries stay on the device.

### DNS lookup

- Added **DNS lookup**: A, AAAA, CNAME, MX, TXT, NS, SOA, CAA, SRV and reverse PTR records from Cloudflare, Google or AdGuard over encrypted DNS-over-HTTPS, with TTLs, DNSSEC status, copying, links and international names. The last 10 names and the chosen resolver stay on the device.
- Text fields no longer merge nearby labels into their accessible name.

### Network info

- Added **Network info**: the connection type, internet access, VPN, metering and data saving; local IP addresses, router and DNS; Wi-Fi signal, band, channel, link speed and standard; and mobile carrier, network type, signal, data switch and roaming. The page follows connection changes.
- The public IP is looked up from Cloudflare only after a tap. The Wi-Fi name is shown only after a tap and the system's location prompt. Nothing is saved.
- Android declares network, Wi-Fi and basic phone state (granted at install) and location (asked for only for the Wi-Fi name). iOS adds a location usage text and the Access Wi-Fi Information entitlement.

### Internet speed test

- Added the **Network** category with **Speed test**: ping, jitter, download and upload against Cloudflare, with a live dial, a speed line for each direction, stopping, the data used, what the connection suits and the last 10 results on the device.
- Android release builds now declare the INTERNET permission. Only the speed test connects, and only after **Start**.

### Video info

- Added **Video info**: see a video's format, size, duration, resolution, frame rate, codec, HDR, average bitrate and sound details. The details are read on the device, can be selected and copied, and nothing is saved.

### Merge videos

- Added **Merge videos**: join 2 to 10 videos from the library or Files into one MP4 in an order set by dragging. The first video sets the frame, others are fitted on black, and videos without sound play silently. The copy's dimensions, length and sound are checked before it is recorded and shared.

### Video to audio

- On Android, M4A files are written with MediaMuxer. Media3's in-app muxer had added about 400 KB of reserved space to every sound file.

- Added **Video to audio**: save the first sound track of a video from the library or Files as M4A or 16-bit WAV. AAC sound is copied into M4A without re-encoding. The copy is checked for sound, no picture and length before it is recorded and shared.

### Video to GIF

- Added **Video to GIF**: choose a start and a length of up to 10 seconds, 5 to 20 fps and a longest side of 240 to 640 pixels. Frames are read on the device and encoded locally. The looping GIF is checked, recorded in history, previewed and shared as `image/gif`.

### Video conversion

- Added local conversion from the library or Files. Export choices are MP4 and supported WebM on Android, and MP4, MOV and M4V on iOS. The original container is excluded. Copies are checked for container, dimensions and audio before saving and sharing.

### Video resizing

- A missing native video reader now asks for an app update instead of reporting a bad video.

- Added local MP4 resizing with 360p, 480p, 720p and 1080p presets, a proportional size preview, orientation-aware dimension checks, cancellation, sharing and history. No new dependencies or permissions.

### Video compression

- Added the Video category with local single-video compression, three quality options, progress, cancellation, size comparison and MP4 sharing in English and Arabic. Only smaller copies are saved.

### Metadata removal and batches

- Added **Remove metadata** for up to 20 images in JPEG, PNG, HEIC, GIF, WebP, AVIF, SVG, BMP and TIFF. It lists location, device, dates, author, software and other details per image, then saves copies without them, keeping the picture byte for byte and only its orientation and color profile.
- Compression, resizing and conversion can process up to 20 photos with one setting, with progress, cancellation, per-photo results and sharing all copies at once. Resizing a batch uses a percentage or a longest side.
- The iOS photo picker can return several photos in the order chosen. No new dependency or permission.

### Background removal

- Added on-device subject isolation and transparent PNG export with before/after comparison, sharing and history. Bundled U²-Net small and linked ONNX Runtime for Android and iOS. No new permissions.

### Rotate and flip

- Added horizontal and vertical flips to the existing rotation editor. Both can be combined with fine rotation, undone independently or reset together.

### Image watermarking

- Added text or photo logos with a live preview, black or white text, size, opacity, nine placement options and a separate list of recent copies. Both mobile platforms composite locally after EXIF correction.

### Image rotation

- Added a fine adjustment ruler with 0.1° steps, a live grid, reset, 90° turns and automatic zoom to fill the frame.
- Added **Rotate image** with live clockwise previews, output dimensions, local saving, history and sharing in English and Arabic. Android and iOS apply the angle to pixels after correcting camera orientation.

### Image cropping and new home

- Added **Crop image**: free and fixed shapes, a frame moved and resized by dragging, the exact size before saving, comparison and sharing.
- Native codecs on both platforms now cut a region of the displayed photo, after EXIF rotation.
- Replaced the preferences home with Home, Tools and Settings tabs. Home has categories, quick tools, tool search and a light/dark button.
- Changed the theme to a neutral palette with primary #404040, black dark mode and outlined cards.

### Image format conversion

- Added conversion between JPEG, PNG, HEIC, GIF, WebP, AVIF, SVG, BMP and TIFF with a choice of output format. Preview the destination dimensions, compare file sizes and share the saved copy.
- Animations survive conversion between GIF, WebP and AVIF. The screen says beforehand when frames, pages or transparency will be lost.
- Added opening an image from the system file picker.
- Added localized English and Arabic controls and a separate list of recent conversions.
- Updated the Android and iOS preview channel to report the actual input format, including photos without a filename.

### Image resizing

- Added image resizing with 25, 50 and 75% presets and linked width and height fields.
- Kept PNG output and transparency when resizing PNG photos. Original dimensions now appear in both image tools.
- Moved picking, processing, saving, sharing and the tool page to a shared image feature. Compression behaves as before.
- Added a number field that accepts Arabic, Persian and Latin digits.

### Phase 1

- Fixed early removal of temporary photo inputs when leaving a tool during encoding or saving. The worker now releases the input after it finishes.
- Added image compression: choose a photo, set JPEG quality, follow or cancel progress, compare, share and revisit recent copies.
- Added native JPEG encoders for Android and iOS that limit dimensions, apply rotation, flatten transparency to white and drop source metadata.
- Added an iOS photo picker that avoids the plugin's re-encoding, so HEIC sizes and quality describe the real photo.
- Added cleanup for interrupted jobs and temporary picker copies, and history filtering by operation.
- Applied the bundled Tajawal font across the app, with centered line metrics and no letter spacing.
- Added readable file sizes and centered empty and error messages. Added localized iOS photo permission text.

### Phase 0

- Replaced the Flutter counter scaffold with a Material 3 preferences screen and GoRouter navigation.
- Added injectable registrations, scoped Cubits, Equatable states and serialized local preference writes with recovery.
- Added English and Arabic translations, RTL layout, system appearance, light and dark themes, and shared design components.
- Added a searchable debug gallery with working overlays, live preferences, native file selection and visual progress and comparison samples.
- Added safe local workspace and output primitives, SQLite history and privacy-conscious failure handling.
- Added host and widget tests, mobile build checks and project documentation.
