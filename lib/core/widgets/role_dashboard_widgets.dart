import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/notifications/notification_controller.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';

/// Helper returning 1-2 uppercase initials from a full person or company name.
String buildAvatarInitials(String rawName) {
  final parts = rawName
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) return 'ST';
  if (parts.length == 1) {
    final w = parts.first;
    return w.substring(0, math.min(2, w.length)).toUpperCase();
  }
  return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
}

/// Executive greeting header (`"Halo, [Nama] 👋"`, role badge, today's date,
/// notification center button, and profile avatar).
class DashboardGreetingHeader extends StatelessWidget {
  const DashboardGreetingHeader({
    required this.user,
    super.key,
    this.notificationCount = 0,
    this.onNotificationsTap,
  });

  final AuthUser? user;
  final int notificationCount;
  final VoidCallback? onNotificationsTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final displayName = (user?.name.trim().isNotEmpty ?? false)
        ? user!.name.trim().split(' ').first
        : 'Rekan';
    final roleLabel = user?.roleLabel ?? user?.role.label ?? 'Staf';

    NotificationController? notifController;
    try {
      notifController = context.watch<NotificationController>();
    } on ProviderNotFoundException {
      notifController = null;
    }
    final unreadCount = notifController?.unreadCount ?? notificationCount;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Halo, $displayName 👋',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                      letterSpacing: -0.4,
                    ),
                  ),
                  StatusPillBadge(
                    label: roleLabel,
                    color: palette.primary,
                    backgroundColor: palette.primarySoft,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                DateFormatter.formatFullDate(DateTime.now()),
                style: TextStyle(
                  fontSize: 12,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: palette.surface,
              shape: CircleBorder(side: BorderSide(color: palette.border)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onNotificationsTap ??
                    () => _showNotificationCenterSheet(
                      context,
                      roleLabel: roleLabel,
                    ),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(
                    Icons.notifications_none_rounded,
                    size: 21,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ),
            if (unreadCount > 0)
              Positioned(
                right: 1,
                top: 1,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDC2626),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.surface, width: 1.5),
                  ),
                  child: Center(
                    child: Text(
                      unreadCount > 9 ? '9+' : '$unreadCount',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: 'Profil & Akun',
          child: Material(
            color: AppColors.executiveNavy,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => ErpNavPaths.go(context, ErpNavPaths.profile),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: Text(
                    buildAvatarInitials(user?.name ?? 'User'),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showNotificationCenterSheet(
    BuildContext context, {
    required String roleLabel,
  }) {
    final palette = AppColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        NotificationController? notifController;
        try {
          notifController = sheetContext.watch<NotificationController>();
        } on ProviderNotFoundException {
          notifController = null;
        }
        final items = notifController?.items ?? const <AppNotificationItem>[];
        final unreadCount = notifController?.unreadCount ?? 0;

        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.72,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Notifikasi Terbaru',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            StatusPillBadge(
                              label: roleLabel,
                              color: palette.primary,
                              backgroundColor: palette.primarySoft,
                            ),
                          ],
                        ),
                      ),
                      if (unreadCount > 0 && notifController != null)
                        TextButton(
                          onPressed: notifController.markAllAsRead,
                          child: const Text('Tandai semua dibaca'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: palette.primarySoft,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.notifications_off_outlined,
                                color: palette.primary,
                                size: 26,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Belum ada notifikasi untuk $roleLabel',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Pembaruan operasional dan pesan masuk akan muncul di sini.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, index) {
                          final item = items[index];
                          final catColor = item.category.colorFor(palette);
                          final catBg = item.category.softColorFor(palette);
                          return Material(
                            color: item.isRead
                                ? palette.surface
                                : palette.primarySoft.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                notifController?.markAsRead(item.id);
                                Navigator.of(sheetContext).pop();
                                context.go(item.targetRoute);
                              },
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: palette.border),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: catBg,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        item.category.icon,
                                        color: catColor,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  item.title,
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: palette.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                _formatRelativeTime(
                                                  item.createdAt,
                                                ),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: palette.textMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            item.body,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: palette.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!item.isRead) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        width: 8,
                                        height: 8,
                                        margin: const EdgeInsets.only(top: 5),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFDC2626),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatRelativeTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);
    if (diff.inMinutes < 2) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
    final isToday =
        now.year == time.year && now.month == time.month && now.day == time.day;
    if (isToday) return 'Hari ini';
    return DateFormatter.formatFullDate(time);
  }
}

