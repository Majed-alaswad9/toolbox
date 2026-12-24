# Toolix

An offline-first Flutter app for Android and iOS. It currently offers reading text from photos, turning speech into text and text into speech, counting words, removing duplicate lines, sorting lines, details of the device, its battery, storage, screen and sensors, a compass, formatting and checking JSON, encoding and decoding links and Base64, file and video downloads, images to PDF, PDF pages to images, PDF merging, a connection monitor, DNS lookup, network info, an internet speed test, video compression, resizing, conversion, GIF creation, audio extraction, merging and video details, audio trimming and conversion, image metadata removal, background removal, image watermarking, cropping, rotation and flipping, compression, resizing and format conversion, batches of up to 20 photos for compression, resizing and conversion, saved workflows that run several image steps with one tap, preferences, a development gallery and local services. Other utility tools are planned.

## Run locally

Validated with Flutter 3.47.9 and Dart 3.13.7. The existing Android project targets API 24+ with Java 17. The iOS deployment target is 15.0. Use a configured Android SDK or Xcode with a simulator.

```sh
flutter pub get
flutter gen-l10n
dart run build_runner build
flutter run
```

The generated localization and injection sources belong with the app. Regenerate after changing ARB files or registration annotations. Use the versions in `pubspec.lock`. An already populated package cache also supports `flutter pub get --offline`.

## Find a tool

Home lists the tool categories, a few quick tools and a search field that matches tool names in the current language. **Tools** lists every tool by category, **My files** holds the copies you saved, and **Settings** holds appearance and language. Categories and tools appear only once they work.

## Find and delete saved files

**My files** lists every copy a tool saved and every finished download, with its size, tool and time. Show one kind of file, or sort by date or size. Tap a file to open it, share it, save it to the device or delete it. Hold a file, or tap **Select files**, to share or delete several at once.

Deleting asks first and can't be undone. It removes only the copy inside Toolix. Originals, and copies you shared or saved elsewhere, stay. iOS opens files in its own preview. Android hands them to an app you choose, which may only read that one file.

## Test your internet speed

Open **Network → Speed test** and tap **Start**. Toolix measures ping and jitter, then download, then upload, with a live dial and a line of the speed for each direction. A test takes about 25 seconds and can be stopped at any time. The result shows the data it used and which everyday uses the connection suits: browsing, HD and 4K video, video calls and online gaming. The last 10 results stay on the device.

Only the network and download tools use the internet, and only after you start them. The speed test talks to Cloudflare's speed test service over HTTPS, sends only random test data and uploads nothing from the device. Cloudflare sees the device's IP address, as for any website. One test uses at most 370 MB, so a fast connection ends on that budget rather than the 10-second limit for each direction.

## See your network details

Open **Network → Network info** to see how the device is connected: Wi-Fi, mobile data, Ethernet or none, whether the internet works, and whether a VPN, a metered connection or data saving is on. It lists the local IP addresses, the router and DNS, and for Wi-Fi the signal, band and channel, link speed and standard. For mobile data it shows the carrier, the network type (such as 4G · LTE or 5G), the signal, the data switch and roaming. The page updates when the connection changes, and pulling down refreshes it.

Three things need a tap. **Show public IP** asks Cloudflare which address it sees. **Show name** reads the Wi-Fi name, which Android and iOS only share with apps allowed to use location, so the system asks for location then. Toolix doesn't read or keep the location. Nothing on the page is saved. iOS shares less than Android: no Wi-Fi signal, band or link speed, and no carrier name. The Wi-Fi password can't be shown: neither system lets apps read saved passwords. Android 10 and later show it under **Settings → Wi-Fi → Share**, and iOS 16 and later under **Settings → Wi-Fi → ⓘ → Password**.

## Look up DNS records

Open **Network → DNS lookup**, enter a domain or paste a link, choose a record type (A, AAAA, CNAME, MX, TXT, NS, SOA, CAA, SRV or PTR) and a resolver (Cloudflare, Google or AdGuard), and tap **Look up**. Each record shows its value, TTL and a copy button. MX and SRV records are listed by priority, a CNAME chain is shown in full, and DNSSEC-validated answers are marked. An IP address is looked up in reverse. Names in other scripts, such as Arabic domains, are converted to punycode. Changing the type or resolver repeats the lookup.

