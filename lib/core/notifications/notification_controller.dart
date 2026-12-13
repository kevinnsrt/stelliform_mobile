import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/core/notifications/push_notification_service.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/cashier/controllers/cashier_controller.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_models.dart';
import 'package:stelliform_mobile/features/owner/controllers/owner_controller.dart';
import 'package:stelliform_mobile/features/scm/controllers/procurement_controller.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';
import 'package:stelliform_mobile/features/scm/data/models/procurement_model.dart';
import 'package:stelliform_mobile/features/scm/data/scm_models.dart';

/// Visual category for an in-app operational or push notification.
enum AppNotificationCategory {
  delivery,
  stock,
  procurement,
  opname,
  payroll,
  general;

  IconData get icon => switch (this) {
    AppNotificationCategory.delivery => Icons.local_shipping_rounded,
    AppNotificationCategory.stock => Icons.warning_amber_rounded,
    AppNotificationCategory.procurement => Icons.shopping_cart_checkout_rounded,
    AppNotificationCategory.opname => Icons.inventory_2_rounded,
    AppNotificationCategory.payroll => Icons.payments_rounded,
    AppNotificationCategory.general => Icons.notifications_active_rounded,
  };

  Color colorFor(AppPalette palette) => switch (this) {
    AppNotificationCategory.delivery => palette.infoIcon,
    AppNotificationCategory.stock => palette.dangerIcon,
    AppNotificationCategory.procurement => palette.warningIcon,
    AppNotificationCategory.opname => palette.primary,
    AppNotificationCategory.payroll => palette.successIcon,
    AppNotificationCategory.general => palette.primary,
  };

  Color softColorFor(AppPalette palette) => switch (this) {
    AppNotificationCategory.delivery => palette.infoBg,
    AppNotificationCategory.stock => palette.dangerBg,
    AppNotificationCategory.procurement => palette.warningBg,
    AppNotificationCategory.opname => palette.primarySoft,
    AppNotificationCategory.payroll => palette.successBg,
    AppNotificationCategory.general => palette.primarySoft,
  };
}

/// Structured notification item rendered inside the dashboard notification sheet.
@immutable
class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.targetRoute,
    required this.category,
    this.isRead = false,
    this.isRealtimePush = false,
  });

  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final String targetRoute;
  final AppNotificationCategory category;
  final bool isRead;
  final bool isRealtimePush;

  AppNotificationItem copyWith({
    bool? isRead,
    String? title,
    String? body,
    DateTime? createdAt,
  }) {
    return AppNotificationItem(
      id: id,
      title: title ?? this.title,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      targetRoute: targetRoute,
      category: category,
      isRead: isRead ?? this.isRead,
      isRealtimePush: isRealtimePush,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppNotificationItem &&
          id == other.id &&
          title == other.title &&
          body == other.body &&
          targetRoute == other.targetRoute &&
          category == other.category &&
          isRead == other.isRead &&
          isRealtimePush == other.isRealtimePush;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    body,
    targetRoute,
    category,
    isRead,
    isRealtimePush,
  );
}

/// Session-isolated in-app notification controller merging real-time FCM pushes
/// with role-specific operational feeds.
class NotificationController extends ChangeNotifier {
  String? _activeSessionKey;
  final List<AppNotificationItem> _pushItems = [];
  List<AppNotificationItem> _feedItems = const [];
  final Set<String> _readIds = {};

  /// Combined notifications ordered with newest real-time pushes first.
  List<AppNotificationItem> get items =>
      List.unmodifiable([..._pushItems, ..._feedItems]);

  /// Number of unread notifications in the active session.
  int get unreadCount =>
      _pushItems.where((e) => !e.isRead).length +
      _feedItems.where((e) => !e.isRead).length;

  /// Whether at least one unread notification exists.
  bool get hasUnread => unreadCount > 0;

  /// Clears all notification state cleanly on logout or session switch.
  void reset() {
    if (_activeSessionKey == null &&
        _pushItems.isEmpty &&
        _feedItems.isEmpty &&
        _readIds.isEmpty) {
      return;
    }
    _activeSessionKey = null;
    _pushItems.clear();
    _feedItems = const [];
    _readIds.clear();
    notifyListeners();
  }

