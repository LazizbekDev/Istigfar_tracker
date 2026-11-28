import 'package:flutter/material.dart';

/// Colour tokens from the "Serene Remembrance" design system.
abstract final class AppColors {
  static const surface = Color(0xFFFEF9EE);
  static const surfaceDim = Color(0xFFDEDAD0);
  static const surfaceContainerLowest = Color(0xFFFFFFFF);
  static const surfaceContainerLow = Color(0xFFF8F3E9);
  static const surfaceContainer = Color(0xFFF2EDE3);
  static const surfaceContainerHigh = Color(0xFFEDE8DE);
  static const surfaceContainerHighest = Color(0xFFE7E2D8);
  static const onSurface = Color(0xFF1D1C16);
  static const onSurfaceVariant = Color(0xFF424844);
  static const outline = Color(0xFF727974);
  static const outlineVariant = Color(0xFFC2C8C2);
  static const hairline = Color(0xFFE5E0D5);
  static const primary = Color(0xFF042217);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFF1B382B);
  static const primaryFixed = Color(0xFFC9EAD7);
  static const onPrimaryFixed = Color(0xFF022015);
  static const secondary = Color(0xFF486553);
  static const secondaryContainer = Color(0xFFC7E7D1);
  static const onSecondaryContainer = Color(0xFF4C6957);
  static const secondaryFixedDim = Color(0xFFAECEB8);
  static const mutedSage = Color(0xFF8AA190);

  /// Restrained terracotta for destructive actions (no alarming reds).
  static const terracotta = Color(0xFF9E5A52);
  static const terracottaContainer = Color(0xFFF3E1DC);
}

abstract final class AppFonts {
  static const display = 'Outfit';
  static const body = 'Inter';
}

/// Typography scale from the design system.
abstract final class AppText {
  static const _tabular = [FontFeature.tabularFigures()];

  static const displayCounter = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 44,
    height: 52 / 44,
    fontWeight: FontWeight.w300,
    letterSpacing: -0.88,
    color: AppColors.primary,
    fontFeatures: _tabular,
  );

  static const headlineLg = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 26,
    height: 34 / 26,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.26,
    color: AppColors.primary,
  );

  static const headlineMd = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 22,
    height: 30 / 22,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.3,
    color: AppColors.primary,
  );

  static const headlineSm = TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 18,
    height: 26 / 18,
    fontWeight: FontWeight.w600,
    color: AppColors.primary,
  );

  static const bodyLg = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 17,
    height: 26 / 17,
    color: AppColors.onSurface,
  );

  static const bodyMd = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 15,
    height: 23 / 15,
    color: AppColors.onSurface,
  );

  static const bodySm = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 13,
    height: 19 / 13,
    color: AppColors.onSurfaceVariant,
  );

  static const labelLg = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.14,
    color: AppColors.onSurface,
  );

  static const labelMd = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.36,
    color: AppColors.onSurfaceVariant,
  );

  static const labelSm = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 11,
    height: 14 / 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.44,
    color: AppColors.onSurfaceVariant,
  );

  /// Uppercase eyebrow labels ("tracking-widest").
  static const eyebrow = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 11,
    height: 14 / 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.6,
    color: AppColors.secondary,
  );

  static const tabular = _tabular;
}

abstract final class AppSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 36.0;
  static const margin = 20.0;
}

abstract final class AppRadius {
  static const sm = 4.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primaryContainer,
    onPrimary: AppColors.onPrimary,
    primaryContainer: AppColors.primaryFixed,
    onPrimaryContainer: AppColors.onPrimaryFixed,
    secondary: AppColors.secondary,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.secondaryContainer,
    onSecondaryContainer: AppColors.onSecondaryContainer,
    error: AppColors.terracotta,
    onError: Colors.white,
    surface: AppColors.surface,
    onSurface: AppColors.onSurface,
    onSurfaceVariant: AppColors.onSurfaceVariant,
    surfaceContainerLowest: AppColors.surfaceContainerLowest,
    surfaceContainerLow: AppColors.surfaceContainerLow,
    surfaceContainer: AppColors.surfaceContainer,
    surfaceContainerHigh: AppColors.surfaceContainerHigh,
    surfaceContainerHighest: AppColors.surfaceContainerHighest,
    outline: AppColors.outline,
    outlineVariant: AppColors.outlineVariant,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.surface,
    fontFamily: AppFonts.body,
    splashFactory: InkSparkle.splashFactory,
  );

  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: AppColors.onSurface,
      titleTextStyle: AppText.headlineSm,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl)),
      titleTextStyle: AppText.headlineSm,
      contentTextStyle: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.primaryContainer,
      contentTextStyle: AppText.bodySm.copyWith(color: AppColors.surface),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceContainerLowest,
      hintStyle: AppText.bodySm.copyWith(color: AppColors.outline),
      labelStyle: AppText.labelMd,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.secondary),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.terracotta),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.terracotta),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.surface : AppColors.outline),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? AppColors.secondary
              : AppColors.surfaceContainerHighest),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.secondary,
      selectionHandleColor: AppColors.secondary,
    ),
    datePickerTheme: const DatePickerThemeData(
      backgroundColor: AppColors.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
    ),
    timePickerTheme: const TimePickerThemeData(
      backgroundColor: AppColors.surfaceContainerLow,
    ),
  );
}
