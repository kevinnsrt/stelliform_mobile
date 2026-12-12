import 'package:flutter/material.dart';

/// Semantic theme palette extension providing WCAG AA verified Light & Dark tokens.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  /// Creates an [AppPalette] for either Light or Dark mode.
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.searchFill,
    required this.pillInactiveFill,
    required this.pillInactiveText,
    required this.executiveNavy,
    required this.executiveSlate,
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
    required this.successBg,
    required this.successIcon,
    required this.warning,
    required this.onWarning,
    required this.warningBg,
    required this.warningIcon,
    required this.danger,
    required this.onDanger,
    required this.dangerBg,
    required this.dangerIcon,
    required this.info,
    required this.onInfo,
    required this.infoBg,
    required this.infoIcon,
    this.softAlpha = 0.08,
    this.hasSoftShadow = true,
  });

  /// Modern executive Light Mode palette (Cool Off-White + Vibrant Indigo + Deep Midnight Navy).
  static const AppPalette light = AppPalette(
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    surfaceMuted: AppColors.lightSurfaceMuted,
    searchFill: AppColors.searchFill,
    pillInactiveFill: AppColors.pillInactiveFill,
    pillInactiveText: Color(0xFF4B5563),
    executiveNavy: AppColors.executiveNavy,
    executiveSlate: AppColors.executiveSlate,
    primary: AppColors.lightPrimary,
    onPrimary: Colors.white,
    primaryDark: AppColors.lightPrimaryDark,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textMuted: Color(0xFF525866),
    border: AppColors.lightBorder,
    controlBorder: Color(0xFF64748B),
    success: Color(0xFF047857),
    onSuccess: Colors.white,
    successBg: AppColors.pastelSuccessBg,
    successIcon: AppColors.pastelSuccessText,
    warning: Color(0xFFB45309),
    onWarning: Colors.white,
    warningBg: AppColors.pastelWarningBg,
    warningIcon: AppColors.pastelWarningText,
    danger: Color(0xFFB91C1C),
    onDanger: Colors.white,
    dangerBg: AppColors.pastelDangerBg,
    dangerIcon: AppColors.pastelDangerText,
    info: AppColors.pastelInfoText,
    onInfo: Colors.white,
    infoBg: AppColors.pastelInfoBg,
    infoIcon: AppColors.pastelInfoText,
    softAlpha: 0.08,
    hasSoftShadow: true,
  );

  /// Deep Midnight Navy Dark Mode palette (WCAG AA >= 4.5:1 text, >= 3:1 controls).
  static const AppPalette dark = AppPalette(
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    surfaceMuted: AppColors.darkSurfaceMuted,
    searchFill: Color(0xFF1E2740),
    pillInactiveFill: Color(0xFF1E2740),
    pillInactiveText: Color(0xFFCBD5E1),
    executiveNavy: Color(0xFF0B1020),
    executiveSlate: Color(0xFF161F36),
    primary: AppColors.darkPrimary,
    onPrimary: Color(0xFF0F1424),
    primaryDark: AppColors.darkPrimaryDark,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textMuted: Color(0xFFA3B1C6),
    border: AppColors.darkBorder,
    controlBorder: Color(0xFF64748B),
    success: Color(0xFF34D399),
    onSuccess: Color(0xFF052E16),
    successBg: Color(0xFF063B27),
    successIcon: Color(0xFF34D399),
    warning: Color(0xFFFBBF24),
    onWarning: Color(0xFF451A03),
    warningBg: Color(0xFF3F2707),
    warningIcon: Color(0xFFFBBF24),
    danger: Color(0xFFFCA5A5),
    onDanger: Color(0xFF450A0A),
    dangerBg: Color(0xFF451218),
    dangerIcon: Color(0xFFFCA5A5),
    info: Color(0xFF60A5FA),
    onInfo: Color(0xFF082F49),
    infoBg: Color(0xFF102A52),
    infoIcon: Color(0xFF60A5FA),
    softAlpha: 0.14,
    hasSoftShadow: false,
  );

  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color searchFill;
  final Color pillInactiveFill;
  final Color pillInactiveText;
  final Color executiveNavy;
  final Color executiveSlate;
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
  final Color successBg;
  final Color successIcon;
  final Color warning;
  final Color onWarning;
  final Color warningBg;
  final Color warningIcon;
  final Color danger;
  final Color onDanger;
  final Color dangerBg;
  final Color dangerIcon;
  final Color info;
  final Color onInfo;
  final Color infoBg;
  final Color infoIcon;
  final double softAlpha;
  final bool hasSoftShadow;

  /// Soft translucent fill for active primary highlights (WCAG AA safe with [primary]).
  Color get primarySoft => primary.withValues(alpha: softAlpha);

  /// Soft pastel fill for success badges and icon containers.
  Color get successSoft => successBg;

  /// Soft pastel fill for warning badges and icon containers.
  Color get warningSoft => warningBg;

  /// Soft pastel fill for danger alerts and icon containers.
  Color get dangerSoft => dangerBg;

  /// Soft pastel fill for informational banners and icon containers.
  Color get infoSoft => infoBg;

  /// Ultra-soft card elevation shadow in Light Mode, omitted in Dark Mode.
  List<BoxShadow> get cardShadows =>
      hasSoftShadow ? const [AppColors.softCardShadow] : const [];

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? searchFill,
    Color? pillInactiveFill,
    Color? pillInactiveText,
    Color? executiveNavy,
    Color? executiveSlate,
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
    Color? successBg,
    Color? successIcon,
    Color? warning,
    Color? onWarning,
    Color? warningBg,
    Color? warningIcon,
    Color? danger,
    Color? onDanger,
    Color? dangerBg,
    Color? dangerIcon,
    Color? info,
    Color? onInfo,
    Color? infoBg,
    Color? infoIcon,
    double? softAlpha,
    bool? hasSoftShadow,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      searchFill: searchFill ?? this.searchFill,
      pillInactiveFill: pillInactiveFill ?? this.pillInactiveFill,
      pillInactiveText: pillInactiveText ?? this.pillInactiveText,
      executiveNavy: executiveNavy ?? this.executiveNavy,
      executiveSlate: executiveSlate ?? this.executiveSlate,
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
      successBg: successBg ?? this.successBg,
      successIcon: successIcon ?? this.successIcon,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningBg: warningBg ?? this.warningBg,
      warningIcon: warningIcon ?? this.warningIcon,
      danger: danger ?? this.danger,
      onDanger: onDanger ?? this.onDanger,
      dangerBg: dangerBg ?? this.dangerBg,
      dangerIcon: dangerIcon ?? this.dangerIcon,
      info: info ?? this.info,
      onInfo: onInfo ?? this.onInfo,
      infoBg: infoBg ?? this.infoBg,
      infoIcon: infoIcon ?? this.infoIcon,
      softAlpha: softAlpha ?? this.softAlpha,
      hasSoftShadow: hasSoftShadow ?? this.hasSoftShadow,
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
      searchFill: Color.lerp(searchFill, other.searchFill, t) ?? searchFill,
      pillInactiveFill:
          Color.lerp(pillInactiveFill, other.pillInactiveFill, t) ??
          pillInactiveFill,
      pillInactiveText:
          Color.lerp(pillInactiveText, other.pillInactiveText, t) ??
          pillInactiveText,
      executiveNavy:
          Color.lerp(executiveNavy, other.executiveNavy, t) ?? executiveNavy,
      executiveSlate:
          Color.lerp(executiveSlate, other.executiveSlate, t) ?? executiveSlate,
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
      successBg: Color.lerp(successBg, other.successBg, t) ?? successBg,
      successIcon: Color.lerp(successIcon, other.successIcon, t) ?? successIcon,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      onWarning: Color.lerp(onWarning, other.onWarning, t) ?? onWarning,
      warningBg: Color.lerp(warningBg, other.warningBg, t) ?? warningBg,
      warningIcon: Color.lerp(warningIcon, other.warningIcon, t) ?? warningIcon,
      danger: Color.lerp(danger, other.danger, t) ?? danger,
      onDanger: Color.lerp(onDanger, other.onDanger, t) ?? onDanger,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t) ?? dangerBg,
      dangerIcon: Color.lerp(dangerIcon, other.dangerIcon, t) ?? dangerIcon,
      info: Color.lerp(info, other.info, t) ?? info,
      onInfo: Color.lerp(onInfo, other.onInfo, t) ?? onInfo,
      infoBg: Color.lerp(infoBg, other.infoBg, t) ?? infoBg,
      infoIcon: Color.lerp(infoIcon, other.infoIcon, t) ?? infoIcon,
      softAlpha: softAlpha + (other.softAlpha - softAlpha) * t,
      hasSoftShadow: t < 0.5 ? hasSoftShadow : other.hasSoftShadow,
    );
  }
}

