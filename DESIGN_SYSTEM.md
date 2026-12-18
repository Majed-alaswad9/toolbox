# Toolix design system

Import `lib/core/design/design.dart`. The app uses Material 3. Raw values belong in the design layer. Features use semantic theme roles, spacing tokens, generated translations and shared components.

| Token | Use |
| --- | --- |
| AppColors | Primary #404040 with a monochrome scheme. Dark mode uses #E5E5E5 for primary text and icons, because #404040 is unreadable on black, and keeps #404040 for filled surfaces such as the logo tile. White and black backgrounds, outline lines, mint and pine success tones |
| AppCategoryColors | Indigo for Images and rose for Video, used on category icon tiles |
| AppEditorColors | Frame, guides and shade drawn over photos, the same in both modes |
| AppTheme | Cached light and dark ThemeData, component defaults and semantic ColorScheme roles |
| AppThemeExtension | Interpolated success and accent colors accessed through context.palette |
| AppTypography | Bundled Tajawal for Arabic and Latin in weights 400, 500, 700 and 800. Material text scales without letter spacing, stronger headings and readable body line height. Other weights are not bundled, so add the file to `pubspec.yaml` before using one |
| AppSpacing | 4, 8, 12, 16, 24 and 32 logical pixels. Standard gutter 16, maximum content width 680, picture previews at most 320 high |
| AppRadius | Controls 12 and cards 16 |
| AppDurations | Theme transition 220 ms and message duration 3 s |

## Components

| Group | Public components | Contract |
| --- | --- | --- |
| Structure | AppScaffold, AppBar, AppCard, AppText, AppGlyph | Cards are flat and outlined in both modes. Safe, width-constrained layout. Material AppBar is themed and re-exported. Use text roles and directional alignment |
| Actions | AppButton, AppIconButton, AppTextButton | Nullable callbacks disable actions. Supply localized icon tooltips |
| Forms | AppTextField, AppNumberField, AppSearchField, AppDropdown, AppSlider, AppCheckbox, AppSwitch | Controlled values. The caller owns supplied controllers. AppNumberField converts Arabic and Persian digits, and selects its number on focus so typing replaces it. Dropdown choices map stable values to translated labels. Slider values run from 0 to 1 unless a range is given, with optional divisions and a spoken value formatter |
| Overlays | AppDialog, AppBottomSheet, AppSnackbar | Use the shared show methods. Sheets respect keyboard insets and safe areas |
| Feedback | AppLoading, AppEmptyView, AppErrorView, AppProgressIndicator | Status semantics, centered messages, optional actions and retry. A null progress value is indeterminate |
| Files | AppFilePicker, AppFileCard, AppFilePreview | The caller provides a real selection callback and metadata. Sizes use the localized `fileSize` extension in decimal KB and MB. An optional detail, such as dimensions, follows the size. Removal clears selection only. An optional thumbnail may replace the file glyph |
| Processing | ProcessingProgress, ProcessingResultView, BeforeAfterPreview, AppPicturePreview | Supply progress and optional cancellation, result content and actions, or two equal-sized preview widgets. AppPicturePreview shows a saved file at its own proportions and plays animated GIFs. Comparison clips from the reading direction and retains the preview subtrees |

## Navigation and home

A bottom NavigationBar switches between Home, Tools and Settings. Its selected item uses the primary color without an indicator pill. Home has a header with the logo tile, tagline and a light/dark button, then the search field, a three-column grid of category tiles and a list of quick tools. `TileGrid` lays tiles in rows of equal width and height, so long or enlarged labels stay aligned. The Tools tab and category pages show each category's tools in one outlined card, as `ToolGrid`.

## Image tools

`PhotoToolView` provides selection, progress, comparison and recent copies. Tools that accept any format also get a text button for the system file picker. The conversion panel always shows the possible outputs as a wrapping group of Material choice chips. Below them it states the output dimensions, what happens to animation frames or pages, and the limits of the chosen format. Changing a chip rebuilds the options while keeping the selected photo preview mounted.

