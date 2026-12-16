import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/widgets/app_search_bar.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/pill_filter_row.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/cashier/controllers/cashier_controller.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_models.dart';
import 'package:stelliform_mobile/features/owner/data/store_settings_store.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';

/// Executive POS catalog & checkout screen supporting multi-unit building materials,
/// fulfillment segmented toggle (`Direct Pickup` vs `Requires Delivery Service`),
/// dedicated customer card, and 3-method payment selector.
class PosCheckoutScreen extends StatefulWidget {
  const PosCheckoutScreen({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  State<PosCheckoutScreen> createState() => _PosCheckoutScreenState();
}

class _PosCheckoutScreenState extends State<PosCheckoutScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _mobileTabController;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _customerNameController = TextEditingController();
  final TextEditingController _customerPhoneController =
      TextEditingController();
  final TextEditingController _deliveryAddressController =
      TextEditingController();
  final TextEditingController _deliveryFeeController = TextEditingController(
    text: '75000',
  );
  final TextEditingController _cashTenderedController = TextEditingController();

  final Map<String, ProductUnit> _selectedUnitByProduct = {};

  @override
  void initState() {
    super.initState();
    _mobileTabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.read<AuthController>().isRemoteSession) {
        context.read<CashierController>().loadCatalog();
        StoreSettingsStore.instance.load(context.read<ApiClient>());
      }
    });
  }

  @override
  void didUpdateWidget(covariant PosCheckoutScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextIdx = widget.initialTabIndex.clamp(0, 1);
    if (oldWidget.initialTabIndex != widget.initialTabIndex &&
        _mobileTabController.index != nextIdx) {
      _mobileTabController.animateTo(nextIdx);
    }
  }

  @override
  void dispose() {
    _mobileTabController.dispose();
    _searchController.dispose();
    _customerNameController.dispose();
    _customerPhoneController.dispose();
    _deliveryAddressController.dispose();
    _deliveryFeeController.dispose();
    _cashTenderedController.dispose();
    super.dispose();
  }

  ProductUnit _activeUnitFor(ProductItem product) {
    return _selectedUnitByProduct[product.id] ?? product.defaultOption.unit;
  }

  void _syncCashFieldWithGrandTotal(CashierController cashier) {
    if (cashier.paymentMethod == PaymentMethod.cash &&
        cashier.cashTendered > 0) {
      final rounded = cashier.cashTendered.round().toString();
      if (_cashTenderedController.text != rounded) {
        _cashTenderedController.text = rounded;
      }
    }
  }

  Future<void> _handleCheckout() async {
    final cashier = context.read<CashierController>();
    final auth = context.read<AuthController>();
    final scm = context.read<ScmController>();

    if (cashier.customerMode == CustomerSelectionMode.createNew) {
      cashier.updateCustomerDetails(
        name: _customerNameController.text,
        phone: _customerPhoneController.text,
        address: _deliveryAddressController.text,
      );
    } else if (cashier.customerMode == CustomerSelectionMode.registered) {
      cashier.updateCustomerDetails(address: _deliveryAddressController.text);
    }

    if (cashier.requiresDelivery) {
      final parsedFee =
          double.tryParse(
            _deliveryFeeController.text.replaceAll(RegExp(r'[^0-9]'), ''),
          ) ??
          0;
      cashier.setDeliveryFee(parsedFee);
    }

    if (cashier.paymentMethod == PaymentMethod.cash) {
      final parsedCash =
          double.tryParse(
            _cashTenderedController.text.replaceAll(RegExp(r'[^0-9]'), ''),
          ) ??
          cashier.cashTendered;
      cashier.setCashTendered(parsedCash);
    }

    final confirmed = await _showInvoiceConfirmationDialog(cashier);
    if (!confirmed || !mounted) return;

    final receipt = await cashier.submitCheckout(
      cashierName: auth.currentUser?.name ?? 'Kasir',
      onCreateDeliveryOrder: scm.createDeliveryFromCheckout,
    );

    if (!mounted) return;
    if (receipt == null) {
      final ex = cashier.lastException;
      if (ex != null &&
          (ex.isTimeout || ex.isServerError || ex.isUnauthorized)) {
        await ApiErrorFeedback.showErrorDialog(
          context,
          error: ex,
          onRetry: ex.isUnauthorized ? null : _handleCheckout,
        );
      } else {
        ApiErrorFeedback.showSnackBar(
          context,
          ex ?? cashier.errorMessage,
          fallbackMessage: 'Periksa kembali data checkout Anda.',
        );
      }
      return;
    }

    _customerNameController.clear();
    _customerPhoneController.clear();
    _deliveryAddressController.clear();
    _cashTenderedController.clear();
    ErpNavPaths.go(context, AppRoutes.receipt);
  }

  @override
  Widget build(BuildContext context) {
    final cashier = context.watch<CashierController>();
    final palette = AppColors.of(context);
    final isWideLayout = MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kasir POS • TB. Dobrak Mandiri'),
        actions: [
          const ThemeToggleButton(),
          if (context.read<AuthController>().isRemoteSession)
            IconButton(
              tooltip: 'Muat Ulang Katalog',
              icon: cashier.isCatalogLoading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.primary,
                      ),
                    )
                  : const Icon(Icons.refresh_rounded),
              onPressed: cashier.isCatalogLoading ? null : cashier.loadCatalog,
            ),
          IconButton(
            tooltip: 'Riwayat Transaksi',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => ErpNavPaths.go(context, AppRoutes.receiptHistory),
          ),
          IconButton(
            tooltip: 'Lihat Struk Terakhir',
            icon: const Icon(Icons.receipt_long_rounded),
            onPressed: () => ErpNavPaths.go(context, AppRoutes.receipt),
          ),
        ],
        bottom: isWideLayout
            ? null
            : TabBar(
                controller: _mobileTabController,
                indicatorColor: palette.primary,
                labelColor: palette.primary,
                unselectedLabelColor: palette.textSecondary,
                dividerColor: palette.border,
                tabs: [
                  const Tab(
                    icon: Icon(Icons.grid_view_rounded, size: 18),
                    text: 'Katalog Material',
                  ),
                  Tab(
                    icon: const Icon(
                      Icons.shopping_cart_checkout_rounded,
                      size: 18,
                    ),
                    text: 'Checkout (${cashier.totalLineCount})',
                  ),
                ],
              ),
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.posCheckout),
      body: isWideLayout
          ? Row(
              children: [
                Expanded(flex: 6, child: _buildCatalogPane(cashier, palette)),
                VerticalDivider(width: 1, color: palette.border),
                Expanded(flex: 4, child: _buildCheckoutPane(cashier, palette)),
              ],
            )
          : TabBarView(
              controller: _mobileTabController,
              children: [
                _buildCatalogPane(cashier, palette),
                _buildCheckoutPane(cashier, palette),
              ],
            ),
      bottomNavigationBar: AnimatedBuilder(
        animation: _mobileTabController,
        builder: (context, _) {
          final currentTab = isWideLayout ? 0 : _mobileTabController.index;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isWideLayout && _mobileTabController.index == 0)
                _MobileCheckoutSummaryBar(
                  lineCount: cashier.totalLineCount,
                  grandTotal: cashier.grandTotal,
                  onProceed: () => _mobileTabController.animateTo(1),
                ),
              ErpBottomNavBar(
                currentPath: AppRoutes.posCheckout,
                activeTabOverride: currentTab,
                onTabOverrideSelected: (idx) {
                  if (!isWideLayout) {
                    _mobileTabController.animateTo(idx);
                  }
                },
                onCenterActionOverride: () {
                  if (!isWideLayout) {
                    _mobileTabController.animateTo(0);
                  }
                  _searchController.clear();
                  cashier.setSearchQuery('');
                  cashier.setSelectedCategory('Semua');
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<bool> _showInvoiceConfirmationDialog(CashierController cashier) async {
    final palette = AppColors.of(context);
    final customerName = cashier.customerMode == CustomerSelectionMode.createNew
        ? (_customerNameController.text.trim().isEmpty
            ? 'Pelanggan Baru'
            : _customerNameController.text.trim())
        : (cashier.selectedCustomer?.name ?? 'Belum dipilih');

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Invoice'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  StoreSettingsStore.namaToko.toUpperCase(),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  StoreSettingsStore.alamatToko,
                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                ),
                const Divider(height: 16),
                _CheckoutTotalRow(label: 'Pelanggan', value: customerName),
                _CheckoutTotalRow(
                  label: 'Metode Bayar',
                  value: cashier.paymentMethod == PaymentMethod.transfer
                      ? 'Transfer (${cashier.selectedBank})'
                      : cashier.paymentMethod.label,
                ),
                const Divider(height: 16),
                ...cashier.cartItems.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            '${item.product.name} (${item.unitOption.unit.formatQuantity(item.quantity)})',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          CurrencyFormatter.formatIdr(item.subtotal),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 16),
                _CheckoutTotalRow(
                  label: 'Subtotal',
                  value: CurrencyFormatter.formatIdr(cashier.cartSubtotal),
                ),
                if (cashier.requiresDelivery && cashier.deliveryFee > 0)
                  _CheckoutTotalRow(
                    label: 'Biaya Angkut',
                    value: CurrencyFormatter.formatIdr(cashier.deliveryFee),
                  ),
                _CheckoutTotalRow(
                  label: 'Total Bayar',
                  value: CurrencyFormatter.formatIdr(cashier.grandTotal),
                ),
                if (cashier.paymentMethod == PaymentMethod.cash) ...[
                  _CheckoutTotalRow(
                    label: 'Dibayar',
                    value: CurrencyFormatter.formatIdr(cashier.cashTendered),
                  ),
                  _CheckoutTotalRow(
                    label: 'Kembalian',
                    value: CurrencyFormatter.formatIdr(cashier.cashChange),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Konfirmasi'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _showEditQuantityDialog(CartItem item) async {
    final maxStock = item.product.availableStock;
    final initialQty = item.quantity % 1 == 0
        ? item.quantity.toInt().toString()
        : item.quantity.toStringAsFixed(1);
    final controller = TextEditingController(text: initialQty);
    String? errorText;

    final newQty = await showDialog<double>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Ubah Jumlah • ${item.product.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Kuantitas (${item.unitOption.unit.label})',
                  helperText: maxStock > 0
                      ? 'Min 1 • Maks tersedia: ${item.product.baseUnit.formatQuantity(maxStock)}'
                      : 'Minimal 1',
                  errorText: errorText,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                final parsed = double.tryParse(controller.text.trim());
                if (parsed == null || parsed < 1) {
                  setDialogState(() => errorText = 'Minimal kuantitas adalah 1.');
                  return;
                }
                if (maxStock > 0 && parsed > maxStock) {
                  setDialogState(
                    () => errorText =
                        'Melebihi stok tersedia (${item.product.baseUnit.formatQuantity(maxStock)}).',
                  );
                  return;
                }
                Navigator.of(dialogContext).pop(parsed);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (newQty != null && mounted) {
      context.read<CashierController>().setQuantity(item.key, newQty);
    }
  }

  Future<void> _showCustomerPickerSheet(
    BuildContext context,
    CashierController cashier,
  ) async {
    if (context.read<AuthController>().isRemoteSession &&
        cashier.customers.isEmpty) {
      cashier.loadCustomers();
    }
    final searchController = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) {
          final palette = AppColors.of(context);
          final watched = context.watch<CashierController>();
          final q = searchController.text.trim().toLowerCase();
          final filtered = watched.customers
              .where((c) {
                if (q.isEmpty) return true;
                return c.name.toLowerCase().contains(q) ||
                    (c.phone?.toLowerCase().contains(q) ?? false);
              })
              .toList(growable: false);
          final maxHeight = MediaQuery.sizeOf(context).height * 0.82;

          return Container(
            height: maxHeight,
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border(top: BorderSide(color: palette.border)),
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Pilih Pelanggan Terdaftar',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Muat ulang daftar pelanggan',
                        onPressed: watched.isCustomersLoading
                            ? null
                            : () => watched.loadCustomers(
                                search: searchController.text,
                              ),
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                      IconButton(
                        tooltip: 'Tutup',
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: CustomTextField(
                    key: const ValueKey('customer_picker_search'),
                    controller: searchController,
                    hintText: 'Cari nama atau nomor HP...',
                    prefixIcon: Icons.search_rounded,
                    onChanged: (_) => setModalState(() {}),
                  ),
                ),
                if (watched.isCustomersLoading)
                  LinearProgressIndicator(color: palette.primary),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Pelanggan tidak ditemukan. Tutup dialog ini dan pilih "+ Pelanggan Baru".',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: palette.textSecondary,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final customer = filtered[index];
                            final isSelected =
                                watched.selectedCustomer?.id == customer.id;
                            return AppSurfaceCard(
                              key: ValueKey('customer_item_${customer.id}'),
                              padding: const EdgeInsets.all(14),
                              backgroundColor: isSelected
                                  ? palette.primarySoft
                                  : palette.surface,
                              borderColor: isSelected
                                  ? palette.primary
                                  : palette.border,
                              onTap: () {
                                watched.selectRegisteredCustomer(customer);
                                _customerNameController.text = customer.name;
                                _customerPhoneController.text =
                                    customer.phone ?? '';
                                _deliveryAddressController.text =
                                    customer.address ?? '';
                                Navigator.of(sheetContext).pop();
                              },
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    customer.name,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'HP: ${customer.phone?.trim().isNotEmpty == true ? customer.phone! : '-'}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    'Alamat: ${customer.address?.trim().isNotEmpty == true ? customer.address! : '-'}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCatalogPane(CashierController cashier, AppPalette palette) {
    final products = cashier.filteredProducts;

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border(bottom: BorderSide(color: palette.border)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSearchBar(
                controller: _searchController,
                hintText: 'Cari semen, pasir, keramik, pipa, SKU...',
                onChanged: cashier.setSearchQuery,
                onClear: cashier.searchQuery.isNotEmpty
                    ? () {
                        _searchController.clear();
                        cashier.setSearchQuery('');
                      }
                    : null,
              ),
              const SizedBox(height: 10),
              PillFilterRow<String>(
                items: cashier.categories
                    .map((cat) => PillFilterItem(value: cat, label: cat))
                    .toList(growable: false),
                selectedValue: cashier.selectedCategory,
                onSelected: cashier.setSelectedCategory,
              ),
            ],
          ),
        ),
        if (cashier.isCatalogLoading)
          LinearProgressIndicator(color: palette.primary),
        if (cashier.errorMessage != null && !cashier.isSubmitting)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: ApiErrorBanner(
              message: cashier.errorMessage!,
              onRetry: cashier.loadCatalog,
            ),
          ),
        Expanded(
          child: products.isEmpty
              ? ErpEmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'Tidak ada material yang sesuai filter pencarian.',
                  subtitle:
                      cashier.searchQuery.isNotEmpty ||
                          cashier.selectedCategory != 'Semua'
                      ? 'Ubah kata kunci SKU atau tampilkan seluruh kategori material.'
                      : 'Muat ulang katalog untuk mengambil stok terbaru dari gudang.',
                  actionLabel:
                      cashier.searchQuery.isNotEmpty ||
                          cashier.selectedCategory != 'Semua'
                      ? 'Reset Filter'
                      : 'Muat Ulang Katalog',
                  actionIcon:
                      cashier.searchQuery.isNotEmpty ||
                          cashier.selectedCategory != 'Semua'
                      ? Icons.filter_alt_off_rounded
                      : Icons.refresh_rounded,
                  onAction: () {
                    if (cashier.searchQuery.isNotEmpty ||
                        cashier.selectedCategory != 'Semua') {
                      _searchController.clear();
                      cashier.setSearchQuery('');
                      cashier.setSelectedCategory('Semua');
                    } else {
                      cashier.loadCatalog();
                    }
                  },
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    final product = products[index];
                    final selectedUnit = _activeUnitFor(product);
                    final activeOption =
                        product.optionFor(selectedUnit) ??
                        product.defaultOption;

                    return _ProductCatalogRow(
                      product: product,
                      activeOption: activeOption,
                      onSelectUnit: (unit) {
                        setState(() {
                          _selectedUnitByProduct[product.id] = unit;
                        });
                      },
                      onAddToCart: () {
                        cashier.addToCart(product, activeOption.unit);
                        ScaffoldMessenger.of(context).hideCurrentSnackBar();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            duration: const Duration(seconds: 1),
                            content: Text(
                              'Ditambahkan: ${product.name} (1 ${activeOption.unit.label})',
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildCheckoutPane(CashierController cashier, AppPalette palette) {
    final isDelivery = cashier.requiresDelivery;

    return ListView(
      key: const ValueKey('pos_checkout_list'),
      padding: const EdgeInsets.all(16),
      children: [
        if (cashier.errorMessage != null && !cashier.isSubmitting) ...[
          ApiErrorBanner(
            message: cashier.errorMessage!,
            onRetry: cashier.cartItems.isNotEmpty ? _handleCheckout : null,
          ),
          const SizedBox(height: 12),
        ],
        // 1. Cart Line Items Card
        AppSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Keranjang Belanja (${cashier.totalLineCount})',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  if (cashier.cartItems.isNotEmpty)
                    TextButton(
                      onPressed: cashier.clearCart,
                      style: TextButton.styleFrom(
                        foregroundColor: palette.danger,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Kosongkan'),
                    ),
                ],
              ),
              if (cashier.cartItems.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text(
                      'Keranjang masih kosong. Pilih material & satuan dari katalog.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                )
              else ...[
                const SizedBox(height: 10),
                for (var i = 0; i < cashier.cartItems.length; i++) ...[
                  if (i > 0) const Divider(height: 20),
                  _CartLineRow(
                    item: cashier.cartItems[i],
                    onUnitChanged: (newUnit) => cashier.changeCartItemUnit(
                      cashier.cartItems[i].key,
                      newUnit,
                    ),
                    onIncrement: () =>
                        cashier.incrementQuantity(cashier.cartItems[i].key),
                    onDecrement: () =>
                        cashier.decrementQuantity(cashier.cartItems[i].key),
                    onEditQuantity: () =>
                        _showEditQuantityDialog(cashier.cartItems[i]),
                    onRemove: () =>
                        cashier.removeFromCart(cashier.cartItems[i].key),
                  ),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Fulfillment Segmented Card
        AppSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isDelivery ? palette.infoBg : palette.primarySoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      isDelivery
                          ? Icons.local_shipping_outlined
                          : Icons.storefront_outlined,
                      size: 18,
                      color: isDelivery ? palette.infoIcon : palette.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Metode Pengambilan / Pengiriman',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: palette.textPrimary,
                          ),
                        ),
                        Text(
                          cashier.fulfillmentType.subtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: palette.pillInactiveFill,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _FulfillmentOptionButton(
                        key: const ValueKey('fulfillment_pickup_button'),
                        label: 'Direct Pickup',
                        selected: !isDelivery,
                        onTap: () {
                          cashier.setFulfillmentType(
                            FulfillmentType.directPickup,
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _FulfillmentOptionButton(
                        key: const ValueKey('fulfillment_delivery_button'),
                        label: 'Requires Delivery Service',
                        selected: isDelivery,
                        onTap: () {
                          cashier.setFulfillmentType(
                            FulfillmentType.deliveryService,
                          );
                          if (cashier.selectedCustomer != null &&
                              _deliveryAddressController.text.trim().isEmpty) {
                            _deliveryAddressController.text =
                                cashier.selectedCustomer!.address ?? '';
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
              if (isDelivery) ...[
                const SizedBox(height: 12),
                CustomTextField(
                  controller: _deliveryFeeController,
                  label: 'Ongkos Kirim Armada (Rp)',
                  prefixIcon: Icons.local_shipping_outlined,
                  keyboardType: TextInputType.number,
                  onChanged: (value) {
                    final parsed =
                        double.tryParse(
                          value.replaceAll(RegExp(r'[^0-9]'), ''),
                        ) ??
                        0;
                    cashier.setDeliveryFee(parsed);
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. Customer Card (2 full-width aligned buttons + summary card)
        AppSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pelanggan',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _MinimalPillChip(
                      key: const ValueKey('customer_mode_new'),
                      label: '+ Pelanggan Baru',
                      selected:
                          cashier.customerMode == CustomerSelectionMode.createNew,
                      onTap: () {
                        cashier.setCustomerMode(CustomerSelectionMode.createNew);
                        _customerNameController.clear();
                        _customerPhoneController.clear();
                        _deliveryAddressController.clear();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MinimalPillChip(
                      key: const ValueKey('customer_mode_registered'),
                      label: 'Pelanggan Terdaftar',
                      selected:
                          cashier.customerMode ==
                          CustomerSelectionMode.registered,
                      onTap: () {
                        cashier.setCustomerMode(
                          CustomerSelectionMode.registered,
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (cashier.customerMode == CustomerSelectionMode.registered) ...[
                OutlinedButton.icon(
                  key: const ValueKey('open_customer_picker_button'),
                  onPressed: () => _showCustomerPickerSheet(context, cashier),
                  icon: const Icon(Icons.person_search_rounded, size: 18),
                  label: Text(
                    cashier.selectedCustomer == null
                        ? 'Pilih / Cari Pelanggan Terdaftar'
                        : 'Ganti Pelanggan (${cashier.selectedCustomer!.name})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (cashier.selectedCustomer == null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Wajib pilih pelanggan terdaftar atau buat pelanggan baru sebelum checkout.',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
                if (cashier.selectedCustomer != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    key: const ValueKey('selected_customer_summary'),
                    width: double.infinity,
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
                          cashier.selectedCustomer!.name,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'No. HP: ${cashier.selectedCustomer!.phone?.trim().isNotEmpty == true ? cashier.selectedCustomer!.phone! : '-'}',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.textSecondary,
                          ),
                        ),
                        Text(
                          'Alamat: ${cashier.selectedCustomer!.address?.trim().isNotEmpty == true ? cashier.selectedCustomer!.address! : '-'}',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (isDelivery) ...[
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: _deliveryAddressController,
                    label: 'Alamat Pengiriman *',
                    hintText: 'Jalan, nomor proyek, kecamatan...',
                    prefixIcon: Icons.location_on_outlined,
                    maxLines: 2,
                  ),
                ],
              ] else ...[
                CustomTextField(
                  key: const ValueKey('new_customer_name_field'),
                  controller: _customerNameController,
                  label: 'Nama Pelanggan *',
                  hintText: 'Contoh: CV. Karya Mandiri / Pak Budi',
                  prefixIcon: Icons.person_outline_rounded,
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  key: const ValueKey('new_customer_phone_field'),
                  controller: _customerPhoneController,
                  label: 'Nomor HP / WhatsApp *',
                  hintText: '0812-xxxx-xxxx',
                  prefixIcon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  key: const ValueKey('new_customer_address_field'),
                  controller: _deliveryAddressController,
                  label: isDelivery
                      ? 'Alamat Pengiriman *'
                      : 'Alamat Lengkap (Opsional)',
                  hintText: 'Jalan, nomor proyek, kecamatan...',
                  prefixIcon: Icons.location_on_outlined,
                  maxLines: 2,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4. Payment Method Card (3 options: Cash, Transfer, QRIS)
        AppSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Metode Pembayaran',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  const availableMethods = [
                    PaymentMethod.cash,
                    PaymentMethod.transfer,
                    PaymentMethod.qris,
                  ];
                  final useThreeColumns = constraints.maxWidth >= 340;
                  final tileWidth = useThreeColumns
                      ? (constraints.maxWidth - 16) / 3
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: availableMethods.map((method) {
                      final isSelected = cashier.paymentMethod == method;
                      return SizedBox(
                        width: tileWidth,
                        child: Material(
                          color: isSelected
                              ? palette.primarySoft
                              : palette.surfaceMuted,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              cashier.setPaymentMethod(method);
                              _syncCashFieldWithGrandTotal(cashier);
                            },
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 50),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected
                                        ? palette.primary
                                        : palette.border,
                                    width: isSelected ? 1.6 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      method.icon,
                                      size: 18,
                                      color: isSelected
                                          ? palette.primary
                                          : palette.textSecondary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            method.label,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: isSelected
                                                  ? palette.primary
                                                  : palette.textPrimary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            method.subtitle,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: palette.textSecondary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const Divider(height: 22),
              _buildPaymentDetailPanel(cashier, palette),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 5. Grand Total & Pay Primary CTA Card
        AppSurfaceCard(
          child: Column(
            children: [
              _CheckoutTotalRow(
                label: 'Subtotal Material',
                value: CurrencyFormatter.formatIdr(cashier.cartSubtotal),
              ),
              if (cashier.requiresDelivery)
                _CheckoutTotalRow(
                  label: 'Biaya Pengiriman',
                  value: CurrencyFormatter.formatIdr(cashier.deliveryFee),
                ),
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Total Tagihan',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    CurrencyFormatter.formatIdr(cashier.grandTotal),
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: palette.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              CustomButton(
                label: 'Proses Pembayaran & Cetak Struk',
                icon: Icons.check_circle_outline_rounded,
                variant: CustomButtonVariant.executive,
                isLoading: cashier.isSubmitting,
                onPressed: cashier.cartItems.isEmpty ? null : _handleCheckout,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentDetailPanel(
    CashierController cashier,
    AppPalette palette,
  ) {
    switch (cashier.paymentMethod) {
      case PaymentMethod.cash:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomTextField(
              controller: _cashTenderedController,
              label: 'Uang Tunai Diterima (Rp)',
              hintText: 'Masukkan nominal uang tunai',
              prefixIcon: Icons.money_rounded,
              keyboardType: TextInputType.number,
              onChanged: (value) {
                final parsed =
                    double.tryParse(value.replaceAll(RegExp(r'[^0-9]'), '')) ??
                    0;
                cashier.setCashTendered(parsed);
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('Uang Pas'),
                  onPressed: () {
                    final exact = cashier.grandTotal.round();
                    _cashTenderedController.text = exact.toString();
                    cashier.setCashTendered(exact.toDouble());
                  },
                ),
                ActionChip(
                  label: const Text('+50 Rb'),
                  onPressed: () {
                    final next = cashier.grandTotal.round() + 50000;
                    _cashTenderedController.text = next.toString();
                    cashier.setCashTendered(next.toDouble());
                  },
                ),
                ActionChip(
                  label: const Text('+100 Rb'),
                  onPressed: () {
                    final next = cashier.grandTotal.round() + 100000;
                    _cashTenderedController.text = next.toString();
                    cashier.setCashTendered(next.toDouble());
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Kembalian:',
                  style: TextStyle(fontSize: 13, color: palette.textSecondary),
                ),
                Text(
                  CurrencyFormatter.formatIdr(cashier.cashChange),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.success,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        );

      case PaymentMethod.transfer:
        const bankAccounts = <String, String>{
          'BCA': '5210 8842 19',
          'Mandiri': '1330 0198 4421 0',
          'BRI': '0421 0100 8821 503',
        };
        final activeNumber = bankAccounts[cashier.selectedBank] ?? '5210 8842 19';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: bankAccounts.keys.map((bank) {
                final selected = cashier.selectedBank == bank;
                return _MinimalPillChip(
                  label: bank,
                  selected: selected,
                  compact: true,
                  onTap: () => cashier.setSelectedBank(bank),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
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
                          'Bank ${cashier.selectedBank}',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.textSecondary,
                          ),
                        ),
                        Text(
                          activeNumber,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Salin nomor rekening',
                    icon: Icon(Icons.copy_rounded, size: 18, color: palette.primary),
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: activeNumber.replaceAll(' ', '')),
                      );
                      ScaffoldMessenger.maybeOf(context)
                        ?..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text('No. rekening ${cashier.selectedBank} disalin.'),
                          ),
                        );
                    },
                  ),
                ],
              ),
            ),
          ],
        );

      case PaymentMethod.qris:
        return Center(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.qr_code_2_rounded,
                  size: 132,
                  color: Colors.black87,
                ),
                const SizedBox(height: 6),
                Text(
                  'QRIS Statis • TB. Dobrak Mandiri',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        );

      case PaymentMethod.tempo:
        const terms = [14, 30, 45];
        final dueDate = DateTime.now().add(Duration(days: cashier.tempoDays));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tenor Jatuh Tempo (Kredit Proyek)',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: terms.map((days) {
                final selected = cashier.tempoDays == days;
                return _MinimalPillChip(
                  label: '$days Hari',
                  selected: selected,
                  compact: true,
                  onTap: () => cashier.setTempoDays(days),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            Text(
              'Jatuh tempo tagihan: ${DateFormatter.formatShortDate(dueDate)}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: palette.warning,
              ),
            ),
          ],
        );
    }
  }
}

class _MinimalPillChip extends StatelessWidget {
  const _MinimalPillChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final radius = BorderRadius.circular(compact ? 999 : 14);

    return Material(
      color: selected ? palette.primary : palette.pillInactiveFill,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: SizedBox(
          height: compact ? 36 : 44,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 14),
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 12 : 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? palette.onPrimary : palette.pillInactiveText,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductCatalogRow extends StatelessWidget {
  const _ProductCatalogRow({
    required this.product,
    required this.activeOption,
    required this.onSelectUnit,
    required this.onAddToCart,
  });

  final ProductItem product;
  final ProductUnitOption activeOption;
  final ValueChanged<ProductUnit> onSelectUnit;
  final VoidCallback onAddToCart;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);

    return AppSurfaceCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: InkWell(
        onTap: onAddToCart,
        borderRadius: BorderRadius.circular(12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${product.sku} • ${product.category} • Stok: ${product.baseUnit.formatQuantity(product.availableStock)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: product.isLowStock
                          ? palette.danger
                          : palette.textSecondary,
                    ),
                  ),
                  if (product.unitOptions.length > 1) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: product.unitOptions.map((option) {
                        final isSelected = option.unit == activeOption.unit;
                        return _MinimalPillChip(
                          label: option.unit.label,
                          selected: isSelected,
                          compact: true,
                          onTap: () => onSelectUnit(option.unit),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  CurrencyFormatter.formatIdr(activeOption.price),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: palette.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  '/ ${activeOption.unit.label}',
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Tambah ke keranjang',
              onPressed: onAddToCart,
              icon: Icon(
                Icons.add_circle_outline_rounded,
                color: palette.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartLineRow extends StatelessWidget {
  const _CartLineRow({
    required this.item,
    required this.onUnitChanged,
    required this.onIncrement,
    required this.onDecrement,
    required this.onEditQuantity,
    required this.onRemove,
  });

  final CartItem item;
  final ValueChanged<ProductUnit> onUnitChanged;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onEditQuantity;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final qtyDisplay = item.quantity % 1 == 0
        ? item.quantity.toInt().toString()
        : item.quantity.toStringAsFixed(1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.product.name,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: palette.textPrimary,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Hapus ${item.product.name}',
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 19,
                color: palette.danger,
              ),
              onPressed: onRemove,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            if (item.product.unitOptions.length > 1)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: palette.pillInactiveFill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: DropdownButton<ProductUnit>(
                  isDense: true,
                  underline: const SizedBox.shrink(),
                  value: item.unitOption.unit,
                  items: item.product.unitOptions
                      .map(
                        (opt) => DropdownMenuItem(
                          value: opt.unit,
                          child: Text(
                            opt.unit.label,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (next) {
                    if (next != null) onUnitChanged(next);
                  },
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: palette.pillInactiveFill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  item.unitOption.unit.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            const SizedBox(width: 8),
            Container(
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Kurangi kuantitas',
                    onPressed: onDecrement,
                    constraints: const BoxConstraints(
                      minWidth: 38,
                      minHeight: 38,
                    ),
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.remove_rounded, size: 17),
                  ),
                  InkWell(
                    onTap: onEditQuantity,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Text(
                        qtyDisplay,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: palette.primary,
                          decoration: TextDecoration.underline,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tambah kuantitas',
                    onPressed: onIncrement,
                    constraints: const BoxConstraints(
                      minWidth: 38,
                      minHeight: 38,
                    ),
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      Icons.add_rounded,
                      size: 17,
                      color: palette.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                CurrencyFormatter.formatIdr(item.subtotal),
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: palette.primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _FulfillmentOptionButton extends StatelessWidget {
  const _FulfillmentOptionButton({
    super.key,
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
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: Center(
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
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

class _CheckoutTotalRow extends StatelessWidget {
  const _CheckoutTotalRow({required this.label, required this.value});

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
              style: TextStyle(fontSize: 13, color: palette.textSecondary),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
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

class _MobileCheckoutSummaryBar extends StatelessWidget {
  const _MobileCheckoutSummaryBar({
    required this.lineCount,
    required this.grandTotal,
    required this.onProceed,
  });

  final int lineCount;
  final double grandTotal;
  final VoidCallback onProceed;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$lineCount item di keranjang',
                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                ),
                Text(
                  CurrencyFormatter.formatIdr(grandTotal),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: palette.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          CustomButton(
            label: 'Checkout',
            icon: Icons.shopping_bag_rounded,
            isFullWidth: false,
            onPressed: onProceed,
          ),
        ],
      ),
    );
  }
}
