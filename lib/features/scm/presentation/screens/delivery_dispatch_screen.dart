import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/widgets/app_search_bar.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/pill_filter_row.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';
import 'package:stelliform_mobile/features/scm/data/scm_models.dart';
import 'package:stelliform_mobile/features/scm/presentation/widgets/delivery_detail_sheet.dart';
import 'package:stelliform_mobile/features/scm/presentation/widgets/delivery_pod_sheet.dart';

/// Unified warehouse logistics & Finance POD verification screen with
/// overflow-safe status badges, soft search bar, and capsule status filters.
class DeliveryDispatchScreen extends StatefulWidget {
  const DeliveryDispatchScreen({super.key});

  @override
  State<DeliveryDispatchScreen> createState() => _DeliveryDispatchScreenState();
}

class _DeliveryDispatchScreenState extends State<DeliveryDispatchScreen> {
  DeliveryStatus? _statusFilter;
  final TextEditingController _searchController = TextEditingController();

  String? _busyOrderId;
  String? _busyAction;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.read<AuthController>().isRemoteSession) {
        context.read<ScmController>().loadWarehouseData(
          includeInventory: false,
          includeOpname: false,
        );
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _reloadDeliveries() =>
      context.read<ScmController>().loadWarehouseData(
        includeInventory: false,
        includeOpname: false,
        deliverySearch: _searchController.text,
        deliveryStatus: _statusFilter?.deliveryApiStatus,
      );

  int? _resolveDriverId(AuthUser? user) {
    if (user == null) return null;
    final numeric = user.numericId;
    if (numeric != null && numeric > 0) return numeric;
    final digits = user.id.replaceAll(RegExp(r'[^0-9]'), '');
    final parsed = int.tryParse(digits);
    return parsed != null && parsed > 0 ? parsed : null;
  }

  bool _canSelfClaim(AuthUser? user) =>
      user != null && user.role == UserRole.staffGudang;

  bool _isClaimedByCurrentUser(DeliveryOrder order, AuthUser? user) {
    final driverId = _resolveDriverId(user);
    return driverId != null && order.driverId == driverId;
  }

  void _showError(ScmController scm, String fallback) {
    ApiErrorFeedback.showSnackBar(
      context,
      scm.lastException ?? scm.errorMessage,
      fallbackMessage: fallback,
    );
  }

  void _showSuccess(String message) {
    final palette = AppColors.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: palette.success,
          content: Text(
            message,
            style: TextStyle(
              color: palette.onSuccess,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
  }

  Future<void> _claimOrder(DeliveryOrder order) async {
    final auth = context.read<AuthController>();
    final user = auth.currentUser;
    final driverId = _resolveDriverId(user);

    if (user == null || driverId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Akun Anda belum memiliki ID pengguna yang valid untuk mengambil pengiriman.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _busyOrderId = order.id;
      _busyAction = 'claim';
    });

    final scm = context.read<ScmController>();
    final ok = await scm.claimDelivery(
      orderId: order.id,
      driverId: driverId,
      driverName: user.name,
    );

    if (!mounted) return;
    setState(() {
      _busyOrderId = null;
      _busyAction = null;
    });

    if (!ok) {
      _showError(scm, 'Gagal mengambil pengiriman.');
      return;
    }

    await _reloadDeliveries();
    if (!mounted) return;
    _showSuccess(
      'Pengiriman ${order.suratJalanNumber} berhasil diambil. Lanjutkan dengan "Mulai Pengantaran".',
    );
  }

  Future<void> _startDelivery(DeliveryOrder order) async {
    setState(() {
      _busyOrderId = order.id;
      _busyAction = 'start';
    });

    final scm = context.read<ScmController>();
    final ok = await scm.updateDeliveryStatus(
      orderId: order.id,
      status: DeliveryStatus.inTransit,
    );

    if (!mounted) return;
    setState(() {
      _busyOrderId = null;
      _busyAction = null;
    });

    if (!ok) {
      _showError(scm, 'Gagal memulai pengantaran.');
      return;
    }

    await _reloadDeliveries();
    if (!mounted) return;
    _showSuccess('Pengantaran ${order.suratJalanNumber} dimulai.');
  }

  Future<void> _uploadPod(DeliveryOrder order) async {
    final saved = await DeliveryPodSheet.show(context, order);
    if (!mounted || saved != true) return;

    await _reloadDeliveries();
    if (!mounted) return;
    _showSuccess(
      'POD ${order.suratJalanNumber} tersimpan. Pengiriman selesai.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final scm = context.watch<ScmController>();
    final auth = context.watch<AuthController>();
    final user = auth.currentUser;
    final isFinance = user?.role == UserRole.finance;
    final palette = AppColors.of(context);
    final orders = scm.deliveries
        .where((order) {
          return _statusFilter == null || order.status == _statusFilter;
        })
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isFinance ? 'Verifikasi POD & Pengiriman' : 'Pengantaran & POD Gudang',
        ),
        actions: [
          const ThemeToggleButton(),
          if (isFinance)
            IconButton(
              tooltip: 'Verifikasi PO Finance',
              onPressed: () =>
                  ErpNavPaths.go(context, AppRoutes.financeProcurement),
              icon: const Icon(Icons.rule_folder_outlined),
            )
          else
            IconButton(
              tooltip: 'Stock Opname Gudang',
              onPressed: () => ErpNavPaths.go(context, AppRoutes.stockOpname),
              icon: const Icon(Icons.inventory_2_outlined),
            ),
        ],
      ),
      drawer: const ErpNavigationDrawer(
        currentPath: AppRoutes.deliveryDispatch,
      ),
      bottomNavigationBar: const ErpBottomNavBar(
        currentPath: AppRoutes.deliveryDispatch,
      ),
      body: RefreshIndicator(
        onRefresh: _reloadDeliveries,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (scm.isLoading)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: LinearProgressIndicator(color: palette.primary),
              ),
            if (scm.errorMessage != null) ...[
              ApiErrorBanner(
                message: scm.errorMessage!,
                onRetry: _reloadDeliveries,
              ),
              const SizedBox(height: 12),
            ],
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.executiveNavy,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: palette.executiveSlate,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.local_shipping_rounded,
                      size: 19,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      user == null
                          ? 'Masuk sebagai petugas gudang untuk mengambil pengiriman.'
                          : isFinance
                          ? 'Mode Verifikasi Finance: Tinjau foto & TTD POD lalu verifikasi insentif pengantaran.'
                          : 'Login sebagai ${user.name}. Tekan "Ambil" untuk mengklaim pengiriman sebagai kurir Anda.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppSearchBar(
              fieldKey: const ValueKey('delivery_search'),
              controller: _searchController,
              hintText: 'Cari nomor pengiriman atau struk...',
              onSubmitted: (_) => _reloadDeliveries(),
              trailingAction: IconButton(
                tooltip: 'Cari',
                icon: Icon(
                  Icons.arrow_forward_rounded,
                  size: 19,
                  color: palette.primary,
                ),
                onPressed: _reloadDeliveries,
              ),
            ),
            const SizedBox(height: 12),
            PillFilterRow<DeliveryStatus?>(
              items: [
                PillFilterItem(
                  value: null,
                  label: 'Semua (${scm.totalAllDeliveries})',
                ),
                ...DeliveryStatus.values.map(
                  (st) => PillFilterItem(value: st, label: st.label),
                ),
              ],
              selectedValue: _statusFilter,
              onSelected: (next) {
                setState(() {
                  _statusFilter =
                      (next != null && _statusFilter == next) ? null : next;
                });
                _reloadDeliveries();
              },
            ),
            const SizedBox(height: 14),
            if (orders.isEmpty && !scm.isLoading)
              ErpEmptyState(
                icon: Icons.local_shipping_outlined,
                title: 'Tidak ada pengiriman pada filter ini.',
                subtitle:
                    _statusFilter != null ||
                        _searchController.text.trim().isNotEmpty
                    ? 'Hapus filter status atau kata kunci untuk melihat seluruh tugas antar.'
                    : 'Tugas pengiriman baru dari Kasir POS akan otomatis muncul di sini.',
                actionLabel:
                    _statusFilter != null ||
                        _searchController.text.trim().isNotEmpty
                    ? 'Reset Filter'
                    : 'Muat Ulang',
                actionIcon:
                    _statusFilter != null ||
                        _searchController.text.trim().isNotEmpty
                    ? Icons.filter_alt_off_rounded
                    : Icons.refresh_rounded,
                onAction: () {
                  setState(() {
                    _statusFilter = null;
                    _searchController.clear();
                  });
                  _reloadDeliveries();
                },
              ),
            ...orders.map(
              (order) => AppSurfaceCard(
                key: ValueKey('delivery_card_${order.id}'),
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                accentStripeColor: order.status.colorFor(palette),
                onTap: () => DeliveryDetailSheet.show(context, order),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order.suratJalanNumber,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${order.invoiceNumber} • ${DateFormatter.formatDateTime(order.scheduledAt)}',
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
                            label: order.status.label,
                            icon: order.status.icon,
                            color: order.status.colorFor(palette),
                            backgroundColor: order.status.softColorFor(palette),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: palette.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order.customerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: palette.textPrimary,
                                ),
                              ),
                              Text(
                                order.destinationAddress,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (order.items.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: order.items
                            .map(
                              (item) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.pillInactiveFill,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${item.productName} (${item.quantityLabel})',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                    const Divider(height: 22),
                    Row(
                      children: [
                        Icon(
                          Icons.person_pin_circle_outlined,
                          size: 16,
                          color: palette.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            order.driverId == null
                                ? 'Kurir: Belum diambil'
                                : 'Kurir: ${order.driverName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _buildAction(order, user, scm),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAction(DeliveryOrder order, AuthUser? user, ScmController scm) {
    final palette = AppColors.of(context);
    final isBusy = _busyOrderId == order.id;
    final isFinance = user?.role == UserRole.finance;

    if (isFinance) {
      if (order.status == DeliveryStatus.delivered) {
        return Row(
          children: [
            Expanded(
              child: _statusBadge(
                key: ValueKey('delivery_delivered_badge_${order.id}'),
                label: order.isFinanceVerified
                    ? 'Terverifikasi Finance'
                    : 'Terkirim • Perlu Verifikasi',
                icon: Icons.verified_rounded,
                color: order.isFinanceVerified ? palette.success : palette.info,
              ),
            ),
            TextButton.icon(
              key: ValueKey('delivery_detail_btn_${order.id}'),
              onPressed: () => DeliveryDetailSheet.show(context, order),
              icon: const Icon(Icons.visibility_outlined, size: 18),
              label: const Text('Lihat POD'),
            ),
          ],
        );
      }
      return Row(
        children: [
          Expanded(
            child: Text(
              'Mode baca saja (${order.status.indonesianLabel}).',
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
          ),
          TextButton(
            key: ValueKey('delivery_detail_btn_${order.id}'),
            onPressed: () => DeliveryDetailSheet.show(context, order),
            child: const Text('Detail'),
          ),
        ],
      );
    }

    switch (order.status) {
      case DeliveryStatus.delivered:
        return Row(
          children: [
            Expanded(
              child: _statusBadge(
                key: ValueKey('delivery_delivered_badge_${order.id}'),
                label: 'Terkirim / Selesai',
                icon: Icons.verified_rounded,
                color: palette.success,
              ),
            ),
            TextButton.icon(
              key: ValueKey('delivery_detail_btn_${order.id}'),
              onPressed: () => DeliveryDetailSheet.show(context, order),
              icon: const Icon(Icons.visibility_outlined, size: 18),
              label: const Text('Lihat POD'),
            ),
          ],
        );
      case DeliveryStatus.failed:
        return _statusBadge(
          label: 'Gagal Dikirim',
          icon: Icons.error_outline_rounded,
          color: palette.danger,
        );
      case DeliveryStatus.pending:
        if (order.driverId == null) {
          if (!_canSelfClaim(user)) {
            return Text(
              'Menunggu petugas gudang mengambil pengiriman ini.',
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            );
          }
          return CustomButton(
            key: ValueKey('delivery_claim_${order.id}'),
            label: 'Ambil',
            icon: Icons.pan_tool_alt_rounded,
            isLoading: isBusy && _busyAction == 'claim',
            onPressed: isBusy ? null : () => _claimOrder(order),
          );
        }
        if (_isClaimedByCurrentUser(order, user)) {
          return CustomButton(
            key: ValueKey('delivery_start_${order.id}'),
            label: 'Mulai Pengantaran',
            icon: Icons.local_shipping_rounded,
            isLoading: isBusy && _busyAction == 'start',
            onPressed: isBusy ? null : () => _startDelivery(order),
          );
        }
        return Text(
          'Ditugaskan ke ${order.driverName}.',
          style: TextStyle(fontSize: 12, color: palette.textSecondary),
        );
      case DeliveryStatus.inTransit:
        if (_isClaimedByCurrentUser(order, user)) {
          return CustomButton(
            key: ValueKey('delivery_pod_${order.id}'),
            label: 'Selesaikan / Unggah POD',
            icon: Icons.verified_rounded,
            variant: CustomButtonVariant.executive,
            onPressed: () => _uploadPod(order),
          );
        }
        return Text(
          'Dalam perjalanan oleh ${order.driverName}.',
          style: TextStyle(fontSize: 12, color: palette.textSecondary),
        );
    }
  }

  Widget _statusBadge({
    required String label,
    required IconData icon,
    required Color color,
    Key? key,
  }) {
    return Align(
      alignment: Alignment.centerLeft,
      child: StatusPillBadge(key: key, label: label, icon: icon, color: color),
    );
  }
}