Queries go over encrypted DNS-over-HTTPS to the chosen resolver, which sees the name and the device's IP address. The last 10 names and the chosen resolver stay on the device and can be cleared. Results are not saved.

## Read the text in a photo

Open **Text → Image to text**, then choose a photo from the library or Files, or take one with the camera. Toolix reads printed Arabic, English and other Latin-script text on the device and puts it in a field you can correct. Then use **Copy text**, **Share text** or **Save as a text file**. The photo is not changed or uploaded.

Photos turned on their side or upside down are read too. For the best result, fill the frame with the text, hold the phone level and avoid shadows. Always check names and numbers against the photo.

- Arabic vowel marks are often left out. Small print and similar-looking digits can be misread.
- Pages with several columns are read across, line by line.
- Handwriting is not supported.

## Turn text into speech

Open **Text → Text to speech**, type or paste up to 20,000 characters and tap **Listen**. The voice follows the text: any Arabic letter picks an Arabic voice, which reads Latin words too. You can choose another language and voice, a speed from 0.75× to 2× and a lower or higher pitch. Pause, move to any point, then save the speech as MP3, M4A or WAV and share it.

The voices are the ones installed on the device. They work offline, and the text isn't uploaded. If a language has no voice, Android can open its speech settings from the page. On iOS, add one under **Settings → Accessibility**. Check the terms of your device's voices before using saved speech commercially.

## Turn speech into text

Open **Text → Speech to text** and choose the spoken language, Arabic or English. Tap **Record** and speak, or **Choose an audio file** of up to an hour. Toolix writes down the words on the device while you watch, and puts them in a field you can correct. Then use **Copy text**, **Share text** or **Save as a text file**. If you chose the wrong language, the other one is one tap away.

The sound isn't uploaded. Toolix asks for the microphone only when you tap **Record**, records only while the page shows it, and deletes the recording when you leave the page or start another one. Leaving the app ends the recording and keeps what was said.

- Always check the text. On test recordings of people reading single sentences aloud, about one word in eight was wrong in Arabic and one in six in English. That was 3.5% and 8.4% of the letters. Quiet speakers next to loud ones do worse.
- Names, numbers, dialects, noise, music and several people at once make it worse. Speak close to the microphone.
- Speech that mixes both languages is written in the chosen one.

## Count words

Open **Text → Word counter** and type or paste. Words, characters and lines are counted as you type, along with characters without spaces and lines with text. Works offline, and the text is neither saved nor sent.

A word needs a letter or a digit, so a dash or an emoji alone is none. A letter with its vowel marks is one character, and so is an emoji. Line breaks are not characters. Lines end where you press Enter, not where the screen wraps them. Other apps may count differently.

## Remove duplicate lines

Open **Text → Duplicate lines** and type or paste a list. The first of the same lines stays as written, the later ones go, and the order doesn't change. The result shows how many lines were removed and how many are left, ready to copy.

Three switches decide what counts as the same. **Treat A and a as the same** is off. **Ignore spaces at the start and end** is on. **Remove blank lines** is off, so blank lines stay and never count as duplicates. Marks that can't be seen, such as direction marks, never make a difference. Vowel marks and spaces inside a line do. Works offline, and the text is neither saved nor sent.

## Sort lines

Open **Text → Text sorter** and type or paste a list. Choose an order, and turn it around with the switch below:

- **By letters** puts signs first, then numbers, Latin and Arabic letters. Case and accents only decide between lines that are otherwise the same, and 2 comes before 10. A hamza sorts with alef on any seat, ة with ت and ى with ي.
- **By numbers** uses the first number in each line, in Western, Arabic or Persian digits, with a minus, decimals and thousands. Lines without a number come last. A comma before three digits groups thousands, so 1,500 is one thousand five hundred.
- **By length** counts characters as Word counter does, without spaces at the ends of a line.

Lines stay as written. Blank lines are left out. Works offline, and the text is neither saved nor sent.

## Encode or decode Base64

Open **Utilities → Base64**, choose **Encode** or **Decode**, then type or paste. The result appears at once, ready to copy or to turn back the other way. **For links and file names** uses the alphabet that links don't escape. Decoding takes both alphabets, line breaks, missing padding and `data:` links, and says why a code can't be read.

It works on text in UTF-8, not on files. Base64 is not encryption: anyone can decode it. Works offline, and nothing is saved.

