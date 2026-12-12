import 'package:flutter/material.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';

/// Centered loading indicator with an explicit status message for screen readers.
class LoadingIndicator extends StatelessWidget {
  const LoadingIndicator({super.key, this.message, this.compact = false});

  final String? message;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final effectiveLabel = message ?? 'Memuat data operasional...';
    final content = Semantics(
      label: effectiveLabel,
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: palette.primary,
            ),
          ),
          if (message != null || !compact) ...[
            const SizedBox(height: 12),
            Text(
              effectiveLabel,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: palette.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );

    if (compact) {
      return content;
    }

    return Center(
      child: Padding(padding: const EdgeInsets.all(24), child: content),
    );
  }
}

/// Backward-compatible alias delegating to [StatusPillBadge].
class ErpStatusBadge extends StatelessWidget {
  const ErpStatusBadge({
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
    return StatusPillBadge(
      label: label,
      color: color,
      backgroundColor: backgroundColor,
      icon: icon,
    );
  }
}

/// Informative operational empty state naming the cause and offering a next action.
class ErpEmptyState extends StatelessWidget {
  const ErpEmptyState({
    required this.icon,
    required this.title,
    super.key,
    this.subtitle,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: AppSurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: palette.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, size: 23, color: palette.primary),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    subtitle!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: palette.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ],
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: onAction,
                    icon: Icon(actionIcon ?? Icons.refresh_rounded, size: 17),
                    label: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Inline dismissible or retryable API error banner for ERP screens.
class ApiErrorBanner extends StatelessWidget {
  const ApiErrorBanner({
    required this.message,
    super.key,
    this.onRetry,
    this.onDismiss,
  });

  final String message;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.dangerSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(Icons.error_outline_rounded, color: palette.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: palette.danger,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: palette.danger,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Coba Lagi'),
            ),
          if (onDismiss != null)
            IconButton(
              tooltip: 'Tutup pesan galat',
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.close_rounded, size: 18, color: palette.danger),
              onPressed: onDismiss,
            ),
        ],
      ),
    );
  }
}

/// Shared UI feedback helpers for displaying HTTP & timeout errors consistently.
abstract final class ApiErrorFeedback {
  static void showSnackBar(
    BuildContext context,
    Object? error, {
    String fallbackMessage = 'Terjadi kesalahan saat memproses permintaan.',
    VoidCallback? onRetry,
  }) {
    final palette = AppColors.of(context);
    final message = error is ApiException
        ? error.detailedMessage
        : (error?.toString() ?? fallbackMessage);

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: palette.danger,
        content: Text(
          message,
          style: TextStyle(
            color: palette.onDanger,
            fontWeight: FontWeight.w600,
          ),
        ),
        action: onRetry != null
            ? SnackBarAction(
                label: 'Ulangi',
                textColor: palette.onDanger,
                onPressed: onRetry,
              )
            : null,
      ),
    );
  }

  static Future<void> showErrorDialog(
    BuildContext context, {
    required Object error,
    VoidCallback? onRetry,
  }) {
    final palette = AppColors.of(context);
    final title = error is ApiException
        ? error.dialogTitle
        : 'Terjadi Kesalahan';
    final message = error is ApiException
        ? error.detailedMessage
        : error.toString();

    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          Icons.warning_amber_rounded,
          color: palette.danger,
          size: 34,
        ),
        title: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.5, color: palette.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
          if (onRetry != null)
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                onRetry();
              },
              child: const Text('Coba Lagi'),
            ),
        ],
      ),
    );
  }
}
