import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stelliform_mobile/app/config/theme_controller.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/auth/data/auth_repository.dart';
import 'package:stelliform_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:stelliform_mobile/features/cashier/utils/whatsapp_receipt_helper.dart';

void main() {
  test(
    'WhatsAppReceiptHelper normalizes Indonesian phones and builds wa.me URI',
    () {
      expect(
        WhatsAppReceiptHelper.normalizeIndonesianPhone('0812-3456-7890'),
        '6281234567890',
      );
      expect(
        WhatsAppReceiptHelper.normalizeIndonesianPhone('+62 813 9988 1122'),
        '6281399881122',
      );
      expect(WhatsAppReceiptHelper.normalizeIndonesianPhone('  '), isNull);

      final withPhone = WhatsAppReceiptHelper.buildWhatsAppUri(
        receiptText: 'Struk #1',
        phone: '0812-3456-7890',
      );
      expect(
        withPhone.toString(),
        'https://wa.me/6281234567890?text=Struk+%231',
      );

      final withoutPhone = WhatsAppReceiptHelper.buildWhatsAppUri(
        receiptText: 'Struk #2',
      );
      expect(withoutPhone.toString(), 'https://wa.me/?text=Struk+%232');
    },
  );

  test(
    'DateFormatter converts UTC timestamps to local time before formatting',
    () {
      final utcTime = DateTime.utc(2026, 12, 11, 17, 44);
      final local = utcTime.toLocal();
      final expectedHour = local.hour.toString().padLeft(2, '0');
      final expectedMinute = local.minute.toString().padLeft(2, '0');
      final expectedDay = local.day.toString().padLeft(2, '0');

      expect(
        DateFormatter.formatDateTime(utcTime),
        contains(
          '$expectedDay Des ${local.year}, $expectedHour:$expectedMinute',
        ),
      );
    },
  );

  testWidgets('LoginScreen shows welcome SnackBar on successful login', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final auth = AuthController(
      repository: AuthRepository(enableRemoteSync: false),
    );
    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
        GoRoute(
          path: UserRole.kasir.homeRoute,
          builder: (_, _) => const Scaffold(body: Text('Kasir Home')),
        ),
      ],
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeController()),
          ChangeNotifierProvider<AuthController>.value(value: auth),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'kasir@dobrakmandiri.id');
    await tester.enterText(fields.at(1), 'password123');
    await tester.tap(find.text('Masuk ke ERP'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.text('Login berhasil, selamat datang Siti Rahayu'),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    expect(find.text('Kasir Home'), findsOneWidget);
  });
}
