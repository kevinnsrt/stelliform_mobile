import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/core/widgets/app_search_bar.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/pill_filter_row.dart';
import 'package:stelliform_mobile/core/widgets/role_dashboard_widgets.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_models.dart';
import 'package:stelliform_mobile/features/owner/controllers/owner_controller.dart';

/// Master Customer (Pelanggan & Kontraktor) management screen (`Role: Owner`).
class CustomerManagementScreen extends StatefulWidget {
  const CustomerManagementScreen({super.key});

  @override
  State<CustomerManagementScreen> createState() =>
      _CustomerManagementScreenState();
}

class _CustomerManagementScreenState extends State<CustomerManagementScreen> {
  late final TextEditingController _searchController;
  bool? _activeFilter;

  @override
  void initState() {
    super.initState();
    final owner = context.read<OwnerController>();
    _searchController = TextEditingController(text: owner.customerSearch);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<OwnerController>().loadCustomers();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCustomerDialog({CustomerOption? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final addressCtrl = TextEditingController(text: existing?.address ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    var isActive = existing?.isActive ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: Text(
            existing == null ? 'Tambah Pelanggan Baru' : 'Edit Data Pelanggan',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomTextField(
                  key: const ValueKey('customer_form_name'),
                  controller: nameCtrl,
                  label: 'Nama Pelanggan / Kontraktor',
                  hintText: 'Contoh: CV Bangun Jaya',
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  controller: phoneCtrl,
                  label: 'Nomor HP / WhatsApp',
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  controller: addressCtrl,
                  label: 'Alamat Pengiriman',
                  maxLines: 2,
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  controller: notesCtrl,
                  label: 'Catatan (Opsional)',
                  maxLines: 2,
                ),
                if (existing != null) ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Status Aktif'),
                    value: isActive,
                    onChanged: (val) => setModalState(() => isActive = val),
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
              key: const ValueKey('customer_form_submit'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(existing == null ? 'Simpan' : 'Perbarui'),
            ),
          ],
        ),
      ),
    );

    if (saved != true || !mounted) return;
    final owner = context.read<OwnerController>();
    final ok = existing == null
        ? await owner.addCustomer(
            name: nameCtrl.text,
            phone: phoneCtrl.text,
            address: addressCtrl.text,
            notes: notesCtrl.text,
          )
        : await owner.updateCustomer(
            existing.copyWith(
              name: nameCtrl.text.trim(),
              phone: phoneCtrl.text.trim(),
              address: addressCtrl.text.trim(),
              notes: notesCtrl.text.trim(),
              isActive: isActive,
            ),
          );
    if (!mounted) return;
    if (!ok) {
      ApiErrorFeedback.showSnackBar(
        context,
        owner.lastException ?? owner.errorMessage,
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          existing == null
              ? 'Pelanggan ${nameCtrl.text.trim()} berhasil ditambahkan.'
              : 'Data pelanggan ${nameCtrl.text.trim()} diperbarui.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final owner = context.watch<OwnerController>();
    final palette = AppColors.of(context);
    final items = owner.filteredCustomers
        .where((c) {
          if (_activeFilter == null) return true;
          return c.isActive == _activeFilter;
        })
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Master Data Pelanggan'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Muat Ulang Pelanggan',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: owner.isCustomersLoading ? null : owner.loadCustomers,
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(
        currentPath: AppRoutes.customerManagement,
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('add_customer_fab'),
        onPressed: () => _openCustomerDialog(),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Tambah Pelanggan'),
      ),
      bottomNavigationBar: ErpBottomNavBar(
        currentPath: AppRoutes.customerManagement,
        onCenterActionOverride: () => _openCustomerDialog(),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: palette.surface,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppSearchBar(
                    fieldKey: const ValueKey('customer_search_field'),
                    controller: _searchController,
                    hintText: 'Cari nama pelanggan, telepon, atau alamat...',
                    onChanged: owner.setCustomerSearch,
                    onClear: owner.customerSearch.isNotEmpty
                        ? () {
                            _searchController.clear();
                            owner.setCustomerSearch('');
                          }
                        : null,
                  ),
                  const SizedBox(height: 10),
                  PillFilterRow<bool?>(
                    items: const [
                      PillFilterItem(value: null, label: 'Semua'),
                      PillFilterItem(value: true, label: 'Aktif'),
                      PillFilterItem(value: false, label: 'Nonaktif'),
                    ],
                    selectedValue: _activeFilter,
                    onSelected: (val) => setState(() => _activeFilter = val),
                  ),
                ],
              ),
            ),
            if (owner.errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: ApiErrorBanner(
                  message: owner.errorMessage!,
                  onRetry: owner.loadCustomers,
                ),
              ),
            Expanded(
              child: owner.isCustomersLoading && items.isEmpty
                  ? const LoadingIndicator(message: 'Memuat data pelanggan...')
                  : items.isEmpty
                  ? ErpEmptyState(
                      icon: Icons.groups_outlined,
                      title: 'Belum ada pelanggan sesuai filter.',
                      subtitle:
                          _activeFilter != null ||
                              owner.customerSearch.trim().isNotEmpty
                          ? 'Hapus filter status atau pencarian untuk menampilkan seluruh pelanggan.'
                          : 'Tambahkan kontraktor atau pelanggan proyek untuk mempercepat checkout POS.',
                      actionLabel:
                          _activeFilter != null ||
                              owner.customerSearch.trim().isNotEmpty
                          ? 'Reset Filter'
                          : 'Tambah Pelanggan',
                      actionIcon:
                          _activeFilter != null ||
                              owner.customerSearch.trim().isNotEmpty
                          ? Icons.filter_alt_off_rounded
                          : Icons.person_add_alt_1_rounded,
                      onAction: () {
                        if (_activeFilter != null ||
                            owner.customerSearch.trim().isNotEmpty) {
                          _searchController.clear();
                          owner.setCustomerSearch('');
                          setState(() => _activeFilter = null);
                        } else {
                          _openCustomerDialog();
                        }
                      },
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final customer = items[index];
                        return AppSurfaceCard(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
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
                                        buildAvatarInitials(customer.name),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: palette.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          customer.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: palette.textPrimary,
                                          ),
                                        ),
                                        if ((customer.phone ?? '').isNotEmpty)
                                          Text(
                                            'Telp: ${customer.phone}',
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
                                      label: customer.isActive
                                          ? 'Aktif'
                                          : 'Nonaktif',
                                      color: customer.isActive
                                          ? palette.success
                                          : palette.textMuted,
                                      backgroundColor: customer.isActive
                                          ? palette.successBg
                                          : palette.pillInactiveFill,
                                    ),
                                  ),
                                ],
                              ),
                              if ((customer.address ?? '').isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  customer.address!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _openCustomerDialog(
                                        existing: customer,
                                      ),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        'Edit Data',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Switch.adaptive(
                                    key: ValueKey(
                                      'customer_active_${customer.id}',
                                    ),
                                    value: customer.isActive,
                                    onChanged: (_) =>
                                        owner.toggleCustomerActive(customer),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
