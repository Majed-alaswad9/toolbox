import 'package:flutter/material.dart';

import 'tokens.dart';

abstract final class AppTheme {
  static final light = _build(Brightness.light);
  static final dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final night = brightness == Brightness.dark;
    final colors = ColorScheme.fromSeed(
      seedColor: AppColors.seed,
      brightness: brightness,
      primary: night ? AppColors.iris : AppColors.seed,
      surface: night ? AppColors.panel : Colors.white,
      onSurface: night ? null : AppColors.ink,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      fontFamily: AppTypography.family,
      typography: AppTypography.geometry(colors),
    );
    final type = AppTypography.apply(base.textTheme);
    final canvas = night ? AppColors.night : AppColors.paper;
    const shape = RoundedRectangleBorder(borderRadius: AppRadius.control);
    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      textTheme: type,
      extensions: [
        AppThemeExtension(
          success: night ? AppColors.mint : AppColors.pine,
          accent: colors.tertiary,
        ),
      ],
      appBarTheme: AppBarThemeData(
        centerTitle: false,
        backgroundColor: canvas,
        scrolledUnderElevation: 0,
        titleSpacing: AppSpacing.lg,
      ),
      cardTheme: const CardThemeData(
        margin: EdgeInsets.zero,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.card),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, kMinInteractiveDimension),
          shape: shape,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.surfaceContainerLow,
        border: const OutlineInputBorder(borderRadius: AppRadius.control),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.control,
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: shape,
      ),
      dialogTheme: const DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: AppRadius.card),
      ),
    );
  }
}
