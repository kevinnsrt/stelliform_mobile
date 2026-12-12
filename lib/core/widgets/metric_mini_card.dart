import 'package:flutter/material.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';

/// Compact KPI card with pastel rounded-square icon (`38x38`, `radius: 12`),
/// muted label above, and tabular-figures bold value below.
class MetricMiniCard extends StatelessWidget {
  const MetricMiniCard({
    required this.label,
    required this.value,
    required this.icon,
    super.key,
    this.iconColor,
    this.iconBackgroundColor,
    this.subtitle,
    this.badgeText,
    this.badgeColor,
    this.badgeBackgroundColor,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? iconColor;
  final Color? iconBackgroundColor;
  final String? subtitle;
  final String? badgeText;
  final Color? badgeColor;
  final Color? badgeBackgroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final fg = iconColor ?? palette.primary;
    final bg = iconBackgroundColor ?? palette.primarySoft;

    return AppSurfaceCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: fg),
              ),
              if (badgeText != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: StatusPillBadge(
                      label: badgeText!,
                      color: badgeColor ?? fg,
                      backgroundColor: badgeBackgroundColor ?? bg,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
              letterSpacing: -0.3,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: palette.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
