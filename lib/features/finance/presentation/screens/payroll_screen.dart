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
    // Kirim null bila non-Gudang atau tidak ada override manual agar server menghitung otomatis.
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
              // Padding atas mencegah floating label dropdown terpotong.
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
                    color: palette.dangerSoft,
                    borderRadius: BorderRadius.circular(10),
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
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: const Text('Semua'),
                        selected: _role == null,
                        onSelected: (_) {
                          setState(() {
                            _role = null;
                            _selected = null;
                            _incentive.text = '0';
                          });
                          _loadEmployees();
                        },
                      ),
                    ),
                    ...roles.map(
                      (role) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(role),
                          selected: _role == role,
                          onSelected: (_) {
                            setState(() {
                              _role = role;
                              _selected = null;
                              _incentive.text = '0';
                            });
                            _loadEmployees();
                          },
                        ),
                      ),
                    ),
                  ],
                ),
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
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(
                                color: isSelected
                                    ? palette.primary
                                    : palette.border,
                                width: isSelected ? 2 : 1,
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
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: palette.infoSoft,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          employee.role,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: palette.info,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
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
