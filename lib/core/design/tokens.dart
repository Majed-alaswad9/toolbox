import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class AppColors {
  static const seed = Color(0xff4249dc);
  static const ink = Color(0xff181b35);
  static const paper = Color(0xfff5f6fc);
  static const night = Color(0xff10111c);
  static const panel = Color(0xff1d1f2e);
  static const mint = Color(0xff87f1ce);
  static const pine = Color(0xff00684f);
  static const iris = Color(0xffbfc2ff);
}

abstract final class AppSpacing {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 24.0, xxl = 32.0;
  static const gutter = EdgeInsets.all(lg);
  static const contentWidth = 680.0;
  static const iconTile = 48.0;
}

abstract final class AppRadius {
  static const control = BorderRadius.all(Radius.circular(14));
  static const card = BorderRadius.all(Radius.circular(22));
}

abstract final class AppShadows {
  static const card = [
    BoxShadow(color: Color(0x09181b35), blurRadius: 16, offset: Offset(0, 4)),
  ];
}

abstract final class AppDurations {
  static const change = Duration(milliseconds: 220);
  static const message = Duration(seconds: 3);
}

abstract final class AppTypography {
  /// Bundled, so Arabic and Latin text look the same on every device offline.
  static const family = 'Tajawal';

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
