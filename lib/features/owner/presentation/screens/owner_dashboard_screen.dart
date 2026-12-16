import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/metric_mini_card.dart';
import 'package:stelliform_mobile/core/widgets/pill_filter_row.dart';
import 'package:stelliform_mobile/core/widgets/role_dashboard_widgets.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/owner/controllers/owner_controller.dart';
import 'package:stelliform_mobile/features/owner/data/owner_models.dart';
import 'package:stelliform_mobile/features/scm/controllers/procurement_controller.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';

/// Executive analytics and operational control screen for Store Owner.
class OwnerDashboardScreen extends StatefulWidget {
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
        final procurement = context.read<ProcurementController>();
        final scm = context.read<ScmController>();
        await Future.wait([
          owner.refreshAnalytics(),
          procurement.loadAll(
            procurementEndpoint: ApiEndpoints.ownerProcurement,
            includeSuppliers: false,
          ),
          scm.loadWarehouseData(
            includeInventory: false,
            includeDeliveries: false,
          ),
        ]);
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
    final auth = context.watch<AuthController>();
    final palette = AppColors.of(context);
    final snapshot = owner.snapshot;

    final marginRatio = (snapshot.netMarginPercent / 100).clamp(0.0, 1.0);
    final paymentColors = [
      palette.primary,
      palette.successIcon,
      palette.infoIcon,
      palette.warningIcon,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Owner Executive Dashboard'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Pengaturan Toko',
            icon: const Icon(Icons.storefront_rounded),
            onPressed: () => ErpNavPaths.go(context, AppRoutes.storeSettings),
          ),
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
      bottomNavigationBar: const ErpBottomNavBar(
        currentPath: AppRoutes.ownerDashboard,
      ),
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
            DashboardGreetingHeader(
              user: auth.currentUser,
              notificationCount: snapshot.lowStockProducts.length,
            ),
            const SizedBox(height: 14),
            PillFilterRow<AnalyticsPeriod>(
              items: AnalyticsPeriod.values
                  .map((p) => PillFilterItem(value: p, label: p.label))
                  .toList(growable: false),
              selectedValue: owner.selectedPeriod,
              onSelected: owner.setPeriod,
            ),
            const SizedBox(height: 14),

            // 1. Primary Radial Summary Card (Deep Midnight Navy Executive Banner)
            RadialSummaryCard(
              useExecutiveDark: true,
              progress: marginRatio,
              progressLabel: '${snapshot.netMarginPercent.toStringAsFixed(1)}%',
              title: 'TB. Dobrak Mandiri • ${owner.selectedPeriod.label}',
              headlineValue: CurrencyFormatter.formatCompactIdr(
                snapshot.netProfit,
              ),
              subtitle:
                  '${snapshot.totalTransactions} transaksi • Pembaruan ${DateFormatter.formatFullDate(snapshot.lastUpdated)}',
              statusBadgeText: 'Laba Bersih',
            ),
            const SizedBox(height: 14),

