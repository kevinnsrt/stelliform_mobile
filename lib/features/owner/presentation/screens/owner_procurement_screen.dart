import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/scm/controllers/procurement_controller.dart';
import 'package:stelliform_mobile/features/scm/data/models/procurement_model.dart';
import 'package:stelliform_mobile/features/scm/presentation/widgets/procurement_order_card.dart';

/// Stage 3 Owner Final Procurement Approval screen (`Role: Owner`).
///
/// Displays POs in `Verifikasi Finance` status with final actions:
/// - **Setujui (Approve PO)** -> transitions to `Disetujui` (enabling Gudang Goods Receipt)
/// - **Tolak (Reject PO)** -> transitions to `Ditolak` with mandatory reason note
class OwnerProcurementScreen extends StatefulWidget {
  /// Creates an [OwnerProcurementScreen].
  const OwnerProcurementScreen({super.key});

  @override
  State<OwnerProcurementScreen> createState() => _OwnerProcurementScreenState();
}

class _OwnerProcurementScreenState extends State<OwnerProcurementScreen> {
  bool _showPendingOnly = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProcurementController>().loadAll(
        procurementEndpoint: ApiEndpoints.ownerProcurement,
        includeSuppliers: false,
      );
    });
  }

  Future<void> _handleApprove(ProcurementOrderModel order) async {
    final approver =
        context.read<AuthController>().currentUser?.name ?? 'Owner';
    final procurement = context.read<ProcurementController>();
    final ok = await procurement.decideAsOwner(
      idPengadaan: order.idPengadaan,
      approve: true,
      approverName: approver,
    );
    if (!mounted) return;
    if (!ok) {
      ApiErrorFeedback.showSnackBar(
        context,
        procurement.lastException ?? procurement.errorMessage,
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'PO ${order.nomorPengadaan} disetujui! Tim Gudang kini dapat memproses Goods Receipt.',
        ),
      ),
    );
  }

  Future<void> _handleReject(ProcurementOrderModel order) async {
    final reason = await showProcurementRejectionDialog(
      context,
      poNumber: order.nomorPengadaan,
      stageTitle: 'Tolak Pengajuan (Owner)',
    );
    if (reason == null || !mounted) return;

    final approver =
        context.read<AuthController>().currentUser?.name ?? 'Owner';
    final procurement = context.read<ProcurementController>();
    final ok = await procurement.decideAsOwner(
      idPengadaan: order.idPengadaan,
      approve: false,
      approverName: approver,
      rejectionNote: reason,
    );
    if (!mounted) return;
    if (!ok) {
      ApiErrorFeedback.showSnackBar(
        context,
        procurement.lastException ?? procurement.errorMessage,
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('PO ${order.nomorPengadaan} ditolak oleh Owner.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final procurement = context.watch<ProcurementController>();
    final palette = AppColors.of(context);
    final orders = _showPendingOnly
        ? procurement.ownerPendingQueue
        : procurement.allOrders;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Approval Pengadaan (Owner)'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Muat Ulang Approval',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: procurement.isLoading
                ? null
                : () => procurement.loadAll(
                    procurementEndpoint: ApiEndpoints.ownerProcurement,
                    includeSuppliers: false,
                  ),
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(
        currentPath: AppRoutes.ownerProcurement,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: Text(
                        'Verifikasi Finance (${procurement.ownerPendingQueue.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: _showPendingOnly,
                      onSelected: (_) =>
                          setState(() => _showPendingOnly = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: Text(
                        'Semua PO (${procurement.allOrders.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: !_showPendingOnly,
                      onSelected: (_) =>
                          setState(() => _showPendingOnly = false),
                    ),
                  ),
                ],
              ),
            ),
            if (procurement.errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: ApiErrorBanner(
                  message: procurement.errorMessage!,
                  onRetry: () => procurement.loadAll(
                    procurementEndpoint: ApiEndpoints.ownerProcurement,
                    includeSuppliers: false,
                  ),
                ),
              ),
            Expanded(
              child: procurement.isLoading && orders.isEmpty
                  ? const LoadingIndicator(
                      message: 'Memuat antrean approval Owner...',
                    )
                  : orders.isEmpty
                  ? ErpEmptyState(
                      icon: Icons.fact_check_outlined,
                      title: _showPendingOnly
                          ? 'Tidak ada PO berstatus Verifikasi Finance menunggu persetujuan.'
                          : 'Belum ada riwayat Purchase Order.',
                      subtitle: _showPendingOnly
                          ? 'PO yang telah diverifikasi oleh tim Finance akan masuk ke antrean ini.'
                          : 'Daftar seluruh PO dari Gudang akan muncul di sini.',
                      actionLabel: _showPendingOnly
                          ? 'Lihat Semua PO'
                          : 'Muat Ulang',
                      actionIcon: _showPendingOnly
                          ? Icons.list_alt_rounded
                          : Icons.refresh_rounded,
                      onAction: () {
                        if (_showPendingOnly) {
                          setState(() => _showPendingOnly = false);
                        } else {
                          procurement.loadAll(
                            procurementEndpoint: ApiEndpoints.ownerProcurement,
                            includeSuppliers: false,
                          );
                        }
                      },
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: orders.length,
                      itemBuilder: (context, index) {
                        final order = orders[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ProcurementOrderCard(
                            order: order,
                            footerActions: procurement.canOwnerDecide(order)
                                ? Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      ElevatedButton.icon(
                                        key: ValueKey(
                                          'owner_approve_${order.idPengadaan}',
                                        ),
                                        onPressed: procurement.isSubmitting
                                            ? null
                                            : () => _handleApprove(order),
                                        icon: const Icon(
                                          Icons.verified_rounded,
                                          size: 18,
                                        ),
                                        label: const Text(
                                          'Setujui (Approve PO)',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      OutlinedButton.icon(
                                        key: ValueKey(
                                          'owner_reject_${order.idPengadaan}',
                                        ),
                                        onPressed: procurement.isSubmitting
                                            ? null
                                            : () => _handleReject(order),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: palette.danger,
                                          side: BorderSide(
                                            color: palette.danger,
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.block_rounded,
                                          size: 18,
                                        ),
                                        label: const Text(
                                          'Tolak (Reject PO)',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  )
                                : null,
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
