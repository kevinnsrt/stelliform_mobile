import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/features/cashier/controllers/cashier_controller.dart';
import 'package:stelliform_mobile/features/cashier/data/models/transaction_model.dart';
import 'package:stelliform_mobile/features/cashier/presentation/screens/receipt_detail_sheet.dart';

/// POS Receipt & Transaction History screen mapping `transaksi` & `detail_transaksi`.
class ReceiptListScreen extends StatefulWidget {
  /// Creates a [ReceiptListScreen].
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
            onPressed: () => context.go(AppRoutes.posCheckout),
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.receiptHistory),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                key: const ValueKey('receipt_search_field'),
                controller: _searchController,
                onChanged: cashier.setHistorySearchQuery,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Cari nomor struk, pelanggan, atau kasir...',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: palette.textSecondary,
                  ),
                  suffixIcon: cashier.historySearchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Hapus pencarian',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            cashier.setHistorySearchQuery('');
                          },
                        )
                      : null,
                ),
              ),
            ),
            if (cashier.errorMessage != null && !cashier.isHistoryLoading)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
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
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 48,
                color: palette.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                hasQuery
                    ? 'Struk "${cashier.historySearchQuery}" tidak ditemukan.'
                    : 'Belum ada riwayat transaksi POS.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                hasQuery
                    ? 'Coba periksa kembali nomor struk atau nama pelanggan.'
                    : 'Transaksi yang selesai di Kasir POS akan muncul di sini.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () {
                  if (hasQuery) {
                    _searchController.clear();
                    cashier.setHistorySearchQuery('');
                  } else {
                    cashier.fetchTransactionHistory();
                  }
                },
                icon: Icon(
                  hasQuery ? Icons.clear_all_rounded : Icons.refresh_rounded,
                  size: 18,
                ),
                label: Text(hasQuery ? 'Reset Pencarian' : 'Muat Ulang'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => cashier.fetchTransactionHistory(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: transactions.length,
        itemBuilder: (context, index) {
          final tx = transactions[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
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
      'TUNAI' => (palette.successSoft, palette.success),
      'QRIS' => (palette.infoSoft, palette.info),
      'TRANSFER' => (palette.primarySoft, palette.primary),
      'TEMPO' => (palette.warningSoft, palette.warning),
      _ => (palette.surfaceMuted, palette.textSecondary),
    };

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: nomor_struk (Bold) + Badge jenis_pembayaran
              Row(
                children: [
                  Expanded(
                    child: Text(
                      transaction.nomorStruk,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      transaction.jenisPembayaran,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: badgeFg,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Row 2: tanggal_transaksi + Pelanggan / Kasir
              Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 13.5,
                    color: palette.textMuted,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '${DateFormatter.formatDateTime(transaction.tanggalTransaksi)} • ${transaction.namaPelanggan} (${transaction.namaKasir})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Divider(height: 1, color: palette.border),
              const SizedBox(height: 10),
              // Row 3: total_pembayaran (Emerald Green) + Total item count
              Row(
                children: [
                  Expanded(
                    child: Text(
                      CurrencyFormatter.formatIdr(transaction.totalPembayaran),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: palette.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceMuted,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: palette.border),
                    ),
                    child: Text(
                      '${transaction.totalItemCount} item',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: palette.textMuted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
