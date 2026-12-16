import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/theme_controller.dart';
import 'package:stelliform_mobile/core/widgets/app_footer.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/role_dashboard_widgets.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:stelliform_mobile/features/auth/presentation/screens/profile_screen.dart';
import 'package:stelliform_mobile/features/auth/presentation/screens/role_beranda_screen.dart';
import 'package:stelliform_mobile/features/auth/presentation/screens/splash_screen.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_models.dart';
import 'package:stelliform_mobile/features/cashier/presentation/screens/pos_checkout_screen.dart';
import 'package:stelliform_mobile/features/cashier/presentation/screens/receipt_list_screen.dart';
import 'package:stelliform_mobile/features/cashier/presentation/screens/receipt_screen.dart';
import 'package:stelliform_mobile/features/driver/presentation/screens/driver_payroll_history_screen.dart';
import 'package:stelliform_mobile/features/finance/presentation/screens/expense_form_screen.dart';
import 'package:stelliform_mobile/features/finance/presentation/screens/finance_procurement_screen.dart';
import 'package:stelliform_mobile/features/finance/presentation/screens/payroll_screen.dart';
import 'package:stelliform_mobile/features/finance/presentation/screens/pnl_report_screen.dart';
import 'package:stelliform_mobile/features/master/presentation/screens/product_master_screen.dart';
import 'package:stelliform_mobile/features/owner/presentation/screens/customer_management_screen.dart';
import 'package:stelliform_mobile/features/owner/presentation/screens/owner_dashboard_screen.dart';
import 'package:stelliform_mobile/features/owner/presentation/screens/owner_procurement_screen.dart';
import 'package:stelliform_mobile/features/owner/presentation/screens/store_settings_screen.dart';
import 'package:stelliform_mobile/features/owner/presentation/screens/supplier_management_screen.dart';
import 'package:stelliform_mobile/features/owner/presentation/screens/user_management_screen.dart';
import 'package:stelliform_mobile/features/scm/presentation/screens/delivery_dispatch_screen.dart';
import 'package:stelliform_mobile/features/scm/presentation/screens/procurement_screen.dart';
import 'package:stelliform_mobile/features/scm/presentation/screens/stock_opname_screen.dart';

/// Canonical route paths across Dobrak Mandiri / Stelliform ERP.
abstract final class AppRoutes {
  static const String root = '/';
  static const String splash = '/splash';
  static const String login = '/login';
  static const String unauthorized = '/unauthorized';
  static const String beranda = '/beranda';
  static const String profile = '/profile';

  // Cashier module
  static const String posCheckout = '/cashier/pos';
  static const String receipt = '/cashier/receipt';
  static const String receiptHistory = '/cashier/history';

  // SCM & Logistics module
  static const String stockOpname = '/scm/stock-opname';
  static const String deliveryDispatch = '/scm/delivery-dispatch';
  static const String procurement = '/scm/procurement';

  // Finance module
  static const String expenseForm = '/finance/expense-form';
  static const String payroll = '/finance/payroll';
  static const String pnlReport = '/finance/pnl-report';
  static const String financeProcurement = '/finance/procurement';
  static const String productMaster = '/master/products';
  static const String myPayrollHistory = '/user/payroll-history';

  // Owner executive module
  static const String ownerDashboard = '/owner/dashboard';
  static const String userManagement = '/owner/users';
  static const String supplierManagement = '/owner/suppliers';
  static const String customerManagement = '/owner/customers';
  static const String ownerProcurement = '/owner/procurement';
  static const String storeSettings = '/owner/store-settings';
}

/// Metadata entry describing an authorized navigation destination for drawer menus.
class ErpRouteDestination {
  const ErpRouteDestination({
    required this.path,
    required this.title,
    required this.groupLabel,
    required this.icon,
  });

  final String path;
  final String title;
  final String groupLabel;
  final IconData icon;
}

