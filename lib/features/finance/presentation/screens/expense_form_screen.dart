import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/network/feature_flags.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/finance/controllers/finance_controller.dart';
import 'package:stelliform_mobile/features/finance/data/finance_models.dart';

/// Executive operational expense form and recent ledger list with pastel badges.
class ExpenseFormScreen extends StatefulWidget {
  const ExpenseFormScreen({super.key});

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _notesController = TextEditingController();
  ExpenseCategory _selectedCategory = ExpenseCategory.operational;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.read<AuthController>().isRemoteSession) {
        context.read<FinanceController>().loadFinanceData();
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submitExpense() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final cleanAmount =
        double.tryParse(
          _amountController.text.replaceAll(RegExp(r'[^0-9]'), ''),
        ) ??
        0;
    final userName =
        context.read<AuthController>().currentUser?.name ?? 'Finance';
    final finance = context.read<FinanceController>();
    final ok = await finance.submitExpense(
      title: _titleController.text,
      category: _selectedCategory,
      amount: cleanAmount,
      recordedBy: userName,
      notes: _notesController.text,
    );
    if (!mounted) return;
    if (!ok) {
      ApiErrorFeedback.showSnackBar(
        context,
        finance.lastException ?? finance.errorMessage,
        fallbackMessage: 'Gagal menyimpan pengeluaran operasional.',
      );
      return;
    }
    _titleController.clear();
    _amountController.clear();
    _notesController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pengeluaran berhasil dicatat ke buku kas.'),
      ),
    );
  }

  Future<void> _deleteExpense(ExpenseEntry expense) async {
    final finance = context.read<FinanceController>();
    final ok = await finance.deleteExpense(expense.id);
    if (!mounted) return;
    if (!ok) {
      ApiErrorFeedback.showSnackBar(
        context,
        finance.lastException ?? finance.errorMessage,
        fallbackMessage: 'Gagal menghapus pengeluaran operasional.',
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Pengeluaran "${expense.title}" dihapus.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceController>();
    final palette = AppColors.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Catat Pengeluaran Operasional'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Laporan Laba Rugi',
            onPressed: () => ErpNavPaths.go(context, AppRoutes.pnlReport),
            icon: const Icon(Icons.assessment_outlined),
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.expenseForm),
      bottomNavigationBar: const ErpBottomNavBar(
        currentPath: AppRoutes.expenseForm,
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
          AppSurfaceCard(
            padding: const EdgeInsets.all(18),
            child: Form(
              key: _formKey,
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
                          Icons.add_card_rounded,
                          size: 19,
                          color: palette.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Input Biaya Baru',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    controller: _titleController,
                    label: 'Keterangan Pengeluaran',
                    hintText: 'Mis. Solar truk engkel / Servis forklift',
                    prefixIcon: Icons.receipt_outlined,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Wajib diisi' : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Kategori Akun',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<ExpenseCategory>(
                    initialValue: _selectedCategory,
                    isExpanded: true,
                    decoration: const InputDecoration(),
                    items: ExpenseCategory.values
                        .map(
                          (cat) => DropdownMenuItem(
                            value: cat,
                            child: Text(
                              cat.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedCategory = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: _amountController,
                    label: 'Nominal (Rp)',
                    hintText: 'Contoh: 500000',
                    prefixIcon: Icons.payments_outlined,
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      final parsed = double.tryParse(
                        (v ?? '').replaceAll(RegExp(r'[^0-9]'), ''),
                      );
                      if (parsed == null || parsed <= 0) {
                        return 'Nominal harus lebih dari 0';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: _notesController,
                    label: 'Catatan Tambahan (Opsional)',
                    hintText: 'No. nota atau keterangan lampiran',
                    maxLines: 2,
                  ),
                  const SizedBox(height: 18),
                  if (BackendFeatureFlags.operationalExpensePostSupported)
                    CustomButton(
                      label: 'Simpan Pengeluaran',
                      icon: Icons.save_rounded,
                      variant: CustomButtonVariant.executive,
                      isLoading: finance.isSubmitting,
                      onPressed: _submitExpense,
                    )
                  else
                    const LockedFeatureButton(
                      label: 'Simpan Pengeluaran',
                      badgeText: 'Coming Soon',
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Riwayat Pengeluaran Tercatat',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              StatusPillBadge(
                label: CurrencyFormatter.formatIdr(
                  finance.totalRecordedExpenses,
                ),
                color: palette.danger,
                backgroundColor: palette.dangerBg,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (finance.expenses.isEmpty && !finance.isLoading)
            const ErpEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Belum ada pengeluaran operasional tercatat.',
              subtitle:
                  'Biaya solar armada, listrik toko, dan perlengkapan yang disimpan akan muncul di buku kas ini.',
            ),
          ...finance.expenses.map(
            (expense) => AppSurfaceCard(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: palette.dangerBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      expense.category.icon,
                      color: palette.dangerIcon,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          expense.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14.5,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusPillBadge(
                              label: expense.category.label,
                              color: palette.warning,
                              backgroundColor: palette.warningBg,
                            ),
                            Text(
                              DateFormatter.formatDateTime(expense.date),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        CurrencyFormatter.formatIdr(expense.amount),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: palette.danger,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Hapus pengeluaran',
                        visualDensity: VisualDensity.compact,
                        onPressed: finance.isSubmitting
                            ? null
                            : () => _deleteExpense(expense),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
