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
import 'package:stelliform_mobile/features/scm/controllers/procurement_controller.dart';
import 'package:stelliform_mobile/features/scm/data/models/procurement_model.dart';

/// Master Supplier management screen (`Role: Owner`) with circular pastel
/// initial avatars, soft search bar, and capsule filter pills.
class SupplierManagementScreen extends StatefulWidget {
  const SupplierManagementScreen({super.key});

  @override
  State<SupplierManagementScreen> createState() =>
      _SupplierManagementScreenState();
}

class _SupplierManagementScreenState extends State<SupplierManagementScreen> {
  late final TextEditingController _searchController;
  bool? _activeFilter;

  @override
  void initState() {
    super.initState();
    final controller = context.read<ProcurementController>();
    _searchController = TextEditingController(text: controller.supplierSearch);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProcurementController>().loadAll();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openSupplierDialog({SupplierModel? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.namaSupplier ?? '');
    final contactCtrl = TextEditingController(
      text: existing?.kontakPerson ?? '',
    );
    final phoneCtrl = TextEditingController(text: existing?.telepon ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final addressCtrl = TextEditingController(text: existing?.alamat ?? '');
    final notesCtrl = TextEditingController(text: existing?.catatan ?? '');
    var isActive = existing?.isActive ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: Text(
            existing == null ? 'Tambah Supplier Baru' : 'Edit Supplier',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomTextField(
                  key: const ValueKey('supplier_form_name'),
                  controller: nameCtrl,
                  label: 'Nama Supplier / Perusahaan',
                  hintText: 'Contoh: PT Semen Nusantara Abadi',
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  controller: contactCtrl,
                  label: 'Nama PIC / Kontak',
                  hintText: 'Contoh: Bpk. Budi',
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  controller: phoneCtrl,
                  label: 'Nomor Telepon / WhatsApp',
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  controller: emailCtrl,
                  label: 'Email',
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  controller: addressCtrl,
                  label: 'Alamat Gudang / Kantor',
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
              key: const ValueKey('supplier_form_submit'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(existing == null ? 'Simpan Supplier' : 'Perbarui'),
            ),
          ],
        ),
      ),
    );

    if (saved != true || !mounted) return;
    final procurement = context.read<ProcurementController>();
    final ok = existing == null
        ? await procurement.addSupplier(
            namaSupplier: nameCtrl.text,
            kontakPerson: contactCtrl.text,
            telepon: phoneCtrl.text,
            email: emailCtrl.text,
            alamat: addressCtrl.text,
            catatan: notesCtrl.text,
          )
        : await procurement.updateSupplier(
            existing.copyWith(
              namaSupplier: nameCtrl.text.trim(),
              kontakPerson: contactCtrl.text.trim(),
              telepon: phoneCtrl.text.trim(),
              email: emailCtrl.text.trim(),
              alamat: addressCtrl.text.trim(),
              catatan: notesCtrl.text.trim(),
              isActive: isActive,
            ),
          );
    if (!mounted) return;
    if (!ok) {
      ApiErrorFeedback.showSnackBar(
        context,
        procurement.lastException ?? procurement.errorMessage,
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          existing == null
              ? 'Supplier ${nameCtrl.text.trim()} berhasil ditambahkan.'
              : 'Data supplier ${nameCtrl.text.trim()} diperbarui.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final procurement = context.watch<ProcurementController>();
    final palette = AppColors.of(context);
    final items = procurement.filteredSuppliers
        .where((s) {
          if (_activeFilter == null) return true;
          return s.isActive == _activeFilter;
        })
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Master Data Supplier'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Muat Ulang Supplier',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: procurement.isLoading
                ? null
                : () => procurement.loadAll(),
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(
        currentPath: AppRoutes.supplierManagement,
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('add_supplier_fab'),
        onPressed: () => _openSupplierDialog(),
        icon: const Icon(Icons.add_business_rounded),
        label: const Text('Tambah Supplier'),
      ),
      bottomNavigationBar: ErpBottomNavBar(
        currentPath: AppRoutes.supplierManagement,
        onCenterActionOverride: () => _openSupplierDialog(),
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
                    fieldKey: const ValueKey('supplier_search_field'),
                    controller: _searchController,
                    hintText: 'Cari nama supplier, PIC, atau telepon...',
                    onChanged: procurement.setSupplierSearch,
                    onClear: procurement.supplierSearch.isNotEmpty
                        ? () {
                            _searchController.clear();
                            procurement.setSupplierSearch('');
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
            if (procurement.errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: ApiErrorBanner(
                  message: procurement.errorMessage!,
                  onRetry: procurement.loadAll,
                ),
              ),
            Expanded(
              child: procurement.isLoading && items.isEmpty
                  ? const LoadingIndicator(message: 'Memuat daftar supplier...')
                  : items.isEmpty
                  ? ErpEmptyState(
                      icon: Icons.factory_outlined,
                      title: 'Belum ada supplier sesuai filter.',
                      subtitle:
                          _activeFilter != null ||
                              procurement.supplierSearch.trim().isNotEmpty
                          ? 'Hapus filter status atau kata kunci untuk menampilkan seluruh supplier.'
                          : 'Daftarkan pemasok material bangunan agar Gudang dapat mengajukan PO.',
                      actionLabel:
                          _activeFilter != null ||
                              procurement.supplierSearch.trim().isNotEmpty
                          ? 'Reset Filter'
                          : 'Tambah Supplier',
                      actionIcon:
                          _activeFilter != null ||
                              procurement.supplierSearch.trim().isNotEmpty
                          ? Icons.filter_alt_off_rounded
                          : Icons.add_business_rounded,
                      onAction: () {
                        if (_activeFilter != null ||
                            procurement.supplierSearch.trim().isNotEmpty) {
                          _searchController.clear();
                          procurement.setSupplierSearch('');
                          setState(() => _activeFilter = null);
                        } else {
                          _openSupplierDialog();
                        }
                      },
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final supplier = items[index];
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
                                      color: palette.infoBg,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: Text(
                                        buildAvatarInitials(
                                          supplier.namaSupplier,
                                        ),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: palette.info,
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
                                          supplier.namaSupplier,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: palette.textPrimary,
                                          ),
                                        ),
                                        if (supplier.kontakPerson.isNotEmpty ||
                                            supplier.telepon.isNotEmpty)
                                          Text(
                                            [
                                              if (supplier
                                                  .kontakPerson
                                                  .isNotEmpty)
                                                'PIC: ${supplier.kontakPerson}',
                                              if (supplier.telepon.isNotEmpty)
                                                supplier.telepon,
                                            ].join(' • '),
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
                                      label: supplier.isActive
                                          ? 'Aktif'
                                          : 'Nonaktif',
                                      color: supplier.isActive
                                          ? palette.success
                                          : palette.textMuted,
                                      backgroundColor: supplier.isActive
                                          ? palette.successBg
                                          : palette.pillInactiveFill,
                                    ),
                                  ),
                                ],
                              ),
                              if (supplier.alamat.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  supplier.alamat,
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
                                      onPressed: () => _openSupplierDialog(
                                        existing: supplier,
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
                                      'supplier_active_${supplier.id}',
                                    ),
                                    value: supplier.isActive,
                                    onChanged: (_) => procurement
                                        .toggleSupplierActive(supplier),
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