## Encode or decode links

Open **Utilities → URL encoder**, choose **Encode** or **Decode**, then type or paste. Encoding takes the text as one value, so `/`, `?` and `&` are escaped too. Turn on **Whole link** to keep the signs that build a link, and what is escaped already. Decoding takes links with letters that aren't escaped, such as Arabic ones. **Read + as a space** is for text from web forms. A broken code is refused with the reason.

It never opens a link. Works offline, and nothing is saved.

## Format, minify or check JSON

Open **Utilities → JSON viewer & formatter** and type or paste, or choose **Open JSON file**. On Android, a JSON document shared as a file or opened from a compatible file manager can launch this tool. On iOS, Toolix declares the JSON document type as an alternative viewer in Files and compatible apps. The document is read-only and its contents stay in memory; the original is unchanged. Open the full original or formatted view and copy the text only when needed. Files must be UTF-8 and at most 1 MiB; oversized formatted results can be read in original or minified form. Valid JSON appears indented by 2 or 4 spaces, or in one line with **Minify**, with its size before and after. Otherwise Toolix names the problem with its line and column, and **Show the error** selects the place for typed or pasted input.

Only spaces and line breaks change. Names, their order, repeated names, numbers and escapes stay as written. The check follows RFC 8259, so comments, trailing commas and single quotes are errors. Up to 200 levels. It works on text, not on files. Works offline, and nothing is saved.

## See device details

The **Device** category has six pages. They need no permission, work offline and save nothing.

- **Device info** shows the model, manufacturer and system. Android adds the API level, security update and build number. **Copy details** copies them, for example for a support request. It holds no serial number or other identifier.
- **Battery** shows the level and charging state and follows them while the page is open, with power saving. Android adds the power source, condition, temperature and time until full where the phone reports them. iOS gives apps only an approximate level.
- **Storage** shows the total, used and available space of the device itself, without memory cards. The system counts as used.
- **Screen** shows the resolution, pixel ratio, size for apps and highest refresh rate. If the system draws at another size than the panel's, that size has its own line.
- **Sensors** shows the accelerometer in m/s² and the gyroscope in degrees per second, live for each axis. Android adds each sensor's name, maker and range. The accelerometer also feels gravity, so it shows about 9.8 m/s² at rest.
- **Compass** shows the direction from magnetic north, which differs from the north on maps depending on the place. Hold the phone flat. It asks to calibrate when the system says it isn't accurate, and on Android it also warns when something magnetic is close.

## Download a file

Open **Downloads → Download file**, paste a direct link and tap **Check link**. Toolix shows the file's name, size and site before anything is saved. Tap **Download** to start. The card shows progress, speed and time left, with **Pause** when the server can continue a file, and **Cancel**. Up to three downloads run at once.

Downloads go on when you leave Toolix, with a notification if you allow it. On Android it shows the percentage, the time left and a progress bar. The first download asks for that permission, and refusing it only hides the notifications. Finished files are kept in Toolix. **Save to device** opens the system's save dialog, and **Share file** opens the share sheet.

Only HTTPS links work. A plain `http` link is tried over HTTPS. A link that opens a web page, needs a sign-in, or has expired is refused with the reason.

## Download a video

Open **Downloads → Download video** and paste a link to a video file, or to a page that openly offers one. Tap **Find videos**, confirm that you own the videos or have permission to save them, and pick the ones to download. The rest works like file downloads.

Toolix reads the video files a page names in its video tags, sharing tags, structured data and links, up to 12 per page, and checks each one's content. It runs no scripts from the page. Protected videos and live or segmented streams (HLS, DASH) can't be saved. YouTube, TikTok, Instagram, Facebook, X and similar sites are refused, because their terms don't allow it.

## Turn photos into a PDF

Open **PDF → Images to PDF** and choose up to 20 photos from the library or Files. Every format Toolix reads works: JPEG, PNG, HEIC, GIF, WebP, AVIF, SVG, BMP and TIFF. Each photo becomes one page. Hold a photo or drag its handle to change the order, and remove any you don't want. Then pick a page size and photo quality and use **Create PDF**. The originals stay unchanged.