  /// Prepends a foreground FCM [message] as an unread notification.
  void addFromRemoteMessage(
    RemoteMessage message, {
    UserRole? currentRole,
  }) {
    final data = message.data;
    final rawTitle =
        message.notification?.title ?? data['title']?.toString().trim();
    final rawBody =
        message.notification?.body ??
        data['body']?.toString().trim() ??
        data['message']?.toString().trim();

    final title = (rawTitle != null && rawTitle.isNotEmpty)
        ? rawTitle
        : 'Notifikasi Operasional';
    final body = (rawBody != null && rawBody.isNotEmpty)
        ? rawBody
        : 'Pembaruan baru diterima dari server ERP.';

    final parsedRoute = PushNotificationService.parseTargetRoute(data);
    final fallbackRoute = currentRole?.homeRoute ?? AppRoutes.beranda;
    final targetRoute =
        (parsedRoute != null &&
            (currentRole == null ||
                RbacGuard.canAccess(currentRole, parsedRoute)))
        ? parsedRoute
        : fallbackRoute;

    final id = message.messageId?.trim().isNotEmpty == true
        ? 'fcm:${message.messageId}'
        : 'fcm:${DateTime.now().microsecondsSinceEpoch}';

    if (_pushItems.any((item) => item.id == id)) return;

    _pushItems.insert(
      0,
      AppNotificationItem(
        id: id,
        title: title,
        body: body,
        createdAt: message.sentTime ?? DateTime.now(),
        targetRoute: targetRoute,
        category: _categoryFromType(data['type']?.toString()),
        isRead: false,
        isRealtimePush: true,
      ),
    );
    notifyListeners();
  }

  /// Marks a single notification [id] as read.
  void markAsRead(String id) {
    final added = _readIds.add(id);
    var changed = added;

    for (var i = 0; i < _pushItems.length; i++) {
      if (_pushItems[i].id == id && !_pushItems[i].isRead) {
        _pushItems[i] = _pushItems[i].copyWith(isRead: true);
        changed = true;
      }
    }

    final updatedFeed = <AppNotificationItem>[];
    for (final item in _feedItems) {
      if (item.id == id && !item.isRead) {
        updatedFeed.add(item.copyWith(isRead: true));
        changed = true;
      } else {
        updatedFeed.add(item);
      }
    }
    _feedItems = updatedFeed;

    if (changed) notifyListeners();
  }

  /// Marks every active notification in the current session as read.
  void markAllAsRead() {
    var changed = false;
    for (var i = 0; i < _pushItems.length; i++) {
      final item = _pushItems[i];
      _readIds.add(item.id);
      if (!item.isRead) {
        _pushItems[i] = item.copyWith(isRead: true);
        changed = true;
      }
    }

    final updatedFeed = <AppNotificationItem>[];
    for (final item in _feedItems) {
      _readIds.add(item.id);
      if (!item.isRead) {
        updatedFeed.add(item.copyWith(isRead: true));
        changed = true;
      } else {
        updatedFeed.add(item);
      }
    }
    _feedItems = updatedFeed;

    if (changed) notifyListeners();
  }

  /// Synchronizes role-specific operational items from active feature controllers.
  void syncOperationalFeed({
    required AuthUser? user,
    required CashierController cashier,
    required ScmController scm,
    required ProcurementController procurement,
    required OwnerController owner,
  }) {
    if (user == null) {
      reset();
      return;
    }

    final sessionKey = '${user.id}:${user.role.name}';
    if (sessionKey != _activeSessionKey) {
      _pushItems.clear();
      _feedItems = const [];
      _readIds.clear();
      _activeSessionKey = sessionKey;
    }

    final nextFeed = switch (user.role) {
      UserRole.staffGudang => _buildGudangFeed(scm, procurement),
      UserRole.kasir => _buildKasirFeed(cashier),
      UserRole.finance => _buildFinanceFeed(scm, procurement),
      UserRole.owner => _buildOwnerFeed(scm, procurement, owner),
    };

    if (_listEquals(_feedItems, nextFeed)) return;
    _feedItems = nextFeed;
    notifyListeners();
  }

