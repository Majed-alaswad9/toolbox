import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

abstract final class AppColors {
  /// The brand color. Dark mode uses [primaryNight] for legible text and icons
  /// on black, and keeps this color for filled surfaces.
  static const primary = Color(0xff404040);
  static const primaryNight = Color(0xffe5e5e5);
  static const ink = Color(0xff171717);
  static const paper = Color(0xffffffff);
  static const line = Color(0xffe5e5e5);
  static const night = Color(0xff000000);
  static const panel = Color(0xff0a0a0a);
  static const lineNight = Color(0xff262626);
  static const mint = Color(0xff87f1ce);
  static const pine = Color(0xff00684f);
}

/// One accent per tool category, for its icon tile on the home screen.
abstract final class AppCategoryColors {
  static const video = Color(0xffdb4672);
  static const images = Color(0xff6366f1);
  static const audio = Color(0xff059669);
  static const network = Color(0xff0891b2);
  static const pdf = Color(0xffea580c);
  static const text = Color(0xff9333ea);
  static const downloads = Color(0xffa16207);
  static const utilities = Color(0xff64748b);
  static const device = Color(0xff4d7c0f);
}

/// The two directions of a speed test, legible on white and on black.
abstract final class AppSpeedColors {
  static const download = AppCategoryColors.network;
  static const upload = Color(0xff7c3aed);
}

/// Drawn over photos, so they stay the same in light and dark mode.
abstract final class AppEditorColors {
  static const rotationMarker = Color(0xffffc800);
  static const rotationMarkerLight = Color(0xff976000);
  static const frame = Color(0xffffffff);
  static const guide = Color(0x80ffffff);
  static const shade = Color(0x99000000);
}

abstract final class AppSpacing {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 24.0, xxl = 32.0;
  static const gutter = EdgeInsets.all(lg);
  static const contentWidth = 680.0;
  static const iconTile = 48.0;
  static const iconSmall = 20.0;

  /// Tallest a picture preview may be, so portrait results stay on screen.
  static const preview = 320.0;

  /// Height of a sound's waveform.
  static const waveform = 112.0;

  /// Widest a speed gauge is drawn.
  static const gauge = 300.0;

  /// Height of the area that picks a color's saturation and brightness.
  static const colorArea = 200.0;

  /// Widest a PDF page thumbnail cell is drawn.
  static const pageCell = 132.0;
}

abstract final class AppRadius {
  static const control = BorderRadius.all(Radius.circular(12));
  static const card = BorderRadius.all(Radius.circular(16));
}

abstract final class AppDurations {
  static const change = Duration(milliseconds: 220);
  static const message = Duration(seconds: 3);

  /// A dial easing to its next reading.
  static const gauge = Duration(milliseconds: 350);

  /// One slow pulse of an idle call to action.
  static const breathe = Duration(milliseconds: 1800);
}

abstract final class AppTypography {
  /// Bundled, so Arabic and Latin text look the same on every device offline.
  static const family = 'Tajawal';

  /// The system's fixed-width font, for passwords and codes. It tells l, 1
  /// and I apart.
  static String get codeFamily => switch (defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.macOS => 'Menlo',
    _ => 'monospace',
  };

  /// Material's letter spacing is tuned for Roboto. It pulls joined Arabic
  /// letters apart and looks loose in Tajawal.
  static Typography geometry(ColorScheme colors) {
    final base = Typography.material2021(
      platform: defaultTargetPlatform,
      colorScheme: colors,
    );
    return base.copyWith(
      englishLike: base.englishLike.apply(letterSpacingFactor: 0),
      dense: base.dense.apply(letterSpacingFactor: 0),
      tall: base.tall.apply(letterSpacingFactor: 0),
    );
  }

  /// The Open Font License must accompany every copy of the font.
  static void registerLicense() => LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      family,
    ], await rootBundle.loadString('assets/fonts/tajawal/OFL.txt'));
  });

  static TextTheme apply(TextTheme base) => base.copyWith(
    // Live readings, with digits of equal width so they do not shift.
    displayMedium: base.displayMedium?.copyWith(
      fontWeight: FontWeight.w800,
      height: 1.1,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
    headlineMedium: base.headlineMedium?.copyWith(
      fontWeight: FontWeight.w800,
      height: 1.25,
    ),
    titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    bodyMedium: base.bodyMedium?.copyWith(height: 1.5),
  );
}

@immutable
class AppThemeExtension extends ThemeExtension<AppThemeExtension> {
  const AppThemeExtension({required this.success, required this.accent});
  final Color success;
  final Color accent;

  @override
  AppThemeExtension copyWith({Color? success, Color? accent}) =>
      AppThemeExtension(
        success: success ?? this.success,
        accent: accent ?? this.accent,
      );

  @override
  AppThemeExtension lerp(AppThemeExtension? other, double t) => other == null
      ? this
      : AppThemeExtension(
          success: Color.lerp(success, other.success, t)!,
          accent: Color.lerp(accent, other.accent, t)!,
        );
}

extension DesignContext on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  AppThemeExtension get palette =>
      Theme.of(this).extension<AppThemeExtension>()!;
}