| Page size | What you get |
| --- | --- |
| A4 (default) or Letter | The page turns to portrait or landscape to match each photo, which is centered and scaled to fill it. **White margin** adds 10 mm on every side. |
| Fit to photo | Each page is exactly the photo's size, without a margin. |

| Photo quality | Long edge at most | JPEG quality |
| --- | --- | --- |
| High | 4,096 px | 90 |
| Balanced (default) | 2,480 px | 80 |
| Smaller file | 1,600 px | 70 |

Photos are never enlarged. Each one is saved upright as a JPEG inside the PDF, with transparency on white. Animated files use their first frame. If a photo can't be added, the page number is named and nothing is saved. The PDF is kept in the app and can be shared. The last five are listed on the page. Everything happens on the device.

## Save PDF pages as images

Open **PDF → PDF to images** and choose a PDF from Files. Every page appears as a thumbnail and all of them start selected. Tap a page to leave it out, or use **Select none** and **Select all**. Up to 50 pages are saved per run, so a longer PDF starts with its first 50. Choose the format and resolution, then **Save images**.

| Option | Choice |
| --- | --- |
| Format | JPEG (smaller files, the default) or PNG (sharpest text) |
| Resolution | Screen 72 DPI, Standard 150 DPI (the default) or High 300 DPI |

The hint under the options gives the first selected page's size in pixels. A Letter page at 150 DPI is 1275 × 1650. The long edge is capped at 4,096 px. Pages are drawn upright at their crop box on white paper. Each image is kept in the app as soon as it is saved, so if a page fails or you cancel, the earlier images stay. Share them all at once or one by one from the recent list. Password-protected PDFs are refused with a message. The PDF itself is never changed, and the picker's copy is deleted when you leave the tool.

## Merge PDFs

Open **PDF → Merge PDF** and choose up to 20 PDFs from Files, each up to 100 MB. Drag a file's handle, or hold the file, to change the order, and remove any you don't want. **Merge PDFs** needs at least two files and copies every page of each one, in order, into a new PDF.

Pages are copied as they are, so text stays sharp and selectable and nothing is re-compressed. The new PDF has one bookmark per file, named after the file. The files' own bookmarks, form-field data and links to named places are not carried over, though the pages look the same. Password-protected or damaged PDFs are refused when you add them, with a message. The merged PDF is kept in the app and can be shared, and the last five are listed. The originals are never changed, and the picker's copies are deleted when you leave the tool.

## Compress a PDF

Open **PDF → Compress PDF** and choose a PDF from Files, up to 100 MB. Toolix measures what the file is made of: how much of it is pictures, fonts, and text and structure, how many pictures it has, and how many are drawn sharper than 150 DPI on their pages. It then recommends a level, which you can change:

| Level | What happens |
| --- | --- |
| Lossless | Every picture keeps every pixel. Streams are deflated again when that is smaller, identical streams are stored once, small objects are packed into compressed object streams, and unused objects, older revisions, page thumbnails and private editor data are removed |
| Balanced | As Lossless, and photos are kept up to 150 DPI where they appear and saved as JPEG at quality 75. Recommended when pictures are a fifth of the file or more |
| Strong | As Balanced, at 96 DPI and quality 60 |

Text, fonts and vector drawings are never re-drawn, so they stay sharp and selectable. Flat pictures such as charts, screenshots and masks stay lossless, a picture is only replaced when its new version saves a tenth or more, and a picture is only made smaller when every place it is drawn was found. The title, author, bookmarks, links, forms and structure are kept. If the copy would not be smaller than the original, nothing is saved and the page says so, suggesting a stronger level. Signed PDFs are compressed with a warning, because the copy no longer carries a valid signature. Encrypted and damaged PDFs are refused with a message. The copy is kept in the app and can be shared, and the last five are listed. The original is never changed, and the picker's copy is deleted when you leave the tool.

## Reorder PDF pages

Open **PDF → Reorder PDF** and choose a PDF from Files, up to 100 MB and 500 pages. Every page appears as a thumbnail in a grid. Hold a page and drag it onto another page to move it there; the grid scrolls when you hold it near the top or bottom. Tap a page to turn it left or right, move it to the start or end or one place back or forward, or delete it. **Reverse** flips the whole order and **Reset** brings back the original pages. A moved page shows where it came from, for example "4 · was 1". Screen readers offer the same moves, turns and deletion as actions on each page.