  List<AppNotificationItem> _buildGudangFeed(
    ScmController scm,
    ProcurementController procurement,
  ) {
    final items = <AppNotificationItem>[];

    for (final d in scm.deliveries.where(
      (d) => d.status == DeliveryStatus.pending,
    )) {
      final id = 'gudang:delivery:${d.id}';
      items.add(
        AppNotificationItem(
          id: id,
          title: 'Pesanan Delivery Baru: ${d.suratJalanNumber}',
          body: 'Tujuan ${d.customerName} • ${d.destinationAddress}',
          createdAt: d.scheduledAt,
          targetRoute: AppRoutes.deliveryDispatch,
          category: AppNotificationCategory.delivery,
          isRead: _readIds.contains(id),
        ),
      );
    }

    for (final p in scm.inventoryProducts.where((p) => p.isLowStock)) {
      items.add(
        _buildLowStockItem(
          prefix: 'gudang',
          product: p,
          titlePrefix: 'Stok Menipis',
          targetRoute: AppRoutes.stockOpname,
          createdAt: DateTime.now(),
        ),
      );
    }

    for (final po in procurement.allOrders.where(
      (po) =>
          (po.statusTindakLanjut ?? '').trim().toUpperCase() ==
              'DIKONFIRMASI_SUPPLIER' ||
          po.status == ProcurementStatus.disetujui,
    )) {
      final id = 'gudang:po:${po.idPengadaan}:${po.status.name}:${po.statusTindakLanjut ?? ''}';
      items.add(
        AppNotificationItem(
          id: id,
          title: 'PO Siap Penerimaan: ${po.nomorPengadaan}',
          body: '${po.supplier.namaSupplier} • ${po.status.stageDescription}',
          createdAt: po.tanggalApprovalOwner ?? po.tanggalPengajuan,
          targetRoute: AppRoutes.procurement,
          category: AppNotificationCategory.procurement,
          isRead: _readIds.contains(id),
        ),
      );
    }

    for (final op in scm.opnameHistory
        .where((o) => (o.statusLabel ?? '').trim().isNotEmpty)
        .take(4)) {
      final status = op.statusLabel!.trim().toUpperCase();
      final id = 'gudang:opname:${op.id}:$status';
      items.add(
        AppNotificationItem(
          id: id,
          title: 'Hasil Stock Opname ${op.documentNumber ?? op.sku}',
          body: '${op.productName} • Status $status',
          createdAt: op.checkedAt,
          targetRoute: AppRoutes.stockOpname,
          category: AppNotificationCategory.opname,
          isRead: _readIds.contains(id),
        ),
      );
    }

    return items;
  }

  List<AppNotificationItem> _buildKasirFeed(CashierController cashier) {
    final items = <AppNotificationItem>[];

    for (final tx in cashier.transactionHistory
        .where((t) => t.pengiriman != null || t.biayaAngkut > 0)
        .take(5)) {
      final status =
          tx.pengiriman?.status ?? tx.statusPesanan ?? 'MENUNGGU_DIANTAR';
      final id = 'kasir:delivery:${tx.idTransaksi}:$status';
      items.add(
        AppNotificationItem(
          id: id,
          title: 'Delivery ${tx.nomorStruk} • $status',
          body:
              '${tx.namaPelanggan} • ${tx.pengiriman?.alamatTujuan ?? tx.alamatPelanggan ?? 'Pengantaran'}',
          createdAt: tx.tanggalTransaksi,
          targetRoute: AppRoutes.receiptHistory,
          category: AppNotificationCategory.delivery,
          isRead: _readIds.contains(id),
        ),
      );
    }

    for (final p in cashier.filteredProducts.where((p) => p.isLowStock)) {
      items.add(
        _buildLowStockItem(
          prefix: 'kasir',
          product: p,
          titlePrefix: 'Stok Menipis',
          targetRoute: AppRoutes.posCheckout,
          createdAt: DateTime.now(),
        ),
      );
    }

    return items;
  }