            // 2. Quick Actions Row (4 circular pastel 48x48 buttons)
            QuickActionCirclesRow(
              items: [
                QuickActionItem(
                  label: 'Approval PO',
                  icon: Icons.fact_check_rounded,
                  onTap: () =>
                      ErpNavPaths.go(context, AppRoutes.ownerProcurement),
                ),
                QuickActionItem(
                  label: 'Master Supplier',
                  icon: Icons.factory_rounded,
                  iconColor: palette.infoIcon,
                  backgroundColor: palette.infoBg,
                  onTap: () =>
                      ErpNavPaths.go(context, AppRoutes.supplierManagement),
                ),
                QuickActionItem(
                  label: 'Master Pelanggan',
                  icon: Icons.groups_rounded,
                  iconColor: palette.successIcon,
                  backgroundColor: palette.successBg,
                  onTap: () =>
                      ErpNavPaths.go(context, AppRoutes.customerManagement),
                ),
                QuickActionItem(
                  label: 'POS Kasir',
                  icon: Icons.point_of_sale_rounded,
                  iconColor: palette.warningIcon,
                  backgroundColor: palette.warningBg,
                  onTap: () => ErpNavPaths.go(context, AppRoutes.posCheckout),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Executive Admin Dual Action Buttons
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    label: 'User Management',
                    icon: Icons.manage_accounts_rounded,
                    variant: CustomButtonVariant.secondary,
                    onPressed: () =>
                        ErpNavPaths.go(context, AppRoutes.userManagement),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CustomButton(
                    label: 'Financial Reports',
                    icon: Icons.assessment_rounded,
                    variant: CustomButtonVariant.executive,
                    onPressed: () =>
                        ErpNavPaths.go(context, AppRoutes.pnlReport),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    label: 'Master Produk',
                    icon: Icons.inventory_rounded,
                    variant: CustomButtonVariant.secondary,
                    onPressed: () =>
                        ErpNavPaths.go(context, AppRoutes.productMaster),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CustomButton(
                    label: 'Approval Gaji',
                    icon: Icons.payments_rounded,
                    variant: CustomButtonVariant.secondary,
                    onPressed: () =>
                        ErpNavPaths.go(context, AppRoutes.payroll),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 3. 2x2 Mini-KPI Grid
            LayoutBuilder(
              builder: (context, constraints) {
                final twoCols = constraints.maxWidth >= 320;
                final revCard = MetricMiniCard(
                  label: 'Gross Revenue',
                  value: CurrencyFormatter.formatCompactIdr(
                    snapshot.grossRevenue,
                  ),
                  subtitle: '${snapshot.totalTransactions} transaksi',
                  badgeText: owner.selectedPeriod.label,
                  icon: Icons.payments_rounded,
                  iconColor: palette.primary,
                  iconBackgroundColor: palette.primarySoft,
                );
                final profitCard = MetricMiniCard(
                  label: 'Net Profit',
                  value: CurrencyFormatter.formatCompactIdr(snapshot.netProfit),
                  subtitle:
                      'Margin ${snapshot.netMarginPercent.toStringAsFixed(1)}%',
                  badgeText: 'P&L',
                  icon: Icons.account_balance_wallet_rounded,
                  iconColor: palette.successIcon,
                  iconBackgroundColor: palette.successBg,
                  badgeColor: palette.success,
                  badgeBackgroundColor: palette.successBg,
                  onTap: () => ErpNavPaths.go(context, AppRoutes.pnlReport),
                );
                final deliveriesCard = MetricMiniCard(
                  label: 'Active Deliveries',
                  value: '${snapshot.activeDeliveries} Armada',
                  subtitle:
                      '${snapshot.pendingDeliveries} Pending • ${snapshot.inTransitDeliveries} Transit',
                  badgeText: '${snapshot.deliveredCount} Selesai',
                  icon: Icons.local_shipping_rounded,
                  iconColor: palette.infoIcon,
                  iconBackgroundColor: palette.infoBg,
                  badgeColor: palette.info,
                  badgeBackgroundColor: palette.infoBg,
                  onTap: () =>
                      ErpNavPaths.go(context, AppRoutes.deliveryDispatch),
                );
                final stockCard = MetricMiniCard(
                  label: 'Low-Stock Alerts',
                  value: '${snapshot.lowStockProducts.length} SKU',
                  subtitle: snapshot.lowStockProducts.isEmpty
                      ? 'Stok di atas minimum'
                      : 'Perlu pengajuan PO',
                  badgeText: snapshot.lowStockProducts.isEmpty
                      ? 'Aman'
                      : 'Kritis',
                  icon: Icons.warning_amber_rounded,
                  iconColor: snapshot.lowStockProducts.isEmpty
                      ? palette.successIcon
                      : palette.dangerIcon,
                  iconBackgroundColor: snapshot.lowStockProducts.isEmpty
                      ? palette.successBg
                      : palette.dangerBg,
                  badgeColor: snapshot.lowStockProducts.isEmpty
                      ? palette.success
                      : palette.danger,
                  badgeBackgroundColor: snapshot.lowStockProducts.isEmpty
                      ? palette.successBg
                      : palette.dangerBg,
                  onTap: () => ErpNavPaths.go(context, AppRoutes.stockOpname),
                );

                if (!twoCols) {
                  return Column(
                    children: [
                      revCard,
                      const SizedBox(height: 10),
                      profitCard,
                      const SizedBox(height: 10),
                      deliveriesCard,
                      const SizedBox(height: 10),
                      stockCard,
                    ],
                  );
                }

                return Column(
                  children: [
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: revCard),
                          const SizedBox(width: 12),
                          Expanded(child: profitCard),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: deliveriesCard),
                          const SizedBox(width: 12),
                          Expanded(child: stockCard),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),

            // 4. Smooth Indigo Trend Chart + Payment Mix Donut Chart
            AppSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Perbandingan Omzet vs Beban Harian',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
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
                  SmoothTrendAreaChart(
                    labels: snapshot.revenueTrend
                        .map((p) => p.label)
                        .toList(growable: false),
                    primarySeries: snapshot.revenueTrend
                        .map((p) => p.revenue)
                        .toList(growable: false),
                    secondarySeries: snapshot.revenueTrend
                        .map((p) => p.expense)
                        .toList(growable: false),
                  ),
                  if (snapshot.paymentBreakdown.isNotEmpty) ...[
                    const Divider(height: 26),
                    Text(
                      'Komposisi Metode Pembayaran',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DonutCompositionChart(
                      centerLabel: '${snapshot.totalTransactions} Tx',
                      segments: [
                        for (
                          var i = 0;
                          i < snapshot.paymentBreakdown.length;
                          i++
                        )
                          DonutChartSegment(
                            label: snapshot.paymentBreakdown[i].method.label,
                            value: snapshot.paymentBreakdown[i].amount > 0
                                ? snapshot.paymentBreakdown[i].amount
                                : snapshot.paymentBreakdown[i].percentage,
                            formattedValue: CurrencyFormatter.formatCompactIdr(
                              snapshot.paymentBreakdown[i].amount,
                            ),
                            color: paymentColors[i % paymentColors.length],
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 5. Today's Operational Alerts & Tasks List
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Peringatan Stok & Tugas Hari Ini',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      ErpNavPaths.go(context, AppRoutes.stockOpname),
                  child: const Text('Stock Opname'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (snapshot.lowStockProducts.isEmpty)
              AppSurfaceCard(
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: palette.successBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.check_circle_rounded,
                        size: 20,
                        color: palette.successIcon,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Semua material bangunan berada di atas batas minimum.',
                        style: TextStyle(
                          fontSize: 13,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final item in snapshot.lowStockProducts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ActivityTaskCard(
                    icon: Icons.warning_amber_rounded,
                    title: item.name,
                    subtitle:
                        'SKU: ${item.sku} • Min: ${item.baseUnit.formatQuantity(item.minStockThreshold)}',
                    statusLabel:
                        'Sisa ${item.baseUnit.formatQuantity(item.stockQuantity)}',
                    statusColor: palette.danger,
                    statusBackgroundColor: palette.dangerBg,
                    onTap: () => ErpNavPaths.go(context, AppRoutes.stockOpname),
                  ),
                ),
          ],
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
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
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
