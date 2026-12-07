import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/finance/controllers/payroll_controller.dart';
import 'package:stelliform_mobile/features/finance/data/models/payroll_model.dart';
import 'package:stelliform_mobile/features/finance/presentation/screens/payroll_detail_sheet.dart';

/// Employee & driver payroll management screen for Finance and Owner roles.
class PayrollScreen extends StatefulWidget {
  /// Creates a [PayrollScreen].
  const PayrollScreen({super.key});

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<PayrollController>().fetchPayrolls();
    });
  }

  Future<void> _showGeneratePayrollDialog() async {
    final controller = context.read<PayrollController>();
    final employees = controller.employeeOptions;
    AuthUser? selectedEmployee = employees.isNotEmpty ? employees.first : null;
    final userIdCtrl = TextEditingController(
      text: (selectedEmployee?.numericId ?? 1).toString(),
    );
    final baseSalaryCtrl = TextEditingController(text: '3500000');
    final deductionCtrl = TextEditingController(text: '0');
    final notesCtrl = TextEditingController();

    final now = DateTime.now();
    int selectedMonth = now.month;
    int selectedYear = now.year;
    String? formError;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: const Text('Buat Draf Gaji'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (employees.isNotEmpty) ...[
                  DropdownButtonFormField<AuthUser>(
                    initialValue: selectedEmployee,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Karyawan'),
                    items: employees
                        .map(
                          (u) => DropdownMenuItem(
                            value: u,
                            child: Text(
                              '${u.name} (${u.role.registrationCode})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setModalState(() {
                          selectedEmployee = value;
                          if (value.numericId != null) {
                            userIdCtrl.text = value.numericId.toString();
                          }
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                CustomTextField(
                  key: const ValueKey('payroll_user_id_field'),
                  controller: userIdCtrl,
                  label: 'ID Karyawan (user_id)',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: selectedMonth,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Bulan'),
                        items: List.generate(
                          12,
                          (idx) => DropdownMenuItem(
                            value: idx + 1,
                            child: Text(
                              PayrollModel.monthName(idx + 1),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        onChanged: (value) {
                          if (value != null) {
                            setModalState(() => selectedMonth = value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: selectedYear,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Tahun'),
                        items: [now.year - 1, now.year, now.year + 1]
                            .map(
                              (y) =>
                                  DropdownMenuItem(value: y, child: Text('$y')),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setModalState(() => selectedYear = value);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  key: const ValueKey('payroll_base_salary_field'),
                  controller: baseSalaryCtrl,
                  label: 'Gaji Pokok (Rp)',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  key: const ValueKey('payroll_deduction_field'),
                  controller: deductionCtrl,
                  label: 'Total Potongan (Rp)',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  key: const ValueKey('payroll_notes_field'),
                  controller: notesCtrl,
                  label: 'Catatan (Opsional)',
                  maxLines: 2,
                ),
                if (formError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    formError!,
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
              key: const ValueKey('payroll_generate_submit'),
              onPressed: () {
                final uid = int.tryParse(userIdCtrl.text.trim()) ?? 0;
                final gaji = double.tryParse(baseSalaryCtrl.text.trim()) ?? -1;
                if (uid <= 0 || gaji < 0) {
                  setModalState(() {
                    formError = 'Isi ID karyawan dan gaji pokok yang valid.';
                  });
                  return;
                }
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Generate Draf'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    final uid = int.tryParse(userIdCtrl.text.trim()) ?? 0;
    final gajiPokok = double.tryParse(baseSalaryCtrl.text.trim()) ?? 0;
    final potongan = double.tryParse(deductionCtrl.text.trim()) ?? 0;

    final created = await controller.generatePayroll(
      userId: uid,
      periodeBulan: selectedMonth,
      periodeTahun: selectedYear,
      gajiPokok: gajiPokok,
      totalPotongan: potongan,
      catatan: notesCtrl.text,
      fallbackEmployeeName: selectedEmployee?.name,
      fallbackRole: selectedEmployee?.role.registrationCode,
    );
    if (!mounted) return;

    if (created == null) {
      ApiErrorFeedback.showSnackBar(
        context,
        controller.lastException ?? controller.errorMessage,
        fallbackMessage: 'Gagal membuat draf gaji.',
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Draf slip ${created.nomorSlip} (${created.namaKaryawan}) berhasil dibuat.',
        ),
      ),
    );
  }

  Future<void> _confirmAndPay(PayrollModel entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Pencairan Gaji'),
        content: Text(
          'Proses pembayaran gaji untuk ${entry.namaKaryawan} (${entry.nomorSlip}) sebesar ${CurrencyFormatter.formatIdr(entry.gajiBersih)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            key: const ValueKey('payroll_confirm_pay_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Proses Bayar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final controller = context.read<PayrollController>();
    final ok = await controller.payPayroll(entry.id);
    if (!mounted) return;

    if (!ok) {
      ApiErrorFeedback.showSnackBar(
        context,
        controller.lastException ?? controller.errorMessage,
        fallbackMessage: 'Gagal mencairkan slip gaji.',
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Slip gaji ${entry.nomorSlip} berstatus DIBAYAR.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PayrollController>();
    final palette = AppColors.of(context);
    final entries = controller.payrolls;
    final currentYear = DateTime.now().year;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Penggajian Karyawan (Payroll)'),
        actions: [
          const ThemeToggleButton(),
          if (context.read<AuthController>().isRemoteSession)
            IconButton(
              tooltip: 'Muat Ulang Payroll',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: controller.isLoading ? null : controller.fetchPayrolls,
            ),
          IconButton(
            tooltip: 'Laba Rugi',
            icon: const Icon(Icons.assessment_outlined),
            onPressed: () => context.go(AppRoutes.pnlReport),
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.payroll),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('payroll_generate_fab'),
        onPressed: controller.isSubmitting ? null : _showGeneratePayrollDialog,
        icon: const Icon(Icons.add_card_rounded),
        label: const Text('Buat Draf Gaji'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: controller.fetchPayrolls,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              // Filter periode bulan, tahun, dan status
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      initialValue: controller.filterMonth,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Bulan',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Semua Bulan'),
                        ),
                        ...List.generate(
                          12,
                          (i) => DropdownMenuItem<int?>(
                            value: i + 1,
                            child: Text(
                              PayrollModel.monthName(i + 1),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (month) => controller.applyFilters(
                        month: month,
                        year: controller.filterYear,
                        status: controller.filterStatus,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      initialValue: controller.filterYear,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Tahun',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Semua Tahun'),
                        ),
                        ...[currentYear - 1, currentYear, currentYear + 1].map(
                          (y) => DropdownMenuItem<int?>(
                            value: y,
                            child: Text('$y'),
                          ),
                        ),
                      ],
                      onChanged: (year) => controller.applyFilters(
                        month: controller.filterMonth,
                        year: year,
                        status: controller.filterStatus,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Semua'),
                      selected: controller.filterStatus == null,
                      onSelected: (_) => controller.applyFilters(
                        month: controller.filterMonth,
                        year: controller.filterYear,
                        status: null,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ...PayrollStatus.values.map(
                      (st) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(st.label),
                          selected: controller.filterStatus == st.backendCode,
                          onSelected: (_) => controller.applyFilters(
                            month: controller.filterMonth,
                            year: controller.filterYear,
                            status: st.backendCode,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (controller.errorMessage != null) ...[
                ApiErrorBanner(
                  message: controller.errorMessage!,
                  onRetry: controller.fetchPayrolls,
                ),
                const SizedBox(height: 12),
              ],
              // Summary card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total Penggajian (${entries.length} Slip)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            CurrencyFormatter.formatIdr(
                              controller.totalPayrollAmount,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: palette.primarySoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${controller.paidCount}/${entries.length} Dibayar',
                        style: TextStyle(
                          color: palette.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (controller.isLoading && entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: LoadingIndicator(
                    message: 'Memuat daftar slip gaji...',
                  ),
                )
              else if (entries.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.border),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.payments_outlined,
                        size: 40,
                        color: palette.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Belum ada slip gaji untuk filter ini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => showPayrollDetailSheet(
                          context,
                          payroll: entry,
                          onLoadDetail: controller.fetchPayrollDetail,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          entry.nomorSlip,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: palette.primary,
                                          ),
                                        ),
                                        Text(
                                          entry.namaKaryawan,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: palette.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          '${entry.roleKaryawan} • ${entry.periodLabel}',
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
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: entry.status.softColorFor(palette),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      entry.status.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: entry.status.colorFor(palette),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _PayrollRow(
                                label: 'Gaji Pokok',
                                value: CurrencyFormatter.formatIdr(
                                  entry.gajiPokok,
                                ),
                              ),
                              _PayrollRow(
                                label: 'Insentif Delivery',
                                value: CurrencyFormatter.formatIdr(
                                  entry.totalInsentif,
                                ),
                              ),
                              if (entry.totalPotongan > 0)
                                _PayrollRow(
                                  label: 'Potongan',
                                  value:
                                      '-${CurrencyFormatter.formatIdr(entry.totalPotongan)}',
                                ),
                              const Divider(height: 18),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Gaji Bersih',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      CurrencyFormatter.formatIdr(
                                        entry.gajiBersih,
                                      ),
                                      textAlign: TextAlign.right,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: palette.primary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (!entry.isPaid) ...[
                                const SizedBox(height: 10),
                                CustomButton(
                                  key: ValueKey('payroll_pay_btn_${entry.id}'),
                                  label: 'Proses Bayar / Cairkan',
                                  icon: Icons.check_circle_outline_rounded,
                                  isLoading: controller.isSubmitting,
                                  onPressed: () => _confirmAndPay(entry),
                                ),
                              ],
                            ],
                          ),
                        ),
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

class _PayrollRow extends StatelessWidget {
  const _PayrollRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
              color: palette.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