  List<AppNotificationItem> _buildFinanceFeed(
    ScmController scm,
    ProcurementController procurement,
  ) {
    final items = <AppNotificationItem>[];

    for (final po in procurement.financePendingQueue) {
      final id = 'finance:po:diajukan:${po.idPengadaan}';
      items.add(
        AppNotificationItem(
          id: id,
          title: 'PO Baru Butuh Approval: ${po.nomorPengadaan}',
          body: '${po.supplier.namaSupplier} • Diajukan ${po.namaPengaju}',
          createdAt: po.tanggalPengajuan,
          targetRoute: AppRoutes.financeProcurement,
          category: AppNotificationCategory.procurement,
          isRead: _readIds.contains(id),
        ),
      );
    }

    for (final po in procurement.partialFollowUpQueue) {
      final id = 'finance:po:partial:${po.idPengadaan}';
      items.add(
        AppNotificationItem(
          id: id,
          title: 'PO Diterima Sebagian: ${po.nomorPengadaan}',
          body: 'Perlu follow-up supplier ${po.supplier.namaSupplier}',
          createdAt: po.tanggalDiterima ?? po.tanggalPengajuan,
          targetRoute: AppRoutes.financeProcurement,
          category: AppNotificationCategory.procurement,
          isRead: _readIds.contains(id),
        ),
      );
    }

    for (final d in scm.deliveries.where(
      (d) => d.status == DeliveryStatus.delivered && !d.isFinanceVerified,
    )) {
      final id = 'finance:pod:${d.id}';
      items.add(
        AppNotificationItem(
          id: id,
          title: 'Verifikasi POD Pengantaran: ${d.suratJalanNumber}',
          body: 'Pengiriman ke ${d.customerName} selesai, siap verifikasi.',
          createdAt: d.deliveredAt ?? d.scheduledAt,
          targetRoute: AppRoutes.deliveryDispatch,
          category: AppNotificationCategory.delivery,
          isRead: _readIds.contains(id),
        ),
      );
    }

    for (final op in scm.opnameHistory.where((o) => o.isCounted)) {
      final id = 'finance:opname:${op.id}';
      items.add(
        AppNotificationItem(
          id: id,
          title: 'Opname Menunggu Approval: ${op.documentNumber ?? op.sku}',
          body: '${op.productName} • Status DIHITUNG',
          createdAt: op.checkedAt,
          targetRoute: AppRoutes.stockOpname,
          category: AppNotificationCategory.opname,
          isRead: _readIds.contains(id),
        ),
      );
    }

    return items;
  }

  List<AppNotificationItem> _buildOwnerFeed(
    ScmController scm,
    ProcurementController procurement,
    OwnerController owner,
  ) {
    final items = <AppNotificationItem>[];

    for (final po in procurement.ownerPendingQueue) {
      final id = 'owner:po:${po.idPengadaan}';
      items.add(
        AppNotificationItem(
          id: id,
          title: 'PO Menunggu Approval Akhir: ${po.nomorPengadaan}',
          body: '${po.supplier.namaSupplier} • Disetujui Finance',
          createdAt: po.tanggalVerifikasiFinance ?? po.tanggalPengajuan,
          targetRoute: AppRoutes.ownerProcurement,
          category: AppNotificationCategory.procurement,
          isRead: _readIds.contains(id),
        ),
      );
    }

    for (final op in scm.opnameHistory.where((o) => o.isCounted)) {
      final id = 'owner:opname:${op.id}';
      items.add(
        AppNotificationItem(
          id: id,
          title: 'Opname Menunggu Approval: ${op.documentNumber ?? op.sku}',
          body: '${op.productName} • Status DIHITUNG',
          createdAt: op.checkedAt,
          targetRoute: AppRoutes.stockOpname,
          category: AppNotificationCategory.opname,
          isRead: _readIds.contains(id),
        ),
      );
    }

    for (final p in owner.snapshot.lowStockProducts) {
      items.add(
        _buildLowStockItem(
          prefix: 'owner',
          product: p,
          titlePrefix: 'Alert Stok Kritis',
          targetRoute: AppRoutes.stockOpname,
          createdAt: owner.snapshot.lastUpdated,
        ),
      );
    }

    return items;
  }

  AppNotificationItem _buildLowStockItem({
    required String prefix,
    required ProductItem product,
    required String titlePrefix,
    required String targetRoute,
    required DateTime createdAt,
  }) {
    final stock = _formatQty(product.stockQuantity);
    final minStock = _formatQty(product.minStockThreshold);
    final unit = product.rawUnitLabel ?? product.baseUnit.label;
    final id = '$prefix:lowstock:${product.id}:$stock';
    return AppNotificationItem(
      id: id,
      title: '$titlePrefix: ${product.name}',
      body: 'Sisa $stock $unit (min. $minStock $unit)',
      createdAt: createdAt,
      targetRoute: targetRoute,
      category: AppNotificationCategory.stock,
      isRead: _readIds.contains(id),
    );
  }

  String _formatQty(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : value.toStringAsFixed(1);

  AppNotificationCategory _categoryFromType(String? rawType) {
    return switch ((rawType ?? '').trim()) {
      'delivery_order' || 'delivery_verify' => AppNotificationCategory.delivery,
      'procurement_finance' ||
      'procurement_received' ||
      'procurement_partial' ||
      'procurement_owner_approval' ||
      'procurement_receive' => AppNotificationCategory.procurement,
      'opname_review' || 'opname_result' => AppNotificationCategory.opname,
      'payroll_paid' => AppNotificationCategory.payroll,
      'low_stock' => AppNotificationCategory.stock,
      _ => AppNotificationCategory.general,
    };
  }

  bool _listEquals(List<AppNotificationItem> a, List<AppNotificationItem> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
