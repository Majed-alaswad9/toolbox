import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

abstract final class AppTheme {
  static final light = _build(Brightness.light);
  static final dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final night = brightness == Brightness.dark;
    final colors = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
      primary: night ? AppColors.primaryNight : AppColors.primary,
      onPrimary: night ? AppColors.ink : Colors.white,
      primaryContainer: night ? AppColors.primary : null,
      onPrimaryContainer: night ? AppColors.primaryNight : null,
      surface: night ? AppColors.panel : AppColors.paper,
      onSurface: night ? null : AppColors.ink,
      outlineVariant: night ? AppColors.lineNight : AppColors.line,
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
      dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 1),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: canvas,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => type.labelMedium?.copyWith(
            color: states.contains(WidgetState.selected)
                ? colors.primary
                : colors.onSurfaceVariant,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : null,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: AppSpacing.iconSmall + 2,
            color: states.contains(WidgetState.selected)
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
        ),
      ),
      appBarTheme: AppBarThemeData(
        centerTitle: false,
        backgroundColor: canvas,
        scrolledUnderElevation: 0,
        titleSpacing: AppSpacing.lg,
      ),
      cardTheme: CardThemeData(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.card,
          side: BorderSide(color: colors.outlineVariant),
        ),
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
