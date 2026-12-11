import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_models.dart';
import 'package:stelliform_mobile/features/scm/controllers/procurement_controller.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';
import 'package:stelliform_mobile/features/scm/data/models/procurement_model.dart';
import 'package:stelliform_mobile/features/scm/presentation/widgets/procurement_order_card.dart';

/// Warehouse Purchase Order submission & Goods Receipt screen (`Role: Gudang`).
class ProcurementScreen extends StatefulWidget {
  /// Creates a [ProcurementScreen].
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
    });
  }

  Future<void> _openCreatePoModal() async {
    final procurement = context.read<ProcurementController>();
    final scm = context.read<ScmController>();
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

    SupplierModel selectedSupplier = activeSuppliers.first;
    ProductItem selectedProduct = catalogProducts.first;
    final qtyController = TextEditingController(text: '20');
    final priceController = TextEditingController(
      text:
          (selectedProduct.costPrice ??
                  (selectedProduct.defaultOption.price * 0.8))
              .round()
              .toString(),
    );
    final alasanController = TextEditingController();
    final draftItems = <ProcurementItemModel>[];
    String? formError;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) {
          final palette = AppColors.of(context);
          final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

          void addLineItem() {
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
              draftItems.add(
                ProcurementItemModel(
                  idProduk: selectedProduct.id,
                  namaProduk: selectedProduct.name,
                  sku: selectedProduct.sku,
                  satuan:
                      selectedProduct.rawUnitLabel ??
                      selectedProduct.baseUnit.label,
                  jumlahDiminta: qty,
                  perkiraanHarga: price,
                ),
              );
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
                top: Radius.circular(20),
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
                        borderRadius: BorderRadius.circular(2),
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
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup formulir PO',
                        visualDensity: VisualDensity.compact,
                        onPressed: () =>
                            Navigator.of(sheetContext).pop(false),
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
                    initialValue: selectedSupplier,
                    isExpanded: true,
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
                    onChanged: (value) {
                      if (value != null) {
                        setModalState(() => selectedSupplier = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ProductItem>(
                    initialValue: selectedProduct,
                    isExpanded: true,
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
                    onChanged: (value) {
                      if (value != null) {
                        setModalState(() {
                          selectedProduct = value;
                          priceController.text =
                              (value.costPrice ??
                                      (value.defaultOption.price * 0.8))
                                  .round()
                                  .toString();
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: qtyController,
                          label:
                              'Kuantitas (${selectedProduct.rawUnitLabel ?? selectedProduct.baseUnit.label})',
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
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: palette.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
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
                              fontSize: 13,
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
                          onPressed: () =>
                              Navigator.of(sheetContext).pop(false),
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
                          onPressed: () {
                            if (draftItems.isEmpty) {
                              setModalState(() {
                                formError =
                                    'Tambahkan minimal 1 item sebelum mengirim PO.';
                              });
                              return;
                            }
                            Navigator.of(sheetContext).pop(true);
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

    if (submitted != true || !mounted) return;
    final requester =
        context.read<AuthController>().currentUser?.name ?? 'Staff Gudang';
    final created = await procurement.submitPurchaseOrder(
      supplier: selectedSupplier,
      items: draftItems,
      alasan: alasanController.text,
      requestedBy: requester,
    );
    if (!mounted) return;
    if (created == null) {
      ApiErrorFeedback.showSnackBar(
        context,
        procurement.lastException ?? procurement.errorMessage,
      );
      return;
    }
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
    final noteController = TextEditingController();
    var dialogPopped = false;

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Konfirmasi Penerimaan Barang'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Terima seluruh barang sesuai PO ${order.nomorPengadaan} dan tambah stok gudang sekarang?',
                ),
                const SizedBox(height: 12),
                CustomTextField(
                  controller: noteController,
                  label: 'No. Surat Jalan Supplier / Catatan (Opsional)',
                  hintText: 'Contoh: SJ-SUP-2026-88',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                if (dialogPopped) return;
                dialogPopped = true;
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: const ValueKey('goods_receipt_confirm_button'),
              onPressed: () {
                if (dialogPopped) return;
                dialogPopped = true;
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Terima Barang'),
            ),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;
      final receiver =
          context.read<AuthController>().currentUser?.name ?? 'Staff Gudang';
      final procurement = context.read<ProcurementController>();
      final scm = context.read<ScmController>();
      final ok = await procurement.receiveApprovedOrder(
        idPengadaan: order.idPengadaan,
        receiverName: receiver,
        deliveryNote: noteController.text,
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
            'Goods Receipt selesai untuk ${order.nomorPengadaan}. Stok gudang diperbarui!',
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
      body: SafeArea(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  FilterChip(
                    label: const Text('Semua'),
                    selected: _statusFilter == null,
                    onSelected: (_) => setState(() => _statusFilter = null),
                  ),
                  const SizedBox(width: 8),
                  ...ProcurementStatus.values.map(
                    (status) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(status.label),
                        selected: _statusFilter == status,
                        onSelected: (_) =>
                            setState(() => _statusFilter = status),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (procurement.errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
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
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      itemCount: orders.length,
                      itemBuilder: (context, index) {
                        final order = orders[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ProcurementOrderCard(
                            order: order,
                            footerActions:
                                order.status == ProcurementStatus.disetujui
                                ? CustomButton(
                                    key: ValueKey(
                                      'goods_receipt_${order.idPengadaan}',
                                    ),
                                    label:
                                        'Proses Penerimaan Barang (Goods Receipt)',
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
