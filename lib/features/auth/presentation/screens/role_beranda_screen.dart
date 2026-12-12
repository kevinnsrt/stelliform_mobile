import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/metric_mini_card.dart';
import 'package:stelliform_mobile/core/widgets/role_dashboard_widgets.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/cashier/controllers/cashier_controller.dart';
import 'package:stelliform_mobile/features/finance/controllers/finance_controller.dart';
import 'package:stelliform_mobile/features/finance/controllers/payroll_controller.dart';
import 'package:stelliform_mobile/features/owner/presentation/screens/owner_dashboard_screen.dart';
import 'package:stelliform_mobile/features/scm/controllers/procurement_controller.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';
import 'package:stelliform_mobile/features/scm/data/scm_models.dart';

/// Role-adaptive operational Beranda Dashboard for Kasir, Gudang, and Finance
/// (delegating to [OwnerDashboardScreen] for Owner).
class RoleBerandaScreen extends StatefulWidget {
  const RoleBerandaScreen({super.key});

  @override
  State<RoleBerandaScreen> createState() => _RoleBerandaScreenState();
}

class _RoleBerandaScreenState extends State<RoleBerandaScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthController>();
      final role = auth.currentRole;
      if (role == UserRole.kasir) {
        context.read<CashierController>().fetchTransactionHistory();
        if (auth.isRemoteSession) {
          context.read<CashierController>().loadCatalog();
        }
      } else if (role == UserRole.staffGudang) {
        if (auth.isRemoteSession) {
          context.read<ScmController>().loadWarehouseData();
        }
        context.read<ProcurementController>().loadAll(
          procurementEndpoint: ApiEndpoints.procurement,
        );
      } else if (role == UserRole.finance) {
        if (auth.isRemoteSession) {
          context.read<FinanceController>().loadFinanceData();
          context.read<ScmController>().loadWarehouseData(
            includeInventory: false,
            includeOpname: false,
          );
        }
        context.read<ProcurementController>().loadAll(
          procurementEndpoint: ApiEndpoints.financeProcurement,
          includeSuppliers: false,
        );
        context.read<PayrollController>().fetchPayrolls();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final user = auth.currentUser;
    final role = auth.currentRole ?? UserRole.kasir;

    if (role == UserRole.owner) {
      return const OwnerDashboardScreen();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Beranda ${role.label}'),
        actions: const [ThemeToggleButton()],
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.beranda),
      bottomNavigationBar: const ErpBottomNavBar(
        currentPath: AppRoutes.beranda,
      ),
      body: switch (role) {
        UserRole.kasir => _buildKasirBeranda(context, user),
        UserRole.staffGudang => _buildGudangBeranda(context, user),
        UserRole.finance => _buildFinanceBeranda(context, user),
        UserRole.owner => const SizedBox.shrink(),
      },
    );
  }

  Widget _buildKasirBeranda(BuildContext context, AuthUser? user) {
    final palette = AppColors.of(context);
    final cashier = context.watch<CashierController>();
    final txs = cashier.transactionHistory;
    final totalProducts = cashier.filteredProducts.length;
    final lowStock = cashier.filteredProducts.where((p) => p.isLowStock).length;
    final totalRevenue = txs.fold<double>(
      0,
      (sum, tx) => sum + tx.totalPembayaran,
    );
    final paidCount = txs
        .where((tx) => tx.statusPembayaran.toUpperCase() == 'LUNAS')
        .length;
    final paidRatio = txs.isEmpty ? 1.0 : (paidCount / txs.length);

    return RefreshIndicator(
      onRefresh: () async {
        await cashier.fetchTransactionHistory();
        await cashier.loadCatalog();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          DashboardGreetingHeader(user: user, notificationCount: lowStock),
          const SizedBox(height: 16),
          RadialSummaryCard(
            useExecutiveDark: true,
            progress: paidRatio,
            title: 'Penyelesaian Transaksi POS',
            headlineValue: CurrencyFormatter.formatCompactIdr(totalRevenue),
            subtitle:
                '$paidCount dari ${txs.length} transaksi berstatus Lunas • ${cashier.totalLineCount} item di keranjang aktif',
            statusBadgeText: 'Kasir Aktif',
          ),
          const SizedBox(height: 14),
          _buildTwoByTwoGrid([
            MetricMiniCard(
              label: 'Total Transaksi',
              value: '${txs.length}',
              icon: Icons.receipt_long_rounded,
              iconColor: palette.primary,
              iconBackgroundColor: palette.primarySoft,
              onTap: () => context.go(AppRoutes.receiptHistory),
            ),
            MetricMiniCard(
              label: 'Omzet Tercatat',
              value: CurrencyFormatter.formatCompactIdr(totalRevenue),
              icon: Icons.payments_rounded,
              iconColor: palette.successIcon,
              iconBackgroundColor: palette.successBg,
              onTap: () => context.go(AppRoutes.receiptHistory),
            ),
            MetricMiniCard(
              label: 'SKU Katalog',
              value: '$totalProducts SKU',
              icon: Icons.inventory_2_rounded,
              iconColor: palette.infoIcon,
              iconBackgroundColor: palette.infoBg,
              onTap: () => context.go(AppRoutes.posCheckout),
            ),
            MetricMiniCard(
              label: 'Stok Menipis',
              value: '$lowStock SKU',
              icon: Icons.warning_amber_rounded,
              iconColor: lowStock > 0
                  ? palette.dangerIcon
                  : palette.successIcon,
              iconBackgroundColor: lowStock > 0
                  ? palette.dangerBg
                  : palette.successBg,
              onTap: () => context.go(AppRoutes.posCheckout),
            ),
          ]),
          const SizedBox(height: 14),
          QuickActionCirclesRow(
            items: [
              QuickActionItem(
                label: 'Katalog POS',
                icon: Icons.grid_view_rounded,
                onTap: () => context.go(AppRoutes.posCheckout),
              ),
              QuickActionItem(
                label: 'Riwayat',
                icon: Icons.history_rounded,
                iconColor: palette.infoIcon,
                backgroundColor: palette.infoBg,
                onTap: () => context.go(AppRoutes.receiptHistory),
              ),
              QuickActionItem(
                label: 'Struk Akhir',
                icon: Icons.receipt_rounded,
                iconColor: palette.successIcon,
                backgroundColor: palette.successBg,
                onTap: () => context.go(AppRoutes.receipt),
              ),
              QuickActionItem(
                label: 'Slip Gaji',
                icon: Icons.account_balance_wallet_rounded,
                iconColor: palette.warningIcon,
                backgroundColor: palette.warningBg,
                onTap: () => context.go(AppRoutes.myPayrollHistory),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _SectionTitleRow(
            title: 'Transaksi Terbaru Hari Ini',
            actionLabel: 'Semua',
            onAction: () => context.go(AppRoutes.receiptHistory),
          ),
          const SizedBox(height: 10),
          if (txs.isEmpty)
            ErpEmptyState(
              icon: Icons.point_of_sale_rounded,
              title: 'Belum ada transaksi POS hari ini.',
              subtitle: 'Buka Katalog POS untuk mencatat pesanan pelanggan.',
              actionLabel: 'Buka Kasir POS',
              actionIcon: Icons.add_shopping_cart_rounded,
              onAction: () => context.go(AppRoutes.posCheckout),
            )
          else
            for (final tx in txs.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ActivityTaskCard(
                  icon: Icons.receipt_long_rounded,
                  title: '${tx.nomorStruk} • ${tx.namaPelanggan}',
                  subtitle:
                      '${DateFormatter.formatDateTime(tx.tanggalTransaksi)} • ${CurrencyFormatter.formatIdr(tx.totalPembayaran)}',
                  statusLabel: tx.jenisPembayaran,
                  statusColor: palette.success,
                  statusBackgroundColor: palette.successBg,
                  onTap: () => context.go(AppRoutes.receiptHistory),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildGudangBeranda(BuildContext context, AuthUser? user) {
    final palette = AppColors.of(context);
    final scm = context.watch<ScmController>();
    final procurement = context.watch<ProcurementController>();
    final deliveries = scm.deliveries;
    final deliveredCount = deliveries
        .where((d) => d.status == DeliveryStatus.delivered)
        .length;
    final activeTrips = deliveries
        .where(
          (d) =>
              d.status == DeliveryStatus.pending ||
              d.status == DeliveryStatus.inTransit,
        )
        .length;
    final lowStockCount = scm.inventoryProducts
        .where((p) => p.isLowStock)
        .length;
    final openPoCount = procurement.allOrders.length;
    final completionRatio = deliveries.isEmpty
        ? 1.0
        : (deliveredCount / deliveries.length);

    return RefreshIndicator(
      onRefresh: () async {
        await scm.loadWarehouseData();
        await procurement.loadAll(
          procurementEndpoint: ApiEndpoints.procurement,
        );
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          DashboardGreetingHeader(
            user: user,
            notificationCount: activeTrips + lowStockCount,
          ),
          const SizedBox(height: 16),
          RadialSummaryCard(
            useExecutiveDark: true,
            progress: completionRatio,
            title: 'Target Pengantaran Gudang',
            headlineValue: '$deliveredCount / ${deliveries.length} Selesai',
            subtitle:
                '$activeTrips tugas antar aktif • $lowStockCount SKU stok menipis perlu dipantau',
            statusBadgeText: 'Logistik',
          ),
          const SizedBox(height: 14),
          _buildTwoByTwoGrid([
            MetricMiniCard(
              label: 'Tugas Antar Aktif',
              value: '$activeTrips Tugas',
              icon: Icons.local_shipping_rounded,
              iconColor: palette.infoIcon,
              iconBackgroundColor: palette.infoBg,
              onTap: () => context.go(AppRoutes.deliveryDispatch),
            ),
            MetricMiniCard(
              label: 'Terkirim (POD)',
              value: '$deliveredCount SJ',
              icon: Icons.verified_rounded,
              iconColor: palette.successIcon,
              iconBackgroundColor: palette.successBg,
              onTap: () => context.go(AppRoutes.deliveryDispatch),
            ),
            MetricMiniCard(
              label: 'Stok Menipis',
              value: '$lowStockCount SKU',
              icon: Icons.warning_amber_rounded,
              iconColor: lowStockCount > 0
                  ? palette.dangerIcon
                  : palette.successIcon,
              iconBackgroundColor: lowStockCount > 0
                  ? palette.dangerBg
                  : palette.successBg,
              onTap: () => context.go(AppRoutes.stockOpname),
            ),
            MetricMiniCard(
              label: 'Pengadaan (PO)',
              value: '$openPoCount PO',
              icon: Icons.shopping_cart_rounded,
              iconColor: palette.warningIcon,
              iconBackgroundColor: palette.warningBg,
              onTap: () => context.go(AppRoutes.procurement),
            ),
          ]),
          const SizedBox(height: 14),
          QuickActionCirclesRow(
            items: [
              QuickActionItem(
                label: 'Opname Stok',
                icon: Icons.inventory_2_rounded,
                onTap: () => context.go(AppRoutes.stockOpname),
              ),
              QuickActionItem(
                label: 'Ajukan PO',
                icon: Icons.add_shopping_cart_rounded,
                iconColor: palette.warningIcon,
                backgroundColor: palette.warningBg,
                onTap: () => context.go(AppRoutes.procurement),
              ),
              QuickActionItem(
                label: 'Pengiriman',
                icon: Icons.local_shipping_rounded,
                iconColor: palette.infoIcon,
                backgroundColor: palette.infoBg,
                onTap: () => context.go(AppRoutes.deliveryDispatch),
              ),
              QuickActionItem(
                label: 'Slip Gaji',
                icon: Icons.payments_rounded,
                iconColor: palette.successIcon,
                backgroundColor: palette.successBg,
                onTap: () => context.go(AppRoutes.myPayrollHistory),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _SectionTitleRow(
            title: 'Tugas Pengiriman & Opname Hari Ini',
            actionLabel: 'Buka Pengiriman',
            onAction: () => context.go(AppRoutes.deliveryDispatch),
          ),
          const SizedBox(height: 10),
          if (deliveries.isEmpty)
            ErpEmptyState(
              icon: Icons.local_shipping_outlined,
              title: 'Belum ada tugas pengantaran hari ini.',
              subtitle: 'Pesanan delivery dari Kasir POS akan muncul di sini.',
              actionLabel: 'Cek Stok Gudang',
              actionIcon: Icons.inventory_2_outlined,
              onAction: () => context.go(AppRoutes.stockOpname),
            )
          else
            for (final d in deliveries.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ActivityTaskCard(
                  icon: d.status.icon,
                  title: '${d.suratJalanNumber} • ${d.customerName}',
                  subtitle:
                      '${DateFormatter.formatDateTime(d.scheduledAt)} • ${d.destinationAddress}',
                  statusLabel: d.status.label,
                  statusColor: d.status.colorFor(palette),
                  statusBackgroundColor: d.status.softColorFor(palette),
                  onTap: () => context.go(AppRoutes.deliveryDispatch),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildFinanceBeranda(BuildContext context, AuthUser? user) {
    final palette = AppColors.of(context);
    final finance = context.watch<FinanceController>();
    final scm = context.watch<ScmController>();
    final procurement = context.watch<ProcurementController>();
    final payroll = context.watch<PayrollController>();

    final pnl = finance.pnlSummary;
    final unverifiedPod = scm.deliveries
        .where(
          (d) => d.status == DeliveryStatus.delivered && !d.isFinanceVerified,
        )
        .length;
    final pendingPo = procurement.financePendingQueue.length;
    final marginRatio = (pnl.netMarginPercent / 100).clamp(0.0, 1.0);

    return RefreshIndicator(
      onRefresh: () async {
        await finance.loadFinanceData();
        await payroll.fetchPayrolls();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          DashboardGreetingHeader(
            user: user,
            notificationCount: unverifiedPod + pendingPo,
          ),
          const SizedBox(height: 16),
          RadialSummaryCard(
            useExecutiveDark: true,
            progress: marginRatio,
            progressLabel: '${pnl.netMarginPercent.toStringAsFixed(1)}%',
            title: 'Margin Laba Bersih (${pnl.periodLabel})',
            headlineValue: CurrencyFormatter.formatCompactIdr(pnl.netProfit),
            subtitle:
                '$pendingPo PO menunggu verifikasi • $unverifiedPod POD siap diverifikasi insentif',
            statusBadgeText: 'Finance',
          ),
          const SizedBox(height: 14),
          _buildTwoByTwoGrid([
            MetricMiniCard(
              label: 'Pendapatan Kotor',
              value: CurrencyFormatter.formatCompactIdr(pnl.grossRevenue),
              icon: Icons.trending_up_rounded,
              iconColor: palette.successIcon,
              iconBackgroundColor: palette.successBg,
              onTap: () => context.go(AppRoutes.pnlReport),
            ),
            MetricMiniCard(
              label: 'Beban Operasional',
              value: CurrencyFormatter.formatCompactIdr(pnl.operatingExpenses),
              icon: Icons.receipt_long_rounded,
              iconColor: palette.dangerIcon,
              iconBackgroundColor: palette.dangerBg,
              onTap: () => context.go(AppRoutes.expenseForm),
            ),
            MetricMiniCard(
              label: 'Antrean PO Finance',
              value: '$pendingPo PO',
              icon: Icons.rule_folder_rounded,
              iconColor: palette.warningIcon,
              iconBackgroundColor: palette.warningBg,
              onTap: () => context.go(AppRoutes.financeProcurement),
            ),
            MetricMiniCard(
              label: 'Verifikasi POD',
              value: '$unverifiedPod SJ',
              icon: Icons.verified_user_rounded,
              iconColor: palette.infoIcon,
              iconBackgroundColor: palette.infoBg,
              onTap: () => context.go(AppRoutes.deliveryDispatch),
            ),
          ]),
          const SizedBox(height: 14),
          QuickActionCirclesRow(
            items: [
              QuickActionItem(
                label: 'Catat Biaya',
                icon: Icons.add_card_rounded,
                onTap: () => context.go(AppRoutes.expenseForm),
              ),
              QuickActionItem(
                label: 'Verif POD',
                icon: Icons.local_shipping_rounded,
                iconColor: palette.infoIcon,
                backgroundColor: palette.infoBg,
                onTap: () => context.go(AppRoutes.deliveryDispatch),
              ),
              QuickActionItem(
                label: 'Verif PO',
                icon: Icons.fact_check_rounded,
                iconColor: palette.warningIcon,
                backgroundColor: palette.warningBg,
                onTap: () => context.go(AppRoutes.financeProcurement),
              ),
              QuickActionItem(
                label: 'Payroll',
                icon: Icons.payments_rounded,
                iconColor: palette.successIcon,
                backgroundColor: palette.successBg,
                onTap: () => context.go(AppRoutes.payroll),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _SectionTitleRow(
            title: 'Aktivitas Keuangan & Pengeluaran',
            actionLabel: 'Input Biaya',
            onAction: () => context.go(AppRoutes.expenseForm),
          ),
          const SizedBox(height: 10),
          if (finance.expenses.isEmpty && pendingPo == 0)
            ErpEmptyState(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Belum ada transaksi biaya baru hari ini.',
              subtitle:
                  'Catat pengeluaran operasional atau periksa laporan Laba Rugi.',
              actionLabel: 'Catat Pengeluaran',
              actionIcon: Icons.add_card_rounded,
              onAction: () => context.go(AppRoutes.expenseForm),
            )
          else ...[
            for (final po in procurement.financePendingQueue.take(2))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ActivityTaskCard(
                  icon: Icons.rule_folder_rounded,
                  title: '${po.nomorPengadaan} • ${po.supplier.namaSupplier}',
                  subtitle:
                      '${DateFormatter.formatDateTime(po.tanggalPengajuan)} • ${CurrencyFormatter.formatIdr(po.totalEstimasi)}',
                  statusLabel: po.status.label,
                  statusColor: po.status.colorFor(palette),
                  statusBackgroundColor: po.status.softColorFor(palette),
                  onTap: () => context.go(AppRoutes.financeProcurement),
                ),
              ),
            for (final exp in finance.expenses.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ActivityTaskCard(
                  icon: exp.category.icon,
                  title: exp.title,
                  subtitle:
                      '${DateFormatter.formatDateTime(exp.date)} • ${CurrencyFormatter.formatIdr(exp.amount)}',
                  statusLabel: exp.category.label,
                  statusColor: palette.danger,
                  statusBackgroundColor: palette.dangerBg,
                  onTap: () => context.go(AppRoutes.expenseForm),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildTwoByTwoGrid(List<Widget> cards) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 310) {
          return Column(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                cards[i],
              ],
            ],
          );
        }
        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[1]),
                ],
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[2]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[3]),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SectionTitleRow extends StatelessWidget {
  const _SectionTitleRow({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
        ),
        TextButton(onPressed: onAction, child: Text(actionLabel)),
      ],
    );
  }
}
