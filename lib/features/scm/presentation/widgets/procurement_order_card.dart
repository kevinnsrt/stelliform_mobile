import 'package:flutter/material.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';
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
              foregroundColor: AppColors.of(context).onDanger,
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

/// Shared overflow-safe Purchase Order card with left vertical status accent bar
/// rendered across Gudang, Finance, and Owner views.
class ProcurementOrderCard extends StatelessWidget {
  const ProcurementOrderCard({
    required this.order,
    super.key,
    this.footerActions,
    this.showPrices = true,
  });

  final ProcurementOrderModel order;
  final Widget? footerActions;
  final bool showPrices;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final status = order.status;
    final statusColor = status.colorFor(palette);

    return AppSurfaceCard(
      padding: const EdgeInsets.all(15),
      accentStripeColor: statusColor,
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
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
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
              Flexible(
                child: StatusPillBadge(
                  label: status.label,
                  color: statusColor,
                  backgroundColor: status.softColorFor(palette),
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
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.surfaceMuted,
              borderRadius: BorderRadius.circular(14),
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
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                !showPrices
                                    ? item.formattedQuantity
                                    : (item.perkiraanHarga > 0
                                        ? '${item.formattedQuantity} × ${CurrencyFormatter.formatIdr(item.perkiraanHarga)}'
                                        : '${item.formattedQuantity} × Harga belum diisi'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: (!showPrices || item.perkiraanHarga > 0)
                                      ? palette.textSecondary
                                      : palette.warning,
                                ),
                              ),
                            ),
                            if (showPrices) ...[
                              const SizedBox(width: 8),
                              Text(
                                CurrencyFormatter.formatIdr(
                                  item.estimasiSubtotal,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (item.jumlahDiterima > 0 ||
                            order.status ==
                                ProcurementStatus.diterimaSebagian) ...[
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Icon(
                                item.sisaDiterima <= 0
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.timelapse_rounded,
                                size: 13,
                                color: item.sisaDiterima <= 0
                                    ? palette.success
                                    : palette.warning,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Diterima: ${item.jumlahDiterima.toInt()}/${item.jumlahDiminta.toInt()} ${item.satuan}'
                                  '${item.sisaDiterima > 0 ? ' (Kurang ${item.sisaDiterima.toInt()})' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: item.sisaDiterima <= 0
                                        ? palette.success
                                        : palette.warning,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (item.catatanPenerimaan != null &&
                            item.catatanPenerimaan!.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Catatan Gudang: ${item.catatanPenerimaan}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (showPrices) ...[
                  Divider(height: 12, color: palette.border),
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
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: palette.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          _WorkflowAuditTrail(order: order),
          if (footerActions != null) ...[
            const SizedBox(height: 12),
            footerActions!,
          ],
        ],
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
            fontWeight: FontWeight.w700,
            color: order.status.colorFor(palette),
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
        if (order.status == ProcurementStatus.diterimaSebagian) ...[
          const SizedBox(height: 2),
          Text(
            'Progres Unit: ${order.progressLabel}',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: palette.warning,
            ),
          ),
        ],
        if (order.catatanFinance != null &&
            order.catatanFinance!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: palette.infoSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.support_agent_rounded, size: 16, color: palette.info),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Follow-up Finance (${order.statusTindakLanjut == 'DIKONFIRMASI_SUPPLIER' ? 'Dikonfirmasi Supplier' : 'Menunggu'}): ${order.catatanFinance}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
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
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: palette.dangerBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Alasan Tolak: ${order.catatanPenolakan}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: palette.danger,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
