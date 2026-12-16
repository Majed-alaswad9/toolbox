# Toolix design system

Import `lib/core/design/design.dart`. The app uses Material 3. Raw values belong in the design layer. Features use semantic theme roles, spacing tokens, generated translations and shared components.

| Token | Use |
| --- | --- |
| AppColors | Indigo seed, paper and night backgrounds, panel surfaces, mint and pine success tones |
| AppTheme | Cached light and dark ThemeData, component defaults and semantic ColorScheme roles |
| AppThemeExtension | Interpolated success and accent colors accessed through context.palette |
| AppTypography | Bundled Tajawal for Arabic and Latin in weights 400, 500, 700 and 800. Material text scales without letter spacing, stronger headings and readable body line height. Other weights are not bundled, so add the file to `pubspec.yaml` before using one |
| AppSpacing | 4, 8, 12, 16, 24 and 32 logical pixels. Standard gutter 16, maximum content width 680 |
| AppRadius | Controls 14 and cards 22 |
| AppShadows | Subtle card shadow |
| AppDurations | Theme transition 220 ms and message duration 3 s |

## Components

| Group | Public components | Contract |
| --- | --- | --- |
| Structure | AppScaffold, AppBar, AppCard, AppText, AppGlyph | Safe, width-constrained layout. Material AppBar is themed and re-exported. Use text roles and directional alignment |
| Actions | AppButton, AppIconButton, AppTextButton | Nullable callbacks disable actions. Supply localized icon tooltips |
| Forms | AppTextField, AppNumberField, AppSearchField, AppDropdown, AppSlider, AppCheckbox, AppSwitch | Controlled values. The caller owns supplied controllers. AppNumberField converts Arabic and Persian digits, and selects its number on focus so typing replaces it. Dropdown choices map stable values to translated labels. Slider values run from 0 to 1, with optional divisions and a spoken value formatter |
| Overlays | AppDialog, AppBottomSheet, AppSnackbar | Use the shared show methods. Sheets respect keyboard insets and safe areas |
| Feedback | AppLoading, AppEmptyView, AppErrorView, AppProgressIndicator | Status semantics, centered messages, optional actions and retry. A null progress value is indeterminate |
| Files | AppFilePicker, AppFileCard, AppFilePreview | The caller provides a real selection callback and metadata. Sizes use the localized `fileSize` extension in decimal KB and MB. An optional detail, such as dimensions, follows the size. Removal clears selection only. An optional thumbnail may replace the file glyph |
| Processing | ProcessingProgress, ProcessingResultView, BeforeAfterPreview | Supply progress and optional cancellation, result content and actions, or two equal-sized preview widgets. Comparison clips from the reading direction and retains the preview subtrees |

## Image tools

`PhotoToolView` provides selection, progress, comparison and recent copies. Tools that accept any format also get a text button for the system file picker. The conversion panel always shows the possible outputs as a wrapping group of Material choice chips. Below them it states the output dimensions, what happens to animation frames or pages, and the limits of the chosen format. Changing a chip rebuilds the options while keeping the selected photo preview mounted.

## Preview checklist

Run in debug mode and open the gallery. Use the tune button to test both languages and both themes. Check RTL, long labels, keyboard visibility, accessible control names and enlarged text on a device. The gallery uses a small eager column for its seven searchable groups. Filtering out a sample resets its local controls. File selection remains route-scoped. The gallery never reports a utility job as completed.

Update both ARBs and regenerate with `flutter gen-l10n`. See [Flutter internationalization](https://docs.flutter.dev/ui/internationalization) and [Material theming](https://api.flutter.dev/flutter/material/ThemeData-class.html).
