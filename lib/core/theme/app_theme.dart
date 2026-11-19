import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Material 3 light & dark themes built from [AppPalette].
///
/// Both themes use the bundled Persian font (Vazirmatn). Text direction is
/// not set here — it comes from the app locale (`fa` → RTL) in `app.dart`.
abstract final class AppTheme {
  static const fontFamily = 'Vazirmatn';

  static ThemeData light() => _build(
        const ColorScheme(
          brightness: Brightness.light,
          primary: AppPalette.brand,
          onPrimary: Colors.white,
          primaryContainer: Color(0xFFE9E3FF),
          onPrimaryContainer: Color(0xFF2A1A7A),
          secondary: AppPalette.accent,
          onSecondary: Colors.white,
          error: AppPalette.error,
          onError: Colors.white,
          surface: AppPalette.lightSurface,
          onSurface: AppPalette.lightOnSurface,
          onSurfaceVariant: AppPalette.lightOnSurfaceVariant,
          surfaceContainerLowest: AppPalette.lightSurface,
          surfaceContainerLow: AppPalette.lightBackground,
          surfaceContainer: AppPalette.lightSurfaceHigh,
          surfaceContainerHigh: AppPalette.lightSurfaceHigh,
          surfaceContainerHighest: AppPalette.lightSurfaceHighest,
          outline: AppPalette.lightOutline,
          outlineVariant: AppPalette.lightSurfaceHighest,
        ),
        scaffoldBackground: AppPalette.lightBackground,
      );

  static ThemeData dark() => _build(
        const ColorScheme(
          brightness: Brightness.dark,
          primary: AppPalette.brandLight,
          onPrimary: Color(0xFF1B1040),
          primaryContainer: Color(0xFF3B2C8F),
          onPrimaryContainer: Color(0xFFE9E3FF),
          secondary: AppPalette.accent,
          onSecondary: Colors.white,
          error: AppPalette.error,
          onError: Colors.white,
          surface: AppPalette.darkSurface,
          onSurface: AppPalette.darkOnSurface,
          onSurfaceVariant: AppPalette.darkOnSurfaceVariant,
          surfaceContainerLowest: AppPalette.darkBackground,
          surfaceContainerLow: AppPalette.darkSurface,
          surfaceContainer: AppPalette.darkSurfaceHigh,
          surfaceContainerHigh: AppPalette.darkSurfaceHigh,
          surfaceContainerHighest: AppPalette.darkSurfaceHighest,
          outline: AppPalette.darkOutline,
          outlineVariant: AppPalette.darkSurfaceHighest,
        ),
        scaffoldBackground: AppPalette.darkBackground,
      );

  static ThemeData _build(
    ColorScheme scheme, {
    required Color scaffoldBackground,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: scaffoldBackground,
    );

    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.md),
    );

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackground,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainer,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: rounded,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: rounded,
          side: BorderSide(color: scheme.outline),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primary.withValues(alpha: 0.18),
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStatePropertyAll(
          base.textTheme.labelMedium?.copyWith(fontFamily: fontFamily),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.primary,
        dividerColor: Colors.transparent,
        labelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w700,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.onSurface.withValues(alpha: 0.15),
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.12),
        trackHeight: 3,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
      ),
      // Bottom messages: colour is set per type by showAppMessage(); info
      // blue is the fallback, so none uses Material's light default.
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: rounded,
        backgroundColor: AppPalette.messageInfo,
        contentTextStyle: const TextStyle(
          fontFamily: fontFamily,
          color: Colors.white,
        ),
        actionTextColor: Colors.white,
        closeIconColor: Colors.white,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        shape: rounded,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
