import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/pill_filter_row.dart';
import 'package:stelliform_mobile/core/widgets/role_dashboard_widgets.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/finance/controllers/finance_controller.dart';
import 'package:stelliform_mobile/features/finance/data/finance_models.dart';

enum _PnlSegment { overview, pendapatan, pengeluaran }

/// Executive Profit & Loss (Laporan Laba Rugi) analytics screen with segmented
/// pill tabs (`Overview`, `Pendapatan`, `Pengeluaran`), margin trend badge,
/// smooth Indigo area chart, and cost composition donut chart.
class PnlReportScreen extends StatefulWidget {
  const PnlReportScreen({super.key});

  @override
  State<PnlReportScreen> createState() => _PnlReportScreenState();
}

class _PnlReportScreenState extends State<PnlReportScreen> {
  _PnlSegment _segment = _PnlSegment.overview;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (context.read<AuthController>().isRemoteSession) {
        final finance = context.read<FinanceController>();
        await finance.loadFinanceData();
        if (!mounted || finance.lastException == null) return;
        ApiErrorFeedback.showSnackBar(
          context,
          finance.lastException,
          onRetry: finance.loadFinanceData,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceController>();
    final palette = AppColors.of(context);
    final pnl = finance.pnlSummary;
    final isPositive = pnl.netProfit >= 0;
    final totalCost = pnl.cogs + pnl.operatingExpenses + pnl.payrollTotal;

    final trendLabels = const ['HPP', 'Operasional', 'Laba Kotor', 'Omzet'];
    final primaryTrend = switch (_segment) {
      _PnlSegment.overview => [
        pnl.cogs,
        pnl.operatingExpenses + pnl.payrollTotal,
        pnl.grossProfit.clamp(0.0, double.infinity),
        pnl.grossRevenue,
      ],
      _PnlSegment.pendapatan => [
        pnl.tempoReceivables,
        pnl.netProfit.clamp(0.0, double.infinity),
        pnl.grossProfit.clamp(0.0, double.infinity),
        pnl.grossRevenue,
      ],
      _PnlSegment.pengeluaran => [
        pnl.payrollTotal,
        pnl.operatingExpenses,
        pnl.cogs,
        totalCost,
      ],
    };

    final costSegments = [
      DonutChartSegment(
        label: 'HPP Material',
        value: pnl.cogs,
        formattedValue: CurrencyFormatter.formatCompactIdr(pnl.cogs),
        color: palette.primary,
      ),
      DonutChartSegment(
        label: 'Beban Operasional',
        value: pnl.operatingExpenses,
        formattedValue: CurrencyFormatter.formatCompactIdr(
          pnl.operatingExpenses,
        ),
        color: palette.warningIcon,
      ),
      DonutChartSegment(
        label: 'Payroll Karyawan',
        value: pnl.payrollTotal,
        formattedValue: CurrencyFormatter.formatCompactIdr(pnl.payrollTotal),
        color: palette.infoIcon,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Laba Rugi (P&L)'),
        actions: [
          const ThemeToggleButton(),
          if (context.read<AuthController>().isRemoteSession)
            IconButton(
              tooltip: 'Muat Ulang Laporan',
              icon: finance.isLoading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.primary,
                      ),
                    )
                  : const Icon(Icons.refresh_rounded),
              onPressed: finance.isLoading ? null : finance.loadFinanceData,
            ),
        ],
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.pnlReport),
      bottomNavigationBar: const ErpBottomNavBar(
        currentPath: AppRoutes.pnlReport,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (finance.isLoading)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(color: palette.primary),
            ),
          if (finance.errorMessage != null) ...[
            ApiErrorBanner(
              message: finance.errorMessage!,
              onRetry: finance.loadFinanceData,
            ),
            const SizedBox(height: 12),
          ],
          // Segmented Pill Tabs: Overview | Pendapatan | Pengeluaran
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: palette.pillInactiveFill,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _SegmentPillTab(
                    label: 'Overview',
                    selected: _segment == _PnlSegment.overview,
                    onTap: () =>
                        setState(() => _segment = _PnlSegment.overview),
                  ),
                ),
                Expanded(
                  child: _SegmentPillTab(
                    label: 'Pendapatan',
                    selected: _segment == _PnlSegment.pendapatan,
                    onTap: () =>
                        setState(() => _segment = _PnlSegment.pendapatan),
                  ),
                ),
                Expanded(
                  child: _SegmentPillTab(
                    label: 'Pengeluaran',
                    selected: _segment == _PnlSegment.pengeluaran,
                    onTap: () =>
                        setState(() => _segment = _PnlSegment.pengeluaran),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PillFilterRow<String>(
            items: finance.availablePeriods
                .map((p) => PillFilterItem(value: p, label: p))
                .toList(growable: false),
            selectedValue: finance.selectedPeriod,
            onSelected: finance.setSelectedPeriod,
          ),
          const SizedBox(height: 14),

          // Hero Score & Margin Card
          AppSurfaceCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        switch (_segment) {
                          _PnlSegment.overview =>
                            'Laba Bersih (${pnl.periodLabel})',
                          _PnlSegment.pendapatan =>
                            'Pendapatan Kotor (${pnl.periodLabel})',
                          _PnlSegment.pengeluaran =>
                            'Total Beban & HPP (${pnl.periodLabel})',
                        },
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Flexible(
                      child: StatusPillBadge(
                        icon: isPositive
                            ? Icons.trending_up_rounded
                            : Icons.trending_down_rounded,
                        label:
                            '${isPositive ? '+' : ''}${pnl.netMarginPercent.toStringAsFixed(1)}% Margin',
                        color: isPositive ? palette.success : palette.danger,
                        backgroundColor: isPositive
                            ? palette.successBg
                            : palette.dangerBg,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  CurrencyFormatter.formatIdr(switch (_segment) {
                    _PnlSegment.overview => pnl.netProfit,
                    _PnlSegment.pendapatan => pnl.grossRevenue,
                    _PnlSegment.pengeluaran => totalCost,
                  }),
                  style: TextStyle(
                    color: switch (_segment) {
                      _PnlSegment.overview =>
                        isPositive ? palette.primary : palette.danger,
                      _PnlSegment.pendapatan => palette.success,
                      _PnlSegment.pengeluaran => palette.danger,
                    },
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Piutang Tempo Aktif: ${CurrencyFormatter.formatIdr(pnl.tempoReceivables)}',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Smooth Indigo Area Trend Chart Card
          if (_segment != _PnlSegment.pengeluaran) ...[
            AppSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _segment == _PnlSegment.pendapatan
                        ? 'Profil Pendapatan & Margin'
                        : 'Grafik Tren Kinerja Keuangan',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Perbandingan realisasi komponen pada periode ${pnl.periodLabel}.',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SmoothTrendAreaChart(
                    labels: _segment == _PnlSegment.pendapatan
                        ? const ['Piutang', 'Laba Bersih', 'Laba Kotor', 'Omzet']
                        : trendLabels,
                    primarySeries: primaryTrend,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Donut Cost Composition Card
          if (_segment != _PnlSegment.pendapatan) ...[
            AppSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Komposisi Struktur Biaya',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Proporsi HPP material, beban operasional, dan penggajian.',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  DonutCompositionChart(
                    segments: costSegments,
                    centerLabel: CurrencyFormatter.formatCompactIdr(totalCost),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // P&L Statement Card
          AppSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ikhtisar Laba Rugi',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                _PnlRow(
                  label: 'Pendapatan Kotor (Gross Revenue)',
                  amount: pnl.grossRevenue,
                  color: palette.textPrimary,
                  bold: true,
                ),
                _PnlRow(
                  label: 'Harga Pokok Penjualan (HPP)',
                  amount: -pnl.cogs,
                  color: palette.danger,
                ),
                const Divider(height: 18),
                _PnlRow(
                  label: 'Laba Kotor (Gross Profit)',
                  amount: pnl.grossProfit,
                  color: palette.primary,
                  bold: true,
                ),
                _PnlRow(
                  label: 'Beban Operasional & Armada',
                  amount: -pnl.operatingExpenses,
                  color: palette.danger,
                ),
                _PnlRow(
                  label: 'Beban Gaji Karyawan (Payroll)',
                  amount: -pnl.payrollTotal,
                  color: palette.danger,
                ),
                const Divider(height: 18),
                _PnlRow(
                  label: 'Laba Bersih (Net Profit)',
                  amount: pnl.netProfit,
                  color: isPositive ? palette.success : palette.danger,
                  bold: true,
                ),
              ],
            ),
          ),

          if (_segment == _PnlSegment.pengeluaran &&
              finance.expenses.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final ExpenseEntry exp in finance.expenses.take(5))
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
                  onTap: () => ErpNavPaths.go(context, AppRoutes.expenseForm),
                ),
              ),
          ],

          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: CustomButton(
                  label: 'Input Biaya',
                  icon: Icons.add_card_rounded,
                  variant: CustomButtonVariant.secondary,
                  onPressed: () =>
                      ErpNavPaths.go(context, AppRoutes.expenseForm),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CustomButton(
                  label: 'Kelola Payroll',
                  icon: Icons.payments_outlined,
                  variant: CustomButtonVariant.outline,
                  onPressed: () => ErpNavPaths.go(context, AppRoutes.payroll),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SegmentPillTab extends StatelessWidget {
  const _SegmentPillTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Material(
      color: selected ? palette.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? palette.onPrimary : palette.pillInactiveText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PnlRow extends StatelessWidget {
  const _PnlRow({
    required this.label,
    required this.amount,
    required this.color,
    this.bold = false,
  });

  final String label;
  final double amount;
  final Color color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: bold ? 13.5 : 13,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: palette.textPrimary,
              ),
            ),
          ),
          Text(
            CurrencyFormatter.formatIdr(amount),
            style: TextStyle(
              fontSize: bold ? 14.5 : 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