**Save new PDF** writes a new copy with the new order. Page content, pictures and fonts are copied byte for byte, so nothing is re-drawn. Turned pages add a quarter turn to their own rotation, and pages keep the size, crop and resources they inherited. Bookmarks, links, forms, the title and author are kept. Bookmarks that only led to deleted pages are removed and the rest follow their pages. A bookmark whose page was deleted but that still has bookmarks under it leads to the first of them. Page labels (such as i, ii, 1, 2) are dropped because they would no longer match. Older revisions hidden in the file are left out. Signed PDFs show a warning, because the copy no longer carries a valid signature. Encrypted and damaged PDFs are refused with a message. The copy is kept in the app and can be shared, and the last five are listed. The original is never changed, and the picker's copy is deleted when you leave the tool.

## Extract pages from a PDF

Open **PDF → Extract pages** and choose a PDF from Files, up to 100 MB and 500 pages. Every page appears as a thumbnail, none of them chosen. Tap pages to choose them, or type page numbers and ranges such as `1-3, 7, 10-` in the field above the grid, with Latin or Arabic digits. The field and the grid follow each other: tapping a page rewrites the field, and typing selects the pages it names. A range may run backwards or leave out an end (`10-` means page 10 to the last). Text that isn't pages, or names a page the PDF doesn't have, shows why under the field and keeps the last pages chosen. **Select all** and **Select none** work on the whole PDF.

**Extract pages** saves the chosen pages, in their original order, as a new PDF. It is disabled until at least one page is chosen, and when every page is chosen, because that would only copy the file. Pages are copied as Reorder PDF copies them: byte for byte, with their size, crop, rotation and resources. Bookmarks and links that led only to pages left out are removed. Signed PDFs show a warning, and encrypted and damaged PDFs are refused with a message. The copy is kept in the app and can be shared, and the last five extracted PDFs are listed apart from reordered ones. The original is never changed, and the picker's copy is deleted when you leave the tool.

## Protect a PDF with a password

Open **PDF → Protect PDF** and choose a PDF from Files, up to 100 MB. Type a password of at least 6 characters twice. Letters in any language, digits, symbols and spaces all count, and the eye button shows or hides it. **Protect PDF** saves a copy encrypted with AES-256 (the PDF 2.0 standard) that opens only with that password, in Acrobat, Preview, iOS, Android viewers and browsers. Once open, it can be printed and copied as before. The same password also lets readers remove the protection. Pages, text, links, bookmarks, forms, the title and author are kept, and page content is copied unchanged before it is encrypted. The copy is checked with the password before it is saved.

Toolix doesn't keep the password and can't recover it, so keep it safe. The password fields are emptied once the copy is saved. A PDF that is already protected is refused, and signed PDFs show a warning. The copy is kept in the app and can be shared, and the last five protected PDFs are listed. The original is never changed, and the picker's copy is deleted when you leave the tool.

## Remove a PDF's password

Open **PDF → Unlock PDF** and choose a protected PDF from Files, up to 100 MB. The card says whether it needs a password and how it is encrypted. Type the password that opens it. The owner password works too, and the eye button shows or hides it. **Remove password** saves a copy that opens anywhere without a password and with no printing, copying or editing restrictions. A wrong password is shown under the field, and you can try again.

Some PDFs open without a password but restrict printing, copying or editing. For those no password is asked, and **Remove restrictions** saves a copy without them. Toolix opens RC4 (40 to 128-bit), AES-128 and AES-256 files from Acrobat, Word, Preview and other apps. Files protected with certificates are refused, and so are PDFs that aren't protected. Pages, text, links, bookmarks, forms, the title and author are kept, and the copy is read back and compared page by page before saving. Signed PDFs show a warning. The password is never saved and is emptied once the copy is saved. The copy is kept in the app and can be shared, and the last five unlocked PDFs are listed. The original is never changed, and the picker's copy is deleted when you leave the tool.

## Monitor the connection

Open **Network → Connection monitor** and tap **Start monitoring**. Toolix checks the internet about every 2 seconds and shows whether it works, the latest latency, a chart of the last 5 minutes with missed checks marked, uptime, missed checks, average latency, jitter, the number of outages and the longest one. The timeline lists switches between Wi-Fi and mobile data, each outage with its cause (no connection, no answer, or a blocked or login page) and how long it lasted. Two missed checks in a row, or the system reporting no connection, count as an outage. One missed check only counts as a miss.

