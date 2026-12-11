import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';
import 'package:stelliform_mobile/features/scm/data/scm_models.dart';
import 'package:stelliform_mobile/features/scm/presentation/widgets/delivery_detail_sheet.dart';
import 'package:stelliform_mobile/features/scm/presentation/widgets/delivery_pod_sheet.dart';

/// Unified warehouse logistics screen for claiming deliveries ("Ambil"),
/// starting trips, and submitting Proof of Delivery (POD) as a single
/// `GUDANG` role.
class DeliveryDispatchScreen extends StatefulWidget {
  /// Creates a [DeliveryDispatchScreen].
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

  /// Resolves a stable numeric driver ID for both remote numeric IDs and
  /// offline demo IDs such as `USR-003`.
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
          content: Text(message, style: const TextStyle(color: Colors.white)),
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
      'POD ${order.suratJalanNumber} tersimpan. Pengiriman selesai (DELIVERED).',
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
          isFinance ? 'Monitoring Pengantaran' : 'Pengantaran & POD Gudang',
        ),
        actions: [
          const ThemeToggleButton(),
          if (!isFinance)
            TextButton.icon(
              onPressed: () => context.go(AppRoutes.stockOpname),
              icon: const Icon(Icons.inventory_2_outlined, size: 18),
              label: const Text('Opname'),
            ),
        ],
      ),
      drawer: const ErpNavigationDrawer(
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
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.primarySoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: palette.primary.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.person_pin_circle_rounded,
                    size: 20,
                    color: palette.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      user == null
                          ? 'Masuk sebagai petugas gudang untuk mengambil pengiriman.'
                          : isFinance
                          ? 'Mode Read-Only Finance: Pantau status pengantaran dan verifikasi bukti POD.'
                          : 'Login sebagai ${user.name}. Tekan "Ambil" untuk mengklaim pengiriman sebagai kurir Anda sendiri.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('delivery_search'),
              controller: _searchController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari nomor pengiriman atau struk',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  tooltip: 'Cari',
                  icon: const Icon(Icons.arrow_forward_rounded),
                  onPressed: _reloadDeliveries,
                ),
              ),
              onSubmitted: (_) => _reloadDeliveries(),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FilterChip(
                    label: Text('Semua (${scm.deliveries.length})'),
                    selected: _statusFilter == null,
                    onSelected: (_) {
                      setState(() => _statusFilter = null);
                      _reloadDeliveries();
                    },
                  ),
                  const SizedBox(width: 8),
                  ...DeliveryStatus.values.map(
                    (status) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(status.label),
                        selected: _statusFilter == status,
                        onSelected: (_) {
                          setState(() {
                            _statusFilter = _statusFilter == status
                                ? null
                                : status;
                          });
                          _reloadDeliveries();
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (orders.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text(
                    'Tidak ada pengiriman pada filter ini.',
                    style: TextStyle(color: palette.textSecondary),
                  ),
                ),
              ),
            ...orders.map(
              (order) => InkWell(
                key: ValueKey('delivery_card_${order.id}'),
                onTap: () => DeliveryDetailSheet.show(context, order),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.border),
                  ),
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
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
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
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: order.status.softColor,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            order.status.label,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: order.status.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      order.customerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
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
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: order.items
                          .map(
                            (item) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: palette.surfaceMuted,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: palette.border),
                              ),
                              child: Text(
                                '${item.productName} (${item.quantityLabel})',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const Divider(height: 20),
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
                    : 'Delivered • Perlu Verifikasi',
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
                label: 'Selesai / Delivered',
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
            label: 'Selesaikan / Upload POD',
            icon: Icons.verified_rounded,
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
      child: Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