/// Role-Based Access Control (RBAC) route middleware and permission policy table.
abstract final class RbacGuard {
  static const List<ErpRouteDestination> _allDestinations = [
    ErpRouteDestination(
      path: AppRoutes.ownerDashboard,
      title: 'Dashboard Eksekutif',
      groupLabel: 'Owner',
      icon: Icons.analytics_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.userManagement,
      title: 'Manajemen User & RBAC',
      groupLabel: 'Owner',
      icon: Icons.manage_accounts_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.ownerProcurement,
      title: 'Approval Pengadaan (PO)',
      groupLabel: 'Owner',
      icon: Icons.fact_check_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.supplierManagement,
      title: 'Master Data Supplier',
      groupLabel: 'Owner',
      icon: Icons.factory_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.customerManagement,
      title: 'Master Data Pelanggan',
      groupLabel: 'Owner',
      icon: Icons.groups_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.posCheckout,
      title: 'Kasir POS Checkout',
      groupLabel: 'Kasir',
      icon: Icons.point_of_sale_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.receiptHistory,
      title: 'Riwayat Transaksi',
      groupLabel: 'Kasir',
      icon: Icons.history_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.stockOpname,
      title: 'Stock Opname Gudang',
      groupLabel: 'SCM & Logistik',
      icon: Icons.inventory_2_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.deliveryDispatch,
      title: 'Pengantaran & POD Gudang',
      groupLabel: 'SCM & Logistik',
      icon: Icons.departure_board_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.procurement,
      title: 'Pengadaan Barang (PO)',
      groupLabel: 'SCM & Logistik',
      icon: Icons.add_shopping_cart_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.pnlReport,
      title: 'Laporan Laba Rugi',
      groupLabel: 'Finance',
      icon: Icons.assessment_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.financeProcurement,
      title: 'Verifikasi Pengadaan',
      groupLabel: 'Finance',
      icon: Icons.rule_folder_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.expenseForm,
      title: 'Pengeluaran Operasional',
      groupLabel: 'Finance',
      icon: Icons.add_card_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.payroll,
      title: 'Penggajian Karyawan',
      groupLabel: 'Finance',
      icon: Icons.payments_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.productMaster,
      title: 'Master Data Produk',
      groupLabel: 'Master Data',
      icon: Icons.inventory_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.storeSettings,
      title: 'Pengaturan Toko',
      groupLabel: 'Owner',
      icon: Icons.storefront_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.beranda,
      title: 'Beranda Operasional',
      groupLabel: 'Karyawan',
      icon: Icons.space_dashboard_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.myPayrollHistory,
      title: 'Slip Gaji Saya',
      groupLabel: 'Karyawan',
      icon: Icons.receipt_rounded,
    ),
    ErpRouteDestination(
      path: AppRoutes.profile,
      title: 'Profil & Akun',
      groupLabel: 'Karyawan',
      icon: Icons.person_rounded,
    ),
  ];

  /// Explicit route permissions enforced dynamically per [UserRole].
  static const Map<UserRole, Set<String>> rolePermissions = {
    UserRole.kasir: {
      AppRoutes.beranda,
      AppRoutes.profile,
      AppRoutes.posCheckout,
      AppRoutes.receipt,
      AppRoutes.receiptHistory,
      AppRoutes.myPayrollHistory,
    },
    UserRole.staffGudang: {
      AppRoutes.beranda,
      AppRoutes.profile,
      AppRoutes.stockOpname,
      AppRoutes.deliveryDispatch,
      AppRoutes.procurement,
      AppRoutes.myPayrollHistory,
    },
    UserRole.finance: {
      AppRoutes.beranda,
      AppRoutes.profile,
      AppRoutes.deliveryDispatch,
      AppRoutes.expenseForm,
      AppRoutes.payroll,
      AppRoutes.pnlReport,
      AppRoutes.financeProcurement,
      AppRoutes.productMaster,
      AppRoutes.myPayrollHistory,
    },
    UserRole.owner: {
      AppRoutes.beranda,
      AppRoutes.profile,
      AppRoutes.ownerDashboard,
      AppRoutes.userManagement,
      AppRoutes.supplierManagement,
      AppRoutes.customerManagement,
      AppRoutes.ownerProcurement,
      AppRoutes.storeSettings,
      AppRoutes.posCheckout,
      AppRoutes.receipt,
      AppRoutes.receiptHistory,
      AppRoutes.stockOpname,
      AppRoutes.deliveryDispatch,
      AppRoutes.procurement,
      AppRoutes.expenseForm,
      AppRoutes.payroll,
      AppRoutes.pnlReport,
      AppRoutes.financeProcurement,
      AppRoutes.productMaster,
      AppRoutes.myPayrollHistory,
    },
  };

  static bool canAccess(UserRole role, String path) {
    final allowed = rolePermissions[role];
    if (allowed == null) return false;
    return allowed.contains(path);
  }

  static List<ErpRouteDestination> accessibleDestinationsFor(UserRole role) {
    return _allDestinations
        .where((dest) => canAccess(role, dest.path))
        .toList(growable: false);
  }

  static String? evaluateRedirect({
    required AuthController authController,
    required GoRouterState state,
  }) {
    final location = state.uri.path;
    if (location == AppRoutes.splash) {
      return null;
    }

    final isAuthenticated = authController.isAuthenticated;

    if (!isAuthenticated) {
      if (location == AppRoutes.login) return null;
      return AppRoutes.login;
    }

    final currentUser = authController.currentUser!;
    if (!currentUser.isActive) {
      return AppRoutes.login;
    }

    if (location == AppRoutes.login || location == AppRoutes.root) {
      final requestedFrom = state.uri.queryParameters['from'];
      if (requestedFrom != null && requestedFrom.isNotEmpty) {
        final parsed = Uri.tryParse(requestedFrom);
        if (parsed != null && canAccess(currentUser.role, parsed.path)) {
          return requestedFrom;
        }
      }
      return currentUser.role.homeRoute;
    }

    if (location == AppRoutes.unauthorized) {
      return null;
    }

    if (!canAccess(currentUser.role, location)) {
      return '${AppRoutes.unauthorized}?attempted=${Uri.encodeComponent(location)}';
    }

    return null;
  }
}

