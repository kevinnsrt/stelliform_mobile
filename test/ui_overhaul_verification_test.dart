import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stelliform_mobile/core/theme/app_colors.dart';
import 'package:stelliform_mobile/main.dart';

Future<void> _loginAs(WidgetTester tester, String email) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), email);
  await tester.enterText(fields.at(1), 'password123');
  final btn = find.text('Masuk ke ERP');
  await tester.ensureVisible(btn);
  await tester.tap(btn);
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Design system exposes exact executive palette tokens', () {
    expect(AppColors.lightBackground, const Color(0xFFF7F8FC));
    expect(AppColors.lightSurface, const Color(0xFFFFFFFF));
    expect(AppColors.lightBorder, const Color(0xFFEAEEF6));
    expect(AppColors.lightPrimary, const Color(0xFF5B5CE6));
    expect(AppColors.indigoSoft, const Color(0xFFEDEEFC));
    expect(AppColors.executiveNavy, const Color(0xFF131A2E));
    expect(AppColors.executiveSlate, const Color(0xFF1E2942));
  });

  testWidgets(
    'Bottom nav + center (+) action, Beranda, Profile logout, and P&L segmented tabs work on 360x800 phone',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const DobrakMandiriApp(enableRemoteSync: false));
      await tester.pumpAndSettle();

      // 1. Login as Finance -> P&L Report
      await _loginAs(tester, 'finance@dobrakmandiri.id');
      expect(find.text('Laporan Laba Rugi (P&L)'), findsOneWidget);

      // Click through P&L segmented pill tabs: Overview -> Pendapatan -> Pengeluaran
      await tester.tap(find.text('Pendapatan'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pendapatan Kotor'), findsWidgets);

      await tester.tap(find.text('Pengeluaran'));
      await tester.pumpAndSettle();
      expect(find.text('Komposisi Struktur Biaya'), findsOneWidget);

      // Tap center (+) primary action on Finance bottom nav -> Catat Pengeluaran Operasional
      await tester.tap(find.byKey(const ValueKey('erp_bottom_center_action')));
      await tester.pumpAndSettle();
      expect(find.text('Catat Pengeluaran Operasional'), findsOneWidget);

      // Tap Beranda Finance tab on bottom nav
      await tester.tap(find.byTooltip('Beranda Finance'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Halo,'), findsOneWidget);

      // Tap Avatar -> ProfileScreen -> Log Out
      await tester.tap(find.byTooltip('Profil & Akun'));
      await tester.pumpAndSettle();
      expect(find.text('Profil & Akun'), findsOneWidget);

      final logoutBtn = find.byKey(const ValueKey('profile_logout_button'));
      await tester.scrollUntilVisible(
        logoutBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(logoutBtn);
      await tester.pumpAndSettle();
      expect(find.text('Dobrak Mandiri ERP'), findsOneWidget);

      // 2. Login as Gudang -> test Beranda & center (+) quick sheet
      await _loginAs(tester, 'gudang@dobrakmandiri.id');
      await tester.tap(find.byTooltip('Beranda Gudang'));
      await tester.pumpAndSettle();
      expect(find.text('Target Pengantaran Gudang'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('erp_bottom_center_action')));
      await tester.pumpAndSettle();
      expect(find.text('Aksi Cepat Gudang'), findsOneWidget);
      await tester.tap(find.text('Input Stock Opname'));
      await tester.pumpAndSettle();
      expect(find.text('Stock Opname Gudang'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );
}
