import 'package:flutter/material.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';

/// Centered loading indicator with an explicit status message for screen readers.
class LoadingIndicator extends StatelessWidget {
  /// Creates a [LoadingIndicator].
  const LoadingIndicator({super.key, this.message, this.compact = false});

  /// Optional status caption displayed beneath the spinner.
  final String? message;

  /// Whether to render a compact inline spinner without vertical padding.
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

/// Structured tactical status badge using a 6px radius (non-pill) and 1px border.
class ErpStatusBadge extends StatelessWidget {
  /// Creates an [ErpStatusBadge].
  const ErpStatusBadge({
    required this.label,
    required this.color,
    super.key,
    this.backgroundColor,
    this.icon,
  });

  /// Status text displayed inside the badge.
  final String label;

  /// Foreground text, icon, and border base color (must meet >= 4.5:1 on background).
  final Color color;

  /// Optional soft translucent background fill.
  final Color? backgroundColor;

  /// Optional leading status glyph so feedback never relies on hue alone.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final bg =
        backgroundColor ?? color.withValues(alpha: palette.softAlpha);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.34)),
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
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Informative operational empty state naming the cause and offering a next action.
class ErpEmptyState extends StatelessWidget {
  /// Creates an [ErpEmptyState].
  const ErpEmptyState({
    required this.icon,
    required this.title,
    super.key,
    this.subtitle,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  /// Contextual icon relevant to the empty module.
  final IconData icon;

  /// Primary sentence explaining why the view is empty.
  final String title;

  /// Optional supporting guidance on what populates this view.
  final String? subtitle;

  /// Optional primary/secondary recovery button label.
  final String? actionLabel;

  /// Optional icon for the recovery button.
  final IconData? actionIcon;

  /// Callback executed when the recovery button is pressed.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: palette.surfaceMuted,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.border),
                  ),
                  child: Icon(icon, size: 22, color: palette.textSecondary),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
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
                      height: 1.4,
                    ),
                  ),
                ],
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: onAction,
                    icon: Icon(
                      actionIcon ?? Icons.refresh_rounded,
                      size: 17,
                    ),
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
  /// Creates an [ApiErrorBanner].
  const ApiErrorBanner({
    required this.message,
    super.key,
    this.onRetry,
    this.onDismiss,
  });

  /// Error description shown to the employee.
  final String message;

  /// Optional retry action callback.
  final VoidCallback? onRetry;

  /// Optional dismiss callback.
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.dangerSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.danger.withValues(alpha: 0.4)),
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
  /// Shows a floating SnackBar for [error] (or fallback [fallbackMessage]).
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

  /// Presents an error dialog for critical failures (timeouts, 401, 400, 500).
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