Monitoring runs only while the screen is open and pauses when Toolix goes to the background, so background time does not count. Each check fetches Cloudflare's small trace page, about 2.1 MB an hour. **Stop** saves a summary: start, length, uptime, outages, longest outage, average latency and missed checks. The last 10 summaries stay on the device and **Delete all** removes them. Individual checks are not saved.

## See a video's details

Open **Video → Video info** and choose a video from the library or Files. Toolix shows the file's format and size, then the duration, display resolution (with a name such as 1080p or 4K), average frame rate, picture codec, HDR, and average bitrate. It also shows the sound codec, sample rate and channels, or says the video has no sound. Values can be selected and copied. The details are read on the device. The private copy the picker makes is deleted right after reading, and nothing is saved to history.

## Convert audio files

Open **Audio → Convert audio** and choose up to 20 sound files from Files. Pick **MP3**, **M4A** or **WAV** for all of them. Each card shows the expected size. **Convert and save** works through the files one after another, and each gets its own copy or a reason. Originals stay unchanged.

| Quality | MP3 | AAC in M4A |
| --- | --- | --- |
| Small file | 128 kbps | 96 kbps |
| Balanced | 192 kbps | 160 kbps |
| High | 320 kbps | 256 kbps |

These are for stereo. Mono gets half, and sound with a low sample rate gets less. AAC sound can be copied into M4A without re-encoding. MP3 holds mono or stereo only, and surround sound may become stereo in M4A. Titles, artists and covers aren't copied. The readable input formats depend on the device.

The first build downloads the LAME source and compiles it. It needs Xcode, or Android NDK 28.2.13676358.

## Merge audio files

Open **Audio → Merge audio** and choose 2 to 20 sound files from Files. They can have different formats, sample rates and channels. Hold a file or drag its handle to change the order. Pick **MP3**, **M4A** or **WAV** and a quality from the table above, then use **Merge and save**. The page shows the total length and the expected size.

- **Silence between files** adds nothing, 0.5, 1 or 2 seconds.
- **Even out the volume** brings the files to about the same loudness without distortion.

The sound is encoded again. The result uses the highest sample rate among the files, up to 48 kHz, and is stereo when any file is. Files with more than two channels can't be merged. Titles, artists and covers aren't copied. Originals stay unchanged.

## Trim an audio file

Open **Audio → Trim audio** and choose a sound file from Files. Toolix reads it once and draws its waveform. Drag the two handles around the part to keep, or move the start and end by 0.1 seconds with the buttons. Zoom in on long files, use **Play this part** to listen, then **Save this part**. The shortest part is 0.5 seconds. The original stays unchanged.

| Format | What you get |
| --- | --- |
| MP3 | Offered only when the chosen file is an MP3. Its frames are copied without re-encoding, so the cut can be up to about 0.1 seconds off. |
| M4A | AAC sound. AAC files are copied without re-encoding. Other sound is encoded as AAC. |
| WAV | Uncompressed 16-bit sound. Not offered when the part would pass the format's 4 GB limit. |

Only the first sound track is saved, without title, artist or cover. Which other formats open, such as FLAC or Ogg, depends on the system decoders. Protected files are refused.

## Merge videos

Open **Video → Merge videos** and add two to ten videos from the library or Files. They play from top to bottom: hold a video or drag its handle to change the order, and remove any you don't want. Use **Merge videos** to save one MP4. The originals stay unchanged.

The merged video takes the first video's orientation and proportions, with the short side capped at 1080 pixels. Videos with other proportions or orientations are fitted inside it on black. The copy keeps sound when any video has it, and videos without sound play silently. Before saving, Toolix checks the dimensions, the total length and the sound.

## Save the sound of a video

Open **Video → Video to audio** and choose a video from the library or Files. Pick **M4A** or **WAV** and use **Extract audio**. Videos without sound are refused when chosen. The original stays unchanged.

| Format | What you get |
| --- | --- |
| M4A | AAC sound. When the video already has AAC sound, as most phone videos do, it is copied without re-encoding. Other sound is encoded as AAC. |
| WAV | Uncompressed 16-bit sound at the original sample rate and channels, for editing apps. The panel shows the expected size. Not offered when the file would pass the format's 4 GB limit. |

