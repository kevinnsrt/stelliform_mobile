import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';
import 'package:stelliform_mobile/features/scm/data/scm_models.dart';
import 'package:stelliform_mobile/features/scm/presentation/widgets/delivery_pod_sheet.dart';

/// Bottom sheet showing delivery details, framed Proof of Delivery (POD) photo
/// and signature preview cards when `DELIVERED`, and Finance verification action.
class DeliveryDetailSheet extends StatelessWidget {
  const DeliveryDetailSheet({required this.order, super.key});

  final DeliveryOrder order;

  static Future<void> show(BuildContext context, DeliveryOrder order) {
    final palette = AppColors.of(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => DeliveryDetailSheet(order: order),
    );
  }

  static String? resolveMediaUrl(String? rawPath) {
    final path = rawPath?.trim();
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final origin = Uri.parse(ApiEndpoints.baseUrl).origin;
    if (path.startsWith('/')) {
      return '$origin$path';
    }
    return '$origin/storage/$path';
  }

  Future<void> _verify(BuildContext context, DeliveryOrder current) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Verifikasi Pengantaran?'),
        content: Text(
          'Pastikan bukti foto & tanda tangan untuk ${current.suratJalanNumber} sudah sesuai.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Verifikasi'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final scm = context.read<ScmController>();
    final ok = await scm.verifyDeliveryIncentive(current.id);
    if (!context.mounted) return;
    if (!ok) {
      ApiErrorFeedback.showSnackBar(
        context,
        scm.lastException ?? scm.errorMessage,
        fallbackMessage: 'Gagal memverifikasi pengantaran.',
      );
      return;
    }
    final palette = AppColors.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: palette.success,
          content: Text(
            'Pengantaran ${current.suratJalanNumber} & insentif terverifikasi.',
            style: TextStyle(
              color: palette.onSuccess,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
  }

  void _openZoomDialog(
    BuildContext context, {
    required String title,
    Uint8List? bytes,
    String? url,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(title),
            leading: IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: bytes != null
                  ? Image.memory(bytes, fit: BoxFit.contain)
                  : Image.network(
                      url!,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 48,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final scm = context.watch<ScmController>();
    final role = context.watch<AuthController>().currentRole;
    final current = scm.deliveries.firstWhere(
      (d) => d.id == order.id,
      orElse: () => order,
    );
    final isDelivered = current.status == DeliveryStatus.delivered;
    final isFinance = role == UserRole.finance;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.84,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: palette.border,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            current.suratJalanNumber,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: palette.textPrimary,
                            ),
                          ),
                          if (current.invoiceNumber.isNotEmpty)
                            Text(
                              current.invoiceNumber,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: palette.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: StatusPillBadge(
                        label: current.isFinanceVerified
                            ? 'Terverifikasi'
                            : current.status.label,
                        icon: current.isFinanceVerified
                            ? Icons.verified_rounded
                            : current.status.icon,
                        color: current.isFinanceVerified
                            ? palette.success
                            : current.status.colorFor(palette),
                        backgroundColor: current.isFinanceVerified
                            ? palette.successBg
                            : current.status.softColorFor(palette),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Tutup detail pengiriman',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  title: 'Informasi Pengiriman',
                  children: [
                    _InfoRow('Pelanggan', current.customerName),
                    _InfoRow(
                      'Nama Penerima',
                      (current.receiverName?.trim().isNotEmpty ?? false)
                          ? current.receiverName!
                          : current.customerName,
                    ),
                    _InfoRow('Telepon', current.customerPhone),
                    _InfoRow('Alamat Tujuan', current.destinationAddress),
                    _InfoRow(
                      'Kurir / Pengirim',
                      current.driverId == null
                          ? 'Belum diambil'
                          : current.driverName,
                    ),
                    _InfoRow(
                      'Dijadwalkan',
                      DateFormatter.formatDateTime(current.scheduledAt),
                    ),
                    if (current.dispatchedAt != null)
                      _InfoRow(
                        'Berangkat',
                        DateFormatter.formatDateTime(current.dispatchedAt!),
                      ),
                    if (current.shippingCost > 0)
                      _InfoRow(
                        'Biaya Angkut',
                        CurrencyFormatter.formatIdr(current.shippingCost),
                      ),
                    if (current.incentiveAmount > 0)
                      _InfoRow(
                        'Insentif Pengirim',
                        CurrencyFormatter.formatIdr(current.incentiveAmount),
                      ),
                    if (current.notes != null &&
                        current.notes!.trim().isNotEmpty)
                      _InfoRow('Catatan', current.notes!),
                  ],
                ),
                const SizedBox(height: 12),
                _SectionCard(
                  title: 'Daftar Barang (${current.items.length})',
                  children: current.items.isEmpty
                      ? [
                          Text(
                            'Tidak ada rincian barang.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.textSecondary,
                            ),
                          ),
                        ]
                      : current.items
                            .map(
                              (item) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.productName,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w500,
                                          color: palette.textPrimary,
                                        ),
                                      ),
                                    ),
                                    StatusPillBadge(
                                      label: item.quantityLabel,
                                      color: palette.primary,
                                      backgroundColor: palette.primarySoft,
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(growable: false),
                ),
                if (isDelivered) ...[
                  const SizedBox(height: 12),
                  _SectionCard(
                    title: 'Bukti Pengantaran (Proof of Delivery)',
                    children: [
                      _InfoRow(
                        'Nama Penerima',
                        (current.receiverName?.trim().isNotEmpty ?? false)
                            ? current.receiverName!
                            : current.customerName,
                      ),
                      _InfoRow(
                        'Waktu Diterima',
                        current.deliveredAt != null
                            ? DateFormatter.formatDateTime(current.deliveredAt!)
                            : '-',
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Foto Bukti Pengantaran (Tap untuk perbesar)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _PodImagePreview(
                        key: const ValueKey('pod_photo_preview'),
                        bytes: current.proofPhotoBytes,
                        imageUrl: resolveMediaUrl(current.proofPhotoPath),
                        emptyLabel: 'Foto bukti pengantaran belum tersedia.',
                        height: 184,
                        onZoom: (bytes, url) => _openZoomDialog(
                          context,
                          title: 'Foto Bukti Pengantaran',
                          bytes: bytes,
                          url: url,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Tanda Tangan Penerima (TTD)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _PodImagePreview(
                        key: const ValueKey('pod_signature_preview'),
                        bytes: current.signatureBytes,
                        imageUrl: resolveMediaUrl(current.signaturePath),
                        emptyLabel: 'Tanda tangan penerima belum tersedia.',
                        height: 136,
                        backgroundColor: Colors.white,
                        fit: BoxFit.contain,
                        onZoom: (bytes, url) => _openZoomDialog(
                          context,
                          title: 'Tanda Tangan Penerima',
                          bytes: bytes,
                          url: url,
                        ),
                      ),
                    ],
                  ),
                ],
                if (isFinance && isDelivered) ...[
                  const SizedBox(height: 16),
                  if (current.isFinanceVerified)
                    Container(
                      key: ValueKey('delivery_verified_badge_${current.id}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: palette.successBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: palette.success.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            color: palette.success,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Pengantaran & Insentif Terverifikasi Finance',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: palette.success,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    CustomButton(
                      key: ValueKey('finance_verify_delivery_${current.id}'),
                      label: 'Verifikasi Pengantaran / Insentif',
                      icon: Icons.verified_user_rounded,
                      variant: CustomButtonVariant.executive,
                      isLoading: scm.isSubmitting,
                      onPressed: scm.isSubmitting
                          ? null
                          : () => _verify(context, current),
                    ),
                ],
                if (!isFinance && !isDelivered) ...[
                  const SizedBox(height: 16),
                  CustomButton(
                    key: ValueKey('gudang_upload_pod_${current.id}'),
                    label: 'Unggah Bukti Serah Terima (POD)',
                    icon: Icons.upload_file_rounded,
                    variant: CustomButtonVariant.executive,
                    onPressed: () async {
                      final saved = await DeliveryPodSheet.show(
                        context,
                        current,
                      );
                      if (saved == true && context.mounted) {
                        await scm.loadWarehouseData(
                          includeInventory: false,
                          includeOpname: false,
                        );
                        if (context.mounted) {
                          Navigator.of(context).maybePop();
                        }
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return AppSurfaceCard(
      backgroundColor: palette.surfaceMuted,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PodImagePreview extends StatelessWidget {
  const _PodImagePreview({
    required this.emptyLabel,
    required this.height,
    required this.onZoom,
    this.bytes,
    this.imageUrl,
    this.backgroundColor,
    this.fit = BoxFit.cover,
    super.key,
  });

  final Uint8List? bytes;
  final String? imageUrl;
  final String emptyLabel;
  final double height;
  final Color? backgroundColor;
  final BoxFit fit;
  final void Function(Uint8List? bytes, String? url) onZoom;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final hasImage =
        bytes != null || (imageUrl != null && imageUrl!.isNotEmpty);

    if (!hasImage) {
      return Container(
        height: 88,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Text(
          emptyLabel,
          style: TextStyle(fontSize: 12, color: palette.textSecondary),
        ),
      );
    }

    return InkWell(
      onTap: () => onZoom(bytes, imageUrl),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: height,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: backgroundColor ?? palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (bytes != null)
              Image.memory(bytes!, fit: fit)
            else
              Image.network(
                imageUrl!,
                fit: fit,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  );
                },
                errorBuilder: (_, _, _) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.broken_image_outlined,
                        color: palette.textSecondary,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Gagal memuat gambar',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Positioned(
              right: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.executiveNavy.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.zoom_in_rounded, size: 14, color: Colors.white),
                    SizedBox(width: 4),
                    Text(
                      'Perbesar',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
