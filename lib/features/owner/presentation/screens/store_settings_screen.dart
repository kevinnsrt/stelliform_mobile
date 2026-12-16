import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/features/owner/data/store_settings_store.dart';

/// Owner screen to configure store name, address, and phone for receipts/invoices.
class StoreSettingsScreen extends StatefulWidget {
  const StoreSettingsScreen({super.key});

  @override
  State<StoreSettingsScreen> createState() => _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends State<StoreSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isLoading = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _syncControllers();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _syncControllers() {
    _nameController.text = StoreSettingsStore.namaToko;
    _addressController.text = StoreSettingsStore.alamatToko;
    _phoneController.text = StoreSettingsStore.teleponToko;
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    await StoreSettingsStore.instance.load(context.read<ApiClient>());
    if (!mounted) return;
    _syncControllers();
    setState(() => _isLoading = false);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);
    try {
      await StoreSettingsStore.instance.save(
        context.read<ApiClient>(),
        namaToko: _nameController.text,
        alamatToko: _addressController.text,
        teleponToko: _phoneController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pengaturan nama & alamat toko disimpan.'),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) ApiErrorFeedback.showSnackBar(context, e);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal menyimpan pengaturan toko.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan Toko'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Muat Ulang',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _isLoading ? null : _load,
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.storeSettings),
      bottomNavigationBar: const ErpBottomNavBar(
        currentPath: AppRoutes.storeSettings,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_isLoading)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(color: palette.primary),
            ),
          AppSurfaceCard(
            padding: const EdgeInsets.all(18),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Identitas Toko untuk Struk & Invoice',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Nama dan alamat toko ini akan ditampilkan pada header struk POS, detail transaksi, dan pesan WhatsApp.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    controller: _nameController,
                    label: 'Nama Toko',
                    prefixIcon: Icons.storefront_rounded,
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Nama toko wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: _addressController,
                    label: 'Alamat Toko',
                    prefixIcon: Icons.location_on_outlined,
                    maxLines: 2,
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Alamat toko wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: _phoneController,
                    label: 'Telepon Toko (Opsional)',
                    prefixIcon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 18),
                  CustomButton(
                    label: 'Simpan Pengaturan Toko',
                    icon: Icons.save_rounded,
                    variant: CustomButtonVariant.executive,
                    isLoading: _isSaving,
                    onPressed: _save,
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