Only the first sound track is saved. Before saving, Toolix checks that the copy has sound, no picture and the same length. MP3 is not offered because neither Android nor iOS includes an MP3 encoder.

## Make a GIF from a video

Open **Video → Video to GIF** and choose a video. Pick the part to keep with **Start** and **Length** (0.5 to 10 seconds), a frame rate of 5, 10, 15 or 20 fps and the longest side: 240, 320, 480 or 640 pixels, never larger than the video. The panel shows the GIF dimensions and the expected frame count. Use **Create GIF**, keep the screen open until the copy is saved, then watch the result play and use **Share copy**.

GIFs have no sound and up to 256 colors per frame, so gradients can band and the file can be larger than the video. The GIF loops forever. The original stays unchanged and nothing is uploaded.

## Convert video

Open **Video → Convert video** and choose a clip from the library or Files. Toolix checks the video on the device and offers alternative output formats. The original stays unchanged. Use **Convert and save**, keep the tool open until the copy is saved and use **Share copy** to export it.

| Platform | Output choices |
| --- | --- |
| Android | MP4 and WebM. WebM needs a VP8 encoder and, for videos with sound, an Opus encoder. |
| iOS | MP4, MOV and M4V when allowed by the system export session. |

Input support depends on the tracks, container and system decoder. A conversion can change quality and byte size. Extra audio tracks, subtitles and metadata may be omitted. Before saving, Toolix checks the output container, displayed dimensions and presence of audio when the original has audio.

## Resize video

Open **Video → Resize video** and choose a video. Select **360p**, **480p**, **720p** or **1080p**. The resolution sets the shorter display edge. Toolix rounds the other edge to even pixels and shows the resulting dimensions. The current resolution is disabled. Enlarging cannot restore detail and may increase file size.

Keep the screen open during export. The app checks the MP4's displayed dimensions before saving. The copy can take more bytes than the original. Use **Share copy** before leaving the screen to export it.

## Compress video

Open **Video → Compress video**, choose one local video and pick Smaller file, Balanced (default) or Higher quality. Keep the screen open during export. You can cancel until the final save. Toolix saves a separate MP4 only if it is smaller, records it in local history and offers **Share copy**. Share or export the result before leaving the screen. The global files browser is still planned.

Encoding is lossy. Resolution, bitrate and supported inputs depend on the platform and device. Allow space for the picked file, temporary export and saved copy. There is no upload or background processing service.

## Remove metadata

Open **Images → Remove metadata** and choose up to 20 images from the photo library or Files. Every format Toolix reads is accepted: JPEG, PNG, HEIC, GIF, WebP, AVIF, SVG, BMP and TIFF. Each image lists what it carries: location, device and camera, dates, author and descriptions, software or other details. Tap **Remove from N images**. Images without metadata are skipped.

The picture is never decoded or re-encoded. Its dimensions, format, quality and file type stay the same. Only the orientation and color profile remain. JPEG keeps its compressed data byte for byte. PNG, WebP, GIF and TIFF keep their image chunks, frames and pages. In HEIC and AVIF the EXIF and XMP items are overwritten in place. SVG loses its `<metadata>`, comments and Inkscape or Sodipodi editor state. BMP only loses data after its declared end. Before saving, each copy is opened again and must have the same dimensions and frames, and nothing left to remove. The originals stay unchanged. Anything visible inside the picture, such as text in a screenshot, is not affected.

## Work on several photos

**Compress**, **Resize** and **Convert** each offer **Process several photos at once** before a photo is chosen. A batch holds up to 20 photos, which can be added in several steps or removed one by one. One setting applies to all: a JPEG quality, a percentage (25, 50 or 75%) or a longest side (1,080, 1,600 or 2,048 px), or a target format. The photos are processed one at a time, with progress and cancellation. A photo that fails does not stop the others, but full storage does. Cancelling keeps the copies already saved. Photos already in the target format or size are skipped. Share all copies in one sheet or each copy alone.

## Run several image steps with one tap

Open **Images → Smart workflow** and tap **New workflow**, or start from the website example. Name it and turn on the steps you need:

| Step | Setting |
| --- | --- |
| Resize | Longest side, 16 to 4,096 px. Smaller images are not enlarged |
| Remove metadata | None |
| Convert | JPEG, PNG, WebP or AVIF |
| Compress | Largest file size, 10 to 20,000 KB, where 1 KB is 1,000 bytes |
| Export as ZIP | None |

