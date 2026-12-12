import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/widgets/app_search_bar.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';
import 'package:stelliform_mobile/features/cashier/controllers/cashier_controller.dart';
import 'package:stelliform_mobile/features/cashier/data/models/transaction_model.dart';
import 'package:stelliform_mobile/features/cashier/presentation/screens/receipt_detail_sheet.dart';

/// POS Receipt & Transaction History screen with soft search bar and clean white cards.
class ReceiptListScreen extends StatefulWidget {
  const ReceiptListScreen({super.key});

  @override
  State<ReceiptListScreen> createState() => _ReceiptListScreenState();
}

class _ReceiptListScreenState extends State<ReceiptListScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    final cashier = context.read<CashierController>();
    _searchController = TextEditingController(text: cashier.historySearchQuery);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CashierController>().fetchTransactionHistory();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openReceiptDetail(
    BuildContext context,
    TransactionModel transaction,
  ) async {
    final cashier = context.read<CashierController>();
    await showReceiptDetailSheet(
      context,
      transaction: transaction,
      onLoadDetail: cashier.fetchTransactionDetail,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cashier = context.watch<CashierController>();
    final palette = AppColors.of(context);
    final transactions = cashier.filteredTransactionHistory;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Transaksi & Struk'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Muat Ulang Riwayat',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: cashier.isHistoryLoading
                ? null
                : () => cashier.fetchTransactionHistory(),
          ),
          IconButton(
            tooltip: 'Kasir POS',
            icon: const Icon(Icons.point_of_sale_rounded),
            onPressed: () => ErpNavPaths.go(context, AppRoutes.posCheckout),
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.receiptHistory),
      bottomNavigationBar: const ErpBottomNavBar(
        currentPath: AppRoutes.receiptHistory,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: palette.surface,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: AppSearchBar(
                fieldKey: const ValueKey('receipt_search_field'),
                controller: _searchController,
                hintText: 'Cari nomor struk, pelanggan, atau kasir...',
                onChanged: cashier.setHistorySearchQuery,
                onClear: cashier.historySearchQuery.isNotEmpty
                    ? () {
                        _searchController.clear();
                        cashier.setHistorySearchQuery('');
                      }
                    : null,
              ),
            ),
            if (cashier.errorMessage != null && !cashier.isHistoryLoading)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: ApiErrorBanner(
                  message: cashier.errorMessage!,
                  onRetry: () => cashier.fetchTransactionHistory(),
                ),
              ),
            Expanded(
              child: _buildListBody(
                context,
                cashier: cashier,
                transactions: transactions,
                palette: palette,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListBody(
    BuildContext context, {
    required CashierController cashier,
    required List<TransactionModel> transactions,
    required AppPalette palette,
  }) {
    if (cashier.isHistoryLoading && transactions.isEmpty) {
      return const LoadingIndicator(message: 'Memuat riwayat transaksi...');
    }

    if (transactions.isEmpty) {
      final hasQuery = cashier.historySearchQuery.trim().isNotEmpty;
      return ErpEmptyState(
        icon: Icons.receipt_long_outlined,
        title: hasQuery
            ? 'Struk "${cashier.historySearchQuery}" tidak ditemukan.'
            : 'Belum ada riwayat transaksi POS.',
        subtitle: hasQuery
            ? 'Periksa kembali nomor struk atau nama pelanggan.'
            : 'Transaksi yang diselesaikan di Kasir POS akan tercatat di sini.',
        actionLabel: hasQuery ? 'Reset Pencarian' : 'Muat Ulang',
        actionIcon: hasQuery ? Icons.clear_all_rounded : Icons.refresh_rounded,
        onAction: () {
          if (hasQuery) {
            _searchController.clear();
            cashier.setHistorySearchQuery('');
          } else {
            cashier.fetchTransactionHistory();
          }
        },
      );
    }

    return RefreshIndicator(
      onRefresh: () => cashier.fetchTransactionHistory(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: transactions.length,
        itemBuilder: (context, index) {
          final tx = transactions[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _TransactionHistoryCard(
              transaction: tx,
              onTap: () => _openReceiptDetail(context, tx),
            ),
          );
        },
      ),
    );
  }
}

class _TransactionHistoryCard extends StatelessWidget {
  const _TransactionHistoryCard({
    required this.transaction,
    required this.onTap,
  });

  final TransactionModel transaction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final (Color badgeBg, Color badgeFg) = switch (transaction.jenisPembayaran
        .toUpperCase()) {
      'TUNAI' => (palette.successBg, palette.success),
      'QRIS' => (palette.infoBg, palette.info),
      'TRANSFER' => (palette.primarySoft, palette.primary),
      'TEMPO' => (palette.warningBg, palette.warning),
      _ => (palette.pillInactiveFill, palette.textSecondary),
    };

    return AppSurfaceCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: palette.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  size: 19,
                  color: palette.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      transaction.nomorStruk,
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
                      '${DateFormatter.formatDateTime(transaction.tanggalTransaksi)} • ${transaction.namaPelanggan} (${transaction.namaKasir})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: StatusPillBadge(
                  label: transaction.jenisPembayaran,
                  color: badgeFg,
                  backgroundColor: badgeBg,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: palette.border),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  CurrencyFormatter.formatIdr(transaction.totalPembayaran),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: palette.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusPillBadge(
                label: '${transaction.totalItemCount} item',
                color: palette.textSecondary,
                backgroundColor: palette.pillInactiveFill,
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 19,
                color: palette.textMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
