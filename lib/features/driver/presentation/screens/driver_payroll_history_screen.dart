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
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/finance/controllers/payroll_controller.dart';
import 'package:stelliform_mobile/features/finance/data/models/payroll_model.dart';
import 'package:stelliform_mobile/features/finance/presentation/screens/payroll_detail_sheet.dart';

/// Employee & driver self-service payroll history screen (`GET /api/v1/user/payroll/history`).
class DriverPayrollHistoryScreen extends StatefulWidget {
  /// Creates a [DriverPayrollHistoryScreen].
  const DriverPayrollHistoryScreen({super.key});

  @override
  State<DriverPayrollHistoryScreen> createState() =>
      _DriverPayrollHistoryScreenState();
}

class _DriverPayrollHistoryScreenState
    extends State<DriverPayrollHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthController>();
      context.read<PayrollController>().fetchMyPayrollHistory(
        currentUser: auth.currentUser,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PayrollController>();
    final auth = context.watch<AuthController>();
    final palette = AppColors.of(context);
    final slips = controller.myPayrollHistoryFor(auth.currentUser);
    final totalReceived = slips
        .where((s) => s.isPaid)
        .fold<double>(0, (sum, s) => sum + s.gajiBersih);
    final canFetchFinanceDetail =
        auth.currentRole == UserRole.finance ||
        auth.currentRole == UserRole.owner;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Slip Gaji Saya'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Muat Ulang Slip Gaji',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: controller.isMyHistoryLoading
                ? null
                : controller.fetchMyPayrollHistory,
          ),
          if (auth.currentRole == UserRole.kurir)
            IconButton(
              tooltip: 'Kembali ke POD Kurir',
              icon: const Icon(Icons.local_shipping_outlined),
              onPressed: () => context.go(AppRoutes.driverPod),
            ),
        ],
      ),
      drawer: const ErpNavigationDrawer(
        currentPath: AppRoutes.myPayrollHistory,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: controller.fetchMyPayrollHistory,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (controller.errorMessage != null) ...[
                ApiErrorBanner(
                  message: controller.errorMessage!,
                  onRetry: controller.fetchMyPayrollHistory,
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
                      auth.currentUser?.name ?? 'Karyawan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Total Gaji Cair (${slips.where((s) => s.isPaid).length} slip dibayar)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      CurrencyFormatter.formatIdr(totalReceived),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: palette.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (controller.isMyHistoryLoading && slips.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: LoadingIndicator(
                    message: 'Memuat riwayat slip gaji Anda...',
                  ),
                )
              else if (slips.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.border),
                  ),
                  child: Text(
                    'Belum ada riwayat slip gaji untuk akun ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: palette.textSecondary,
                    ),
                  ),
                )
              else
                ...slips.map(
                  (slip) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _MyPayrollCard(
                      slip: slip,
                      onTap: () => showPayrollDetailSheet(
                        context,
                        payroll: slip,
                        onLoadDetail: canFetchFinanceDetail
                            ? controller.fetchPayrollDetail
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MyPayrollCard extends StatelessWidget {
  const _MyPayrollCard({required this.slip, required this.onTap});

  final PayrollModel slip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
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
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          slip.nomorSlip,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: palette.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          slip.periodLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: slip.status.softColorFor(palette),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      slip.status.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: slip.status.colorFor(palette),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _BreakdownRow(
                label: 'Gaji Pokok',
                value: CurrencyFormatter.formatIdr(slip.gajiPokok),
              ),
              _BreakdownRow(
                label: '+ Insentif Pengantaran',
                value: CurrencyFormatter.formatIdr(slip.totalInsentif),
                valueColor: palette.info,
              ),
              if (slip.totalPotongan > 0)
                _BreakdownRow(
                  label: '- Potongan Kasbon',
                  value: '-${CurrencyFormatter.formatIdr(slip.totalPotongan)}',
                  valueColor: palette.danger,
                ),
              const Divider(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      slip.tanggalDibayar != null
                          ? 'Dibayar ${DateFormatter.formatFullDate(slip.tanggalDibayar!)}'
                          : 'Tap untuk rincian slip',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    CurrencyFormatter.formatIdr(slip.gajiBersih),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: palette.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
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

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: valueColor ?? palette.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