/// Central [GoRouter] factory wired to [AuthController] RBAC middleware.
abstract final class AppRouter {
  static GoRouter createRouter(
    AuthController authController, {
    GlobalKey<NavigatorState>? navigatorKey,
  }) {
    return GoRouter(
      navigatorKey: navigatorKey,
      initialLocation: AppRoutes.splash,
      refreshListenable: authController,
      debugLogDiagnostics: false,
      redirect: (context, state) => RbacGuard.evaluateRedirect(
        authController: authController,
        state: state,
      ),
      routes: [
        GoRoute(
          path: AppRoutes.splash,
          name: 'splash',
          builder: (context, state) => const SplashScreen(),
        ),
        GoRoute(
          path: AppRoutes.login,
          name: 'login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: AppRoutes.beranda,
          name: 'beranda',
          builder: (context, state) => const RoleBerandaScreen(),
        ),
        GoRoute(
          path: AppRoutes.profile,
          name: 'profile',
          builder: (context, state) => const ProfileScreen(),
        ),
        GoRoute(
          path: AppRoutes.unauthorized,
          name: 'unauthorized',
          builder: (context, state) => UnauthorizedScreen(
            attemptedPath: state.uri.queryParameters['attempted'],
          ),
        ),
        GoRoute(
          path: AppRoutes.posCheckout,
          name: 'pos_checkout',
          builder: (context, state) => PosCheckoutScreen(
            initialTabIndex: state.uri.queryParameters['tab'] == 'checkout'
                ? 1
                : 0,
          ),
        ),
        GoRoute(
          path: AppRoutes.receipt,
          name: 'receipt',
          builder: (context, state) {
            final extraReceipt = state.extra is TransactionReceipt
                ? state.extra as TransactionReceipt
                : null;
            return ReceiptScreen(
              receipt: extraReceipt,
              invoiceNumber: state.uri.queryParameters['invoice'],
            );
          },
        ),
        GoRoute(
          path: AppRoutes.receiptHistory,
          name: 'receipt_history',
          builder: (context, state) => const ReceiptListScreen(),
        ),
        GoRoute(
          path: AppRoutes.stockOpname,
          name: 'stock_opname',
          builder: (context, state) => const StockOpnameScreen(),
        ),
        GoRoute(
          path: AppRoutes.deliveryDispatch,
          name: 'delivery_dispatch',
          builder: (context, state) => const DeliveryDispatchScreen(),
        ),
        GoRoute(
          path: AppRoutes.procurement,
          name: 'procurement',
          builder: (context, state) => const ProcurementScreen(),
        ),
        GoRoute(
          path: AppRoutes.expenseForm,
          name: 'expense_form',
          builder: (context, state) => const ExpenseFormScreen(),
        ),
        GoRoute(
          path: AppRoutes.payroll,
          name: 'payroll',
          builder: (context, state) => const PayrollScreen(),
        ),
        GoRoute(
          path: AppRoutes.myPayrollHistory,
          name: 'my_payroll_history',
          builder: (context, state) => const DriverPayrollHistoryScreen(),
        ),
        GoRoute(
          path: AppRoutes.pnlReport,
          name: 'pnl_report',
          builder: (context, state) => const PnlReportScreen(),
        ),
        GoRoute(
          path: AppRoutes.financeProcurement,
          name: 'finance_procurement',
          builder: (context, state) => const FinanceProcurementScreen(),
        ),
        GoRoute(
          path: AppRoutes.productMaster,
          name: 'product_master',
          builder: (context, state) => const ProductMasterScreen(),
        ),
        GoRoute(
          path: AppRoutes.storeSettings,
          name: 'store_settings',
          builder: (context, state) => const StoreSettingsScreen(),
        ),
        GoRoute(
          path: AppRoutes.ownerDashboard,
          name: 'owner_dashboard',
          builder: (context, state) => const OwnerDashboardScreen(),
        ),
        GoRoute(
          path: AppRoutes.userManagement,
          name: 'user_management',
          builder: (context, state) => const UserManagementScreen(),
        ),
        GoRoute(
          path: AppRoutes.supplierManagement,
          name: 'supplier_management',
          builder: (context, state) => const SupplierManagementScreen(),
        ),
        GoRoute(
          path: AppRoutes.customerManagement,
          name: 'customer_management',
          builder: (context, state) => const CustomerManagementScreen(),
        ),
        GoRoute(
          path: AppRoutes.ownerProcurement,
          name: 'owner_procurement',
          builder: (context, state) => const OwnerProcurementScreen(),
        ),
      ],
      errorBuilder: (context, state) =>
          _RouterNotFoundScreen(location: state.uri.toString()),
    );
  }
}