/// Executive ERP color tokens for Stelliform / Dobrak Mandiri Mobile.
abstract final class AppColors {
  // Light Theme Core Tokens
  static const Color lightBackground = Color(0xFFF7F8FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceMuted = Color(0xFFF6F7FB);
  static const Color lightPrimary = Color(0xFF5B5CE6);
  static const Color lightPrimaryDark = Color(0xFF4344C9);
  static const Color indigoSoft = Color(0xFFEDEEFC);
  static const Color executiveNavy = Color(0xFF131A2E);
  static const Color executiveSlate = Color(0xFF1E2942);
  static const Color lightTextPrimary = Color(0xFF111827);
  static const Color lightTextSecondary = Color(0xFF6B7280);
  static const Color lightBorder = Color(0xFFEAEEF6);
  static const Color searchFill = Color(0xFFF1F3F9);
  static const Color pillInactiveFill = Color(0xFFEFF1F8);

  // Semantic Pastel Accents
  static const Color pastelSuccessText = Color(0xFF059669);
  static const Color pastelSuccessBg = Color(0xFFECFDF5);
  static const Color pastelInfoText = Color(0xFF2563EB);
  static const Color pastelInfoBg = Color(0xFFEFF6FF);
  static const Color pastelWarningText = Color(0xFFD97706);
  static const Color pastelWarningBg = Color(0xFFFFFBEB);
  static const Color pastelDangerText = Color(0xFFDC2626);
  static const Color pastelDangerBg = Color(0xFFFEF2F2);

  static const BoxShadow softCardShadow = BoxShadow(
    color: Color(0x0A141933),
    blurRadius: 16,
    offset: Offset(0, 4),
  );

  // Dark Theme Core Tokens
  static const Color darkBackground = Color(0xFF0F1424);
  static const Color darkSurface = Color(0xFF161D31);
  static const Color darkSurfaceMuted = Color(0xFF1E2740);
  static const Color darkPrimary = Color(0xFF818CF8);
  static const Color darkPrimaryDark = Color(0xFF5B5CE6);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFFCBD5E1);
  static const Color darkBorder = Color(0xFF26314D);

  // Shared semantic tokens for non-BuildContext models
  static const Color primary = lightPrimary;
  static const Color primaryDark = lightPrimaryDark;
  static const Color accent = lightPrimary;
  static const Color secondary = executiveNavy;
  static const Color background = lightBackground;
  static const Color surface = lightSurface;
  static const Color surfaceMuted = lightSurfaceMuted;
  static const Color border = lightBorder;
  static const Color textPrimary = lightTextPrimary;
  static const Color textSecondary = lightTextSecondary;
  static const Color textMuted = Color(0xFF525866);
  static const Color success = Color(0xFF047857);
  static const Color warning = Color(0xFFB45309);
  static const Color danger = Color(0xFFB91C1C);
  static const Color info = pastelInfoText;

  /// Returns the active [AppPalette] matching the current [ThemeData.brightness].
  static AppPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppPalette>() ??
        (theme.brightness == Brightness.dark
            ? AppPalette.dark
            : AppPalette.light);
  }
}
