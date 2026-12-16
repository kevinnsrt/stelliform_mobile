import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/core/widgets/app_search_bar.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/pill_filter_row.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/cashier/controllers/cashier_controller.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';

class _MasterCategory {
  const _MasterCategory({required this.id, required this.name});

  final int id;
  final String name;

  factory _MasterCategory.fromJson(Map<String, dynamic> json) {
    return _MasterCategory(
      id: (json['id_kategori'] ?? json['id'] ?? 0) as int,
      name: (json['nama_kategori'] ?? json['name'] ?? '').toString().trim(),
    );
  }
}

class _MasterProduct {
  const _MasterProduct({
    required this.id,
    required this.sku,
    required this.name,
    required this.unit,
    required this.sellPrice,
    required this.buyPrice,
    required this.stock,
    required this.minStock,
    this.categoryId,
    this.categoryName,
  });

  final int id;
  final String sku;
  final String name;
  final String unit;
  final int sellPrice;
  final int? buyPrice;
  final int stock;
  final int minStock;
  final int? categoryId;
  final String? categoryName;

  factory _MasterProduct.fromJson(Map<String, dynamic> json) {
    final kategori = json['kategori'] as Map<String, dynamic>?;
    return _MasterProduct(
      id: (json['id_produk'] ?? json['id'] ?? 0) as int,
      sku: (json['kode_sku'] ?? '').toString(),
      name: (json['nama_produk'] ?? '').toString(),
      unit: (json['satuan'] ?? 'unit').toString(),
      sellPrice: ((json['harga'] ?? 0) as num).round(),
      buyPrice: json['harga_modal'] is num
          ? (json['harga_modal'] as num).round()
          : null,
      stock: ((json['kuantitas'] ?? 0) as num).round(),
      minStock: ((json['stok_minimum'] ?? 5) as num).round(),
      categoryId: json['id_kategori'] as int?,
      categoryName: kategori?['nama_kategori']?.toString(),
    );
  }
}

/// Master Data Produk & Kategori screen for Owner (full CRUD + category creation)
/// and Finance (search + edit harga beli & harga jual).
class ProductMasterScreen extends StatefulWidget {
  const ProductMasterScreen({super.key});

  @override
  State<ProductMasterScreen> createState() => _ProductMasterScreenState();
}

