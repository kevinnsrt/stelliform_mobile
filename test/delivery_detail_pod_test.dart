import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/auth/data/auth_repository.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_repository.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';
import 'package:stelliform_mobile/features/scm/data/scm_models.dart';
import 'package:stelliform_mobile/features/scm/data/scm_repository.dart';
import 'package:stelliform_mobile/features/scm/presentation/widgets/delivery_detail_sheet.dart';

void main() {
  test('RbacGuard allows Finance to access deliveryDispatch', () {
    expect(
      RbacGuard.canAccess(UserRole.finance, AppRoutes.deliveryDispatch),
      isTrue,
    );
  });

  test('DeliveryDetailSheet.resolveMediaUrl handles relative & full URLs', () {
    expect(
      DeliveryDetailSheet.resolveMediaUrl('https://cdn.example.com/a.jpg'),
      'https://cdn.example.com/a.jpg',
    );
    expect(
      DeliveryDetailSheet.resolveMediaUrl('/storage/pod/a.jpg'),
      'https://stelliform-esd.user.cloudjkt02.com/storage/pod/a.jpg',
    );
    expect(
      DeliveryDetailSheet.resolveMediaUrl('pod/a.jpg'),
      'https://stelliform-esd.user.cloudjkt02.com/storage/pod/a.jpg',
    );
    expect(DeliveryDetailSheet.resolveMediaUrl('  '), isNull);
  });

  test('DeliveryOrder.fromBackendJson maps POD fields', () {
    final order = DeliveryOrder.fromBackendJson({
      'id_pengiriman': 42,
      'nomor_pengiriman': 'DLV-042',
      'nama_penerima': 'Pak Budi',
      'alamat_tujuan': 'Jl. Merpati No. 1',
      'status': 'DELIVERED',
      'foto_pod': 'pod/foto_42.jpg',
      'ttd_penerima': 'pod/ttd_42.png',
      'waktu_selesai': '2026-12-10T10:15:00Z',
    });

    expect(order.status, DeliveryStatus.delivered);
    expect(order.receiverName, 'Pak Budi');
    expect(order.proofPhotoPath, 'pod/foto_42.jpg');
    expect(order.signaturePath, 'pod/ttd_42.png');
    expect(order.deliveredAt, isNotNull);
    expect(order.isFinanceVerified, isFalse);
  });

  test('DeliveryOrder.fromBackendJson maps Finance verification fields', () {
    final verifiedOrder = DeliveryOrder.fromBackendJson({
      'id_pengiriman': 43,
      'nomor_pengiriman': 'DLV-043',
      'nama_penerima': 'Pak Andi',
      'alamat_tujuan': 'Jl. Kenanga No. 2',
      'status': 'DELIVERED',
      'is_verified': true,
      'verified_at': '2026-12-11T08:00:00Z',
      'foto_pod': 'pod/foto_43.jpg',
      'ttd_penerima': 'pod/ttd_43.png',
    });

    expect(verifiedOrder.status, DeliveryStatus.delivered);
    expect(verifiedOrder.isFinanceVerified, isTrue);
    expect(verifiedOrder.proofPhotoPath, 'pod/foto_43.jpg');
    expect(verifiedOrder.signaturePath, 'pod/ttd_43.png');
  });

  Widget buildSheetHost({
    required DeliveryOrder order,
    required AuthController auth,
    required ScmController scm,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthController>.value(value: auth),
        ChangeNotifierProvider<ScmController>.value(value: scm),
      ],
      child: MaterialApp(
        home: Scaffold(body: DeliveryDetailSheet(order: order)),
      ),
    );
  }

  testWidgets('hides POD when not DELIVERED and enforces role actions', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final scm = ScmController(
      repository: ScmRepository(
        cashierRepository: CashierRepository(enableRemoteSync: false),
        enableRemoteSync: false,
      ),
    );
    final inTransit = scm.deliveries.firstWhere(
      (d) => d.status == DeliveryStatus.inTransit,
    );
    final delivered = scm.deliveries.firstWhere(
      (d) => d.status == DeliveryStatus.delivered,
    );

    final auth = AuthController(
      repository: AuthRepository(enableRemoteSync: false),
    );
    await tester.runAsync(
      () => auth.login(
        email: 'gudang@dobrakmandiri.id',
        password: 'password123',
      ),
    );

    await tester.pumpWidget(
      buildSheetHost(order: inTransit, auth: auth, scm: scm),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bukti Pengantaran (Proof of Delivery)'), findsNothing);

    await tester.pumpWidget(
      buildSheetHost(order: delivered, auth: auth, scm: scm),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Bukti Pengantaran (Proof of Delivery)'),
      200,
    );
    expect(find.text('Bukti Pengantaran (Proof of Delivery)'), findsOneWidget);
    expect(find.text('Hendro Susilo'), findsOneWidget);
    expect(find.text('Verifikasi Pengantaran / Insentif'), findsNothing);

    await tester.runAsync(
      () => auth.login(
        email: 'finance@dobrakmandiri.id',
        password: 'password123',
      ),
    );
    await tester.pumpWidget(
      buildSheetHost(order: delivered, auth: auth, scm: scm),
    );
    await tester.pumpAndSettle();

    final verifyBtn = find.text('Verifikasi Pengantaran / Insentif');
    await tester.scrollUntilVisible(verifyBtn, 200);
    await tester.ensureVisible(verifyBtn);
    await tester.pumpAndSettle();
    expect(verifyBtn, findsOneWidget);
    await tester.tap(verifyBtn);
    await tester.pumpAndSettle();

    expect(find.text('Verifikasi Pengantaran?'), findsOneWidget);
    await tester.tap(find.text('Verifikasi'));
    await tester.pumpAndSettle();

    expect(
      find.text('Pengantaran & Insentif Terverifikasi Finance'),
      findsOneWidget,
    );
    expect(find.text('Verifikasi Pengantaran / Insentif'), findsNothing);
    await tester.scrollUntilVisible(find.text('Verified'), -200);
    expect(find.text('Verified'), findsOneWidget);
  });
}
