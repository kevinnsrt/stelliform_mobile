import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/widgets/app_search_bar.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/metric_mini_card.dart';
import 'package:stelliform_mobile/core/widgets/pill_filter_row.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_models.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';
import 'package:stelliform_mobile/features/scm/data/scm_models.dart';

/// Executive warehouse Stock Opname screen with category pill filters,
/// left status accent cards, discrepancy indicators, and Finance/Owner approval actions.
class StockOpnameScreen extends StatefulWidget {
  const StockOpnameScreen({super.key});

  @override
  State<StockOpnameScreen> createState() => _StockOpnameScreenState();
}

class _StockOpnameScreenState extends State<StockOpnameScreen> {
  static const int _itemsPerPage = 10;

  final TextEditingController _searchController = TextEditingController();
  String _search = '';
  String _selectedCategory = 'Semua';
  String _auditStatusFilter = 'Semua Audit';
  int _currentPage = 1;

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
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.of(dialogContext).danger,
              foregroundColor: AppColors.of(dialogContext).onDanger,
            ),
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
    final categories = scm.inventoryCategories;
    final effectiveCategory = categories.contains(_selectedCategory)
        ? _selectedCategory
        : 'Semua';
    final filteredProducts = scm.inventoryProducts
        .where((item) {
          final matchesCategory =
              effectiveCategory == 'Semua' ||
              item.category == effectiveCategory;
          if (!matchesCategory) return false;
          if (_search.trim().isEmpty) return true;
          final q = _search.toLowerCase();
          return item.name.toLowerCase().contains(q) ||
              item.sku.toLowerCase().contains(q);
        })
        .toList(growable: false);
    final totalPages = filteredProducts.isEmpty
        ? 1
        : (filteredProducts.length / _itemsPerPage).ceil();
    final safePage = _currentPage.clamp(1, totalPages);
    final startIndex = (safePage - 1) * _itemsPerPage;
    final endIndex = (startIndex + _itemsPerPage).clamp(
      0,
      filteredProducts.length,
    );
    final products = filteredProducts.sublist(startIndex, endIndex);
    final lowStockCount = scm.inventoryProducts
        .where((item) => item.isLowStock)
        .length;

    final filteredHistory = scm.opnameHistory
        .where((entry) {
          if (_auditStatusFilter == 'Semua Audit') return true;
          final raw = (entry.statusLabel ?? '').toUpperCase();
          if (_auditStatusFilter == 'Dihitung') {
            return entry.isCounted || raw.contains('DIHITUNG');
          }
          if (_auditStatusFilter == 'Disetujui') {
            return raw.contains('DISETUJUI') || raw.contains('SELESAI');
          }
          return true;
        })
        .take(8)
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stock Opname Gudang'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Pengantaran & POD Gudang',
            onPressed: () =>
                ErpNavPaths.go(context, AppRoutes.deliveryDispatch),
            icon: const Icon(Icons.local_shipping_outlined),
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.stockOpname),
      bottomNavigationBar: ErpBottomNavBar(
        currentPath: AppRoutes.stockOpname,
        onCenterActionOverride: products.isNotEmpty
            ? () => _openOpnameDialog(products.first)
            : null,
      ),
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
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: MetricMiniCard(
                    label: 'Total SKU Material',
                    value: '${scm.inventoryProducts.length}',
                    icon: Icons.inventory_2_rounded,
                    iconColor: palette.primary,
                    iconBackgroundColor: palette.primarySoft,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MetricMiniCard(
                    label: 'Stok Menipis',
                    value: '$lowStockCount SKU',
                    icon: Icons.warning_amber_rounded,
                    iconColor: lowStockCount > 0
                        ? palette.dangerIcon
                        : palette.successIcon,
                    iconBackgroundColor: lowStockCount > 0
                        ? palette.dangerBg
                        : palette.successBg,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppSearchBar(
            controller: _searchController,
            hintText: 'Cari material atau kode SKU...',
            onChanged: (value) => setState(() {
              _search = value;
              _currentPage = 1;
            }),
            onClear: _search.isNotEmpty
                ? () {
                    _searchController.clear();
                    setState(() {
                      _search = '';
                      _currentPage = 1;
                    });
                  }
                : null,
          ),
          const SizedBox(height: 10),
          PillFilterRow<String>(
            items: categories
                .map((c) => PillFilterItem(value: c, label: c))
                .toList(growable: false),
            selectedValue: effectiveCategory,
            onSelected: (category) => setState(() {
              _selectedCategory = category;
              _currentPage = 1;
            }),
          ),
          const SizedBox(height: 14),
          if (filteredProducts.isEmpty && !scm.isLoading)
            ErpEmptyState(
              icon: Icons.inventory_2_outlined,
              title: _search.trim().isNotEmpty || effectiveCategory != 'Semua'
                  ? 'Material tidak ditemukan pada filter ini.'
                  : 'Belum ada daftar SKU material di gudang.',
              subtitle:
                  _search.trim().isNotEmpty || effectiveCategory != 'Semua'
                  ? 'Ubah kata kunci SKU atau tampilkan seluruh kategori material.'
                  : 'Muat ulang data gudang untuk mengambil daftar stok.',
              actionLabel:
                  _search.trim().isNotEmpty || effectiveCategory != 'Semua'
                  ? 'Reset Filter'
                  : 'Muat Ulang Stok',
              actionIcon:
                  _search.trim().isNotEmpty || effectiveCategory != 'Semua'
                  ? Icons.filter_alt_off_rounded
                  : Icons.refresh_rounded,
              onAction: () {
                if (_search.trim().isNotEmpty || effectiveCategory != 'Semua') {
                  _searchController.clear();
                  setState(() {
                    _search = '';
                    _selectedCategory = 'Semua';
                    _currentPage = 1;
                  });
                } else {
                  scm.loadWarehouseData(includeDeliveries: false);
                }
              },
            ),
          ...products.map(
            (product) => AppSurfaceCard(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(15),
              accentStripeColor: product.isLowStock
                  ? palette.danger
                  : palette.success,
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
                              ? palette.dangerBg
                              : palette.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          product.isLowStock
                              ? Icons.warning_amber_rounded
                              : Icons.inventory_2_rounded,
                          color: product.isLowStock
                              ? palette.dangerIcon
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
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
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
                      Flexible(
                        child: StatusPillBadge(
                          label: product.isLowStock ? 'Menipis' : 'Normal',
                          color: product.isLowStock
                              ? palette.danger
                              : palette.success,
                          backgroundColor: product.isLowStock
                              ? palette.dangerBg
                              : palette.successBg,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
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
          if (filteredProducts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 12),
              child: _StockPaginationBar(
                currentPage: safePage,
                totalPages: totalPages,
                onPrevious: safePage > 1
                    ? () => setState(() => _currentPage = safePage - 1)
                    : null,
                onNext: safePage < totalPages
                    ? () => setState(() => _currentPage = safePage + 1)
                    : null,
              ),
            ),
          if (scm.opnameHistory.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Riwayat Audit Opname Terbaru',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            PillFilterRow<String>(
              items: const [
                PillFilterItem(value: 'Semua Audit', label: 'Semua Audit'),
                PillFilterItem(value: 'Dihitung', label: 'Dihitung'),
                PillFilterItem(value: 'Disetujui', label: 'Disetujui'),
              ],
              selectedValue: _auditStatusFilter,
              onSelected: (v) => setState(() => _auditStatusFilter = v),
            ),
            const SizedBox(height: 10),
            for (final entry in filteredHistory)
              Builder(
                builder: (context) {
                  final showActions =
                      canApproveOpname &&
                      entry.opnameId != null &&
                      entry.isCounted;
                  final statusText = entry.statusLabel ?? 'DIHITUNG';
                  final (Color stFg, Color stBg) = switch (statusText
                      .toUpperCase()) {
                    'DISETUJUI' => (palette.success, palette.successBg),
                    'DIBATALKAN' ||
                    'DITOLAK' => (palette.danger, palette.dangerBg),
                    _ => (palette.warning, palette.warningBg),
                  };
                  final diffSign = entry.discrepancy >= 0 ? '+' : '';
                  final diffColor = entry.discrepancy == 0
                      ? palette.success
                      : (entry.discrepancy > 0
                            ? palette.info
                            : palette.danger);

                  return AppSurfaceCard(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    accentStripeColor: stFg,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                entry.productName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: StatusPillBadge(
                                label: statusText,
                                color: stFg,
                                backgroundColor: stBg,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            StatusPillBadge(
                              label:
                                  'Selisih $diffSign${entry.discrepancy.toStringAsFixed(1)} ${entry.unitLabel}',
                              color: diffColor,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${DateFormatter.formatDateTime(entry.checkedAt)} • ${entry.checkedBy}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (entry.reason.trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            entry.reason,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                        if (showActions) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              FilledButton.icon(
                                onPressed: scm.isSubmitting
                                    ? null
                                    : () => _approveOpname(entry),
                                icon: const Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 16,
                                ),
                                label: const Text('Setujui'),
                              ),
                              OutlinedButton.icon(
                                onPressed: scm.isSubmitting
                                    ? null
                                    : () => _cancelOpname(entry),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: palette.danger,
                                  side: BorderSide(color: palette.danger),
                                ),
                                icon: Icon(
                                  Icons.cancel_outlined,
                                  size: 16,
                                  color: palette.danger,
                                ),
                                label: const Text('Batalkan'),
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
    );
  }
}

class _StockPaginationBar extends StatelessWidget {
  const _StockPaginationBar({
    required this.currentPage,
    required this.totalPages,
    required this.onPrevious,
    required this.onNext,
  });

  final int currentPage;
  final int totalPages;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final buttonStyle = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      visualDensity: VisualDensity.compact,
      minimumSize: const Size(0, 40),
    );
    return Row(
      children: [
        Flexible(
          child: OutlinedButton.icon(
            key: const ValueKey('stock_prev_page_button'),
            style: buttonStyle,
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left_rounded, size: 18),
            label: const Text(
              'Sebelumnya',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Halaman $currentPage dari $totalPages',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        Flexible(
          child: OutlinedButton.icon(
            key: const ValueKey('stock_next_page_button'),
            style: buttonStyle,
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_rounded, size: 18),
            iconAlignment: IconAlignment.end,
            label: const Text(
              'Berikutnya',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }
}
