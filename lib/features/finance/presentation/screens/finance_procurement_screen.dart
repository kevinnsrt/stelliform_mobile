import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/scm/controllers/procurement_controller.dart';
import 'package:stelliform_mobile/features/scm/data/models/procurement_model.dart';
import 'package:stelliform_mobile/features/scm/presentation/widgets/procurement_order_card.dart';

/// Stage 2 Finance Procurement Verification Queue (`Role: Finance`).
///
/// Lists orders in `Diajukan` status for verification:
/// - **Setujui (Forward to Owner)** -> transitions to `Verifikasi Finance`
/// - **Tolak (dengan Catatan Alasan)** -> transitions to `Ditolak`
class FinanceProcurementScreen extends StatefulWidget {
  /// Creates a [FinanceProcurementScreen].
  const FinanceProcurementScreen({super.key});

  @override
  State<FinanceProcurementScreen> createState() =>
      _FinanceProcurementScreenState();
}

class _FinanceProcurementScreenState extends State<FinanceProcurementScreen> {
  bool _showQueueOnly = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProcurementController>().loadAll(
        procurementEndpoint: ApiEndpoints.financeProcurement,
        includeSuppliers: false,
      );
    });
  }

  Future<void> _handleApprove(ProcurementOrderModel order) async {
    Map<String, double>? updatedPrices;

    // If any item in `pengadaan_item` lacks a procurement price, prompt Finance to fill it cleanly.
    if (order.items.any((item) => item.perkiraanHarga <= 0)) {
      updatedPrices = await _showUnitPriceVerificationDialog(order);
      if (updatedPrices == null || !mounted) return;
    }

    final verifier =
        context.read<AuthController>().currentUser?.name ?? 'Tim Finance';
    final procurement = context.read<ProcurementController>();
    final ok = await procurement.decideAsFinance(
      idPengadaan: order.idPengadaan,
      approve: true,
      verifierName: verifier,
      updatedUnitPrices: updatedPrices,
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
          'PO ${order.nomorPengadaan} diteruskan ke Owner (Verifikasi Finance).',
        ),
      ),
    );
  }

  Future<Map<String, double>?> _showUnitPriceVerificationDialog(
    ProcurementOrderModel order,
  ) async {
    final controllers = {
      for (final item in order.items)
        item.idItem ?? item.idProduk: TextEditingController(
          text: item.perkiraanHarga > 0
              ? item.perkiraanHarga.round().toString()
              : '',
        ),
    };
    String? errorMsg;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: const Text('Lengkapi Harga Pengadaan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sebagian item pada ${order.nomorPengadaan} belum memiliki harga satuan pengadaan. Masukkan harga beli per satuan sebelum menyetujui:',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.of(context).textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                ...order.items.map((item) {
                  final key = item.idItem ?? item.idProduk;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CustomTextField(
                      controller: controllers[key],
                      label: '${item.namaProduk} (${item.formattedQuantity})',
                      hintText: 'Harga satuan (Rp)',
                      keyboardType: TextInputType.number,
                    ),
                  );
                }),
                if (errorMsg != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    errorMsg!,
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
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                for (final item in order.items) {
                  final key = item.idItem ?? item.idProduk;
                  final val =
                      double.tryParse(controllers[key]!.text.trim()) ?? 0;
                  if (val <= 0) {
                    setModalState(() {
                      errorMsg =
                          'Harga pengadaan untuk ${item.namaProduk} harus > 0.';
                    });
                    return;
                  }
                }
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Simpan & Setujui'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return null;
    return {
      for (final entry in controllers.entries)
        entry.key: double.tryParse(entry.value.text.trim()) ?? 0,
    };
  }

  Future<void> _handleReject(ProcurementOrderModel order) async {
    final reason = await showProcurementRejectionDialog(
      context,
      poNumber: order.nomorPengadaan,
      stageTitle: 'Tolak Pengajuan (Finance)',
    );
    if (reason == null || !mounted) return;

    final verifier =
        context.read<AuthController>().currentUser?.name ?? 'Tim Finance';
    final procurement = context.read<ProcurementController>();
    final ok = await procurement.decideAsFinance(
      idPengadaan: order.idPengadaan,
      approve: false,
      verifierName: verifier,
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
      SnackBar(
        content: Text('PO ${order.nomorPengadaan} ditolak oleh Finance.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final procurement = context.watch<ProcurementController>();
    final palette = AppColors.of(context);
    final orders = _showQueueOnly
        ? procurement.financePendingQueue
        : procurement.allOrders;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verifikasi Pengadaan (Finance)'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Muat Ulang Antrean',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: procurement.isLoading
                ? null
                : () => procurement.loadAll(
                    procurementEndpoint: ApiEndpoints.financeProcurement,
                    includeSuppliers: false,
                  ),
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(
        currentPath: AppRoutes.financeProcurement,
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
                        'Antrean Diajukan (${procurement.financePendingQueue.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: _showQueueOnly,
                      onSelected: (_) => setState(() => _showQueueOnly = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: Text(
                        'Semua Riwayat (${procurement.allOrders.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: !_showQueueOnly,
                      onSelected: (_) => setState(() => _showQueueOnly = false),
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
                    procurementEndpoint: ApiEndpoints.financeProcurement,
                    includeSuppliers: false,
                  ),
                ),
              ),
            Expanded(
              child: procurement.isLoading && orders.isEmpty
                  ? const LoadingIndicator(
                      message: 'Memuat antrean verifikasi Finance...',
                    )
                  : orders.isEmpty
                  ? ErpEmptyState(
                      icon: Icons.rule_folder_outlined,
                      title: _showQueueOnly
                          ? 'Tidak ada PO berstatus Diajukan untuk diverifikasi.'
                          : 'Belum ada riwayat pengadaan barang.',
                      subtitle: _showQueueOnly
                          ? 'Seluruh pengajuan dari Gudang sudah diproses atau belum ada PO baru.'
                          : 'Pengajuan PO dari Gudang akan tercatat pada daftar ini.',
                      actionLabel: _showQueueOnly
                          ? 'Lihat Semua Riwayat'
                          : 'Muat Ulang',
                      actionIcon: _showQueueOnly
                          ? Icons.list_alt_rounded
                          : Icons.refresh_rounded,
                      onAction: () {
                        if (_showQueueOnly) {
                          setState(() => _showQueueOnly = false);
                        } else {
                          procurement.loadAll(
                            procurementEndpoint:
                                ApiEndpoints.financeProcurement,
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
                            footerActions:
                                order.status == ProcurementStatus.diajukan
                                ? Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      ElevatedButton.icon(
                                        key: ValueKey(
                                          'finance_approve_${order.idPengadaan}',
                                        ),
                                        onPressed: procurement.isSubmitting
                                            ? null
                                            : () => _handleApprove(order),
                                        icon: const Icon(
                                          Icons.forward_to_inbox_rounded,
                                          size: 18,
                                        ),
                                        label: const Text(
                                          'Setujui (Forward to Owner)',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      OutlinedButton.icon(
                                        key: ValueKey(
                                          'finance_reject_${order.idPengadaan}',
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
                                          Icons.close_rounded,
                                          size: 18,
                                        ),
                                        label: const Text(
                                          'Tolak',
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
