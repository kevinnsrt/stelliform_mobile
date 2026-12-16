import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/pill_filter_row.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/scm/controllers/procurement_controller.dart';
import 'package:stelliform_mobile/features/scm/data/models/procurement_model.dart';
import 'package:stelliform_mobile/features/scm/presentation/widgets/procurement_order_card.dart';

enum _FinancePoFilter {
  semua('Semua'),
  menungguApproval('Menunggu Approval'),
  disetujui('Disetujui'),
  selesai('Selesai'),
  ditolak('Ditolak');

  const _FinancePoFilter(this.label);
  final String label;

  bool matches(ProcurementOrderModel order) => switch (this) {
    _FinancePoFilter.semua => true,
    _FinancePoFilter.menungguApproval =>
      order.status == ProcurementStatus.diajukan ||
          order.status == ProcurementStatus.verifikasiFinance,
    _FinancePoFilter.disetujui => order.status == ProcurementStatus.disetujui,
    _FinancePoFilter.selesai =>
      order.status == ProcurementStatus.selesaiDiterima ||
          order.status == ProcurementStatus.diterimaSebagian,
    _FinancePoFilter.ditolak => order.status == ProcurementStatus.ditolak,
  };
}

/// Stage 2 Finance Procurement Verification Queue & Full PO History (`Role: Finance`).
class FinanceProcurementScreen extends StatefulWidget {
  const FinanceProcurementScreen({super.key});

  @override
  State<FinanceProcurementScreen> createState() =>
      _FinanceProcurementScreenState();
}

class _FinanceProcurementScreenState extends State<FinanceProcurementScreen> {
  _FinancePoFilter _statusFilter = _FinancePoFilter.semua;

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

  Future<void> _handleFollowUp(ProcurementOrderModel order) async {
    final noteController = TextEditingController(
      text: order.catatanFinance ?? '',
    );
    String? errorMsg;

    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: const Text('Konfirmasi ke Supplier'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Catat hasil koordinasi supplier untuk sisa barang PO ${order.nomorPengadaan}:',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.of(context).textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                CustomTextField(
                  controller: noteController,
                  label: 'Catatan Tindak Lanjut Finance',
                  hintText:
                      'Mis. Supplier konfirmasi kirim sisa 4 sak besok pagi',
                  maxLines: 3,
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 6),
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
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                final text = noteController.text.trim();
                if (text.isEmpty) {
                  setModalState(() {
                    errorMsg = 'Catatan tindak lanjut wajib diisi.';
                  });
                  return;
                }
                Navigator.of(dialogContext).pop(text);
              },
              child: const Text('Simpan Konfirmasi'),
            ),
          ],
        ),
      ),
    );

    if (note == null || !mounted) return;
    final procurement = context.read<ProcurementController>();
    final ok = await procurement.submitFinanceFollowUp(
      idPengadaan: order.idPengadaan,
      catatanFinance: note,
    );
    if (!mounted) return;
    if (!ok) {
      ApiErrorFeedback.showSnackBar(
        context,
        procurement.lastException ?? procurement.errorMessage,
      );
      return;
    }
    await procurement.loadAll(
      procurementEndpoint: ApiEndpoints.financeProcurement,
      includeSuppliers: false,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Tindak lanjut supplier untuk ${order.nomorPengadaan} berhasil dikonfirmasi.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final procurement = context.watch<ProcurementController>();
    final palette = AppColors.of(context);
    final partialOrders = procurement.partialFollowUpQueue;
    final orders = procurement.allOrders
        .where(_statusFilter.matches)
        .toList(growable: false);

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
      bottomNavigationBar: const ErpBottomNavBar(
        currentPath: AppRoutes.financeProcurement,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: palette.surface,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: PillFilterRow<_FinancePoFilter>(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                items: _FinancePoFilter.values
                    .map(
                      (f) => PillFilterItem(
                        value: f,
                        label:
                            '${f.label} (${procurement.allOrders.where(f.matches).length})',
                      ),
                    )
                    .toList(growable: false),
                selectedValue: _statusFilter,
                onSelected: (val) => setState(() => _statusFilter = val),
              ),
            ),
            if (procurement.errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: ApiErrorBanner(
                  message: procurement.errorMessage!,
                  onRetry: () => procurement.loadAll(
                    procurementEndpoint: ApiEndpoints.financeProcurement,
                    includeSuppliers: false,
                  ),
                ),
              ),
            Expanded(
              child: procurement.isLoading && orders.isEmpty && partialOrders.isEmpty
                  ? const LoadingIndicator(
                      message: 'Memuat antrean verifikasi Finance...',
                    )
                  : orders.isEmpty && partialOrders.isEmpty
                  ? ErpEmptyState(
                      icon: Icons.rule_folder_outlined,
                      title: _statusFilter != _FinancePoFilter.semua
                          ? 'Tidak ada PO pada filter "${_statusFilter.label}".'
                          : 'Belum ada riwayat pengadaan barang.',
                      subtitle: _statusFilter != _FinancePoFilter.semua
                          ? 'Pilih filter "Semua" untuk melihat seluruh riwayat PO.'
                          : 'Pengajuan PO dari Gudang akan tercatat pada daftar ini.',
                      actionLabel: _statusFilter != _FinancePoFilter.semua
                          ? 'Lihat Semua Riwayat'
                          : 'Muat Ulang',
                      actionIcon: _statusFilter != _FinancePoFilter.semua
                          ? Icons.list_alt_rounded
                          : Icons.refresh_rounded,
                      onAction: () {
                        if (_statusFilter != _FinancePoFilter.semua) {
                          setState(() => _statusFilter = _FinancePoFilter.semua);
                        } else {
                          procurement.loadAll(
                            procurementEndpoint:
                                ApiEndpoints.financeProcurement,
                            includeSuppliers: false,
                          );
                        }
                      },
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      children: [
                        if (partialOrders.isNotEmpty) ...[
                          Row(
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                size: 18,
                                color: palette.warning,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Tindak Lanjut Pengadaan Bermasalah (${partialOrders.length})',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...partialOrders.map(
                            (order) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: ProcurementOrderCard(
                                order: order,
                                footerActions: CustomButton(
                                  key: ValueKey(
                                    'finance_followup_${order.idPengadaan}',
                                  ),
                                  label:
                                      order.statusTindakLanjut ==
                                          'DIKONFIRMASI_SUPPLIER'
                                      ? 'Perbarui Konfirmasi Supplier'
                                      : 'Konfirmasi ke Supplier',
                                  icon: Icons.support_agent_rounded,
                                  onPressed: procurement.isSubmitting
                                      ? null
                                      : () => _handleFollowUp(order),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        ...orders.map(
                          (order) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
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
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
