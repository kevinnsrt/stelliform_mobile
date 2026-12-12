import 'package:flutter/material.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';

/// Executive Material 3 theme generator for Light and Dark modes.
abstract final class AppTheme {
  static const String primaryFontFamily = 'Plus Jakarta Sans';
  static const List<String> fontFallback = [
    'Inter',
    'Segoe UI',
    'Roboto',
    'sans-serif',
  ];

  /// Soft Cool Off-White Light Theme with Vibrant Indigo & Deep Midnight Navy accents.
  static ThemeData get lightTheme => _buildTheme(
    base: ThemeData.light(useMaterial3: true),
    brightness: Brightness.light,
    palette: AppPalette.light,
  );

  /// Deep Midnight Navy Dark Theme with high-contrast Soft Indigo accents.
  static ThemeData get darkTheme => _buildTheme(
    base: ThemeData.dark(useMaterial3: true),
    brightness: Brightness.dark,
    palette: AppPalette.dark,
  );

  static ThemeData _buildTheme({
    required ThemeData base,
    required Brightness brightness,
    required AppPalette palette,
  }) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.primary,
      onPrimary: palette.onPrimary,
      primaryContainer: palette.primarySoft,
      onPrimaryContainer: palette.primary,
      secondary: palette.executiveNavy,
      onSecondary: Colors.white,
      secondaryContainer: palette.surfaceMuted,
      onSecondaryContainer: palette.textPrimary,
      surface: palette.surface,
      onSurface: palette.textPrimary,
      onSurfaceVariant: palette.textSecondary,
      error: palette.danger,
      onError: palette.onDanger,
      outline: palette.controlBorder,
      outlineVariant: palette.border,
    );

    final textTheme = base.textTheme
        .apply(
          fontFamily: primaryFontFamily,
          fontFamilyFallback: fontFallback,
          bodyColor: palette.textPrimary,
          displayColor: palette.textPrimary,
        )
        .copyWith(
          headlineSmall: TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
            letterSpacing: -0.4,
            height: 1.25,
          ),
          titleLarge: TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
            letterSpacing: -0.3,
            height: 1.3,
          ),
          titleMedium: TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
            letterSpacing: -0.15,
            height: 1.35,
          ),
          titleSmall: TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
            height: 1.35,
          ),
          bodyLarge: TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 14.5,
            fontWeight: FontWeight.w400,
            color: palette.textPrimary,
            height: 1.45,
          ),
          bodyMedium: TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
            color: palette.textPrimary,
            height: 1.45,
          ),
          bodySmall: TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: palette.textSecondary,
            height: 1.4,
          ),
          labelLarge: TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
            letterSpacing: -0.1,
          ),
          labelMedium: TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: palette.textSecondary,
          ),
          labelSmall: TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: palette.textMuted,
            letterSpacing: 0.1,
          ),
        );

    return base.copyWith(
      colorScheme: colorScheme,
      textTheme: textTheme,
      extensions: [palette],
      scaffoldBackgroundColor: palette.background,
      canvasColor: palette.background,
      focusColor: palette.primary.withValues(alpha: 0.18),
      hoverColor: palette.primary.withValues(alpha: 0.08),
      splashFactory: InkSparkle.splashFactory,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surface,
        foregroundColor: palette.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 58,
        shape: Border(bottom: BorderSide(color: palette.border, width: 1)),
        titleTextStyle: TextStyle(
          fontFamily: primaryFontFamily,
          fontFamilyFallback: fontFallback,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: palette.textPrimary,
          letterSpacing: -0.25,
        ),
        iconTheme: IconThemeData(color: palette.textPrimary, size: 22),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        modalBackgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: primaryFontFamily,
          fontFamilyFallback: fontFallback,
          color: palette.textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        contentTextStyle: TextStyle(
          fontFamily: primaryFontFamily,
          fontFamilyFallback: fontFallback,
          color: palette.textSecondary,
          fontSize: 13.5,
          height: 1.45,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.border, width: 1.2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.danger, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.danger, width: 1.8),
        ),
        hintStyle: TextStyle(color: palette.textMuted, fontSize: 13.5),
        labelStyle: TextStyle(
          color: palette.textSecondary,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        errorStyle: TextStyle(
          color: palette.danger,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          disabledBackgroundColor: palette.surfaceMuted,
          disabledForegroundColor: palette.textMuted,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          disabledBackgroundColor: palette.surfaceMuted,
          disabledForegroundColor: palette.textMuted,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.textPrimary,
          disabledForegroundColor: palette.textMuted,
          side: BorderSide(color: palette.controlBorder, width: 1),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.primary,
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: primaryFontFamily,
            fontFamilyFallback: fontFallback,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(44, 44),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.primary,
        foregroundColor: palette.onPrimary,
        elevation: 2,
        focusElevation: 3,
        hoverElevation: 3,
        highlightElevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        extendedTextStyle: const TextStyle(
          fontFamily: primaryFontFamily,
          fontFamilyFallback: fontFallback,
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.pillInactiveFill,
        selectedColor: palette.primary,
        secondarySelectedColor: palette.primary,
        checkmarkColor: palette.onPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        labelStyle: TextStyle(
          fontFamily: primaryFontFamily,
          fontFamilyFallback: fontFallback,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: palette.pillInactiveText,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: primaryFontFamily,
          fontFamilyFallback: fontFallback,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: palette.onPrimary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide.none,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? palette.onPrimary
              : palette.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? palette.primary
              : palette.surfaceMuted;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? palette.primary
              : palette.controlBorder;
        }),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.executiveNavy,
        elevation: 2,
        contentTextStyle: const TextStyle(
          fontFamily: primaryFontFamily,
          fontFamilyFallback: fontFallback,
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