Tap a saved workflow, choose up to 20 images and tap **Run workflow**. With the ZIP step, Toolix saves one ZIP whose images are named `image-01`, `image-02` and so on. Without it, each image is saved as its own copy and images that already meet every step are skipped. The originals stay unchanged.

All steps share one encoding, so an image loses quality only once and the order of the steps is fixed. To reach a file size, Toolix lowers the quality first and then the dimensions, and shows both results. An image that still doesn't fit is reported and left out. An image that is encoded again never carries its metadata, even without that step.

**Share as JSON** in a workflow's menu sends its name and steps, never images. **Open a shared workflow** checks such a file and shows it in the editor before anything is saved:

```json
{
  "type": "toolix.workflow",
  "version": 1,
  "name": "Prepare images for website",
  "steps": [
    {"tool": "resize", "longestSide": 1080},
    {"tool": "removeMetadata"},
    {"tool": "convert", "format": "webp"},
    {"tool": "compress", "maxKilobytes": 200},
    {"tool": "zip"}
  ]
}
```

Up to 50 workflows stay on the device. HEIC is not offered as a target, because some devices can't write it.

## Remove a background

Open **Images → Remove background**, choose a JPEG, PNG or supported HEIC photo, then tap **Remove background and save**. Toolix finds the main subject on the device, saves a separate transparent PNG and shows a comparison. The checkerboard represents transparency. Share the saved file to export it.

Use a clear subject with a distinct outline. Small objects, fine hair, transparent materials and overlapping subjects can be missed. The output preserves proportions and existing transparency, up to 2,560 px on the longest edge. Cancellation waits for the current processing step. The U²-Net model ships with the app. A clean developer build needs Gradle and Swift Package Manager downloads for ONNX Runtime. See [dependencies and notices](DEPENDENCIES.md).

## Watermark an image

Open **Images → Watermark** and choose a JPEG, PNG or supported HEIC photo. Enter one line of text (up to 80 characters) in white or black, or select **Logo** and pick another photo. A transparent PNG works best for logos. Adjust size and opacity, then choose one of nine positions in the grid. The preview updates as you edit. Save the copy to compare or share it.

The longest output edge is at most 4,096 px. PNG retains transparency. JPEG and HEIC become JPEG at quality 92. A logo uses a preview up to 960 px on its longest edge, so large logos may soften. Toolix removes source metadata and keeps the original unchanged.

## Rotate or flip an image

Open **Images → Rotate & flip** and choose a JPEG, PNG or HEIC photo. **Flip horizontal** swaps left and right. **Flip vertical** swaps top and bottom. Tap either again to undo it. You can combine both with rotation. The selected axis follows the photo when you turn it 90°. Reset clears both flips and the angle.

Drag the ruler under the fixed marker to straighten the photo by up to 45° either way. Tap the left or right side to subtract or add 0.1°. The grid appears during a drag. The 90° button turns clockwise without losing the fine angle. For fine rotation, the preview and saved copy zoom in and trim edges to avoid empty corners. A steep angle on a panorama can remove much of the picture. Tap **Save copy** to create a separate copy, compare it and share it. The longest side is limited to 4,096 px. PNG keeps transparency. JPEG and HEIC are saved as JPEG at quality 92. Source metadata is removed.

## Crop an image

1. Open **Crop image** and choose a JPEG, PNG or HEIC photo.
2. Pick a shape: free, the photo's own shape, 1:1, 4:3, 3:4, 16:9 or 9:16. Drag inside the frame to move it, or drag a corner to resize it. A free frame can also be resized from its edges. The size of the area appears under the shapes.
3. Tap **Crop and save**, then compare and share the copy. The copy keeps every pixel of the area. Areas over 4,096 px on the longest side are scaled down. PNG stays PNG, other photos are saved as JPEG at quality 92, and original metadata is removed.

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

1. Open Toolix. In **Settings**, change appearance and language, then restart to check persistence. The button at the top of Home switches between light and dark. System mode follows the device. Unsupported locales fall back to English.
2. In debug mode, open **Settings** and tap **Component gallery** under **Development**. The tune button opens the same preferences controls without losing the route. Changes here also persist.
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
