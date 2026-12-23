# Toolix design system

Import `lib/core/design/design.dart`. The app uses Material 3. Raw values belong in the design layer. Features use semantic theme roles, spacing tokens, generated translations and shared components.

| Token | Use |
| --- | --- |
| AppColors | Primary #404040 with a monochrome scheme. Dark mode uses #E5E5E5 for primary text and icons, because #404040 is unreadable on black, and keeps #404040 for filled surfaces such as the logo tile. White and black backgrounds, outline lines, mint and pine success tones |
| AppCategoryColors | Indigo for Images, rose for Video, cyan (#0891B2) for Network, orange (#EA580C) for PDF, green (#059669) for Audio and amber (#A16207) for Downloads, used on category icon tiles |
| AppSpeedColors | Download cyan (#0891B2) and upload violet (#7C3AED). Both keep at least 3:1 contrast as graphics on white and on black |
| AppEditorColors | Frame, guides and shade drawn over photos, the same in both modes |
| AppTheme | Cached light and dark ThemeData, component defaults and semantic ColorScheme roles |
| AppThemeExtension | Interpolated success and accent colors accessed through context.palette |
| AppTypography | `TextRole.display` is the large live reading, weight 800 with tabular figures so digits do not shift. Bundled Tajawal for Arabic and Latin in weights 400, 500, 700 and 800. Material text scales without letter spacing, stronger headings and readable body line height. Other weights are not bundled, so add the file to `pubspec.yaml` before using one |
| AppSpacing | 4, 8, 12, 16, 24 and 32 logical pixels. Standard gutter 16, maximum content width 680, picture previews at most 320 high, speed dial at most 300 wide |
| AppRadius | Controls 12 and cards 16 |
| AppDurations | Theme transition 220 ms, message duration 3 s, a dial easing to its next reading in 350 ms and one 1.8 s breath of an idle call to action |

## Components

| Group | Public components | Contract |
| --- | --- | --- |
| Structure | AppScaffold, AppPinnedAction, AppBar, AppCard, AppText, AppGlyph | Cards are flat and outlined in both modes. AppCard takes `onTap` and `onLongPress`, and is announced as a button when it has `onTap`. AppText reads titles out as headings. Pass `heading: false` for values, live text and titles inside a tappable card. Safe, width-constrained layout. Material AppBar is themed and re-exported. Use text roles and directional alignment |
| Actions | AppButton, AppIconButton, AppTextButton | Nullable callbacks disable actions. Supply localized icon tooltips |
| Forms | AppTextField, AppNumberField, AppSearchField, AppDropdown, AppSlider, AppCheckbox, AppSwitch | Controlled values. The caller owns supplied controllers. AppTextField takes `minLines` and `maxLines` for longer text. AppNumberField converts Arabic and Persian digits, and selects its number on focus so typing replaces it. Dropdown choices map stable values to translated labels. Slider values run from 0 to 1 unless a range is given, with optional divisions and a spoken value formatter |
| Overlays | AppDialog, AppBottomSheet, AppSnackbar | Use the shared show methods. Sheets and dialogs open above the tabs and their snackbars. Sheets respect keyboard insets and safe areas |
| Feedback | AppLoading, AppEmptyView, AppErrorView, AppProgressIndicator | Status semantics, centered messages, optional actions and retry. A null progress value is indeterminate |
| Files | AppFilePicker, AppFileCard, AppFilePreview | The caller provides a real selection callback and metadata. Sizes use the localized `fileSize` extension in decimal KB and MB. An optional detail, such as dimensions, follows the size. Removal clears selection only. An optional thumbnail may replace the file glyph |
| Processing | ProcessingProgress, ProcessingResultView, BeforeAfterPreview, AppPicturePreview | Supply progress and optional cancellation, result content and actions, or two equal-sized preview widgets. AppPicturePreview shows a saved file at its own proportions and plays animated GIFs. Comparison clips from the reading direction and retains the preview subtrees |

## Main action

Pages that process files keep their main button in `AppPinnedAction`, a bar below the scrolling content, so it is in reach however long the options are.

- The bar holds the button with its hint, and in its place progress with **Cancel**. The last failure stands above the button. Anything the button causes must be in sight.
- Results open at the top of the page, and the bar goes away. The page returns to its top by itself.
- Secondary actions, such as **Clear all** or **Change photo**, scroll with the content.
- The bar takes at most half of the page and scrolls inside, for large text and an open keyboard.
- Empty pages have no bar. Their button stays in the empty view.

## Navigation and home

A bottom NavigationBar switches between Home, Tools, My files and Settings. Its selected item uses the primary color without an indicator pill. Home has a header with the logo tile, tagline and a light/dark button, then the search field, a three-column grid of category tiles and a list of quick tools. `TileGrid` lays tiles in rows of equal width and height, so long or enlarged labels stay aligned. The Tools tab and category pages show each category's tools in one outlined card, as `ToolGrid`.

## Image tools

`PhotoToolView` provides selection, progress, comparison and recent copies. Tools that accept any format also get a text button for the system file picker. The conversion panel always shows the possible outputs as a wrapping group of Material choice chips. Below them it states the output dimensions, what happens to animation frames or pages, and the limits of the chosen format. Changing a chip rebuilds the options while keeping the selected photo preview mounted.

The crop tool replaces the preview with `CropEditor`: the photo with a shaded outside, a thirds grid, corner marks and, for a free frame, edge marks. Touch targets reach 24 px around the frame. The size label and Reset wrap onto two lines when text is large.

Rotation and flipping share the same fixed preview area. Two wrapping filter chips below the ruler toggle horizontal and vertical reflection independently. The axes stay physical in both locales. A horizontal ruler with fading ticks slides under a fixed gold marker. The total angle stays left-to-right above the marker. Reset is on the left and clockwise turn on the right in both locales. A thirds grid appears on the photo during drags. A tap either side of the marker changes the fine angle by 0.1°.

Watermark uses wrapping chips for text or logo and black or white lettering. The two percentage sliders and a physical 3 × 3 position grid stack on narrow layouts or with enlarged text. Positions remain physical in RTL. In the photo, the watermark fits inside a 3% inset on each edge. Only controls respond to the system text size.

`PhotoBatchView` lists the chosen photos as outlined cards: a 48 px thumbnail, name, size and dimensions, and one status line. The line is a hint before running, the label style for the photo in progress, the success color for a saved copy and the error color for a failure. A remove button closes each card before running, and a share button replaces it after. Above the list, the count reads "N of 20 photos". Below it, an outlined **Add photos** button, the tool's options card and **Clear all**. The pinned action button gives the photo count. While running, one card shows the overall progress, "Photo i of n" and Cancel. The result card names how many copies were saved and offers **Share all copies** and **Start a new batch**. Single-photo tools that support batches show **Process several photos at once** as a text button in their empty state. Metadata kinds are joined with the locale's list separator.

Smart workflow lists saved workflows as cards: the name, then one row per step with an icon, and a menu for edit, share and delete. Tapping the card opens the run page. The empty state offers the website example. The editor has one card per step with a switch. Its field and value chips appear only while the step is on, and errors stand under the field. The run page is `PhotoBatchView` with the steps on top. A ZIP result card gives the number of images and the size, with **Share ZIP** and **Start a new batch**. Write set sizes without decimals through `stepKilobytes`, and measured ones with the usual file size format.

Background removal shows the destination dimensions and the model's limitations. The result uses the shared comparison slider. A checkerboard from the active surface colors is clipped to the output rectangle and is never exported.

## Network tools

The speed test centers on a 240° dial that opens at the bottom, with marks at 0, 1, 5, 10, 25, 50, 100, 250, 500 and 1000 Mbps evenly spaced, so a 2 Mbps and a 500 Mbps line both move the arc visibly. The arc fades in from the start in the direction's color and ends in a glowing tip. It eases to each reading in 350 ms. The dial stays left to right in Arabic, like a physical gauge. Its numbers are capped at 1.3× text scale so they do not collide.

Before a test the middle holds a round **Start** button in the brand fill, inside a cyan halo that breathes three times, then rests. While testing, the middle shows the reading in `TextRole.display` with its unit and the measurement's name. After the test it shows the download.

Four tiles sit below in a two-column `TileGrid`: download, upload, ping and jitter. The running one is outlined in its color. Download and upload have a bottom band where the live speed draws across the phase like a time axis, so the line also shows progress. Ping and jitter show a progress bar there while measured. Each tile is one semantic node, such as "Download: 94.2 Mbps".

When finished, a card lists everyday uses with a success check or a neutral sign, and a note that this is a guide. Recent results show the date and three figures with icons. Screen readers hear each figure's name. Reduced motion stops the halo and makes the dial jump.

Network info opens with a connection card: the connection's icon in a soft cyan ring, its name in `TextRole.headline`, the Wi-Fi name or the carrier and generation below, four signal bars, and small tinted badges for internet access, VPN, metered and data saving. Cards for addresses, Wi-Fi and mobile data follow, each a list of label and value rows. Addresses, routers and DNS stay left to right in Arabic and have a copy button. The bars carry a "3 of 4 bars" label and the quality is also written in words, so color is never the only signal. Missing platform details are left out, with one line saying the system doesn't share them.

DNS lookup puts the field, record type chips, resolver chips and the **Look up** button in one card. Domains and values stay left to right in Arabic. Recent names follow as chips with **Clear**. The answer card shows the name, the record count, time and resolver, a success-colored DNSSEC mark, then one row per record: a tinted type badge, the value, the owner name when it differs (in a CNAME chain), the TTL in its largest unit and a copy button. `AppTextField` is now its own semantics container, so nearby labels no longer join the field's name. It also takes `onSubmitted`, `keyboardType`, `autocorrect` and `textDirection`.

Connection monitor opens with a status card: an icon in a soft ring tinted success, error or neutral, the state in `TextRole.headline` with the same color, the connection and monitored time below, the latest latency in `TextRole.display`, and **Start** or **Stop**. The card is a live region. The latency chart draws each run of answers as a cyan line over a fading fill, with missed checks as error-tinted bars. Newest checks sit on the right in both languages, like a time axis. The screen reader gets a summary of answered and missed checks. Six stats follow in a two-column `TileGrid`, then the timeline (newest first, with tinted icons for lost and restored) and previous sessions with **Delete all**. Times use Western digits in Arabic like every other figure.

## Audio tools

Trim audio shows the file card, then a **Part to keep** card with the waveform (`AppSpacing.waveform`), the start, end and length, 0.1-second buttons, zoom and **Play this part**. The kept part uses the primary color and the rest is muted. The waveform and times stay left to right in Arabic. Every drag has a button that does the same, for screen readers and small corrections. Format chips, progress and result cards follow Video to audio.

Convert audio follows the photo batches: a file card each with a remove button and one status line (expected size, already in this format, why it cannot be converted, then the result in the success color), then **Add files**, one options card and **Convert and save**. The options are format chips, a switch to copy AAC when the list has any, and quality chips. The quality disappears when nothing would be encoded. The summary with **Share all copies** takes the top of the page when the run ends. Format names stay in one piece inside Arabic text.

Merge audio follows Merge videos: the count and total length, a reorderable card for each file with a remove button and a drag handle, then **Add files**, one options card and **Merge and save**. The options are the format and quality chips shared with Convert audio (`FormatChips`, `QualityChips` in `sound_views.dart`), chips for the silence and a switch for even volume. The expected size stands above the action and gives way to the reason when the merge is not possible yet. Handles disappear while files are being merged.

Settings has an **Open-source licenses** card that opens Flutter's [showLicensePage](https://api.flutter.dev/flutter/material/showLicensePage.html).

## Text tools

Image to text opens with one card: a glyph, a hint, a filled **Choose a photo** button, and text buttons for **Take a photo** and **Choose from Files**. Saved text files follow it. After picking, the photo stays above a progress card with **Cancel**. The result card has the photo, a reminder to check the text, a multi-line field that follows the direction of the text it found, a filled **Copy text** button, and text buttons for sharing, saving and choosing another photo. The actions turn off when the field is empty. When no text is found, the only button is **Choose another photo**, because reading the same photo again gives the same answer.

Text to speech has the text field with a character count and **Clear**, one card for the voice, then one filled button, **Listen**. The card holds a language menu that starts on **Automatic**, a voice menu only when the language has several voices, and chips for speed and pitch. Below the language it says which one the text asked for. A missing voice is explained in the same card, with a button to the system's speech settings on Android. The button gives way to progress with **Cancel**, then to a result card that starts playing: play or pause, a position slider with the time below it, format chips and **Save audio**, which becomes **Share audio**. While saving, only that button turns into progress, so the page does not jump. The player runs left to right in both languages.

Speech to text opens with two chips for the spoken language and one card: a glyph, a hint, a filled **Record** button and a text button for **Choose an audio file**. While recording, the page shows only the recording card: the time, a level bar, a filled **Stop and write it down** and **Cancel**. The level is hidden from screen readers. The words then appear under the progress as they are found. The result card is the one of Image to text (`FoundText`), with a text button that tries the other language. A microphone turned off in the system is explained with a button to the settings.

The Text category uses `AppCategoryColors.text`.

Word counter shows its three figures above the field, where the keyboard can't cover them. Each has its label, a headline number that shrinks rather than breaks, and a quiet second figure whose line stays reserved. With text above 130% they stack. **Paste** gives way to **Clear** once there is text.

Duplicate lines has one card with the field and three switches, then the result in `CodeResult`. A quiet line above the text says what was removed and what is left. Without duplicates the title says so.

Text sorter uses the same layout, with chips for the order and one switch that turns it around. The switch names the result for the chosen order, such as **Largest first**, instead of a general "reverse".

Use `PasteField` for longer texts in tools without files. It holds **Paste** and **Clear**. Turn `autocorrect` off for codes, which also keeps quotes and dashes straight.

Tools that encode and decode use `CodePage`: mode chips, the field, one switch for the mode's option, then the result with a filled **Copy** button and a text button that turns it back. Codes run from left to right in both languages, and decoded text by its own letters. `CodeResult` also shows formatted JSON, whose lines scroll sideways instead of breaking. A problem in JSON is the field's error, with a button below that selects its place.

## Device tools

Each page opens with one card for its main figure, `DetailHeadline`: a glyph, a headline, a quiet line and, for battery and storage, a labeled bar. A second card lists the values with their labels above them. Names, codes and sizes get their own text direction through `isolated`, so they read correctly inside Arabic. The category uses `AppCategoryColors.device`.

Sensor axes have bars that grow from the middle, to the right for positive values in every language. The compass card turns under a fixed mark by the shortest way, and jumps when the system asks for reduced motion. Only the card is drawn as a picture: the degrees and direction stay text for screen readers.

`fileSize` now shows gigabytes from 1,000 MB on, in every tool.

## Download tools

File downloader and Video downloader share one page. The first card holds a hint, the **Link** field, which always reads left to right, a paste button inside it and one filled button. Problems with the link are the field's error. While it checks, the button gives way to a progress bar with **Cancel**. The result card shows a glyph, the name, and the size, format and site on one line, with a filled **Download** button for each file. The video card opens with a permission checkbox, and its buttons stay disabled until it is ticked.

**In progress** lists one card per download: name, amount, speed and time left, a labeled bar with the percentage, then text buttons for **Cancel** and **Pause** or **Resume**. The bar moves without a percentage while the size is unknown, and a paused bar never moves. A failure replaces the bar with its reason in the error color, with **Retry** and **Remove from list**. **Recent downloads** has the last five files with **Save to device** and **Share file**. A privacy note closes the page.

## PDF tools

Images to PDF follows Merge videos: a reorderable list of outlined cards with a 48 px thumbnail, the page number as the label, then name, size and dimensions as a hint, a remove button and a drag handle. Holding a card also moves it. The handle and the long press are hidden while a document is being created. Below the list come **Add photos** and **Add from Files**, then an options card with page size and quality dropdowns, a **White margin** switch for paper sizes and one hint line that explains how pages are laid out. Progress, the saved result with **Share PDF** and **New PDF**, and errors follow the rules of the main action above. Before any photo is chosen, the page shows the empty card and the last five PDFs.

PDF to images shows the chosen file as an `AppFilePreview` card with **Choose another PDF**, then the selection count with one **Select all** or **Select none** button, then a grid of page cells no wider than `AppSpacing.pageCell`. A cell is an outlined card with the thumbnail and the page number. A selected page has a filled check in its top corner at the end side. An unselected page is dimmed and shows an empty circle. Each cell is one button for screen readers, named "Page N" and marked selected. An options card with format and resolution dropdowns and a pixel-size hint follows. Progress, the saved result with thumbnails and **Share all copies**, and errors take the place of **Save images**. The recent list reuses `RecentCopies`.

Merge PDF uses the same reorderable list of outlined cards as Images to PDF, with the PDF glyph, the file name, and its size and page count. A header gives the number of files and pages, with a hint that dragging changes the order and that each file becomes a bookmark. **Add PDFs** follows the list until 20 files are added, then a hint replaces it. **Merge PDFs** is disabled with a hint until two files are added. Progress, the saved result with **Share PDF** and **New merge**, and errors take the place of the action. A refused file is reported under the list with the reason, and a failed merge names the file by its position.

Compress PDF shows the chosen file as an `AppFilePreview` card with **Choose another PDF**. A **What's inside** card follows, with one row each for pictures, fonts, and text and structure: the label, the share and size at the end, and a progress bar for the share. Each row is one semantic node. A hint gives the number of pictures and how many are sharper than 150 DPI, and a signed file adds a warning in the error color. The level card has wrapping choice chips for Lossless, Balanced and Strong, a hint explaining the chosen level, and the recommendation in the label style. Progress, the saved result with the new size, the saving in the success color, **Share PDF** and **Compress another PDF**, and errors take the place of **Compress PDF**. A copy that would not be smaller is a hint, not an error.

Reorder PDF shows the chosen file as an `AppFilePreview` card with a signed warning in the error color and **Choose another PDF**. A header gives the page count, or "N of M pages" after a deletion, with **Reverse** and **Reset** text buttons and a hint on holding and tapping. The grid reuses the PDF to images cells no wider than `AppSpacing.pageCell`: an outlined card with the thumbnail turned by its quarter turns, and the position below in the hint style, or "position · was original" in the label style for a moved page. A page under a dragged page gets a 2-point primary outline. The dragged page floats as an elevated surface card. Tapping a page opens a bottom sheet titled with the page, listing turn left and right, move to start, back one, forward one, move to end, and delete, each disabled where it does not apply. Each page is one button for screen readers, named with its position, origin and turn. **Save new PDF** is disabled with a hint until something changes. Progress, the saved result with **Share PDF** and **Reorder another PDF**, and errors take its place.

Extract pages shows the chosen file as an `AppFilePreview` card with a signed warning in the error color and **Choose another PDF**. A header gives "N of M pages selected" with **Select all** or **Select none**, a hint, and an `AppTextField` for page ranges that always reads left to right and shows its error under the field. The grid reuses the PDF to images cells: an outlined card with the thumbnail, faded when not chosen, a check or empty circle at the top end, and the page number. **Extract pages** is disabled with a hint when no page or every page is chosen. Progress, the saved result with **Share PDF** and **Extract from another PDF**, and errors take its place.

Protect PDF shows the chosen file as an `AppFilePreview` card with a signed warning in the error color and **Choose another PDF**. The password card has two hidden `AppTextField`s, **Password** and **Type the password again**, the first with an eye button that shows or hides both. Problems appear as field errors: too short under the first field once typing starts, a mismatch under the second once it is typed. A hint states the rules, and a label-style warning says a lost password can't be recovered. **Protect PDF** with a lock icon is disabled until the password can be used. Progress, the saved result with a lock glyph, "Encrypted with AES-256" as a hint, **Share PDF** and **Protect another PDF**, and errors take its place. Recent copies use the lock glyph.

Unlock PDF shows the chosen file as an `AppFilePreview` card with a lock glyph, a hint saying whether it needs a password and its cipher ("AES-256", "AES-128" or "RC4 128-bit"), a signed warning in the error color when known, and **Choose another PDF**. Files that need a password get a card with one hidden **Password** `AppTextField`, an eye button, and a hint that the owner password works too. A wrong password is the field's error. Restriction-only files get a card that says no password is needed instead. The button reads **Remove password** or **Remove restrictions** with an open lock, and is disabled until a password is typed or after a wrong one. Progress, the saved result with an open lock glyph, **Share PDF** and **Unlock another PDF**, and errors take its place. Recent copies use the open lock glyph.

## My files

- Kinds are choice chips above the list, shown only for kinds that exist and only when there are two or more. A quiet line gives the count and size of what is shown.
- Each file is an AppCard with an AppFilePreview: a small picture for images and a glyph for the rest, then size, tool and time. Isolate the tool's name and the time, or a Latin word in an Arabic title moves the day beside it.
- Actions are in a bottom sheet with the file's name. While selecting, each card ends in a checkbox and the app bar holds select all, share, delete and close.
- Deleting always asks in a dialog that says it can't be undone. The result is a snackbar with the number of files.

## Preview checklist

Run in debug mode and open the gallery. Use the tune button to test both languages and both themes. Check RTL, long labels, keyboard visibility, accessible control names and enlarged text on a device. The gallery uses a small eager column for its seven searchable groups. Filtering out a sample resets its local controls. File selection remains route-scoped. The gallery never reports a utility job as completed.

Update both ARBs and regenerate with `flutter gen-l10n`. See [Flutter internationalization](https://docs.flutter.dev/ui/internationalization) and [Material theming](https://api.flutter.dev/flutter/material/ThemeData-class.html).

Video resizing presents four resolution chips, a live dimensions preview and an upscaling warning. The current resolution is disabled. The original and result cards show dimensions in display order.

Video info shows the file card, then a Picture card and a Sound card with label and value rows. Values are aligned to the visual end of the row, and codec names stay left-to-right in Arabic. Each row is merged into one semantic node for screen readers. Values that a file doesn't report read "Not reported". The cards sit in a `SelectionArea` so values can be copied. The picker buttons stay below the details.

Merge videos lists clips in a `ReorderableListView`: each card shows the name, size, dimensions and length, a remove button and a drag handle. Holding the card also starts a drag, and screen readers get the list's move actions. A muted camera glyph marks videos without sound. A card below the list states the merged frame and any silent clips, and the merge button stays disabled until there are two videos. The page title and the button share one label.

Video to audio reuses the picker with a Files button, progress and result cards. Format chips show left-to-right labels. A live line explains the chosen format: copied or encoded AAC for M4A, or the expected size for WAV. The result card uses an audio file glyph.

Video to GIF shows the selected range as start and end times, a start slider, a length slider in 0.1 s steps, frame-rate chips and longest-side chips. A live line states the GIF dimensions and expected frame count. Progress reads "Reading video frames" and then "Creating GIF". The result card plays the saved GIF above its file details.

Video conversion reuses the picker, progress and result cards. The output chips use left-to-right format names in both locales. The source format is excluded from output choices.
