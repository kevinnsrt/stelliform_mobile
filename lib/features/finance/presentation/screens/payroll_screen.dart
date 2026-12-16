import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/pill_filter_row.dart';
import 'package:stelliform_mobile/core/widgets/role_dashboard_widgets.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/finance/controllers/payroll_controller.dart';
import 'package:stelliform_mobile/features/finance/data/models/payroll_model.dart';
import 'package:stelliform_mobile/features/finance/presentation/screens/payroll_detail_sheet.dart';

/// Employee & driver payroll management screen with clean white payslip cards,
/// circular pastel avatars, and pastel status badges.
class PayrollScreen extends StatefulWidget {
  const PayrollScreen({super.key});

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  double? _incentiveRate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<PayrollController>().fetchPayrolls();
      _loadIncentiveRate();
    });
  }

  Future<void> _loadIncentiveRate() async {
    try {
      final res = await context.read<ApiClient>().get<Map<String, dynamic>>(
        ApiEndpoints.payrollIncentiveRate,
      );
      final data = ApiClient.unwrapData(res.data);
      if (mounted && data is Map<String, dynamic>) {
        setState(() {
          _incentiveRate =
              (data['tarif_per_pengantaran'] as num?)?.toDouble() ?? 0;
        });
      }
    } catch (_) {}
  }

  Future<void> _showIncentiveRateDialog() async {
    final rateController = TextEditingController(
      text: (_incentiveRate ?? 0).round().toString(),
    );
    String? error;

    final savedRate = await showDialog<double>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: const Text('Atur Tarif Insentif Pengiriman'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tarif ini dikalikan otomatis dengan jumlah pengantaran selesai per petugas saat membuat slip gaji.',
                style: TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: rateController,
                label: 'Tarif Insentif per Antar (Rp)',
                keyboardType: TextInputType.number,
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.of(context).danger,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                final parsed = double.tryParse(rateController.text.trim());
                if (parsed == null || parsed < 0) {
                  setModalState(
                    () => error = 'Masukkan nominal tarif yang valid (>= 0).',
                  );
                  return;
                }
                try {
                  await this.context.read<ApiClient>().put<Map<String, dynamic>>(
                    ApiEndpoints.payrollIncentiveRate,
                    data: {'tarif_per_pengantaran': parsed},
                  );
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop(parsed);
                  }
                } on ApiException catch (e) {
                  setModalState(() => error = e.detailedMessage);
                } catch (_) {
                  setModalState(
                    () => error = 'Gagal menyimpan tarif insentif.',
                  );
                }
              },
              child: const Text('Simpan Tarif'),
            ),
          ],
        ),
      ),
    );

    if (savedRate != null && mounted) {
      setState(() => _incentiveRate = savedRate);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tarif insentif pengiriman diatur ke ${CurrencyFormatter.formatIdr(savedRate)}/antar.',
          ),
        ),
      );
    }
  }

  Future<void> _showGeneratePayrollDialog() async {
    final controller = context.read<PayrollController>();
    final created = await showDialog<PayrollModel>(
      context: context,
      builder: (_) => const _PayrollDraftDialog(),
    );
    if (!mounted) return;
    if (created == null) return;
    await controller.fetchPayrolls();
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Pengajuan slip ${created.nomorSlip} (${created.namaKaryawan}) dikirim ke Owner untuk persetujuan.',
        ),
      ),
    );
  }

  Future<void> _confirmAndApproveOwner(PayrollModel entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Persetujuan Penggajian'),
        content: Text(
          'Setujui slip gaji ${entry.namaKaryawan} (${entry.nomorSlip}) sebesar ${CurrencyFormatter.formatIdr(entry.gajiBersih)} agar dapat dicairkan Finance?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Setujui'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final controller = context.read<PayrollController>();
    final ok = await controller.approvePayroll(entry.id);
    if (!mounted) return;
    if (!ok) {
      ApiErrorFeedback.showSnackBar(
        context,
        controller.lastException ?? controller.errorMessage,
        fallbackMessage: 'Gagal menyetujui pengajuan penggajian.',
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Slip gaji ${entry.nomorSlip} disetujui Owner.'),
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
        content: Text('Slip gaji ${entry.nomorSlip} berstatus DICAIRKAN.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PayrollController>();
    final currentRole = context.watch<AuthController>().currentRole;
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
            onPressed: () => ErpNavPaths.go(context, AppRoutes.pnlReport),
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
      bottomNavigationBar: const ErpBottomNavBar(
        currentPath: AppRoutes.payroll,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: controller.fetchPayrolls,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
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
              const SizedBox(height: 10),
              PillFilterRow<String?>(
                items: [
                  const PillFilterItem(value: null, label: 'Semua'),
                  ...PayrollStatus.values.map(
                    (st) =>
                        PillFilterItem(value: st.backendCode, label: st.label),
                  ),
                ],
                selectedValue: controller.filterStatus,
                onSelected: (status) => controller.applyFilters(
                  month: controller.filterMonth,
                  year: controller.filterYear,
                  status: status,
                ),
              ),
              const SizedBox(height: 12),
              if (currentRole == UserRole.finance ||
                  currentRole == UserRole.owner) ...[
                AppSurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.local_shipping_outlined,
                        color: palette.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tarif Insentif Pengiriman',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: palette.textSecondary,
                              ),
                            ),
                            Text(
                              _incentiveRate == null
                                  ? 'Memuat...'
                                  : '${CurrencyFormatter.formatIdr(_incentiveRate!)} / pengantaran',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: palette.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _showIncentiveRateDialog,
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: const Text('Atur Tarif'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (controller.errorMessage != null) ...[
                ApiErrorBanner(
                  message: controller.errorMessage!,
                  onRetry: controller.fetchPayrolls,
                ),
                const SizedBox(height: 12),
              ],
              AppSurfaceCard(
                backgroundColor: palette.executiveNavy,
                borderColor: palette.executiveSlate,
                padding: const EdgeInsets.all(18),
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
                            style: const TextStyle(
                              color: Color(0xFFCBD5E1),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            CurrencyFormatter.formatIdr(
                              controller.totalPayrollAmount,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: StatusPillBadge(
                        label:
                            '${controller.paidCount}/${entries.length} Dibayar',
                        color: Colors.white,
                        backgroundColor: AppColors.lightPrimary,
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
                ErpEmptyState(
                  icon: Icons.payments_outlined,
                  title: 'Belum ada slip gaji untuk filter ini.',
                  subtitle:
                      controller.filterMonth != null ||
                          controller.filterYear != null ||
                          controller.filterStatus != null
                      ? 'Reset filter periode atau buat draf slip gaji karyawan baru.'
                      : 'Tekan tombol Buat Draf Gaji untuk menyusun penggajian periode ini.',
                  actionLabel:
                      controller.filterMonth != null ||
                          controller.filterYear != null ||
                          controller.filterStatus != null
                      ? 'Reset Filter'
                      : 'Buat Draf Gaji',
                  actionIcon:
                      controller.filterMonth != null ||
                          controller.filterYear != null ||
                          controller.filterStatus != null
                      ? Icons.filter_alt_off_rounded
                      : Icons.add_card_rounded,
                  onAction: () {
                    if (controller.filterMonth != null ||
                        controller.filterYear != null ||
                        controller.filterStatus != null) {
                      controller.applyFilters(
                        month: null,
                        year: null,
                        status: null,
                      );
                    } else {
                      _showGeneratePayrollDialog();
                    }
                  },
                )
              else
                ...entries.map(
                  (entry) => AppSurfaceCard(
                    margin: const EdgeInsets.only(bottom: 12),
                    onTap: () => showPayrollDetailSheet(
                      context,
                      payroll: entry,
                      onLoadDetail: controller.fetchPayrollDetail,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: palette.primarySoft,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  buildAvatarInitials(entry.namaKaryawan),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: palette.primary,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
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
                                      fontWeight: FontWeight.w600,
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
                            Flexible(
                              child: StatusPillBadge(
                                label: entry.status.label,
                                color: entry.status.colorFor(palette),
                                backgroundColor: entry.status.softColorFor(
                                  palette,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _PayrollRow(
                          label: 'Gaji Pokok',
                          value: CurrencyFormatter.formatIdr(entry.gajiPokok),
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
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                CurrencyFormatter.formatIdr(entry.gajiBersih),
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
                        if (currentRole == UserRole.owner &&
                            entry.canOwnerApprove) ...[
                          const SizedBox(height: 12),
                          CustomButton(
                            key: ValueKey('payroll_owner_approve_${entry.id}'),
                            label: 'Setujui / Konfirmasi Penggajian',
                            icon: Icons.verified_rounded,
                            variant: CustomButtonVariant.executive,
                            isLoading: controller.isSubmitting,
                            onPressed: () => _confirmAndApproveOwner(entry),
                          ),
                        ] else if (currentRole == UserRole.finance &&
                            entry.canDisburse) ...[
                          const SizedBox(height: 12),
                          CustomButton(
                            key: ValueKey('payroll_pay_btn_${entry.id}'),
                            label: 'Cairkan',
                            icon: Icons.check_circle_outline_rounded,
                            variant: CustomButtonVariant.executive,
                            isLoading: controller.isSubmitting,
                            onPressed: () => _confirmAndPay(entry),
                          ),
                        ] else if (currentRole == UserRole.finance &&
                            !entry.isPaid) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Menunggu konfirmasi Owner sebelum dapat dicairkan.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.warning,
                            ),
                          ),
                        ],
                      ],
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

class _PayrollDraftDialog extends StatefulWidget {
  const _PayrollDraftDialog();

  @override
  State<_PayrollDraftDialog> createState() => _PayrollDraftDialogState();
}

class _PayrollDraftDialogState extends State<_PayrollDraftDialog> {
  final _baseSalary = TextEditingController();
  final _incentive = TextEditingController(text: '0');
  final _deduction = TextEditingController(text: '0');
  final _notes = TextEditingController();
  int _month = DateTime.now().month;
  int _year = DateTime.now().year;
  String? _role;
  PayrollEmployeeModel? _selected;
  List<PayrollEmployeeModel> _employees = const [];
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadEmployees());
  }

  @override
  void dispose() {
    _baseSalary.dispose();
    _incentive.dispose();
    _deduction.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadEmployees() async {
    final previousId = _selected?.id;
    setState(() {
      _loading = true;
      _error = null;
    });
    final controller = context.read<PayrollController>();
    await controller.filterEmployees(role: _role, month: _month, year: _year);
    if (!mounted) return;
    setState(() {
      _employees = controller.employees;
      _selected = previousId == null
          ? null
          : _employees.where((item) => item.id == previousId).firstOrNull;
      _error = controller.errorMessage;
      _loading = false;
    });
    _applySelectedEmployee();
  }

  String? _serverIncentiveText;

  void _applySelectedEmployee() {
    final employee = _selected;
    _baseSalary.text = employee == null
        ? ''
        : employee.gajiPokok.toStringAsFixed(0);
    if (_showIncentiveField(employee)) {
      final initial = employee!.totalInsentif.toStringAsFixed(0);
      _incentive.text = initial;
      _serverIncentiveText = initial;
      _refreshGudangIncentive(employee);
    } else {
      _incentive.text = '';
      _serverIncentiveText = null;
    }
  }

  Future<void> _refreshGudangIncentive(PayrollEmployeeModel employee) async {
    final controller = context.read<PayrollController>();
    final preview = await controller.previewIncentive(
      userId: employee.id,
      month: _month,
      year: _year,
    );
    if (!mounted) return;
    if (preview == null) {
      setState(() {
        _error =
            controller.errorMessage ??
            'Gagal memuat insentif pengantaran dari server.';
      });
      return;
    }
    if (_selected?.id != employee.id) return;
    setState(() {
      final serverText = preview.totalInsentif.toStringAsFixed(0);
      _incentive.text = serverText;
      _serverIncentiveText = serverText;
      _error = null;
    });
  }

  bool _isGudangRole(String? role) =>
      (role ?? '').trim().toUpperCase() == 'GUDANG';

  bool _isGudang(PayrollEmployeeModel employee) => _isGudangRole(employee.role);

  bool _showIncentiveField(PayrollEmployeeModel? employee) =>
      employee != null && _isGudang(employee);

  Future<void> _submit() async {
    final employee = _selected;
    final salary = double.tryParse(_baseSalary.text.trim());
    final showIncentive = _showIncentiveField(employee);
    final rawIncentive = _incentive.text.trim();
    final parsedIncentive = rawIncentive.isEmpty
        ? null
        : double.tryParse(rawIncentive);
    final hasInvalidIncentive =
        showIncentive &&
        rawIncentive.isNotEmpty &&
        (parsedIncentive == null || parsedIncentive < 0);
    // Send null when non-Gudang or unmodified so server calculates automatically.
    final double? incentive =
        (!showIncentive ||
            rawIncentive.isEmpty ||
            rawIncentive == _serverIncentiveText)
        ? null
        : parsedIncentive;
    final deduction = double.tryParse(_deduction.text.trim());
    if (employee == null ||
        salary == null ||
        salary < 0 ||
        hasInvalidIncentive ||
        deduction == null ||
        deduction < 0) {
      setState(
        () => _error = 'Pilih karyawan dan masukkan nominal gaji yang valid.',
      );
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final created = await context.read<PayrollController>().generatePayroll(
      userId: employee.id,
      periodeBulan: _month,
      periodeTahun: _year,
      gajiPokok: salary,
      totalPotongan: deduction,
      totalInsentif: incentive,
      catatan: _notes.text,
      fallbackEmployeeName: employee.name,
      fallbackRole: employee.role,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (created == null) {
      setState(
        () => _error =
            context.read<PayrollController>().errorMessage ??
            'Gagal menyimpan draf gaji.',
      );
      return;
    }
    Navigator.of(context).pop(created);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final controller = context.watch<PayrollController>();
    final controllerRoles = controller.availableRoles;
    final roles = controllerRoles.isNotEmpty
        ? controllerRoles
        : _employees
              .map((employee) => employee.role.trim())
              .where((role) => role.isNotEmpty)
              .toSet()
              .toList(growable: false);
    final years = [
      DateTime.now().year - 1,
      DateTime.now().year,
      DateTime.now().year + 1,
    ];
    final selected = _selected;
    final showIncentive = _showIncentiveField(selected);

    return AlertDialog(
      title: const Text('Buat Draf Gaji'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<int>(
                      initialValue: _month,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Bulan'),
                      items: List.generate(
                        12,
                        (index) => DropdownMenuItem(
                          value: index + 1,
                          child: Text(
                            PayrollModel.monthName(index + 1),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _month = value);
                        _loadEmployees();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<int>(
                      initialValue: _year,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Tahun'),
                      items: years
                          .map(
                            (year) => DropdownMenuItem(
                              value: year,
                              child: Text('$year'),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _year = value);
                        _loadEmployees();
                      },
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.dangerBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.danger),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _error!,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: palette.danger, fontSize: 12.5),
                      ),
                      if (_employees.isEmpty)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _loading ? null : _loadEmployees,
                            child: const Text('Coba Lagi'),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                'Filter role',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              PillFilterRow<String?>(
                items: [
                  const PillFilterItem(value: null, label: 'Semua'),
                  ...roles.map((r) => PillFilterItem(value: r, label: r)),
                ],
                selectedValue: _role,
                onSelected: (nextRole) {
                  setState(() {
                    _role = nextRole;
                    _selected = null;
                    _incentive.text = '0';
                  });
                  _loadEmployees();
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pilih karyawan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Muat ulang daftar karyawan',
                    visualDensity: VisualDensity.compact,
                    onPressed: _loading ? null : _loadEmployees,
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 220,
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _employees.isEmpty
                    ? Center(
                        child: Text(
                          'Tidak ada karyawan untuk filter ini.',
                          style: TextStyle(color: palette.textSecondary),
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.builder(
                        itemCount: _employees.length,
                        itemBuilder: (context, index) {
                          final employee = _employees[index];
                          final isSelected = employee.id == selected?.id;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: isSelected
                                    ? palette.primary
                                    : palette.border,
                                width: isSelected ? 1.8 : 1,
                              ),
                            ),
                            child: ListTile(
                              dense: true,
                              onTap: () => setState(() {
                                _selected = employee;
                                _applySelectedEmployee();
                              }),
                              title: Text(
                                employee.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      StatusPillBadge(
                                        label: employee.role,
                                        color: palette.info,
                                        backgroundColor: palette.infoBg,
                                      ),
                                      Text(
                                        employee.email,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: palette.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_isGudang(employee))
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        '${employee.jumlahPengantaran}x pengantaran selesai - Insentif: ${CurrencyFormatter.formatIdr(employee.totalInsentif)}',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: palette.primary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              trailing: isSelected
                                  ? Icon(
                                      Icons.check_circle,
                                      color: palette.primary,
                                    )
                                  : null,
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 10),
              CustomTextField(
                key: const ValueKey('payroll_base_salary_field'),
                controller: _baseSalary,
                label: 'Gaji Pokok (Rp)',
                keyboardType: TextInputType.number,
              ),
              if (showIncentive) ...[
                const SizedBox(height: 8),
                CustomTextField(
                  key: const ValueKey('payroll_incentive_override_field'),
                  controller: _incentive,
                  label: 'Insentif Pengantaran (Rp)',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 6),
                Text(
                  'Otomatis dari ${selected!.jumlahPengantaran}x pengantaran selesai periode ini (khusus GUDANG).',
                  style: TextStyle(color: palette.primary, fontSize: 12),
                ),
              ],
              const SizedBox(height: 8),
              CustomTextField(
                key: const ValueKey('payroll_deduction_field'),
                controller: _deduction,
                label: 'Total Potongan (Rp)',
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 8),
              AnimatedBuilder(
                animation: Listenable.merge([
                  _baseSalary,
                  _incentive,
                  _deduction,
                ]),
                builder: (context, _) {
                  final net =
                      (double.tryParse(_baseSalary.text) ?? 0) +
                      (showIncentive
                          ? (double.tryParse(_incentive.text) ?? 0)
                          : 0) -
                      (double.tryParse(_deduction.text) ?? 0);
                  return Text(
                    'Gaji bersih: ${CurrencyFormatter.formatIdr(net)}',
                    style: TextStyle(
                      color: palette.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              CustomTextField(
                key: const ValueKey('payroll_notes_field'),
                controller: _notes,
                label: 'Catatan (Opsional)',
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          key: const ValueKey('payroll_generate_submit'),
          onPressed: _submitting || _loading ? null : _submit,
          child: Text(_submitting ? 'Menyimpan...' : 'Simpan Draf Gaji'),
        ),
      ],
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