/// Primary executive summary card with a `#5B5CE6` radial progress ring on the left
/// and operational breakdown metrics on the right.
class RadialSummaryCard extends StatelessWidget {
  const RadialSummaryCard({
    required this.progress,
    required this.title,
    required this.headlineValue,
    required this.subtitle,
    super.key,
    this.progressLabel,
    this.statusBadgeText,
    this.useExecutiveDark = false,
  });

  final double progress;
  final String title;
  final String headlineValue;
  final String subtitle;
  final String? progressLabel;
  final String? statusBadgeText;
  final bool useExecutiveDark;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final clamped = progress.clamp(0.0, 1.0);
    final percentText = progressLabel ?? '${(clamped * 100).round()}%';

    final cardBg = useExecutiveDark ? palette.executiveNavy : palette.surface;
    final titleColor = useExecutiveDark
        ? const Color(0xFFCBD5E1)
        : palette.textSecondary;
    final valueColor = useExecutiveDark ? Colors.white : palette.textPrimary;
    final subColor = useExecutiveDark
        ? const Color(0xFFCBD5E1)
        : palette.textSecondary;

    return AppSurfaceCard(
      backgroundColor: cardBg,
      borderColor: useExecutiveDark ? palette.executiveSlate : palette.border,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          SizedBox(
            width: 74,
            height: 74,
            child: CustomPaint(
              painter: _RadialRingPainter(
                progress: clamped,
                activeColor: const Color(0xFF5B5CE6),
                trackColor: useExecutiveDark
                    ? palette.executiveSlate
                    : palette.pillInactiveFill,
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      percentText,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: valueColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: titleColor,
                        ),
                      ),
                    ),
                    if (statusBadgeText != null) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: StatusPillBadge(
                          label: statusBadgeText!,
                          color: useExecutiveDark
                              ? Colors.white
                              : palette.primary,
                          backgroundColor: useExecutiveDark
                              ? palette.executiveSlate
                              : palette.primarySoft,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  headlineValue,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: valueColor,
                    letterSpacing: -0.3,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: subColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RadialRingPainter extends CustomPainter {
  const _RadialRingPainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
  });

  final double progress;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 7.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;
    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RadialRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.trackColor != trackColor;
}

/// Descriptor for a circular pastel quick action button (`48x48`).
class QuickActionItem {
  const QuickActionItem({
    required this.label,
    required this.icon,
    required this.onTap,
    this.iconColor,
    this.backgroundColor,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color? iconColor;
  final Color? backgroundColor;
}

/// Row of 4 circular pastel quick action buttons (`48x48`) with short labels below.
class QuickActionCirclesRow extends StatelessWidget {
  const QuickActionCirclesRow({required this.items, super.key});

  final List<QuickActionItem> items;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);

    return AppSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: items[i].onTap,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: items[i].backgroundColor ?? palette.primarySoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          items[i].icon,
                          size: 22,
                          color: items[i].iconColor ?? palette.primary,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        items[i].label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Compact operational activity/task card with left status indicator, title,
/// accurate local timestamp, and right status pill badge.
class ActivityTaskCard extends StatelessWidget {
  const ActivityTaskCard({
    required this.title,
    required this.subtitle,
    required this.statusLabel,
    required this.statusColor,
    super.key,
    this.statusBackgroundColor,
    this.icon,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final String statusLabel;
  final Color statusColor;
  final Color? statusBackgroundColor;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final bg = statusBackgroundColor ?? statusColor.withValues(alpha: 0.12);

    return AppSurfaceCard(
      padding: const EdgeInsets.all(14),
      accentStripeColor: statusColor,
      onTap: onTap,
      child: Row(
        children: [
          if (icon != null) ...[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 19, color: statusColor),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 132),
              child: StatusPillBadge(
                label: statusLabel,
                color: statusColor,
                backgroundColor: bg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Smooth Indigo cubic-bezier line & area chart for revenue/expense trends.
class SmoothTrendAreaChart extends StatelessWidget {
  const SmoothTrendAreaChart({
    required this.labels,
    required this.primarySeries,
    super.key,
    this.secondarySeries,
    this.height = 148,
  });

  final List<String> labels;
  final List<double> primarySeries;
  final List<double>? secondarySeries;
  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    if (primarySeries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'Belum ada data tren pada periode ini.',
          style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _SmoothAreaPainter(
              primary: primarySeries,
              secondary: secondarySeries,
              primaryColor: palette.primary,
              secondaryColor: palette.controlBorder,
              gridColor: palette.border,
            ),
          ),
        ),
        if (labels.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: labels
                .map(
                  (label) => Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                )
                .toList(growable: false),
          ),
        ],
      ],
    );
  }
}

class _SmoothAreaPainter extends CustomPainter {
  const _SmoothAreaPainter({
    required this.primary,
    required this.primaryColor,
    required this.secondaryColor,
    required this.gridColor,
    this.secondary,
  });

  final List<double> primary;
  final List<double>? secondary;
  final Color primaryColor;
  final Color secondaryColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final y = (size.height - 12) * (i / 2) + 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    double maxVal = 1;
    for (final v in primary) {
      if (v > maxVal) maxVal = v;
    }
    if (secondary != null) {
      for (final v in secondary!) {
        if (v > maxVal) maxVal = v;
      }
    }

    if (secondary != null && secondary!.isNotEmpty) {
      _drawSeries(
        canvas,
        size,
        values: secondary!,
        maxVal: maxVal,
        color: secondaryColor,
        fillArea: false,
      );
    }

    _drawSeries(
      canvas,
      size,
      values: primary,
      maxVal: maxVal,
      color: primaryColor,
      fillArea: true,
    );
  }

  void _drawSeries(
    Canvas canvas,
    Size size, {
    required List<double> values,
    required double maxVal,
    required Color color,
    required bool fillArea,
  }) {
    final topPad = 10.0;
    final bottomPad = 10.0;
    final usableH = math.max(1.0, size.height - topPad - bottomPad);
    final count = values.length;

    final pts = <Offset>[];
    for (var i = 0; i < count; i++) {
      final x = count == 1 ? size.width / 2 : (size.width * i / (count - 1));
      final norm = (values[i].clamp(0.0, maxVal)) / maxVal;
      final y = topPad + usableH * (1 - norm);
      pts.add(Offset(x, y));
    }

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    if (fillArea && pts.length > 1) {
      final fillPath = Path.from(path)
        ..lineTo(pts.last.dx, size.height)
        ..lineTo(pts.first.dx, size.height)
        ..close();
      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.24),
            color.withValues(alpha: 0.01),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawPath(fillPath, fillPaint);
    }

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = fillArea ? 2.8 : 1.8
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, strokePaint);

    if (fillArea) {
      final dotFill = Paint()..color = Colors.white;
      final dotStroke = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4;
      for (final p in pts) {
        canvas.drawCircle(p, 3.8, dotFill);
        canvas.drawCircle(p, 3.8, dotStroke);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SmoothAreaPainter oldDelegate) =>
      oldDelegate.primary != primary || oldDelegate.secondary != secondary;
}

/// Segment entry for [DonutCompositionChart].
class DonutChartSegment {
  const DonutChartSegment({
    required this.label,
    required this.value,
    required this.formattedValue,
    required this.color,
  });

  final String label;
  final double value;
  final String formattedValue;
  final Color color;
}

/// Ring/donut composition chart with percentage legend rendered alongside.
class DonutCompositionChart extends StatelessWidget {
  const DonutCompositionChart({
    required this.segments,
    required this.centerLabel,
    super.key,
  });

  final List<DonutChartSegment> segments;
  final String centerLabel;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final total = segments.fold<double>(
      0,
      (sum, s) => sum + (s.value > 0 ? s.value : 0),
    );

    return Row(
      children: [
        SizedBox(
          width: 112,
          height: 112,
          child: CustomPaint(
            painter: _DonutPainter(
              segments: segments,
              total: total,
              emptyTrackColor: palette.pillInactiveFill,
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Text(
                  centerLabel,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: segments.map((seg) {
              final pct = total > 0
                  ? ((seg.value.clamp(0, total) / total) * 100)
                  : 0.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: seg.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            seg.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          Text(
                            seg.formattedValue,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.textSecondary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${pct.toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              );
            }).toList(growable: false),
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.segments,
    required this.total,
    required this.emptyTrackColor,
  });

  final List<DonutChartSegment> segments;
  final double total;
  final Color emptyTrackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = emptyTrackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, trackPaint);

    if (total <= 0) return;

    var startAngle = -math.pi / 2;
    for (final seg in segments) {
      if (seg.value <= 0) continue;
      final sweep = (seg.value / total) * 2 * math.pi;
      final paint = Paint()
        ..color = seg.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, math.max(0.02, sweep - 0.03), false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.total != total || oldDelegate.segments != segments;
}
