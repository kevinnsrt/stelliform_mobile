import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/pill_filter_row.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_models.dart';
import 'package:stelliform_mobile/features/scm/controllers/procurement_controller.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';
import 'package:stelliform_mobile/features/scm/data/models/procurement_model.dart';
import 'package:stelliform_mobile/features/scm/presentation/widgets/procurement_order_card.dart';

/// Warehouse Purchase Order submission & Goods Receipt screen (`Role: Gudang`).
class ProcurementScreen extends StatefulWidget {
  const ProcurementScreen({super.key});

  @override
  State<ProcurementScreen> createState() => _ProcurementScreenState();
}

class _ProcurementScreenState extends State<ProcurementScreen> {
  ProcurementStatus? _statusFilter;
  bool _isHandlingReceipt = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProcurementController>().loadAll(
        procurementEndpoint: ApiEndpoints.procurement,
      );
      final scm = context.read<ScmController>();
      if (scm.inventoryProducts.isEmpty ||
          scm.inventoryProducts.any((p) => p.numericId == null)) {
        scm.loadWarehouseData(
          includeOpname: false,
          includeDeliveries: false,
        );
      }
    });
  }

  Future<void> _openCreatePoModal() async {
    final procurement = context.read<ProcurementController>();
    final scm = context.read<ScmController>();
    if (scm.inventoryProducts.isEmpty ||
        scm.inventoryProducts.any((p) => p.numericId == null)) {
      await scm.loadWarehouseData(
        includeOpname: false,
        includeDeliveries: false,
      );
      if (!mounted) return;
    }
    final activeSuppliers = procurement.activeSuppliers;
    final catalogProducts = scm.inventoryProducts;

    if (activeSuppliers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Belum ada supplier aktif. Hubungi Owner untuk mengaktifkan supplier.',
          ),
        ),
      );
      return;
    }
    if (catalogProducts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Katalog produk kosong. Muat ulang stok terlebih dahulu.',
          ),
        ),
      );
      return;
    }

    SupplierModel? selectedSupplier;
    SupplierModel? poSupplier;
    ProductItem? selectedProduct;
    final qtyController = TextEditingController();
    final priceController = TextEditingController();
    final alasanController = TextEditingController();
    final draftItems = <ProcurementItemModel>[];
    String? formError;
    var isSubmittingPo = false;

    final created = await showModalBottomSheet<ProcurementOrderModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) {
          final palette = AppColors.of(context);
          final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

          void addLineItem() {
            final activeSupplier = selectedSupplier ?? poSupplier;
            if (activeSupplier == null) {
              setModalState(() {
                formError = 'Pilih supplier terlebih dahulu.';
              });
              return;
            }
            final product = selectedProduct;
            if (product == null) {
              setModalState(() {
                formError = 'Pilih produk material terlebih dahulu.';
              });
              return;
            }
            final qty = double.tryParse(qtyController.text.trim()) ?? 0;
            final price = double.tryParse(priceController.text.trim()) ?? 0;
            if (qty <= 0 || price <= 0) {
              setModalState(() {
                formError = 'Kuantitas dan estimasi harga harus lebih dari 0.';
              });
              return;
            }
            setModalState(() {
              formError = null;
              poSupplier = activeSupplier;
              draftItems.add(
                ProcurementItemModel(
                  idProduk: product.id,
                  namaProduk: product.name,
                  sku: product.sku,
                  satuan: product.rawUnitLabel ?? product.baseUnit.label,
                  jumlahDiminta: qty,
                  perkiraanHarga: price,
                ),
              );
              selectedSupplier = null;
              selectedProduct = null;
              qtyController.clear();
              priceController.clear();
            });
          }

          final draftTotal = draftItems.fold<double>(
            0,
            (sum, i) => sum + i.estimasiSubtotal,
          );

          return Container(
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border(top: BorderSide(color: palette.border)),
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Ajukan Purchase Order (PO) Baru',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup formulir PO',
                        visualDensity: VisualDensity.compact,
                        onPressed: isSubmittingPo
                            ? null
                            : () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Status awal PO: Diajukan (Menunggu Verifikasi Finance)',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<SupplierModel>(
                    key: ValueKey(
                      'po_supplier_${selectedSupplier?.id ?? 'empty'}',
                    ),
                    initialValue: selectedSupplier,
                    isExpanded: true,
                    hint: const Text('Pilih Supplier'),
                    decoration: const InputDecoration(
                      labelText: 'Pilih Supplier',
                    ),
                    items: activeSuppliers
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(
                              s.namaSupplier,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: isSubmittingPo
                        ? null
                        : (value) {
                            setModalState(() => selectedSupplier = value);
                          },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ProductItem>(
                    key: ValueKey(
                      'po_product_${selectedProduct?.id ?? 'empty'}',
                    ),
                    initialValue: selectedProduct,
                    isExpanded: true,
                    hint: const Text('Pilih Produk Material'),
                    decoration: const InputDecoration(
                      labelText: 'Pilih Produk Material',
                    ),
                    items: catalogProducts
                        .map(
                          (p) => DropdownMenuItem(
                            value: p,
                            child: Text(
                              '${p.name} (${p.rawUnitLabel ?? p.baseUnit.label})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: isSubmittingPo
                        ? null
                        : (value) {
                            setModalState(() {
                              selectedProduct = value;
                              if (value != null) {
                                priceController.text =
                                    (value.costPrice ??
                                            (value.defaultOption.price * 0.8))
                                        .round()
                                        .toString();
                              } else {
                                priceController.clear();
                              }
                            });
                          },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: qtyController,
                          label:
                              'Kuantitas (${selectedProduct?.rawUnitLabel ?? selectedProduct?.baseUnit.label ?? 'Unit'})',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomTextField(
                          controller: priceController,
                          label: 'Estimasi Harga (Rp)',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const ValueKey('po_add_item_button'),
                    onPressed: addLineItem,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Tambahkan Item ke Daftar PO'),
                  ),
                  if (draftItems.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: palette.surfaceMuted,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: palette.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (poSupplier != null) ...[
                            Text(
                              'Supplier: ${poSupplier!.namaSupplier}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: palette.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                          ...draftItems.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final line = entry.value;
                            return Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${line.namaProduk} (${line.formattedQuantity})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.formatIdr(
                                    line.estimasiSubtotal,
                                  ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Hapus item dari PO',
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: palette.danger,
                                  ),
                                  onPressed: () {
                                    setModalState(
                                      () => draftItems.removeAt(idx),
                                    );
                                  },
                                ),
                              ],
                            );
                          }),
                          Divider(height: 12, color: palette.border),
                          Text(
                            'Total Estimasi PO: ${CurrencyFormatter.formatIdr(draftTotal)}',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: palette.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: alasanController,
                    label: 'Alasan / Catatan Pengadaan',
                    hintText:
                        'Contoh: Stok menipis untuk kebutuhan proyek minggu ini',
                    maxLines: 2,
                  ),
                  if (formError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      formError!,
                      style: TextStyle(fontSize: 12.5, color: palette.danger),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: isSubmittingPo
                              ? null
                              : () => Navigator.of(sheetContext).pop(),
                          child: const Text('Batal'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: CustomButton(
                          key: const ValueKey('po_submit_button'),
                          label: 'Kirim Pengajuan PO',
                          icon: Icons.send_rounded,
                          variant: CustomButtonVariant.executive,
                          isLoading: isSubmittingPo,
                          onPressed: isSubmittingPo
                              ? null
                              : () async {
                                  final supplier =
                                      poSupplier ?? selectedSupplier;
                                  if (draftItems.isEmpty || supplier == null) {
                                    setModalState(() {
                                      formError =
                                          'Tambahkan minimal 1 item sebelum mengirim PO.';
                                    });
                                    return;
                                  }
                                  setModalState(() {
                                    isSubmittingPo = true;
                                    formError = null;
                                  });
                                  try {
                                    final requester =
                                        this.context
                                            .read<AuthController>()
                                            .currentUser
                                            ?.name ??
                                        'Staff Gudang';
                                    final result = await procurement
                                        .submitPurchaseOrder(
                                          supplier: supplier,
                                          items: draftItems,
                                          alasan: alasanController.text,
                                          requestedBy: requester,
                                        );
                                    if (!mounted) return;
                                    if (result != null) {
                                      if (sheetContext.mounted) {
                                        Navigator.of(sheetContext).pop(result);
                                      }
                                    } else if (sheetContext.mounted) {
                                      setModalState(() {
                                        formError =
                                            procurement.errorMessage ??
                                            'Gagal mengirim pengajuan pengadaan.';
                                      });
                                    }
                                  } finally {
                                    if (sheetContext.mounted) {
                                      setModalState(
                                        () => isSubmittingPo = false,
                                      );
                                    }
                                  }
                                },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (created == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'PO ${created.nomorPengadaan} berhasil diajukan (Status: ${created.status.label}).',
        ),
      ),
    );
  }

  Future<void> _handleGoodsReceipt(ProcurementOrderModel order) async {
    if (_isHandlingReceipt) return;
    _isHandlingReceipt = true;

    final receivableItems = order.items
        .where((i) => i.sisaDiterima > 0)
        .toList(growable: false);
    if (receivableItems.isEmpty) {
      _isHandlingReceipt = false;
      return;
    }

    final qtyControllers = {
      for (final item in receivableItems)
        item.idItem ?? item.idProduk: TextEditingController(
          text: item.sisaDiterima.toInt().toString(),
        ),
    };
    final noteControllers = {
      for (final item in receivableItems)
        item.idItem ?? item.idProduk: TextEditingController(),
    };
    String? formError;

    try {
      final payloadItems = await showModalBottomSheet<List<Map<String, dynamic>>>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => StatefulBuilder(
          builder: (context, setModalState) {
            final palette = AppColors.of(context);
            final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

            return Container(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                border: Border(top: BorderSide(color: palette.border)),
              ),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: palette.border,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      order.status == ProcurementStatus.diterimaSebagian
                          ? 'Terima Barang Susulan'
                          : 'Penerimaan Barang (Goods Receipt)',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${order.nomorPengadaan} • ${order.supplier.namaSupplier}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ...receivableItems.map((item) {
                      final key = item.idItem ?? item.idProduk;
                      final sisa = item.sisaDiterima.toInt();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: palette.surfaceMuted,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.namaProduk,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Dipesan: ${item.jumlahDiminta.toInt()} ${item.satuan}  •  Sudah Diterima: ${item.jumlahDiterima.toInt()}  •  Sisa: $sisa',
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            CustomTextField(
                              controller: qtyControllers[key],
                              label: 'Diterima Sekarang (${item.satuan})',
                              keyboardType: TextInputType.number,
                            ),
                            const SizedBox(height: 8),
                            CustomTextField(
                              controller: noteControllers[key],
                              label: 'Catatan Kurang / Rusak (Opsional)',
                              hintText: 'Mis. 2 sak pecah di jalan, menyusul',
                            ),
                          ],
                        ),
                      );
                    }),
                    if (formError != null) ...[
                      Text(
                        formError!,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: palette.danger,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            child: const Text('Batal'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            key: const ValueKey('goods_receipt_confirm_button'),
                            onPressed: () {
                              final parsed = <Map<String, dynamic>>[];
                              var totalSession = 0;

                              for (final item in receivableItems) {
                                final key = item.idItem ?? item.idProduk;
                                final rawQty = int.tryParse(
                                  qtyControllers[key]!.text.trim(),
                                );
                                final maxSisa = item.sisaDiterima.toInt();
                                if (rawQty == null ||
                                    rawQty < 0 ||
                                    rawQty > maxSisa) {
                                  setModalState(() {
                                    formError =
                                        'Jumlah diterima untuk ${item.namaProduk} harus antara 0 dan $maxSisa.';
                                  });
                                  return;
                                }
                                totalSession += rawQty;
                                final note = noteControllers[key]!.text.trim();
                                final idItemInt = item.idItem != null
                                    ? int.tryParse(item.idItem!)
                                    : null;
                                parsed.add({
                                  if (idItemInt != null) 'id_item': idItemInt,
                                  'id_produk':
                                      int.tryParse(item.idProduk) ??
                                      item.idProduk,
                                  'jumlah_diterima': rawQty,
                                  if (note.isNotEmpty) 'catatan': note,
                                });
                              }

                              if (totalSession <= 0) {
                                setModalState(() {
                                  formError =
                                      'Minimal satu item harus diterima lebih dari 0.';
                                });
                                return;
                              }

                              Navigator.of(sheetContext).pop(parsed);
                            },
                            child: const Text('Simpan Penerimaan'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );

      if (payloadItems == null || !mounted) return;
      final receiver =
          context.read<AuthController>().currentUser?.name ?? 'Staff Gudang';
      final procurement = context.read<ProcurementController>();
      final scm = context.read<ScmController>();
      final ok = await procurement.receiveApprovedOrder(
        idPengadaan: order.idPengadaan,
        receiverName: receiver,
        receivedItems: payloadItems,
      );
      if (!mounted) return;
      if (!ok) {
        ApiErrorFeedback.showSnackBar(
          context,
          procurement.lastException ?? procurement.errorMessage,
        );
        return;
      }
      await scm.loadWarehouseData(
        includeInventory: true,
        includeOpname: false,
        includeDeliveries: false,
      );
      if (!mounted) return;
      await procurement.loadAll(includeSuppliers: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Penerimaan barang untuk ${order.nomorPengadaan} berhasil disimpan. Stok gudang diperbarui!',
          ),
        ),
      );
    } finally {
      _isHandlingReceipt = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final procurement = context.watch<ProcurementController>();
    final palette = AppColors.of(context);
    final orders = _statusFilter == null
        ? procurement.allOrders
        : procurement.allOrders
              .where((o) => o.status == _statusFilter)
              .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengadaan Barang (PO Gudang)'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Muat Ulang PO',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: procurement.isLoading
                ? null
                : () => procurement.loadAll(
                    procurementEndpoint: ApiEndpoints.procurement,
                  ),
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.procurement),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('gudang_new_po_fab'),
        onPressed: _openCreatePoModal,
        icon: const Icon(Icons.add_shopping_cart_rounded),
        label: const Text('Ajukan PO'),
      ),
      bottomNavigationBar: ErpBottomNavBar(
        currentPath: AppRoutes.procurement,
        onCenterActionOverride: _openCreatePoModal,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: palette.surface,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: PillFilterRow<ProcurementStatus?>(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                items: [
                  const PillFilterItem(value: null, label: 'Semua'),
                  ...ProcurementStatus.values.map(
                    (status) =>
                        PillFilterItem(value: status, label: status.label),
                  ),
                ],
                selectedValue: _statusFilter,
                onSelected: (value) => setState(() => _statusFilter = value),
              ),
            ),
            if (procurement.errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: ApiErrorBanner(
                  message: procurement.errorMessage!,
                  onRetry: () => procurement.loadAll(),
                ),
              ),
            Expanded(
              child: procurement.isLoading && orders.isEmpty
                  ? const LoadingIndicator(message: 'Memuat pengajuan PO...')
                  : orders.isEmpty
                  ? ErpEmptyState(
                      icon: Icons.assignment_outlined,
                      title: 'Belum ada pengajuan pengadaan pada filter ini.',
                      subtitle: _statusFilter != null
                          ? 'Tampilkan semua status PO atau buat pengajuan baru ke supplier.'
                          : 'Ajukan Purchase Order baru saat stok material mendekati batas minimum.',
                      actionLabel: _statusFilter != null
                          ? 'Reset Filter'
                          : 'Ajukan PO Baru',
                      actionIcon: _statusFilter != null
                          ? Icons.filter_alt_off_rounded
                          : Icons.add_shopping_cart_rounded,
                      onAction: () {
                        if (_statusFilter != null) {
                          setState(() => _statusFilter = null);
                        } else {
                          _openCreatePoModal();
                        }
                      },
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: orders.length,
                      itemBuilder: (context, index) {
                        final order = orders[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: ProcurementOrderCard(
                            order: order,
                            footerActions:
                                (order.status == ProcurementStatus.disetujui ||
                                    order.status ==
                                        ProcurementStatus.diterimaSebagian)
                                ? CustomButton(
                                    key: ValueKey(
                                      'goods_receipt_${order.idPengadaan}',
                                    ),
                                    label:
                                        order.status ==
                                            ProcurementStatus.diterimaSebagian
                                        ? 'Terima Susulan (${order.progressLabel})'
                                        : 'Proses Penerimaan Barang (Goods Receipt)',
                                    icon: Icons.inventory_rounded,
                                    onPressed: procurement.isSubmitting
                                        ? null
                                        : () => _handleGoodsReceipt(order),
                                  )
                                : null,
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