class _ProductMasterScreenState extends State<ProductMasterScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<_MasterProduct> _products = const [];
  List<_MasterCategory> _categories = const [];
  int? _selectedCategoryId;
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadData();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final api = context.read<ApiClient>();
      final allProducts = <_MasterProduct>[];
      var page = 1;
      var lastPage = 1;
      do {
        final res = await api.get<Map<String, dynamic>>(
          ApiEndpoints.products,
          queryParameters: {'per_page': 100, 'page': page},
        );
        allProducts.addAll(
          ApiClient.unwrapList(res.data).map(_MasterProduct.fromJson),
        );
        final meta = res.data?['meta'];
        lastPage = meta is Map<String, dynamic> && meta['last_page'] is num
            ? (meta['last_page'] as num).toInt()
            : 1;
        page++;
      } while (page <= lastPage);

      final catRes = await api.get<Map<String, dynamic>>(
        ApiEndpoints.categories,
        queryParameters: {'per_page': 100},
      );
      final rawCategories = ApiClient.unwrapList(catRes.data);
      if (!mounted) return;
      setState(() {
        _products = List.unmodifiable(allProducts);
        _categories = rawCategories
            .map(_MasterCategory.fromJson)
            .where((c) => c.id > 0 && c.name.isNotEmpty)
            .toList(growable: false);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorMessage = e.detailedMessage);
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Gagal memuat master data produk.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<_MasterProduct> get _filteredProducts {
    final q = _searchController.text.trim().toLowerCase();
    return _products.where((p) {
      final matchesCat =
          _selectedCategoryId == null || p.categoryId == _selectedCategoryId;
      final matchesQuery =
          q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          p.sku.toLowerCase().contains(q);
      return matchesCat && matchesQuery;
    }).toList(growable: false);
  }

  Future<_MasterCategory?> _showCreateCategoryDialog() async {
    final nameController = TextEditingController();
    String? error;

    final created = await showDialog<_MasterCategory>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: const Text('Tambah Kategori Baru'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextField(
                controller: nameController,
                label: 'Nama Kategori',
                hintText: 'Contoh: Cat & Pelapis',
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
                final name = nameController.text.trim();
                if (name.isEmpty) {
                  setModalState(() => error = 'Nama kategori wajib diisi.');
                  return;
                }
                try {
                  final api = this.context.read<ApiClient>();
                  final res = await api.post<Map<String, dynamic>>(
                    ApiEndpoints.categories,
                    data: {'nama_kategori': name},
                  );
                  final data = ApiClient.unwrapData(res.data);
                  if (data is Map<String, dynamic> && dialogContext.mounted) {
                    Navigator.of(
                      dialogContext,
                    ).pop(_MasterCategory.fromJson(data));
                  }
                } on ApiException catch (e) {
                  setModalState(() => error = e.detailedMessage);
                } catch (_) {
                  setModalState(() => error = 'Gagal menyimpan kategori.');
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (created != null && mounted) {
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kategori "${created.name}" ditambahkan.')),
        );
      }
    }
    return created;
  }

  Future<void> _showFinancePriceDialog(_MasterProduct product) async {
    final buyController = TextEditingController(
      text: (product.buyPrice ?? 0).toString(),
    );
    final sellController = TextEditingController(
      text: product.sellPrice.toString(),
    );
    String? error;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: Text('Atur Harga • ${product.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomTextField(
                controller: buyController,
                label: 'Harga Beli / Modal (Rp)',
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: sellController,
                label: 'Harga Jual (Rp)',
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
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                final buy = int.tryParse(buyController.text.trim());
                final sell = int.tryParse(sellController.text.trim());
                if (buy == null || buy < 0 || sell == null || sell < 0) {
                  setModalState(
                    () => error = 'Masukkan angka harga beli dan jual yang valid.',
                  );
                  return;
                }
                setState(() => _isSubmitting = true);
                try {
                  await this.context.read<ApiClient>().patch<Map<String, dynamic>>(
                    ApiEndpoints.productById(product.id),
                    data: {'harga_modal': buy, 'harga': sell},
                  );
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop(true);
                  }
                } on ApiException catch (e) {
                  setModalState(() => error = e.detailedMessage);
                } catch (_) {
                  setModalState(() => error = 'Gagal memperbarui harga produk.');
                } finally {
                  if (mounted) setState(() => _isSubmitting = false);
                }
              },
              child: const Text('Simpan Harga'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      await _loadData();
      if (mounted) {
        context.read<CashierController>().loadCatalog();
        context.read<ScmController>().loadWarehouseData(
          includeOpname: false,
          includeDeliveries: false,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Harga "${product.name}" diperbarui.')),
        );
      }
    }
  }

  Future<void> _showOwnerProductDialog({_MasterProduct? product}) async {
    final isEdit = product != null;
    final nameController = TextEditingController(text: product?.name ?? '');
    final skuController = TextEditingController(text: product?.sku ?? '');
    final unitController = TextEditingController(text: product?.unit ?? 'pcs');
    final buyController = TextEditingController(
      text: product?.buyPrice?.toString() ?? '',
    );
    final sellController = TextEditingController(
      text: product?.sellPrice.toString() ?? '',
    );
    final minStockController = TextEditingController(
      text: (product?.minStock ?? 5).toString(),
    );
    final initialStockController = TextEditingController(text: '0');
    int? selectedCatId = product?.categoryId;
    String? error;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: Text(isEdit ? 'Edit Produk' : 'Tambah Produk Baru'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CustomTextField(
                    controller: nameController,
                    label: 'Nama Produk',
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: skuController,
                    label: 'Kode SKU (Opsional)',
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int?>(
                          initialValue: _categories.any((c) => c.id == selectedCatId)
                              ? selectedCatId
                              : null,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Kategori',
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Tanpa Kategori'),
                            ),
                            ..._categories.map(
                              (c) => DropdownMenuItem<int?>(
                                value: c.id,
                                child: Text(c.name),
                              ),
                            ),
                          ],
                          onChanged: (v) =>
                              setModalState(() => selectedCatId = v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: () async {
                          final created = await _showCreateCategoryDialog();
                          if (created != null) {
                            setModalState(() => selectedCatId = created.id);
                          }
                        },
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Kategori'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: unitController,
                          label: 'Satuan',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomTextField(
                          controller: minStockController,
                          label: 'Stok Minimum',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: buyController,
                          label: 'Harga Beli (Rp)',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomTextField(
                          controller: sellController,
                          label: 'Harga Jual (Rp)',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  if (!isEdit) ...[
                    const SizedBox(height: 10),
                    CustomTextField(
                      controller: initialStockController,
                      label: 'Stok Awal (Opsional)',
                      keyboardType: TextInputType.number,
                    ),
                  ],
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
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameController.text.trim();
                final sell = int.tryParse(sellController.text.trim());
                final buy = int.tryParse(buyController.text.trim());
                final minStock =
                    int.tryParse(minStockController.text.trim()) ?? 5;
                final initialStock =
                    int.tryParse(initialStockController.text.trim()) ?? 0;
                if (name.isEmpty || sell == null || sell < 0) {
                  setModalState(
                    () => error = 'Nama produk dan harga jual wajib valid.',
                  );
                  return;
                }
                final payload = <String, dynamic>{
                  'nama_produk': name,
                  if (skuController.text.trim().isNotEmpty)
                    'kode_sku': skuController.text.trim(),
                  'id_kategori': selectedCatId,
                  'satuan': unitController.text.trim().isEmpty
                      ? 'unit'
                      : unitController.text.trim(),
                  'harga': sell,
                  if (buy != null) 'harga_modal': buy,
                  'stok_minimum': minStock < 0 ? 0 : minStock,
                  if (!isEdit && initialStock > 0)
                    'kuantitas_awal': initialStock,
                };
                try {
                  final api = this.context.read<ApiClient>();
                  if (isEdit) {
                    await api.put<Map<String, dynamic>>(
                      ApiEndpoints.productById(product.id),
                      data: payload,
                    );
                  } else {
                    await api.post<Map<String, dynamic>>(
                      ApiEndpoints.products,
                      data: payload,
                    );
                  }
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop(true);
                  }
                } on ApiException catch (e) {
                  setModalState(() => error = e.detailedMessage);
                } catch (_) {
                  setModalState(() => error = 'Gagal menyimpan data produk.');
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      await _loadData();
      if (mounted) {
        context.read<CashierController>().loadCatalog();
        context.read<ScmController>().loadWarehouseData(
          includeOpname: false,
          includeDeliveries: false,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEdit
                  ? 'Produk "${nameController.text.trim()}" diperbarui.'
                  : 'Produk "${nameController.text.trim()}" ditambahkan.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = context.watch<AuthController>().currentRole;
    final isOwner = role == UserRole.owner;
    final palette = AppColors.of(context);
    final filtered = _filteredProducts;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Master Data Produk'),
        actions: [
          const ThemeToggleButton(),
          if (isOwner)
            IconButton(
              tooltip: 'Tambah Kategori Baru',
              icon: const Icon(Icons.create_new_folder_outlined),
              onPressed: _showCreateCategoryDialog,
            ),
          IconButton(
            tooltip: 'Muat Ulang',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _isLoading ? null : _loadData,
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.productMaster),
      bottomNavigationBar: const ErpBottomNavBar(
        currentPath: AppRoutes.productMaster,
      ),
      floatingActionButton: isOwner
          ? FloatingActionButton.extended(
              onPressed: _isSubmitting ? null : () => _showOwnerProductDialog(),
              icon: const Icon(Icons.add_box_rounded),
              label: const Text('Tambah Produk'),
            )
          : null,
      body: Column(
        children: [
          Container(
            color: palette.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                AppSearchBar(
                  controller: _searchController,
                  hintText: 'Cari nama produk atau SKU...',
                  onChanged: (_) => setState(() {}),
                  onClear: _searchController.text.isNotEmpty
                      ? () {
                          _searchController.clear();
                          setState(() {});
                        }
                      : null,
                ),
                const SizedBox(height: 10),
                PillFilterRow<int?>(
                  items: [
                    const PillFilterItem<int?>(value: null, label: 'Semua'),
                    ..._categories.map(
                      (c) => PillFilterItem<int?>(value: c.id, label: c.name),
                    ),
                  ],
                  selectedValue: _selectedCategoryId,
                  onSelected: (id) => setState(() => _selectedCategoryId = id),
                ),
              ],
            ),
          ),
          if (_isLoading) LinearProgressIndicator(color: palette.primary),
          if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: ApiErrorBanner(
                message: _errorMessage!,
                onRetry: _loadData,
              ),
            ),
          Expanded(
            child: filtered.isEmpty && !_isLoading
                ? const ErpEmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'Tidak ada produk ditemukan.',
                    subtitle:
                        'Ubah kata kunci pencarian atau tambah produk baru.',
                  )
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final p = filtered[index];
                        return AppSurfaceCard(
                          margin: const EdgeInsets.only(bottom: 10),
                          onTap: () => isOwner
                              ? _showOwnerProductDialog(product: p)
                              : _showFinancePriceDialog(p),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.name,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: palette.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${p.sku} • ${p.categoryName ?? 'Tanpa Kategori'} • Stok: ${p.stock} ${p.unit}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: palette.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: [
                                        StatusPillBadge(
                                          label:
                                              'Beli: ${p.buyPrice != null ? CurrencyFormatter.formatIdr(p.buyPrice!.toDouble()) : '-'}',
                                          color: palette.info,
                                          backgroundColor: palette.infoBg,
                                        ),
                                        StatusPillBadge(
                                          label:
                                              'Jual: ${CurrencyFormatter.formatIdr(p.sellPrice.toDouble())}',
                                          color: palette.primary,
                                          backgroundColor: palette.primarySoft,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: isOwner ? 'Edit Produk' : 'Atur Harga',
                                icon: Icon(
                                  isOwner
                                      ? Icons.edit_outlined
                                      : Icons.price_change_outlined,
                                  color: palette.primary,
                                ),
                                onPressed: () => isOwner
                                    ? _showOwnerProductDialog(product: p)
                                    : _showFinancePriceDialog(p),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
