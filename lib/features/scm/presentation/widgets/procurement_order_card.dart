import 'package:flutter/material.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/features/scm/data/models/procurement_model.dart';

/// Shared validated dialog capturing mandatory rejection notes for PO approvals.
Future<String?> showProcurementRejectionDialog(
  BuildContext context, {
  required String poNumber,
  required String stageTitle,
}) async {
  final noteController = TextEditingController();
  String? validationError;

  return showDialog<String>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setModalState) => AlertDialog(
        title: Text(stageTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Masukkan catatan alasan penolakan untuk PO $poNumber:',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.of(context).textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: noteController,
                label: 'Catatan Alasan Penolakan',
                hintText:
                    'Mis. Harga estimasi melebihi anggaran / stok masih cukup',
                maxLines: 3,
              ),
              if (validationError != null) ...[
                const SizedBox(height: 6),
                Text(
                  validationError!,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.of(context).danger,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.of(context).danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final text = noteController.text.trim();
              if (text.isEmpty) {
                setModalState(() {
                  validationError =
                      'Catatan alasan wajib diisi saat menolak PO.';
                });
                return;
              }
              Navigator.of(dialogContext).pop(text);
            },
            child: const Text('Tolak PO'),
          ),
        ],
      ),
    ),
  );
}

/// Shared overflow-safe Purchase Order card rendered across Gudang, Finance, and Owner views.
class ProcurementOrderCard extends StatelessWidget {
  /// Creates a [ProcurementOrderCard].
  const ProcurementOrderCard({
    required this.order,
    super.key,
    this.footerActions,
  });

  /// Purchase Order data record.
  final ProcurementOrderModel order;

  /// Optional role-specific action row rendered at the bottom of the card.
  final Widget? footerActions;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final status = order.status;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.nomorPengadaan,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        order.supplier.namaSupplier,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: palette.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: status.softColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    status.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: status.color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Diajukan ${DateFormatter.formatDateTime(order.tanggalPengajuan)} • ${order.namaPengaju}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
            if (order.alasan.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                order.alasan,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
              ),
            ],
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...order.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.namaProduk,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.perkiraanHarga > 0
                                      ? '${item.formattedQuantity} × ${CurrencyFormatter.formatIdr(item.perkiraanHarga)}'
                                      : '${item.formattedQuantity} × Harga belum diisi',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: item.perkiraanHarga > 0
                                        ? palette.textSecondary
                                        : palette.warning,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                CurrencyFormatter.formatIdr(
                                  item.estimasiSubtotal,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(height: 10, color: palette.border),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Estimasi Total (${order.totalItemCount} item)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                      Text(
                        CurrencyFormatter.formatIdr(order.totalEstimasi),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: palette.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _WorkflowAuditTrail(order: order),
            if (footerActions != null) ...[
              const SizedBox(height: 12),
              footerActions!,
            ],
          ],
        ),
      ),
    );
  }
}

class _WorkflowAuditTrail extends StatelessWidget {
  const _WorkflowAuditTrail({required this.order});

  final ProcurementOrderModel order;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tahap: ${order.status.stageDescription}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: order.status.color,
          ),
        ),
        if (order.disetujuiFinanceOleh != null) ...[
          const SizedBox(height: 2),
          Text(
            'Verifikasi Finance: ${order.disetujuiFinanceOleh}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
          ),
        ],
        if (order.disetujuiOwnerOleh != null) ...[
          const SizedBox(height: 2),
          Text(
            'Approval Owner: ${order.disetujuiOwnerOleh}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
          ),
        ],
        if (order.diterimaOleh != null) ...[
          const SizedBox(height: 2),
          Text(
            'Diterima Gudang: ${order.diterimaOleh}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: palette.success),
          ),
        ],
        if (order.catatanPenolakan != null &&
            order.catatanPenolakan!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: palette.dangerSoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Alasan Tolak: ${order.catatanPenolakan}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: palette.danger,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
