import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/owner/controllers/owner_controller.dart';
import 'package:stelliform_mobile/features/owner/data/owner_models.dart';

/// Executive analytics and operational control screen for Store Owner.
class OwnerDashboardScreen extends StatefulWidget {
  /// Creates an [OwnerDashboardScreen].
  const OwnerDashboardScreen({super.key});

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (context.read<AuthController>().isRemoteSession) {
        final owner = context.read<OwnerController>();
        await owner.refreshAnalytics();
        if (!mounted || owner.lastException == null) return;
        ApiErrorFeedback.showSnackBar(
          context,
          owner.lastException,
          onRetry: owner.refreshAnalytics,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final owner = context.watch<OwnerController>();
    final palette = AppColors.of(context);
    final snapshot = owner.snapshot;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Owner Executive Dashboard'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Muat Ulang Analitik',
            icon: owner.isRefreshing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: palette.primary,
                    ),
                  )
                : const Icon(Icons.refresh_rounded),
            onPressed: owner.isRefreshing ? null : owner.refreshAnalytics,
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.ownerDashboard),
      body: RefreshIndicator(
        onRefresh: owner.refreshAnalytics,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (owner.isRefreshing)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: LinearProgressIndicator(color: palette.primary),
              ),
            if (owner.errorMessage != null) ...[
              ApiErrorBanner(
                message: owner.errorMessage!,
                onRetry: owner.refreshAnalytics,
              ),
              const SizedBox(height: 12),
            ],
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TB. DOBRAK MANDIRI',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Pembaruan terakhir: ${DateFormatter.formatFullDate(snapshot.lastUpdated)}',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: AnalyticsPeriod.values.map((period) {
                      final isSelected = owner.selectedPeriod == period;
                      return ChoiceChip(
                        label: Text(period.label),
                        selected: isSelected,
                        onSelected: (_) => owner.setPeriod(period),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Primary Administration Actions (above the fold on compact mobile screens)
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    label: 'User Management',
                    icon: Icons.manage_accounts_rounded,
                    variant: CustomButtonVariant.secondary,
                    onPressed: () => context.go(AppRoutes.userManagement),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CustomButton(
                    label: 'Financial Reports',
                    icon: Icons.assessment_rounded,
                    variant: CustomButtonVariant.primary,
                    onPressed: () => context.go(AppRoutes.pnlReport),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: Icon(
                    Icons.fact_check_rounded,
                    size: 16,
                    color: palette.primary,
                  ),
                  label: const Text('Approval PO'),
                  onPressed: () => context.go(AppRoutes.ownerProcurement),
                ),
                ActionChip(
                  avatar: Icon(
                    Icons.factory_rounded,
                    size: 16,
                    color: palette.primary,
                  ),
                  label: const Text('Master Supplier'),
                  onPressed: () => context.go(AppRoutes.supplierManagement),
                ),
                ActionChip(
                  avatar: Icon(
                    Icons.groups_rounded,
                    size: 16,
                    color: palette.primary,
                  ),
                  label: const Text('Master Pelanggan'),
                  onPressed: () => context.go(AppRoutes.customerManagement),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Focal Financial Ledger Panel (hierarchical focal point)
            LayoutBuilder(
              builder: (context, constraints) {
                final sideBySide = constraints.maxWidth >= 520;
                final revBlock = _PrimaryFinancialBlock(
                  title: 'Gross Revenue',
                  value: CurrencyFormatter.formatCompactIdr(
                    snapshot.grossRevenue,
                  ),
                  subtitle:
                      '${snapshot.totalTransactions} transaksi (${owner.selectedPeriod.label})',
                  badgeText: owner.selectedPeriod.label,
                  accentColor: palette.primary,
                  icon: Icons.payments_outlined,
                );
                final profitBlock = _PrimaryFinancialBlock(
                  title: 'Net Profit',
                  value: CurrencyFormatter.formatCompactIdr(snapshot.netProfit),
                  subtitle:
                      'Margin bersih ${snapshot.netMarginPercent.toStringAsFixed(1)}%',
                  badgeText: 'Lihat P&L',
                  accentColor: palette.success,
                  icon: Icons.account_balance_wallet_outlined,
                  onTap: () => context.go(AppRoutes.pnlReport),
                );

                if (sideBySide) {
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: revBlock),
                        const SizedBox(width: 10),
                        Expanded(child: profitBlock),
                      ],
                    ),
                  );
                }
                return Column(
                  children: [
                    revBlock,
                    const SizedBox(height: 10),
                    profitBlock,
                  ],
                );
              },
            ),
            const SizedBox(height: 10),

            // Secondary Operational Health Row (overflow-safe intrinsic layout)
            LayoutBuilder(
              builder: (context, constraints) {
                final twoCols = constraints.maxWidth >= 320;
                final deliveriesCard = _OperationalStatCard(
                  title: 'Active Deliveries',
                  value: '${snapshot.activeDeliveries} Armada',
                  subtitle:
                      '${snapshot.pendingDeliveries} Pending • ${snapshot.inTransitDeliveries} Transit',
                  badgeText: '${snapshot.deliveredCount} Selesai',
                  accentColor: palette.info,
                  icon: Icons.local_shipping_outlined,
                  onTap: () => context.go(AppRoutes.deliveryDispatch),
                );
                final stockCard = _OperationalStatCard(
                  title: 'Low-Stock Alerts',
                  value: '${snapshot.lowStockProducts.length} SKU',
                  subtitle: snapshot.lowStockProducts.isEmpty
                      ? 'Seluruh stok di atas minimum'
                      : 'Perlu pengajuan PO segera',
                  badgeText: snapshot.lowStockProducts.isEmpty
                      ? 'Stok Aman'
                      : 'Kritis',
                  accentColor: snapshot.lowStockProducts.isEmpty
                      ? palette.success
                      : palette.danger,
                  icon: Icons.warning_amber_rounded,
                  onTap: () => context.go(AppRoutes.stockOpname),
                );

                if (!twoCols) {
                  return Column(
                    children: [
                      deliveriesCard,
                      const SizedBox(height: 10),
                      stockCard,
                    ],
                  );
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: deliveriesCard),
                      const SizedBox(width: 10),
                      Expanded(child: stockCard),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),

            // Low-Stock Alerts Section
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(
                              Icons.inventory_2_outlined,
                              color: snapshot.lowStockProducts.isEmpty
                                  ? palette.success
                                  : palette.danger,
                              size: 19,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Peringatan Stok Menipis',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go(AppRoutes.stockOpname),
                        child: const Text('Stock Opname'),
                      ),
                    ],
                  ),
                  if (snapshot.lowStockProducts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Semua material bangunan berada di atas batas minimum.',
                        style: TextStyle(color: palette.textSecondary),
                      ),
                    )
                  else ...[
                    for (
                      var i = 0;
                      i < snapshot.lowStockProducts.length;
                      i++
                    ) ...[
                      const Divider(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  snapshot.lowStockProducts[i].name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                Text(
                                  'SKU: ${snapshot.lowStockProducts[i].sku} • Min: ${snapshot.lowStockProducts[i].baseUnit.formatQuantity(snapshot.lowStockProducts[i].minStockThreshold)}',
                                  style: TextStyle(
                                    fontSize: 11.5,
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
                            label:
                                'Sisa ${snapshot.lowStockProducts[i].baseUnit.formatQuantity(snapshot.lowStockProducts[i].stockQuantity)}',
                            color: palette.danger,
                            backgroundColor: palette.dangerSoft,
                          ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Revenue vs Expense Bar Chart + Payment Mix Section
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Perbandingan Omzet vs Beban Harian',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Menjawab apakah omzet harian menutup HPP dan biaya operasional.',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      _ChartLegendDot(
                        color: palette.primary,
                        label: 'Omzet Penjualan',
                      ),
                      _ChartLegendDot(
                        color: palette.controlBorder,
                        label: 'Beban HPP & Operasional',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _RevenueComparisonBars(points: snapshot.revenueTrend),
                  const Divider(height: 24),
                  Text(
                    'Komposisi Metode Pembayaran',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...snapshot.paymentBreakdown.map(
                    (share) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  share.method.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${share.percentage.toInt()}% (${CurrencyFormatter.formatCompactIdr(share.amount)})',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textSecondary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: share.percentage / 100,
                              minHeight: 7,
                              backgroundColor: palette.surfaceMuted,
                              color: palette.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Operational Division Shortcuts
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Akses Cepat Divisi Toko',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: Icon(
                          Icons.point_of_sale_rounded,
                          size: 16,
                          color: palette.primary,
                        ),
                        label: const Text('POS Kasir'),
                        onPressed: () => context.go(AppRoutes.posCheckout),
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.add_card_rounded,
                          size: 16,
                          color: palette.primary,
                        ),
                        label: const Text('Catat Biaya'),
                        onPressed: () => context.go(AppRoutes.expenseForm),
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.payments_rounded,
                          size: 16,
                          color: palette.primary,
                        ),
                        label: const Text('Payroll Staff'),
                        onPressed: () => context.go(AppRoutes.payroll),
                      ),
                    ],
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

class _PrimaryFinancialBlock extends StatelessWidget {
  const _PrimaryFinancialBlock({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.badgeText,
    required this.accentColor,
    required this.icon,
    this.onTap,
  });

  final String title;
  final String value;
  final String subtitle;
  final String badgeText;
  final Color accentColor;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.4),
              width: 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: accentColor, size: 19),
                      const SizedBox(width: 6),
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: ErpStatusBadge(
                      label: badgeText,
                      color: accentColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                  letterSpacing: -0.4,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: palette.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OperationalStatCard extends StatelessWidget {
  const _OperationalStatCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.badgeText,
    required this.accentColor,
    required this.icon,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final String value;
  final String badgeText;
  final Color accentColor;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: accentColor, size: 19),
                  const SizedBox(width: 6),
                  Flexible(
                    child: ErpStatusBadge(
                      label: badgeText,
                      color: accentColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: palette.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChartLegendDot extends StatelessWidget {
  const _ChartLegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: palette.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _RevenueComparisonBars extends StatelessWidget {
  const _RevenueComparisonBars({required this.points});

  final List<RevenueTrendPoint> points;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    if (points.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'Belum ada data tren omzet pada periode ini.',
          style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
        ),
      );
    }
    final maxRevenue = points.fold<double>(
      1,
      (max, p) => p.revenue > max ? p.revenue : max,
    );

    return SizedBox(
      height: 132,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: points.map((point) {
          final revHeight = (point.revenue / maxRevenue) * 90;
          final expHeight = (point.expense / maxRevenue) * 90;
          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      width: 10,
                      height: revHeight.clamp(8, 90),
                      decoration: BoxDecoration(
                        color: palette.primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      width: 10,
                      height: expHeight.clamp(6, 90),
                      decoration: BoxDecoration(
                        color: palette.controlBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  point.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
