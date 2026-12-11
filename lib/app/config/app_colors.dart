import 'package:flutter/material.dart';

/// Semantic theme palette extension providing WCAG AA verified Light & Dark tokens.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  /// Creates an [AppPalette] for either Light or Dark mode.
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.primary,
    required this.onPrimary,
    required this.primaryDark,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.border,
    required this.controlBorder,
    required this.success,
    required this.onSuccess,
    required this.warning,
    required this.onWarning,
    required this.danger,
    required this.onDanger,
    required this.info,
    required this.onInfo,
    this.softAlpha = 0.12,
  });

  /// High-contrast industrial Light Mode palette (WCAG AA >= 4.5:1 text, >= 3:1 controls).
  static const AppPalette light = AppPalette(
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    surfaceMuted: AppColors.lightSurfaceMuted,
    primary: AppColors.lightPrimary,
    onPrimary: Colors.white,
    primaryDark: AppColors.lightPrimaryDark,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textMuted: Color(0xFF526071),
    border: AppColors.lightBorder,
    controlBorder: Color(0xFF64748B),
    success: Color(0xFF166534),
    onSuccess: Colors.white,
    warning: Color(0xFF92400E),
    onWarning: Colors.white,
    danger: Color(0xFFB91C1C),
    onDanger: Colors.white,
    info: Color(0xFF0369A1),
    onInfo: Colors.white,
    softAlpha: 0.12,
  );

  /// Deep obsidian Dark Mode palette (WCAG AA >= 4.5:1 text, >= 3:1 controls).
  static const AppPalette dark = AppPalette(
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    surfaceMuted: AppColors.darkSurfaceMuted,
    primary: AppColors.darkPrimary,
    onPrimary: Color(0xFF042F2E),
    primaryDark: AppColors.darkPrimaryDark,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textMuted: Color(0xFF94A3B8),
    border: AppColors.darkBorder,
    controlBorder: Color(0xFF64748B),
    success: Color(0xFF4ADE80),
    onSuccess: Color(0xFF052E16),
    warning: Color(0xFFFBBF24),
    onWarning: Color(0xFF451A03),
    danger: Color(0xFFFCA5A5),
    onDanger: Color(0xFF450A0A),
    info: Color(0xFF38BDF8),
    onInfo: Color(0xFF082F49),
    softAlpha: 0.14,
  );

  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color primary;
  final Color onPrimary;
  final Color primaryDark;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color border;
  final Color controlBorder;
  final Color success;
  final Color onSuccess;
  final Color warning;
  final Color onWarning;
  final Color danger;
  final Color onDanger;
  final Color info;
  final Color onInfo;
  final double softAlpha;

  /// Soft translucent fill for active primary highlights.
  Color get primarySoft => primary.withValues(alpha: softAlpha);

  /// Soft translucent fill for success badges.
  Color get successSoft => success.withValues(alpha: softAlpha);

  /// Soft translucent fill for warning badges.
  Color get warningSoft => warning.withValues(alpha: softAlpha);

  /// Soft translucent fill for danger alerts.
  Color get dangerSoft => danger.withValues(alpha: softAlpha);

  /// Soft translucent fill for informational banners.
  Color get infoSoft => info.withValues(alpha: softAlpha);

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? primary,
    Color? onPrimary,
    Color? primaryDark,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? border,
    Color? controlBorder,
    Color? success,
    Color? onSuccess,
    Color? warning,
    Color? onWarning,
    Color? danger,
    Color? onDanger,
    Color? info,
    Color? onInfo,
    double? softAlpha,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      primaryDark: primaryDark ?? this.primaryDark,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      border: border ?? this.border,
      controlBorder: controlBorder ?? this.controlBorder,
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      danger: danger ?? this.danger,
      onDanger: onDanger ?? this.onDanger,
      info: info ?? this.info,
      onInfo: onInfo ?? this.onInfo,
      softAlpha: softAlpha ?? this.softAlpha,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t) ?? background,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceMuted:
          Color.lerp(surfaceMuted, other.surfaceMuted, t) ?? surfaceMuted,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t) ?? primaryDark,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      border: Color.lerp(border, other.border, t) ?? border,
      controlBorder:
          Color.lerp(controlBorder, other.controlBorder, t) ?? controlBorder,
      success: Color.lerp(success, other.success, t) ?? success,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t) ?? onSuccess,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      onWarning: Color.lerp(onWarning, other.onWarning, t) ?? onWarning,
      danger: Color.lerp(danger, other.danger, t) ?? danger,
      onDanger: Color.lerp(onDanger, other.onDanger, t) ?? onDanger,
      info: Color.lerp(info, other.info, t) ?? info,
      onInfo: Color.lerp(onInfo, other.onInfo, t) ?? onInfo,
      softAlpha: softAlpha + (other.softAlpha - softAlpha) * t,
    );
  }
}

/// Brand and adaptive Light/Dark color tokens for Dobrak Mandiri ERP.
abstract final class AppColors {
  // Light Theme Palette
  static const Color lightBackground = Color(0xFFF6F8FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceMuted = Color(0xFFEEF2F6);
  static const Color lightPrimary = Color(0xFF0F766E);
  static const Color lightPrimaryDark = Color(0xFF115E59);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF334155);
  static const Color lightBorder = Color(0xFFCBD5E1);

  // Dark Theme Palette
  static const Color darkBackground = Color(0xFF0B0F17);
  static const Color darkSurface = Color(0xFF131B2B);
  static const Color darkSurfaceMuted = Color(0xFF1A2438);
  static const Color darkPrimary = Color(0xFF2DD4BF);
  static const Color darkPrimaryDark = Color(0xFF0F766E);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFFCBD5E1);
  static const Color darkBorder = Color(0xFF293548);

  // Shared semantic tokens for non-BuildContext models
  static const Color primary = lightPrimary;
  static const Color primaryDark = lightPrimaryDark;
  static const Color accent = lightPrimary;
  static const Color secondary = Color(0xFF115E59);
  static const Color background = lightBackground;
  static const Color surface = lightSurface;
  static const Color surfaceMuted = lightSurfaceMuted;
  static const Color border = lightBorder;
  static const Color textPrimary = lightTextPrimary;
  static const Color textSecondary = lightTextSecondary;
  static const Color textMuted = Color(0xFF526071);
  static const Color success = Color(0xFF166534);
  static const Color warning = Color(0xFF92400E);
  static const Color danger = Color(0xFFB91C1C);
  static const Color info = Color(0xFF0369A1);

  /// Returns the active [AppPalette] matching the current [ThemeData.brightness].
  static AppPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppPalette>() ??
        (theme.brightness == Brightness.dark
            ? AppPalette.dark
            : AppPalette.light);
  }
}
