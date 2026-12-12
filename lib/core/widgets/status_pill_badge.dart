import 'package:flutter/material.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';

/// Overflow-safe capsule status badge (`borderRadius: 999`) with soft pastel fill
/// and single-line bold typography.
class StatusPillBadge extends StatelessWidget {
  const StatusPillBadge({
    required this.label,
    required this.color,
    super.key,
    this.backgroundColor,
    this.icon,
  });

  final String label;
  final Color color;
  final Color? backgroundColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final bg = backgroundColor ?? _resolvePastelBackground(palette, color);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
                letterSpacing: 0.05,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _resolvePastelBackground(AppPalette palette, Color fg) {
    if (fg == palette.success || fg == palette.successIcon) {
      return palette.successBg;
    }
    if (fg == palette.info || fg == palette.infoIcon) {
      return palette.infoBg;
    }
    if (fg == palette.warning || fg == palette.warningIcon) {
      return palette.warningBg;
    }
    if (fg == palette.danger || fg == palette.dangerIcon) {
      return palette.dangerBg;
    }
    if (fg == palette.primary) {
      return palette.primarySoft;
    }
    return fg.withValues(alpha: 0.12);
  }
}
