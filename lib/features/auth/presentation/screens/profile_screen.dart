import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/config/theme_controller.dart';
import 'package:stelliform_mobile/core/widgets/app_footer.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/role_dashboard_widgets.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/cashier/controllers/cashier_controller.dart';
import 'package:stelliform_mobile/features/finance/controllers/finance_controller.dart';
import 'package:stelliform_mobile/features/finance/controllers/payroll_controller.dart';
import 'package:stelliform_mobile/features/owner/controllers/owner_controller.dart';
import 'package:stelliform_mobile/features/scm/controllers/procurement_controller.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';

/// Executive Employee Profile & Account screen featuring Deep Midnight Navy
/// curved header (`#131A2E`), Slate Navy 3-column mini-stat strip (`#1E2942`),
/// settings card, and Log Out action.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final themeController = context.watch<ThemeController?>();
    final palette = AppColors.of(context);
    final user = auth.currentUser;

    if (user == null) {
      return const Scaffold(body: SizedBox.shrink());
    }

    final (String statLabel, String statValue) = switch (user.role) {
      UserRole.kasir => (
        'Transaksi',
        '${context.watch<CashierController>().transactionHistory.length}',
      ),
      UserRole.staffGudang => (
        'Pengiriman',
        '${context.watch<ScmController>().deliveries.length}',
      ),
      UserRole.finance => (
        'Biaya Kas',
        '${context.watch<FinanceController>().expenses.length}',
      ),
      UserRole.owner => (
        'Akun Staf',
        '${context.watch<OwnerController>().staffUsers.length}',
      ),
    };

    return Scaffold(
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.profile),
      bottomNavigationBar: const ErpBottomNavBar(
        currentPath: AppRoutes.profile,
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.paddingOf(context).top + 12,
              20,
              24,
            ),
            decoration: const BoxDecoration(
              color: AppColors.executiveNavy,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Builder(
                      builder: (ctx) => IconButton(
                        tooltip: 'Menu Navigasi',
                        onPressed: () => Scaffold.of(ctx).openDrawer(),
                        icon: const Icon(
                          Icons.menu_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const Text(
                      'Profil & Akun',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const ThemeToggleButton(color: Colors.white),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: AppColors.executiveSlate,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.lightPrimary,
                      width: 2.2,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      buildAvatarInitials(user.name),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  user.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                StatusPillBadge(
                  label: user.roleLabel ?? user.role.label,
                  color: Colors.white,
                  backgroundColor: AppColors.lightPrimary,
                  icon: user.role.icon,
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.executiveSlate,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ProfileMiniStat(
                          label: 'Role Kode',
                          value: user.role.backendCode,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 30,
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                      Expanded(
                        child: _ProfileMiniStat(
                          label: 'Status Akun',
                          value: user.isActive ? 'Aktif' : 'Nonaktif',
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 30,
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                      Expanded(
                        child: _ProfileMiniStat(
                          label: statLabel,
                          value: statValue,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Informasi Akun',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                AppSurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _ProfileInfoRow(
                        icon: Icons.email_outlined,
                        label: 'Email Korporat',
                        value: user.email,
                      ),
                      const Divider(height: 22),
                      _ProfileInfoRow(
                        icon: Icons.phone_outlined,
                        label: 'No. Telepon / WA',
                        value: user.phone,
                      ),
                      const Divider(height: 22),
                      _ProfileInfoRow(
                        icon: Icons.storefront_outlined,
                        label: 'Cabang Operasional',
                        value: user.branchName,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Pengaturan & Pintasan',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                AppSurfaceCard(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      _SettingsNavTile(
                        icon: Icons.receipt_long_outlined,
                        title: 'Slip Gaji Saya',
                        subtitle: 'Lihat riwayat penggajian & insentif bulanan',
                        onTap: () => context.go(AppRoutes.myPayrollHistory),
                      ),
                      const Divider(indent: 56),
                      _SettingsNavTile(
                        icon: Icons.space_dashboard_outlined,
                        title: 'Beranda Operasional',
                        subtitle: 'Kembali ke ringkasan aktivitas hari ini',
                        onTap: () => context.go(
                          user.role == UserRole.owner
                              ? AppRoutes.ownerDashboard
                              : AppRoutes.beranda,
                        ),
                      ),
                      if (themeController != null) ...[
                        const Divider(indent: 56),
                        SwitchListTile(
                          secondary: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: palette.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              themeController.isDarkMode
                                  ? Icons.dark_mode_rounded
                                  : Icons.light_mode_rounded,
                              size: 19,
                              color: palette.primary,
                            ),
                          ),
                          title: Text(
                            'Mode Tampilan Gelap',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            themeController.isDarkMode ? 'Aktif' : 'Nonaktif',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.textSecondary,
                            ),
                          ),
                          value: themeController.isDarkMode,
                          onChanged: (_) => themeController.toggleTheme(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                CustomButton(
                  key: const ValueKey('profile_logout_button'),
                  label: 'Log Out',
                  icon: Icons.logout_rounded,
                  variant: CustomButtonVariant.danger,
                  onPressed: () async {
                    context.read<CashierController?>()?.resetState();
                    context.read<ScmController?>()?.resetState();
                    context.read<ProcurementController?>()?.resetState();
                    context.read<FinanceController?>()?.resetState();
                    context.read<PayrollController?>()?.resetState();
                    context.read<OwnerController?>()?.resetState();
                    await context.read<AuthController>().logout();
                  },
                ),
                const SizedBox(height: 12),
                const AppFooter(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileMiniStat extends StatelessWidget {
  const _ProfileMiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFFCBD5E1),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: palette.primarySoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: palette.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 12, color: palette.textSecondary),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsNavTile extends StatelessWidget {
  const _SettingsNavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: palette.primarySoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 19, color: palette.primary),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: palette.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: palette.textSecondary),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: palette.textMuted),
    );
  }
}
