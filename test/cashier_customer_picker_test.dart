import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stelliform_mobile/app/config/theme_controller.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/features/auth/controllers/auth_controller.dart';
import 'package:stelliform_mobile/features/auth/data/auth_repository.dart';
import 'package:stelliform_mobile/features/cashier/controllers/cashier_controller.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_models.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_repository.dart';
import 'package:stelliform_mobile/features/cashier/presentation/screens/pos_checkout_screen.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';
import 'package:stelliform_mobile/features/scm/data/scm_repository.dart';

class _CashierTestAdapter implements HttpClientAdapter {
  _CashierTestAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);
}

ResponseBody _json(Map<String, dynamic> body, {int statusCode = 200}) =>
    ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

void main() {
  test(
    'CashierController validates Tempo/Delivery, creates new customer, and sends id_pelanggan + phone',
    () async {
      final recordedRequests = <RequestOptions>[];
      final client = ApiClient(
        readToken: () => 'token',
        httpClientAdapter: _CashierTestAdapter((options) async {
          recordedRequests.add(options);
          if (options.path == ApiEndpoints.customers &&
              options.method == 'POST') {
            return _json({
              'success': true,
              'data': {
                'id_pelanggan': 77,
                'nama_pelanggan': options.data['nama_pelanggan'],
                'telepon': options.data['telepon'],
                'alamat': options.data['alamat'],
                'is_active': true,
              },
            }, statusCode: 201);
          }
          if (options.path == ApiEndpoints.checkoutTransaction &&
              options.method == 'POST') {
            return _json({
              'success': true,
              'data': {
                'id_transaksi': 501,
                'nomor_struk': 'INV-20261212-501',
                'tanggal_transaksi': '2026-12-12T10:00:00+07:00',
                'jenis_pembayaran': options.data['jenis_pembayaran'],
                'status_pembayaran': 'BELUM_LUNAS',
                'total_pembayaran': 68000,
                'id_pelanggan': options.data['id_pelanggan'],
                'detail': [],
              },
            }, statusCode: 201);
          }
          return _json({'success': true, 'data': []});
        }),
      );

      final repo = CashierRepository(apiClient: client, enableRemoteSync: true);
      final controller = CashierController(repository: repo);

      final sampleProduct = const ProductItem(
        id: '10',
        sku: 'SMN-01',
        name: 'Semen 50kg',
        category: 'Semen',
        baseUnit: ProductUnit.sak,
        stockQuantity: 20,
        minStockThreshold: 5,
        unitOptions: [ProductUnitOption(unit: ProductUnit.sak, price: 68000)],
      );
      controller.addToCart(sampleProduct, ProductUnit.sak);

      // 1) Direct Pickup without selecting registered/new customer must fail
      controller.setCashTendered(68000);
      final failedUnselected = await controller.submitCheckout(
        cashierName: 'Kasir',
      );
      expect(failedUnselected, isNull);
      expect(controller.errorMessage, contains('Pilih pelanggan terdaftar'));

      // 2) Create new customer + Direct Pickup sends id_pelanggan and keeps phone on receipt
      controller.setCustomerMode(CustomerSelectionMode.createNew);
      controller.updateCustomerDetails(
        name: 'Pak Joko',
        phone: '0812-9988-7766',
        address: 'Jl. Melati No. 5',
      );
      final receipt = await controller.submitCheckout(cashierName: 'Kasir');
      expect(receipt, isNotNull);
      expect(receipt!.customerId, 77);
      expect(receipt.customerPhone, '6281299887766');

      final createCustomerReq = recordedRequests.firstWhere(
        (r) => r.path == ApiEndpoints.customers && r.method == 'POST',
      );
      expect(createCustomerReq.data['telepon'], '6281299887766');

      final checkoutReq = recordedRequests.firstWhere(
        (r) => r.path == ApiEndpoints.checkoutTransaction,
      );
      expect(checkoutReq.data['id_pelanggan'], 77);
    },
  );

  testWidgets(
    'PosCheckoutScreen searchable customer picker auto-fills delivery address',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final auth = AuthController(
        repository: AuthRepository(enableRemoteSync: false),
      );
      await tester.runAsync(
        () => auth.login(
          email: 'kasir@dobrakmandiri.id',
          password: 'password123',
        ),
      );

      final cashierRepo = CashierRepository(enableRemoteSync: false);
      final cashier = CashierController(repository: cashierRepo);
      final scm = ScmController(
        repository: ScmRepository(
          cashierRepository: cashierRepo,
          enableRemoteSync: false,
        ),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeController()),
            ChangeNotifierProvider<AuthController>.value(value: auth),
            ChangeNotifierProvider<CashierController>.value(value: cashier),
            ChangeNotifierProvider<ScmController>.value(value: scm),
          ],
          child: const MaterialApp(home: PosCheckoutScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final registeredRect = tester.getRect(
        find.byKey(const ValueKey('customer_mode_registered')),
      );
      final newCustomerRect = tester.getRect(
        find.byKey(const ValueKey('customer_mode_new')),
      );
      expect(registeredRect.left, newCustomerRect.left);
      expect(registeredRect.right, newCustomerRect.right);
      expect(registeredRect.width, newCustomerRect.width);
      expect(registeredRect.height, newCustomerRect.height);
      expect(find.byKey(const ValueKey('locked_pos_auto_print')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('customer_mode_registered')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('open_customer_picker_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('CV. Karya Mandiri Kontraktor'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('customer_picker_search')),
        'Hendro',
      );
      await tester.pumpAndSettle();

      expect(find.text('Bapak Hendro Susilo'), findsOneWidget);
      expect(find.text('CV. Karya Mandiri Kontraktor'), findsNothing);

      await tester.tap(find.text('Bapak Hendro Susilo'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('selected_customer_summary')),
        findsOneWidget,
      );
      expect(
        cashier.deliveryAddress,
        'Perum Harapan Indah Cluster Melati No. 7',
      );
      expect(tester.takeException(), isNull);
    },
  );
}
