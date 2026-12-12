import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';

/// Canonical bottom navigation paths shared across [ErpBottomNavBar] and [AppRoutes].
abstract final class ErpNavPaths {
  static const String beranda = '/beranda';
  static const String profile = '/profile';
  static const String posCheckout = '/cashier/pos';
  static const String receiptHistory = '/cashier/history';
  static const String stockOpname = '/scm/stock-opname';
  static const String procurement = '/scm/procurement';
  static const String deliveryDispatch = '/scm/delivery-dispatch';
  static const String expenseForm = '/finance/expense-form';
  static const String financeProcurement = '/finance/procurement';
  static const String pnlReport = '/finance/pnl-report';
  static const String payroll = '/finance/payroll';
  static const String ownerDashboard = '/owner/dashboard';
  static const String ownerProcurement = '/owner/procurement';
  static const String userManagement = '/owner/users';
  static const String supplierManagement = '/owner/suppliers';
  static const String customerManagement = '/owner/customers';

  /// Navigates safely when [GoRouter] is present; no-op in isolated widget test harnesses.
  static void go(BuildContext context, String path) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(path);
    }
  }
}

class _RoleNavItem {
  const _RoleNavItem({
    required this.label,
    required this.tooltip,
    required this.inactiveIcon,
    required this.activeIcon,
    required this.path,
  });

  final String label;
  final String tooltip;
  final IconData inactiveIcon;
  final IconData activeIcon;
  final String path;
}

/// Executive white bottom navigation bar (`height: 70`) with 4 role-specific
/// items (outline gray icon when inactive, solid `#5B5CE6` icon + label when active)
/// and 1 circular `#5B5CE6` (`+`) center primary action button.
class ErpBottomNavBar extends StatelessWidget {
  const ErpBottomNavBar({
    required this.currentPath,
    super.key,
    this.activeTabOverride,
    this.onTabOverrideSelected,
    this.onCenterActionOverride,
  });

  final String currentPath;
  final int? activeTabOverride;
  final ValueChanged<int>? onTabOverrideSelected;
  final VoidCallback? onCenterActionOverride;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController?>();
    final role = auth?.currentRole;
    if (role == null) {
      return const SizedBox.shrink();
    }