/// Role-filtered navigation drawer with Deep Midnight Navy header.
class ErpNavigationDrawer extends StatelessWidget {
  const ErpNavigationDrawer({required this.currentPath, super.key});

  final String currentPath;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final themeController = context.watch<ThemeController?>();
    final palette = AppColors.of(context);
    final user = auth.currentUser;
    if (user == null) {
      return const Drawer(child: SizedBox.shrink());
    }

    final destinations = RbacGuard.accessibleDestinationsFor(user.role);
    final grouped = <String, List<ErpRouteDestination>>{};
    for (final dest in destinations) {
      grouped.putIfAbsent(dest.groupLabel, () => []).add(dest);
    }

    return Drawer(
      child: Column(
        children: [
          InkWell(
            onTap: () {
              Navigator.of(context).pop();
              if (currentPath != AppRoutes.profile) {
                context.go(AppRoutes.profile);
              }
            },
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                18,
                MediaQuery.paddingOf(context).top + 20,
                18,
                18,
              ),
              decoration: const BoxDecoration(color: AppColors.executiveNavy),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.executiveSlate,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.lightPrimary),
                        ),
                        child: Center(
                          child: Text(
                            buildAvatarInitials(user.name),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user.email,
                              style: const TextStyle(
                                color: Color(0xFFCBD5E1),
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.executiveSlate,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${user.role.label} • ${user.branchName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                for (final entry in grouped.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                    child: Text(
                      entry.key,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textMuted,
                      ),
                    ),
                  ),
                  for (final item in entry.value)
                    _DrawerDestinationTile(
                      item: item,
                      isSelected: item.path == currentPath,
                    ),
                ],
              ],
            ),
          ),
          const Divider(),
          if (themeController != null)
            SwitchListTile(
              secondary: Icon(
                themeController.isDarkMode
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                color: palette.primary,
                size: 20,
              ),
              title: Text(
                themeController.isDarkMode ? 'Mode Terang' : 'Mode Gelap',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              value: themeController.isDarkMode,
              onChanged: (_) => themeController.toggleTheme(),
            ),
          SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: Icon(
                    Icons.logout_rounded,
                    color: palette.danger,
                    size: 20,
                  ),
                  title: Text(
                    'Keluar dari ERP',
                    style: TextStyle(
                      color: palette.danger,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () async {
                    Navigator.of(context).pop();
                    await context.read<AuthController>().logout();
                  },
                ),
                const AppFooter(padding: EdgeInsets.fromLTRB(16, 2, 16, 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerDestinationTile extends StatelessWidget {
  const _DrawerDestinationTile({required this.item, required this.isSelected});

  final ErpRouteDestination item;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: isSelected ? palette.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Navigator.of(context).pop();
            if (!isSelected) {
              context.go(item.path);
            }
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    item.icon,
                    size: 19,
                    color: isSelected ? palette.primary : palette.textSecondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? palette.primary
                            : palette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Screen displayed when an authenticated employee lacks RBAC permission for a route.
class UnauthorizedScreen extends StatelessWidget {
  const UnauthorizedScreen({super.key, this.attemptedPath});

  final String? attemptedPath;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().currentUser;
    final palette = AppColors.of(context);
    final homeRoute = user?.role.homeRoute ?? AppRoutes.login;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Akses Ditolak (RBAC)'),
        actions: const [ThemeToggleButton()],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: AppSurfaceCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.dangerSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.gpp_bad_rounded,
                      size: 36,
                      color: palette.danger,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Izin Akses Tidak Mencukupi',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Role Anda (${user?.role.label ?? 'Tamu'}) tidak memiliki hak akses ke halaman ${attemptedPath ?? 'yang diminta'}.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  CustomButton(
                    label: 'Kembali ke Halaman Utama',
                    icon: Icons.home_rounded,
                    onPressed: () => context.go(homeRoute),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RouterNotFoundScreen extends StatelessWidget {
  const _RouterNotFoundScreen({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final role = context.read<AuthController>().currentRole;
    final palette = AppColors.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Halaman Tidak Ditemukan'),
        actions: const [ThemeToggleButton()],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.explore_off_rounded,
                size: 48,
                color: palette.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                'Rute "$location" tidak terdaftar di sistem.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              CustomButton(
                isFullWidth: false,
                label: 'Kembali',
                onPressed: () => context.go(role?.homeRoute ?? AppRoutes.login),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
