import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_models.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';
import 'package:stelliform_mobile/features/scm/data/scm_models.dart';

/// Minimalist warehouse Stock Opname screen for Staff Gudang.
class StockOpnameScreen extends StatefulWidget {
  /// Creates a [StockOpnameScreen].
  const StockOpnameScreen({super.key});

  @override
  State<StockOpnameScreen> createState() => _StockOpnameScreenState();
}

class _StockOpnameScreenState extends State<StockOpnameScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.read<AuthController>().isRemoteSession) {
        context.read<ScmController>().loadWarehouseData(
          includeDeliveries: false,
        );
      }
    });
  }

  Future<void> _openOpnameDialog(ProductItem product) async {
    final stockController = TextEditingController(
      text: product.stockQuantity % 1 == 0
          ? product.stockQuantity.toInt().toString()
          : product.stockQuantity.toStringAsFixed(1),
    );
    final reasonController = TextEditingController();
    final palette = AppColors.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Opname: ${product.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Stok Sistem: ${product.baseUnit.formatQuantity(product.stockQuantity)}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            CustomTextField(
              controller: stockController,
              label: 'Jumlah Stok Fisik (${product.baseUnit.label})',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            const SizedBox(height: 12),
            CustomTextField(
              controller: reasonController,
              label: 'Catatan Selisih / Kondisi',
              hintText: 'Mis. 2 sak rusak terkena hujan',
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Simpan Opname'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final parsedStock = double.tryParse(
      stockController.text.replaceAll(',', '.'),
    );
    if (parsedStock == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan angka stok fisik yang valid.')),
      );
      return;
    }

    final checkedBy =
        context.read<AuthController>().currentUser?.name ?? 'Staff Gudang';
    final scm = context.read<ScmController>();
    final ok = await scm.submitStockOpname(
      product: product,
      physicalStock: parsedStock,
      reason: reasonController.text,
      checkedBy: checkedBy,
    );
    if (!mounted) return;
    if (!ok) {
      ApiErrorFeedback.showSnackBar(
        context,
        scm.lastException ?? scm.errorMessage,
        fallbackMessage: 'Gagal menyimpan hasil Stock Opname.',
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Hasil hitung ${product.name} (${product.baseUnit.formatQuantity(parsedStock)}) disimpan (DIHITUNG) dan menunggu persetujuan Finance/Owner.',
        ),
      ),
    );
  }

  Future<void> _approveOpname(StockOpnameRecord record) async {
    final opnameId = record.opnameId;
    if (opnameId == null) return;
    final scm = context.read<ScmController>();
    final ok = await scm.approveStockOpname(opnameId);
    if (!mounted) return;
    if (!ok) {
      ApiErrorFeedback.showSnackBar(
        context,
        scm.lastException ?? scm.errorMessage,
        fallbackMessage: 'Gagal menyetujui sesi Stock Opname.',
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Opname ${record.documentNumber ?? record.productName} disetujui dan stok diperbarui.',
        ),
      ),
    );
  }

  Future<void> _cancelOpname(StockOpnameRecord record) async {
    final opnameId = record.opnameId;
    if (opnameId == null) return;
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Batalkan ${record.documentNumber ?? 'Opname'}'),
        content: CustomTextField(
          controller: reasonController,
          label: 'Alasan Pembatalan',
          hintText: 'Mis. Perlu hitung ulang fisik',
          maxLines: 2,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Tutup'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Batalkan Opname'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final reason = reasonController.text.trim();
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Alasan pembatalan wajib diisi.')),
      );
      return;
    }

    final scm = context.read<ScmController>();
    final ok = await scm.cancelStockOpname(opnameId, reason: reason);
    if (!mounted) return;
    if (!ok) {
      ApiErrorFeedback.showSnackBar(
        context,
        scm.lastException ?? scm.errorMessage,
        fallbackMessage: 'Gagal membatalkan sesi Stock Opname.',
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Opname ${record.documentNumber ?? record.productName} dibatalkan.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scm = context.watch<ScmController>();
    final currentRole = context.watch<AuthController>().currentRole;
    final canApproveOpname =
        currentRole == UserRole.finance || currentRole == UserRole.owner;
    final palette = AppColors.of(context);
    final products = scm.inventoryProducts
        .where((item) {
          if (_search.trim().isEmpty) return true;
          final q = _search.toLowerCase();
          return item.name.toLowerCase().contains(q) ||
              item.sku.toLowerCase().contains(q);
        })
        .toList(growable: false);
    final lowStockCount = scm.inventoryProducts
        .where((item) => item.isLowStock)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stock Opname Gudang'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Pengantaran & POD Gudang',
            onPressed: () => context.go(AppRoutes.deliveryDispatch),
            icon: const Icon(Icons.local_shipping_outlined),
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.stockOpname),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (scm.isLoading)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(color: palette.primary),
            ),
          if (scm.errorMessage != null) ...[
            ApiErrorBanner(
              message: scm.errorMessage!,
              onRetry: () => scm.loadWarehouseData(includeDeliveries: false),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: _MetricBanner(
                  label: 'Total SKU Material',
                  value: '${scm.inventoryProducts.length}',
                  color: palette.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricBanner(
                  label: 'Stok Menipis',
                  value: '$lowStockCount SKU',
                  color: lowStockCount > 0 ? palette.danger : palette.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          CustomTextField(
            controller: _searchController,
            hintText: 'Cari material atau kode SKU...',
            prefixIcon: Icons.search_rounded,
            suffixIcon: _search.isNotEmpty
                ? IconButton(
                    tooltip: 'Hapus pencarian SKU',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _search = '');
                    },
                  )
                : null,
            onChanged: (value) => setState(() => _search = value),
          ),
          const SizedBox(height: 12),
          if (products.isEmpty && !scm.isLoading)
            ErpEmptyState(
              icon: Icons.inventory_2_outlined,
              title: _search.trim().isNotEmpty
                  ? 'SKU "$_search" tidak ditemukan.'
                  : 'Belum ada daftar SKU material di gudang.',
              subtitle: _search.trim().isNotEmpty
                  ? 'Periksa ejaan nama material atau kode SKU.'
                  : 'Muat ulang data gudang untuk mengambil daftar stok.',
              actionLabel: _search.trim().isNotEmpty
                  ? 'Reset Pencarian'
                  : 'Muat Ulang Stok',
              actionIcon: _search.trim().isNotEmpty
                  ? Icons.clear_all_rounded
                  : Icons.refresh_rounded,
              onAction: () {
                if (_search.trim().isNotEmpty) {
                  _searchController.clear();
                  setState(() => _search = '');
                } else {
                  scm.loadWarehouseData(includeDeliveries: false);
                }
              },
            ),
          ...products.map(
            (product) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: product.isLowStock
                              ? palette.dangerSoft
                              : palette.primarySoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          product.isLowStock
                              ? Icons.warning_amber_rounded
                              : Icons.inventory_2_rounded,
                          color: product.isLowStock
                              ? palette.danger
                              : palette.primary,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'SKU: ${product.sku} • Min: ${product.baseUnit.formatQuantity(product.minStockThreshold)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ErpStatusBadge(
                        label: product.isLowStock ? 'Menipis' : 'Normal',
                        color: product.isLowStock
                            ? palette.danger
                            : palette.success,
                        backgroundColor: product.isLowStock
                            ? palette.dangerSoft
                            : palette.successSoft,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          product.reservedQuantity > 0
                              ? 'Sistem: ${product.baseUnit.formatQuantity(product.stockQuantity)} • Dipesan: ${product.baseUnit.formatQuantity(product.reservedQuantity)} • Tersedia: ${product.baseUnit.formatQuantity(product.availableStock)}'
                              : 'Stok Sistem: ${product.baseUnit.formatQuantity(product.stockQuantity)}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      CustomButton(
                        label: 'Opname',
                        isFullWidth: false,
                        variant: CustomButtonVariant.secondary,
                        onPressed: () => _openOpnameDialog(product),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (scm.opnameHistory.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Riwayat Audit Opname Terbaru',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                children: [
                  for (
                    var i = 0;
                    i < scm.opnameHistory.take(5).length;
                    i++
                  ) ...[
                    if (i > 0) const Divider(),
                    Builder(
                      builder: (context) {
                        final entry = scm.opnameHistory[i];
                        final showActions =
                            canApproveOpname &&
                            entry.opnameId != null &&
                            entry.isCounted;
                        return ListTile(
                          dense: true,
                          title: Text(
                            '${entry.productName} (${entry.discrepancy >= 0 ? '+' : ''}${entry.discrepancy.toStringAsFixed(1)} ${entry.unitLabel})',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${entry.statusLabel != null ? '[${entry.statusLabel}] ' : ''}${entry.reason} • Oleh ${entry.checkedBy} (${DateFormatter.formatDateTime(entry.checkedAt)})',
                                style: TextStyle(color: palette.textSecondary),
                              ),
                              if (showActions) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    FilledButton.tonalIcon(
                                      onPressed: scm.isSubmitting
                                          ? null
                                          : () => _approveOpname(entry),
                                      icon: const Icon(
                                        Icons.check_circle_outline,
                                        size: 16,
                                      ),
                                      label: const Text('Setujui'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: scm.isSubmitting
                                          ? null
                                          : () => _cancelOpname(entry),
                                      icon: Icon(
                                        Icons.cancel_outlined,
                                        size: 16,
                                        color: palette.danger,
                                      ),
                                      label: Text(
                                        'Batalkan',
                                        style: TextStyle(color: palette.danger),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricBanner extends StatelessWidget {
  const _MetricBanner({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