    final palette = AppColors.of(context);
    final items = _itemsForRole(role);
    final activeIndex = activeTabOverride ?? _resolveActiveIndex(role, items);
    final centerTooltip = _centerTooltipForRole(role);

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.border, width: 1)),
        boxShadow: palette.hasSoftShadow
            ? const [
                BoxShadow(
                  color: Color(0x0A141933),
                  blurRadius: 16,
                  offset: Offset(0, -4),
                ),
              ]
            : const [],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 70,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Expanded(
                  child: _BottomNavTile(
                    item: items[0],
                    selected: activeIndex == 0,
                    onTap: () => _handleItemTap(context, role, 0, items[0]),
                  ),
                ),
                Expanded(
                  child: _BottomNavTile(
                    item: items[1],
                    selected: activeIndex == 1,
                    onTap: () => _handleItemTap(context, role, 1, items[1]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Semantics(
                    button: true,
                    label: centerTooltip,
                    child: Tooltip(
                      message: centerTooltip,
                      child: Material(
                        color: palette.primary,
                        shape: const CircleBorder(),
                        elevation: palette.hasSoftShadow ? 3 : 0,
                        shadowColor: palette.primary.withValues(alpha: 0.35),
                        child: InkWell(
                          key: const ValueKey('erp_bottom_center_action'),
                          customBorder: const CircleBorder(),
                          onTap: () => _handleCenterTap(context, role),
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: Icon(
                              Icons.add_rounded,
                              size: 26,
                              color: palette.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: _BottomNavTile(
                    item: items[2],
                    selected: activeIndex == 2,
                    onTap: () => _handleItemTap(context, role, 2, items[2]),
                  ),
                ),
                Expanded(
                  child: _BottomNavTile(
                    item: items[3],
                    selected: activeIndex == 3,
                    onTap: () => _handleItemTap(context, role, 3, items[3]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<_RoleNavItem> _itemsForRole(UserRole role) {
    return switch (role) {
      UserRole.kasir => const [
        _RoleNavItem(
          label: 'Katalog',
          tooltip: 'Katalog POS',
          inactiveIcon: Icons.grid_view_outlined,
          activeIcon: Icons.grid_view_rounded,
          path: ErpNavPaths.posCheckout,
        ),
        _RoleNavItem(
          label: 'Checkout',
          tooltip: 'Checkout Keranjang',
          inactiveIcon: Icons.shopping_bag_outlined,
          activeIcon: Icons.shopping_bag_rounded,
          path: '${ErpNavPaths.posCheckout}?tab=checkout',
        ),
        _RoleNavItem(
          label: 'Riwayat',
          tooltip: 'Riwayat Transaksi',
          inactiveIcon: Icons.receipt_long_outlined,
          activeIcon: Icons.receipt_long_rounded,
          path: ErpNavPaths.receiptHistory,
        ),
        _RoleNavItem(
          label: 'Profil',
          tooltip: 'Profil & Akun',
          inactiveIcon: Icons.person_outline_rounded,
          activeIcon: Icons.person_rounded,
          path: ErpNavPaths.profile,
        ),
      ],
      UserRole.staffGudang => const [
        _RoleNavItem(
          label: 'Beranda',
          tooltip: 'Beranda Gudang',
          inactiveIcon: Icons.space_dashboard_outlined,
          activeIcon: Icons.space_dashboard_rounded,
          path: ErpNavPaths.beranda,
        ),
        _RoleNavItem(
          label: 'Stok',
          tooltip: 'Stok & Opname',
          inactiveIcon: Icons.inventory_2_outlined,
          activeIcon: Icons.inventory_2_rounded,
          path: ErpNavPaths.stockOpname,
        ),
        _RoleNavItem(
          label: 'PO',
          tooltip: 'Pengadaan (PO)',
          inactiveIcon: Icons.shopping_cart_outlined,
          activeIcon: Icons.shopping_cart_rounded,
          path: ErpNavPaths.procurement,
        ),
        _RoleNavItem(
          label: 'Kirim',
          tooltip: 'Pengiriman & POD',
          inactiveIcon: Icons.local_shipping_outlined,
          activeIcon: Icons.local_shipping_rounded,
          path: ErpNavPaths.deliveryDispatch,
        ),
      ],
      UserRole.finance => const [
        _RoleNavItem(
          label: 'Beranda',
          tooltip: 'Beranda Finance',
          inactiveIcon: Icons.space_dashboard_outlined,
          activeIcon: Icons.space_dashboard_rounded,
          path: ErpNavPaths.beranda,
        ),
        _RoleNavItem(
          label: 'POD',
          tooltip: 'Verifikasi POD',
          inactiveIcon: Icons.verified_outlined,
          activeIcon: Icons.verified_rounded,
          path: ErpNavPaths.deliveryDispatch,
        ),
        _RoleNavItem(
          label: 'P&L',
          tooltip: 'Keuangan & P&L',
          inactiveIcon: Icons.insert_chart_outlined_rounded,
          activeIcon: Icons.insert_chart_rounded,
          path: ErpNavPaths.pnlReport,
        ),
        _RoleNavItem(
          label: 'Payroll',
          tooltip: 'Payroll Karyawan',
          inactiveIcon: Icons.payments_outlined,
          activeIcon: Icons.payments_rounded,
          path: ErpNavPaths.payroll,
        ),
      ],
      UserRole.owner => const [
        _RoleNavItem(
          label: 'Dashboard',
          tooltip: 'Dashboard Owner',
          inactiveIcon: Icons.analytics_outlined,
          activeIcon: Icons.analytics_rounded,
          path: ErpNavPaths.ownerDashboard,
        ),
        _RoleNavItem(
          label: 'Approval',
          tooltip: 'Approval PO & Opname',
          inactiveIcon: Icons.fact_check_outlined,
          activeIcon: Icons.fact_check_rounded,
          path: ErpNavPaths.ownerProcurement,
        ),
        _RoleNavItem(
          label: 'Laporan',
          tooltip: 'Laporan Keuangan',
          inactiveIcon: Icons.insert_chart_outlined_rounded,
          activeIcon: Icons.insert_chart_rounded,
          path: ErpNavPaths.pnlReport,
        ),
        _RoleNavItem(
          label: 'Manajemen',
          tooltip: 'Manajemen User & Master',
          inactiveIcon: Icons.manage_accounts_outlined,
          activeIcon: Icons.manage_accounts_rounded,
          path: ErpNavPaths.userManagement,
        ),
      ],
    };
  }

  int _resolveActiveIndex(UserRole role, List<_RoleNavItem> items) {
    if (role == UserRole.owner &&
        (currentPath == ErpNavPaths.supplierManagement ||
            currentPath == ErpNavPaths.customerManagement)) {
      return 3;
    }
    if (role == UserRole.finance &&
        currentPath == ErpNavPaths.financeProcurement) {
      return 1;
    }
    for (var i = 0; i < items.length; i++) {
      final base = Uri.parse(items[i].path).path;
      if (base == currentPath) return i;
    }
    return -1;
  }

  String _centerTooltipForRole(UserRole role) => switch (role) {
    UserRole.kasir => 'Transaksi POS Baru',
    UserRole.staffGudang => 'Input Opname / PO Baru',
    UserRole.finance => 'Catat Pengeluaran Operasional',
    UserRole.owner => 'Tambah User / Akses Cepat',
  };

  void _handleItemTap(
    BuildContext context,
    UserRole role,
    int index,
    _RoleNavItem item,
  ) {
    if (role == UserRole.kasir &&
        currentPath == ErpNavPaths.posCheckout &&
        (index == 0 || index == 1) &&
        onTabOverrideSelected != null) {
      onTabOverrideSelected!(index);
      return;
    }
    ErpNavPaths.go(context, item.path);
  }

  void _handleCenterTap(BuildContext context, UserRole role) {
    if (onCenterActionOverride != null) {
      onCenterActionOverride!();
      return;
    }
    switch (role) {
      case UserRole.kasir:
        ErpNavPaths.go(context, ErpNavPaths.posCheckout);
      case UserRole.finance:
        ErpNavPaths.go(context, ErpNavPaths.expenseForm);
      case UserRole.staffGudang:
        _showQuickActionSheet(
          context,
          title: 'Aksi Cepat Gudang',
          actions: [
            _QuickSheetAction(
              icon: Icons.inventory_2_rounded,
              title: 'Input Stock Opname',
              subtitle: 'Hitung fisik stok material gudang',
              onTap: () => ErpNavPaths.go(context, ErpNavPaths.stockOpname),
            ),
            _QuickSheetAction(
              icon: Icons.add_shopping_cart_rounded,
              title: 'Ajukan Purchase Order (PO)',
              subtitle: 'Buat pengajuan pengadaan baru ke supplier',
              onTap: () => ErpNavPaths.go(context, ErpNavPaths.procurement),
            ),
          ],
        );
      case UserRole.owner:
        _showQuickActionSheet(
          context,
          title: 'Akses Cepat Eksekutif',
          actions: [
            _QuickSheetAction(
              icon: Icons.person_add_alt_1_rounded,
              title: 'Manajemen & Tambah User',
              subtitle: 'Kelola akun staf dan izin RBAC',
              onTap: () => ErpNavPaths.go(context, ErpNavPaths.userManagement),
            ),
            _QuickSheetAction(
              icon: Icons.fact_check_rounded,
              title: 'Approval PO & Stock Opname',
              subtitle: 'Tinjau antrean persetujuan pengadaan & audit stok',
              onTap: () =>
                  ErpNavPaths.go(context, ErpNavPaths.ownerProcurement),
            ),
            _QuickSheetAction(
              icon: Icons.factory_rounded,
              title: 'Master Data Supplier',
              subtitle: 'Kelola direktori pemasok material',
              onTap: () =>
                  ErpNavPaths.go(context, ErpNavPaths.supplierManagement),
            ),
            _QuickSheetAction(
              icon: Icons.groups_rounded,
              title: 'Master Data Pelanggan',
              subtitle: 'Kelola direktori pelanggan & kontraktor',
              onTap: () =>
                  ErpNavPaths.go(context, ErpNavPaths.customerManagement),
            ),
          ],
        );
    }
  }

  void _showQuickActionSheet(
    BuildContext context, {
    required String title,
    required List<_QuickSheetAction> actions,
  }) {
    final palette = AppColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: palette.surface,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(height: 16),
              Text(
                title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              for (final action in actions) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppSurfaceCard(
                    padding: const EdgeInsets.all(14),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      action.onTap();
                    },
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: palette.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            action.icon,
                            color: palette.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                action.title,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                action.subtitle,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: palette.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickSheetAction {
  const _QuickSheetAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

class _BottomNavTile extends StatelessWidget {
  const _BottomNavTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _RoleNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);

    return Tooltip(
      message: item.tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: selected ? 10 : 6,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? palette.primarySoft
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Icon(
                      selected ? item.activeIcon : item.inactiveIcon,
                      size: 21,
                      color: selected ? palette.primary : palette.textSecondary,
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(height: 2),
                    Flexible(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: palette.primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