The crop tool replaces the preview with `CropEditor`: the photo with a shaded outside, a thirds grid, corner marks and, for a free frame, edge marks. Touch targets reach 24 px around the frame. The size label and Reset wrap onto two lines when text is large.

Rotation and flipping share the same fixed preview area. Two wrapping filter chips below the ruler toggle horizontal and vertical reflection independently. The axes stay physical in both locales. A horizontal ruler with fading ticks slides under a fixed gold marker. The total angle stays left-to-right above the marker. Reset is on the left and clockwise turn on the right in both locales. A thirds grid appears on the photo during drags. A tap either side of the marker changes the fine angle by 0.1°.

Watermark uses wrapping chips for text or logo and black or white lettering. The two percentage sliders and a physical 3 × 3 position grid stack on narrow layouts or with enlarged text. Positions remain physical in RTL. In the photo, the watermark fits inside a 3% inset on each edge. Only controls respond to the system text size.

`PhotoBatchView` lists the chosen photos as outlined cards: a 48 px thumbnail, name, size and dimensions, and one status line. The line is a hint before running, the label style for the photo in progress, the success color for a saved copy and the error color for a failure. A remove button closes each card before running, and a share button replaces it after. Above the list, the count reads "N of 20 photos". Below it, an outlined **Add photos** button, the tool's options card, the filled action button with the photo count and **Clear all**. While running, one card shows the overall progress, "Photo i of n" and Cancel. The result card names how many copies were saved and offers **Share all copies** and **Start a new batch**. Single-photo tools that support batches show **Process several photos at once** as a text button in their empty state. Metadata kinds are joined with the locale's list separator.

Background removal shows the destination dimensions and the model's limitations. The result uses the shared comparison slider. A checkerboard from the active surface colors is clipped to the output rectangle and is never exported.

## Preview checklist

Run in debug mode and open the gallery. Use the tune button to test both languages and both themes. Check RTL, long labels, keyboard visibility, accessible control names and enlarged text on a device. The gallery uses a small eager column for its seven searchable groups. Filtering out a sample resets its local controls. File selection remains route-scoped. The gallery never reports a utility job as completed.

Update both ARBs and regenerate with `flutter gen-l10n`. See [Flutter internationalization](https://docs.flutter.dev/ui/internationalization) and [Material theming](https://api.flutter.dev/flutter/material/ThemeData-class.html).

Video resizing presents four resolution chips, a live dimensions preview and an upscaling warning. The current resolution is disabled. The original and result cards show dimensions in display order.

Video info shows the file card, then a Picture card and a Sound card with label and value rows. Values are aligned to the visual end of the row, and codec names stay left-to-right in Arabic. Each row is merged into one semantic node for screen readers. Values that a file doesn't report read "Not reported". The cards sit in a `SelectionArea` so values can be copied. The picker buttons stay below the details.

Merge videos lists clips in a `ReorderableListView`: each card shows the name, size, dimensions and length, a remove button and a drag handle. Holding the card also starts a drag, and screen readers get the list's move actions. A muted camera glyph marks videos without sound. A card below the list states the merged frame and any silent clips, and the merge button stays disabled until there are two videos. The page title and the button share one label.

Video to audio reuses the picker with a Files button, progress and result cards. Format chips show left-to-right labels. A live line explains the chosen format: copied or encoded AAC for M4A, or the expected size for WAV. The result card uses an audio file glyph.

Video to GIF shows the selected range as start and end times, a start slider, a length slider in 0.1 s steps, frame-rate chips and longest-side chips. A live line states the GIF dimensions and expected frame count. Progress reads "Reading video frames" and then "Creating GIF". The result card plays the saved GIF above its file details.

Video conversion reuses the picker, progress and result cards. The output chips use left-to-right format names in both locales. The source format is excluded from output choices.
