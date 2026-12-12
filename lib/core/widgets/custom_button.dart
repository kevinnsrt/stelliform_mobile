import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/theme_controller.dart';

/// Visual variant supported by [CustomButton].
enum CustomButtonVariant { primary, executive, secondary, outline, danger }

/// Reusable ERP action button aligned with executive Light & Dark themes.
class CustomButton extends StatelessWidget {
  const CustomButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.isLoading = false,
    this.isFullWidth = true,
    this.variant = CustomButtonVariant.primary,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool isFullWidth;
  final CustomButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final effectiveOnPressed = isLoading ? null : onPressed;
    final spinnerColor = switch (variant) {
      CustomButtonVariant.primary => palette.onPrimary,
      CustomButtonVariant.executive => Colors.white,
      CustomButtonVariant.danger => palette.onDanger,
      CustomButtonVariant.outline ||
      CustomButtonVariant.secondary => palette.primary,
    };

    final Widget child = isLoading
        ? Semantics(
            label: 'Memproses $label',
            child: SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                valueColor: AlwaysStoppedAnimation<Color>(spinnerColor),
              ),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );

    final Widget button = switch (variant) {
      CustomButtonVariant.outline => OutlinedButton(
        onPressed: effectiveOnPressed,
        style: OutlinedButton.styleFrom(shape: shape),
        child: child,
      ),
      CustomButtonVariant.primary => ElevatedButton(
        onPressed: effectiveOnPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: shape,
        ),
        child: child,
      ),
      CustomButtonVariant.executive => ElevatedButton(
        onPressed: effectiveOnPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.executiveNavy,
          foregroundColor: Colors.white,
          disabledBackgroundColor: palette.surfaceMuted,
          disabledForegroundColor: palette.textMuted,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: shape,
        ),
        child: child,
      ),
      CustomButtonVariant.secondary => ElevatedButton(
        onPressed: effectiveOnPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.pillInactiveFill,
          foregroundColor: palette.textPrimary,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: shape,
        ),
        child: child,
      ),
      CustomButtonVariant.danger => ElevatedButton(
        onPressed: effectiveOnPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.danger,
          foregroundColor: palette.onDanger,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: shape,
        ),
        child: child,
      ),
    };

    if (!isFullWidth) {
      return button;
    }

    return SizedBox(width: double.infinity, child: button);
  }
}

/// Sun/Moon icon button toggling Light and Dark themes with accessible tooltip.
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    final themeController = context.watch<ThemeController?>();
    if (themeController == null) {
      return const SizedBox.shrink();
    }
    final isDark = themeController.isDarkMode;
    final palette = AppColors.of(context);

    return IconButton(
      key: const ValueKey('theme_toggle_button'),
      tooltip: isDark ? 'Beralih ke Mode Terang' : 'Beralih ke Mode Gelap',
      onPressed: themeController.toggleTheme,
      icon: Icon(
        isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
        color: color ?? palette.textPrimary,
        size: 20,
      ),
    );
  }
}
