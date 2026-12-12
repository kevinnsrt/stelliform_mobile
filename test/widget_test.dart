import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/core/network/feature_flags.dart';
import 'package:stelliform_mobile/core/widgets/app_footer.dart';
import 'package:stelliform_mobile/core/widgets/offline_banner.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/auth/data/auth_repository.dart';
import 'package:stelliform_mobile/features/cashier/controllers/cashier_controller.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_models.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_repository.dart';
import 'package:stelliform_mobile/features/cashier/data/models/product_model.dart'
    as product_dto;
import 'package:stelliform_mobile/features/cashier/data/models/transaction_model.dart';
import 'package:stelliform_mobile/features/finance/data/finance_repository.dart';
import 'package:stelliform_mobile/features/finance/data/models/payroll_model.dart';
import 'package:stelliform_mobile/features/finance/data/payroll_repository.dart';
import 'package:stelliform_mobile/features/owner/data/owner_repository.dart';
import 'package:stelliform_mobile/features/scm/data/models/procurement_model.dart';
import 'package:stelliform_mobile/features/scm/data/procurement_repository.dart';
import 'package:stelliform_mobile/features/scm/data/scm_models.dart';
import 'package:stelliform_mobile/features/scm/data/scm_repository.dart';
import 'package:stelliform_mobile/main.dart';

typedef _MockResponder =
    ResponseBody Function(RequestOptions options, dynamic decodedBody);

class _MockDioAdapter implements HttpClientAdapter {
  _MockDioAdapter(this._responder);

  final _MockResponder _responder;
  final List<RequestOptions> requests = [];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    dynamic body;
    if (options.data is String) {
      body = jsonDecode(options.data as String);
    } else {
      body = options.data;
    }
    return _responder(options, body);
  }
}

ResponseBody _jsonResponse(Map<String, dynamic> data, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

Future<void> _signInViaForm(WidgetTester tester, String email) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), email);
  await tester.enterText(fields.at(1), 'password123');
  await tester.ensureVisible(find.text('Masuk ke ERP'));
  await tester.tap(find.text('Masuk ke ERP'));
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('RBAC Guard Policy', () {
    test('enforces role-specific route permissions across roles', () {
      expect(
        RbacGuard.canAccess(UserRole.kasir, AppRoutes.posCheckout),
        isTrue,
      );
      expect(
        RbacGuard.canAccess(UserRole.kasir, AppRoutes.ownerDashboard),
        isFalse,
      );
      expect(
        RbacGuard.canAccess(UserRole.staffGudang, AppRoutes.stockOpname),
        isTrue,
      );
      expect(
        RbacGuard.canAccess(UserRole.staffGudang, AppRoutes.payroll),
        isFalse,
      );
      expect(
        RbacGuard.canAccess(UserRole.staffGudang, AppRoutes.posCheckout),
        isFalse,
      );
      expect(
        RbacGuard.canAccess(UserRole.finance, AppRoutes.pnlReport),
        isTrue,
      );
      expect(
        RbacGuard.canAccess(UserRole.finance, AppRoutes.userManagement),
        isFalse,
      );
      expect(
        RbacGuard.canAccess(UserRole.owner, AppRoutes.ownerDashboard),
        isTrue,
      );
      expect(
        RbacGuard.canAccess(UserRole.owner, AppRoutes.userManagement),
        isTrue,
      );
      expect(
        RbacGuard.canAccess(UserRole.owner, AppRoutes.posCheckout),
        isTrue,
      );
      expect(UserRole.fromCode('KURIR'), UserRole.staffGudang);
      expect(UserRole.fromCode('DRIVER'), UserRole.staffGudang);
      expect(PaymentMethod.tempo.backendCode, 'TEMPO');
      expect(PaymentMethod.fromBackend('TEMPO'), PaymentMethod.tempo);
      final maskedProduct = ProductItem.fromJson({
        'id_produk': 10,
        'kode_sku': 'SM-01',
        'nama_produk': 'Semen',
        'satuan': 'sak',
        'harga': 65000,
        'kuantitas': 20,
        'kuantitas_dipesan': 6,
        'harga_modal': null,
      });
      expect(maskedProduct.costPrice, isNull);
      expect(maskedProduct.reservedQuantity, 6);
      expect(maskedProduct.availableStock, 14);
    });
  });

  group('REST API v1 Client & Repositories', () {
    test('ApiEndpoints targets expected base URL and paths', () {
      expect(
        ApiEndpoints.baseUrl,
        'https://stelliform-esd.user.cloudjkt02.com/api/v1',
      );
      expect(ApiEndpoints.login, '/auth/login');
      expect(ApiEndpoints.products, '/stok');
      expect(ApiEndpoints.orders, '/kasir/pesanan');
      expect(ApiEndpoints.deliveryTasks, '/kasir/tugas-antar');
      expect(ApiEndpoints.financeDashboard, '/finance/dashboard');
    });

    test(
      'CashierController submits POST /kasir/transaksi and surfaces server stock error verbatim',
      () async {
        final adapter = _MockDioAdapter((options, body) {
          expect(options.headers['Authorization'], 'Bearer test-jwt');
          if (options.path == ApiEndpoints.products) {
            return _jsonResponse({
              'success': true,
              'data': [
                {
                  'id_produk': 1,
                  'kode_sku': 'SMN-001',
                  'nama_produk': 'Semen Tiga Roda',
                  'satuan': 'sak',
                  'harga': 68000,
                  'kuantitas': 1,
                  'stok_minimum': 5,
                },
              ],
            });
          }
          if (options.path == ApiEndpoints.checkoutTransaction ||
              options.path == ApiEndpoints.orders) {
            return _jsonResponse({
              'success': false,
              'message': 'Stok Semen Tiga Roda habis (tersedia 0, diminta 2).',
              'error_code': 'STOK_TIDAK_CUKUP',
            }, statusCode: 422);
          }
          return _jsonResponse({'success': false}, statusCode: 404);
        });

        final client = ApiClient(
          readToken: () => 'test-jwt',
          httpClientAdapter: adapter,
        );
        final repo = CashierRepository(
          apiClient: client,
          enableRemoteSync: true,
        );
        final controller = CashierController(repository: repo);

        await controller.loadCatalog();
        expect(controller.filteredProducts, hasLength(1));

        final product = controller.filteredProducts.first;
        controller.addToCart(product, product.baseUnit, quantity: 2);
        controller.selectRegisteredCustomer(
          const CustomerOption(
            id: 1,
            name: 'Pelanggan Uji',
            phone: '081234567890',
          ),
        );
        controller.setPaymentMethod(PaymentMethod.qris);

        final receipt = await controller.submitCheckout(cashierName: 'Kasir');
        expect(receipt, isNull);
        expect(
          controller.errorMessage,
          'Stok Semen Tiga Roda habis (tersedia 0, diminta 2).',
        );
      },
    );

    test(
      'AuthRepository logs in, persists token to SharedPreferences, attaches Bearer, and restores session',
      () async {
        String? activeToken;
        final adapter = _MockDioAdapter((options, _) {
          if (options.path == ApiEndpoints.login) {
            return _jsonResponse({
              'success': true,
              'message': 'Login berhasil.',
              'data': {
                'token': '1|sanctum-test-token',
                'token_type': 'Bearer',
                'user': {
                  'id': 4,
                  'name': 'Siti Kasir',
                  'email': 'kasir@toko.id',
                  'role': 'KASIR',
                  'is_active': true,
                  'permissions': ['transaksi.create'],
                },
              },
            });
          }
          if (options.path == ApiEndpoints.currentUser) {
            expect(
              options.headers['Authorization'],
              'Bearer 1|sanctum-test-token',
            );
            return _jsonResponse({
              'success': true,
              'data': {
                'id': 4,
                'name': 'Siti Kasir',
                'email': 'kasir@toko.id',
                'role': 'KASIR',
                'is_active': true,
              },
            });
          }
          return _jsonResponse({'success': false}, statusCode: 404);
        });

        final client = ApiClient(
          readToken: () => activeToken,
          httpClientAdapter: adapter,
        );
        final prefs = await SharedPreferences.getInstance();
        final repo = AuthRepository(
          apiClient: client,
          prefs: prefs,
          enableRemoteSync: true,
        );

        final session = await repo.login(
          email: 'kasir@toko.id',
          password: 'password123',
        );
        activeToken = session.accessToken;

        expect(session.accessToken, '1|sanctum-test-token');
        expect(session.user.role, UserRole.kasir);
        expect(prefs.getString('dm_sanctum_token'), '1|sanctum-test-token');

        final restored = await repo.restoreSession();
        expect(restored, isNotNull);
        expect(restored!.user.email, 'kasir@toko.id');
      },
    );

    test(
      'ApiClient triggers unauthorized handler on 401 and surfaces Laravel 422 errors',
      () async {
        var unauthorizedTriggered = false;
        final adapter = _MockDioAdapter((options, _) {
          if (options.path == ApiEndpoints.orders) {
            return _jsonResponse({
              'success': false,
              'message': 'Stok Semen tidak mencukupi (tersedia 2, diminta 5).',
              'error_code': 'STOK_TIDAK_CUKUP',
              'errors': {
                'jumlah': ['Stok tidak mencukupi.'],
              },
            }, statusCode: 422);
          }
          return _jsonResponse({
            'success': false,
            'message': 'Unauthenticated.',
            'error_code': 'UNAUTHENTICATED',
          }, statusCode: 401);
        });

        final client = ApiClient(
          readToken: () => 'expired-token',
          onUnauthorized: () => unauthorizedTriggered = true,
          httpClientAdapter: adapter,
        );

        await expectLater(
          client.get<Map<String, dynamic>>(ApiEndpoints.products),
          throwsA(
            isA<ApiException>().having((e) => e.isUnauthorized, '401', isTrue),
          ),
        );
        expect(unauthorizedTriggered, isTrue);

        await expectLater(
          client.post<Map<String, dynamic>>(ApiEndpoints.orders, data: {}),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 422)
                .having((e) => e.errorCode, 'errorCode', 'STOK_TIDAK_CUKUP'),
          ),
        );
      },
    );

    test(
      'CashierRepository fetches /stok and ScmRepository uploads multipart FormData POD',
      () async {
        final adapter = _MockDioAdapter((options, body) {
          if (options.path == ApiEndpoints.products) {
            return _jsonResponse({
              'success': true,
              'data': [
                {
                  'id_produk': 10,
                  'kode_sku': 'SMN-010',
                  'nama_produk': 'Semen Gresik 50 Kg',
                  'satuan': 'sak',
                  'kategori': {'id_kategori': 1, 'nama_kategori': 'Semen'},
                  'harga': 65000,
                  'harga_modal': 58000,
                  'kuantitas': 40,
                  'stok_minimum': 10,
                },
              ],
            });
          }
          if (options.path == ApiEndpoints.deliveries) {
            return _jsonResponse({
              'success': true,
              'data': [
                {
                  'id_pengiriman': 55,
                  'id_transaksi': 77,
                  'nomor_pengiriman': 'SJ-20261126-077',
                  'nama_penerima': 'Pak Joko',
                  'telepon_penerima': '0812345',
                  'alamat_tujuan': 'Jl. Merdeka No. 9',
                  'biaya_angkut': 0,
                  'insentif_driver': 0,
                  'status': 'MENUNGGU_KURIR',
                  'transaksi': {
                    'id_transaksi': 77,
                    'nomor_struk': 'INV-20261126-077',
                    'tanggal_transaksi': '2026-11-26T10:00:00Z',
                    'pelanggan': {
                      'id_pelanggan': 5,
                      'nama_pelanggan': 'Pak Joko',
                      'telepon': '0812345',
                      'alamat': 'Jl. Merdeka No. 9',
                    },
                    'detail': [
                      {
                        'id_detail': 901,
                        'id_produk': 10,
                        'nama_produk': 'Semen Gresik 50 Kg',
                        'jumlah': 5,
                        'status_barang': 'MENUNGGU_DIANTAR',
                        'produk': {'satuan': 'sak'},
                      },
                    ],
                  },
                },
              ],
            });
          }
          if (options.path == ApiEndpoints.deliveryPod(55)) {
            expect(options.data, isA<FormData>());
            return _jsonResponse({'success': true, 'data': {}});
          }
          return _jsonResponse({'success': true, 'data': {}});
        });

        final client = ApiClient(
          readToken: () => 'valid-token',
          httpClientAdapter: adapter,
        );
        final cashierRepo = CashierRepository(
          apiClient: client,
          enableRemoteSync: true,
        );
        final products = await cashierRepo.fetchProducts();
        expect(products, hasLength(1));
        expect(products.first.numericId, 10);
        expect(products.first.baseUnit, ProductUnit.sak);

        final scmRepo = ScmRepository(
          cashierRepository: cashierRepo,
          apiClient: client,
          enableRemoteSync: true,
        );
        final tasks = await scmRepo.fetchDeliveryTasks();
        expect(tasks, hasLength(1));
        expect(tasks.first.transactionId, 77);

        final updated = await scmRepo.submitProofOfDelivery(
          orderId: tasks.first.id,
          receiverName: 'Pak Joko',
          proofPhotoBytes: Uint8List.fromList([1, 2, 3]),
          proofPhotoName: 'pod.jpg',
          signatureBytes: Uint8List.fromList([4, 5, 6]),
          notes: 'Lengkap dan aman',
        );
        expect(updated.status, DeliveryStatus.delivered);
        expect(adapter.requests.last.path, ApiEndpoints.deliveryPod(55));
      },
    );
  });

  testWidgets(
    'App boots on SplashScreen, removes Demo RBAC chips, and routes Kasir after login',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const DobrakMandiriApp(enableRemoteSync: false));
      expect(find.text('Enterprise ERP Mobile v1.0.0'), findsOneWidget);

      await tester.pumpAndSettle();

      expect(find.text('Dobrak Mandiri ERP'), findsOneWidget);
      expect(find.text('Akses Cepat Demo RBAC (5 Role)'), findsNothing);
      expect(find.text(AppFooter.versionLabel), findsOneWidget);

      await _signInViaForm(tester, 'kasir@dobrakmandiri.id');

      expect(find.text('Kasir POS • TB. Dobrak Mandiri'), findsOneWidget);
      expect(find.textContaining(ProductUnit.sak.label), findsWidgets);
    },
  );

  testWidgets(
    'SplashScreen auto-routes authenticated token in SharedPreferences to role home',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      SharedPreferences.setMockInitialValues({'dm_sanctum_token': 'saved-jwt'});
      final prefs = await SharedPreferences.getInstance();

      final adapter = _MockDioAdapter((options, _) {
        if (options.path == ApiEndpoints.currentUser) {
          return _jsonResponse({
            'success': true,
            'data': {
              'id': 1,
              'name': 'Hendra Owner',
              'email': 'owner@dobrakmandiri.id',
              'role': 'OWNER',
              'is_active': true,
            },
          });
        }
        return _jsonResponse({'success': true, 'data': {}});
      });

      await tester.pumpWidget(
        DobrakMandiriApp(
          sharedPreferences: prefs,
          enableRemoteSync: true,
          httpClientAdapter: adapter,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Owner Executive Dashboard'), findsOneWidget);
    },
  );

  testWidgets(
    'OfflineBanner appears on connection failure and 401 clears token back to /login',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var returnUnauthorized = false;

      final adapter = _MockDioAdapter((options, _) {
        if (options.path == ApiEndpoints.login) {
          return _jsonResponse({
            'success': true,
            'data': {
              'token': 'live-jwt',
              'token_type': 'Bearer',
              'user': {
                'id': 2,
                'name': 'Siti Kasir',
                'email': 'kasir@dobrakmandiri.id',
                'role': 'KASIR',
                'is_active': true,
              },
            },
          });
        }
        if (returnUnauthorized) {
          return _jsonResponse({
            'success': false,
            'message': 'Unauthenticated.',
            'error_code': 'UNAUTHENTICATED',
          }, statusCode: 401);
        }
        if (options.path == ApiEndpoints.products) {
          throw DioException.connectionError(
            requestOptions: options,
            reason: 'Offline',
          );
        }
        return _jsonResponse({'success': true, 'data': []});
      });

      await tester.pumpWidget(
        DobrakMandiriApp(
          sharedPreferences: prefs,
          enableRemoteSync: true,
          httpClientAdapter: adapter,
        ),
      );
      await tester.pumpAndSettle();

      await _signInViaForm(tester, 'kasir@dobrakmandiri.id');

      // Catalog load throws DioException.connectionError -> OfflineBanner must be visible.
      expect(find.text(OfflineBanner.offlineLabel), findsOneWidget);

      // Next request returns 401 Unauthorized -> clears token & redirects to /login.
      returnUnauthorized = true;
      await tester.tap(find.byTooltip('Muat Ulang Katalog'));
      await tester.pumpAndSettle();

      expect(prefs.getString('dm_sanctum_token'), isNull);
      expect(find.text('Dobrak Mandiri ERP'), findsOneWidget);
      expect(
        find.text('Sesi Anda telah berakhir, silakan login kembali.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'POS Checkout supports multi-unit add, delivery toggle, and payment selector',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const DobrakMandiriApp(enableRemoteSync: false));
      await tester.pumpAndSettle();

      await _signInViaForm(tester, 'kasir@dobrakmandiri.id');

      await tester.tap(find.text('Tambah').first);
      await tester.pumpAndSettle();

      expect(find.text('Keranjang Belanja (1)'), findsOneWidget);
      expect(find.text('Direct Pickup'), findsWidgets);
      expect(find.text('QRIS'), findsOneWidget);
      expect(find.text('Tempo / Credit'), findsNothing);
      expect(
        find.byKey(const ValueKey('fulfillment_delivery_switch')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const ValueKey('fulfillment_delivery_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Requires Delivery Service'), findsWidgets);
      expect(find.text('Alamat Pengiriman *'), findsOneWidget);
    },
  );

  testWidgets('Owner login loads executive KPI cards and navigation', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const DobrakMandiriApp(enableRemoteSync: false));
    await tester.pumpAndSettle();

    await _signInViaForm(tester, 'owner@dobrakmandiri.id');

    expect(find.text('Owner Executive Dashboard'), findsOneWidget);
    expect(find.text('Gross Revenue'), findsOneWidget);
    expect(find.text('Net Profit'), findsOneWidget);
    expect(find.text('Active Deliveries'), findsOneWidget);
    expect(find.text('Low-Stock Alerts'), findsOneWidget);
    expect(find.text('User Management'), findsOneWidget);
    expect(find.text('Financial Reports'), findsOneWidget);
  });

  testWidgets(
    'GUDANG login opens unified delivery screen with one-tap Ambil, berangkat, and POD',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(480, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const DobrakMandiriApp(enableRemoteSync: false));
      await tester.pumpAndSettle();

      await _signInViaForm(tester, 'gudang@dobrakmandiri.id');

      expect(find.text('Pengantaran & POD Gudang'), findsWidgets);
      expect(find.byKey(const ValueKey('delivery_driver_id')), findsNothing);
      expect(
        find.byKey(const ValueKey('delivery_driver_filter')),
        findsNothing,
      );

      final claim = find.byKey(const ValueKey('delivery_claim_DEL-002'));
      await tester.scrollUntilVisible(
        claim,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(claim, findsOneWidget);
      await tester.tap(claim);
      await tester.pumpAndSettle();

      final start = find.byKey(const ValueKey('delivery_start_DEL-002'));
      await tester.scrollUntilVisible(
        start,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(start, findsOneWidget);
      await tester.tap(start);
      await tester.pumpAndSettle();

      final pod = find.byKey(const ValueKey('delivery_pod_DEL-002'));
      await tester.scrollUntilVisible(
        pod,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(pod, findsOneWidget);
      await tester.tap(pod);
      await tester.pumpAndSettle();

      expect(find.text('Upload Bukti Pengiriman'), findsOneWidget);
      expect(find.byKey(const ValueKey('pod_submit_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('pod_signature_pad')), findsOneWidget);
    },
  );

  testWidgets('POS Checkout renders cleanly on narrow mobile phone viewport', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const DobrakMandiriApp(enableRemoteSync: false));
    await tester.pumpAndSettle();

    await _signInViaForm(tester, 'kasir@dobrakmandiri.id');

    expect(find.text('Katalog Material'), findsOneWidget);
    expect(find.text('Checkout'), findsOneWidget);
  });

  testWidgets('Theme toggle switches dynamically between Light and Dark Mode', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const DobrakMandiriApp(enableRemoteSync: false));
    await tester.pumpAndSettle();

    final scaffold = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(scaffold).brightness, Brightness.light);
    expect(
      Theme.of(scaffold).scaffoldBackgroundColor,
      AppColors.lightBackground,
    );

    await tester.tap(find.byKey(const ValueKey('theme_toggle_button')));
    await tester.pumpAndSettle();

    final darkScaffold = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(darkScaffold).brightness, Brightness.dark);
    expect(
      Theme.of(darkScaffold).scaffoldBackgroundColor,
      AppColors.darkBackground,
    );
  });

  testWidgets(
    'Locked backend features display Coming Soon notice when tapped',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: LockedFeatureButton(
                key: ValueKey('locked_feature_test_btn'),
                label: 'Fitur Uji',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('locked_feature_test_btn')));
      await tester.pumpAndSettle();

      expect(find.text(BackendFeatureFlags.unsupportedMessage), findsOneWidget);
    },
  );

  testWidgets(
    'PayrollScreen renders without overflow on narrow mobile viewport',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const DobrakMandiriApp(enableRemoteSync: false));
      await tester.pumpAndSettle();

      await _signInViaForm(tester, 'finance@dobrakmandiri.id');

      expect(find.text('Laporan Laba Rugi (P&L)'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Kelola Payroll'), 200);
      await tester.tap(find.text('Kelola Payroll'));
      await tester.pumpAndSettle();

      expect(find.text('Penggajian Karyawan (Payroll)'), findsOneWidget);
      expect(
        find.text('Belum ada slip gaji untuk filter ini.'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('payroll_generate_fab')));
      await tester.pumpAndSettle();
      expect(find.text('Pilih karyawan'), findsOneWidget);
      expect(find.text('Semua'), findsNWidgets(2));
      expect(find.text('Kasir'), findsNothing);
      expect(find.text('Driver'), findsNothing);
    },
  );

  test(
    'TransactionModel and CashierRepository fetchTransactionHistory + fetchTransactionDetail',
    () async {
      final apiClient = ApiClient(readToken: () => 'jwt-kasir-history');
      final mockAdapter = _MockDioAdapter((options, body) {
        if (options.path == ApiEndpoints.orders && options.method == 'GET') {
          return ResponseBody.fromString(
            jsonEncode({
              'status': 'success',
              'data': {
                'data': [
                  {
                    'id_transaksi': 77,
                    'nomor_struk': 'INV-20261130-077',
                    'tanggal_transaksi': '2026-11-30T10:15:00+07:00',
                    'total_pembayaran': 340000,
                    'jenis_pembayaran': 'QRIS',
                    'status_pembayaran': 'LUNAS',
                    'jumlah_bayar': 340000,
                    'kembalian': 0,
                    'biaya_angkut': 25000,
                    'detail_count': 2,
                    'pelanggan': {'nama_pelanggan': 'CV Maju Bangun'},
                    'pengguna': {'nama': 'Rina Kasir'},
                  },
                ],
              },
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }

        if (options.path == ApiEndpoints.orderReceipt(77) &&
            options.method == 'GET') {
          return ResponseBody.fromString(
            jsonEncode({
              'status': 'success',
              'data': {
                'id_transaksi': 77,
                'nomor_struk': 'INV-20261130-077',
                'tanggal_transaksi': '2026-11-30T10:15:00+07:00',
                'total_pembayaran': 340000,
                'jenis_pembayaran': 'QRIS',
                'status_pembayaran': 'LUNAS',
                'jumlah_bayar': 340000,
                'kembalian': 0,
                'biaya_angkut': 25000,
                'catatan': 'Kirim ke proyek utara',
                'pelanggan': {'nama_pelanggan': 'CV Maju Bangun'},
                'pengguna': {'nama': 'Rina Kasir'},
                'items': [
                  {
                    'id_detail': 501,
                    'id_produk': 1,
                    'nama_produk_snapshot': 'Semen Tiga Roda 50 Kg',
                    'satuan': 'sak',
                    'jumlah': 3,
                    'harga_satuan': 70000,
                    'sub_total': 210000,
                    'status_barang': 'DIAMBIL',
                  },
                  {
                    'id_detail': 502,
                    'id_produk': 2,
                    'nama_produk_snapshot': 'Besi Beton Polos 10mm SNI',
                    'satuan': 'batang',
                    'jumlah': 1,
                    'harga_satuan': 105000,
                    'sub_total': 105000,
                    'status_barang': 'MENUNGGU_DIANTAR',
                  },
                ],
              },
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }

        throw StateError(
          'Unexpected endpoint: ${options.method} ${options.path}',
        );
      });
      apiClient.dio.httpClientAdapter = mockAdapter;

      final repo = CashierRepository(
        apiClient: apiClient,
        enableRemoteSync: true,
      );
      final List<TransactionModel> history = await repo
          .fetchTransactionHistory();

      expect(history, hasLength(1));
      expect(history.first.nomorStruk, 'INV-20261130-077');
      expect(history.first.jenisPembayaran, 'QRIS');
      expect(history.first.totalItemCount, 2);
      expect(history.first.hasLoadedItems, isFalse);

      final detailed = await repo.fetchTransactionDetail('77');
      expect(detailed.items, hasLength(2));
      expect(detailed.items[0].namaProdukSnapshot, 'Semen Tiga Roda 50 Kg');
      expect(detailed.items[0].statusBarangLabel, 'Ambil Langsung');
      expect(detailed.items[1].statusBarangLabel, 'Perlu Dikirim');
      expect(detailed.subtotal, 315000);
      expect(detailed.biayaAngkut, 25000);
      expect(
        mockAdapter.requests.every(
          (r) => r.headers['Authorization'] == 'Bearer jwt-kasir-history',
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'ReceiptListScreen filters transactions and opens ReceiptDetailSheet without overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const DobrakMandiriApp(enableRemoteSync: false));
      await tester.pumpAndSettle();

      await _signInViaForm(tester, 'kasir@dobrakmandiri.id');

      await tester.tap(find.byTooltip('Riwayat Transaksi'));
      await tester.pumpAndSettle();

      expect(find.text('Riwayat Transaksi & Struk'), findsOneWidget);
      expect(find.text('INV-20261126-002'), findsOneWidget);
      expect(find.text('INV-20261126-001'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('receipt_search_field')),
        '002',
      );
      await tester.pumpAndSettle();

      expect(find.text('INV-20261126-002'), findsOneWidget);
      expect(find.text('INV-20261126-001'), findsNothing);

      await tester.tap(find.text('INV-20261126-002'));
      await tester.pumpAndSettle();

      expect(find.text('Stelliform by Dobrak Mandiri'), findsOneWidget);
      expect(find.text('Total Pembayaran'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('sheet_locked_thermal_print')),
        findsNothing,
      );

      final shareBtn = find.byKey(
        const ValueKey('sheet_share_digital_receipt'),
      );
      await tester.ensureVisible(shareBtn);
      await tester.tap(shareBtn);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('sheet_send_whatsapp_receipt')),
        findsOneWidget,
      );
      expect(find.text('Struk Disalin ke Clipboard'), findsOneWidget);
    },
  );

  test(
    'ProductItem.fromMap synchronizes batang, lowercase units, and custom fallbacks safely',
    () {
      final besi = product_dto.ProductItem.fromMap({
        'id_produk': 88,
        'kode_sku': 'BSI-10',
        'nama_produk': 'Besi Beton 10mm',
        'satuan': '  batang ',
        'harga': '85000',
        'kuantitas': '15',
        'stok_minimum': 5,
      });
      expect(besi.baseUnit, ProductUnit.batang);
      expect(besi.baseUnit.label, 'Batang');
      expect(besi.rawUnitLabel, 'batang');
      expect(besi.defaultOption.price, 85000);

      final customCat = product_dto.ProductItem.fromMap({
        'id_produk': 89,
        'kode_sku': 'CAT-05',
        'nama_produk': 'Cat Tembok 5Kg',
        'satuan': 'kaleng',
        'harga': 145000,
        'kuantitas': 10,
      });
      expect(customCat.baseUnit, ProductUnit.biji);
      expect(customCat.rawUnitLabel, 'kaleng');

      final missingSatuan = product_dto.ProductItem.fromMap({
        'id_produk': 90,
        'kode_sku': 'MISC-1',
        'nama_produk': 'Paku Beton',
        'harga': 12000,
        'kuantitas': 25,
      });
      expect(missingSatuan.baseUnit, ProductUnit.biji);
    },
  );

  test(
    'Multi-level Procurement transitions Diajukan -> Verifikasi Finance -> Disetujui -> Goods Receipt',
    () async {
      final cashierRepo = CashierRepository(enableRemoteSync: false);
      final procRepo = ProcurementRepository(
        cashierRepository: cashierRepo,
        enableRemoteSync: false,
      );

      final semenBefore = cashierRepo
          .getProducts()
          .firstWhere((p) => p.id == 'PRD-001')
          .stockQuantity;

      final supplier = procRepo.getActiveSuppliers().first;
      final created = await procRepo.submitPurchaseOrder(
        supplier: supplier,
        alasan: 'Restock mingguan semen',
        requestedBy: 'Budi Gudang',
        items: const [
          ProcurementItemModel(
            idProduk: 'PRD-001',
            namaProduk: 'Semen Tiga Roda 50 Kg',
            sku: 'SMN-TR-50',
            satuan: 'Sak',
            jumlahDiminta: 30,
            perkiraanHarga: 58000,
          ),
        ],
      );
      expect(created.status, ProcurementStatus.diajukan);

      // Finance rejection requires mandatory reason note
      await expectLater(
        () => procRepo.financeVerifyOrder(
          created.idPengadaan,
          approve: false,
          verifierName: 'Nadia Finance',
          rejectionNote: '   ',
        ),
        throwsA(isA<FormatException>()),
      );

      final forwarded = await procRepo.financeVerifyOrder(
        created.idPengadaan,
        approve: true,
        verifierName: 'Nadia Finance',
      );
      expect(forwarded.status, ProcurementStatus.verifikasiFinance);

      final approved = await procRepo.ownerApproveOrder(
        created.idPengadaan,
        approve: true,
        approverName: 'Hendra Owner',
      );
      expect(approved.status, ProcurementStatus.disetujui);

      final received = await procRepo.receiveGoods(
        created.idPengadaan,
        receiverName: 'Budi Gudang',
        deliveryNote: 'DO-001',
      );
      expect(received.status, ProcurementStatus.selesaiDiterima);

      final semenAfter = cashierRepo
          .getProducts()
          .firstWhere((p) => p.id == 'PRD-001')
          .stockQuantity;
      expect(semenAfter, semenBefore + 30);
    },
  );

  test(
    'OwnerRepository.createStaffUser posts to /sistem/user with password & GUDANG role + RBAC permissions',
    () async {
      final apiClient = ApiClient(readToken: () => 'jwt-owner');
      final adapter = _MockDioAdapter((options, body) {
        if (options.path == ApiEndpoints.users && options.method == 'POST') {
          expect(body['name'], 'Rizal Gudang');
          expect(body['password'], 'rahasia123');
          expect(body['role'], 'GUDANG');
          return _jsonResponse({
            'success': true,
            'data': {
              'id': 42,
              'name': 'Rizal Gudang',
              'email': 'rizal.gudang@dobrakmandiri.id',
              'phone': '0812999888',
              'role': 'GUDANG',
              'is_active': true,
            },
          });
        }
        throw StateError('Unexpected path: ${options.path}');
      });
      apiClient.dio.httpClientAdapter = adapter;

      final authRepo = AuthRepository(
        apiClient: apiClient,
        enableRemoteSync: true,
      );
      final cashierRepo = CashierRepository(
        apiClient: apiClient,
        enableRemoteSync: false,
      );
      final scmRepo = ScmRepository(
        cashierRepository: cashierRepo,
        enableRemoteSync: false,
      );
      final financeRepo = FinanceRepository(
        cashierRepository: cashierRepo,
        enableRemoteSync: false,
      );
      final ownerRepo = OwnerRepository(
        authRepository: authRepo,
        cashierRepository: cashierRepo,
        scmRepository: scmRepo,
        financeRepository: financeRepo,
        apiClient: apiClient,
        enableRemoteSync: true,
      );

      final createdUser = await ownerRepo.createStaffUser(
        name: 'Rizal Gudang',
        email: 'rizal.gudang@dobrakmandiri.id',
        role: UserRole.staffGudang,
        branchName: 'Pusat',
        phone: '0812999888',
        initialPassword: 'rahasia123',
      );
      expect(createdUser.role, UserRole.staffGudang);
      expect(createdUser.numericId, 42);

      // Verify strict RBAC isolation for new procurement & master routes
      expect(
        RbacGuard.canAccess(UserRole.staffGudang, AppRoutes.procurement),
        isTrue,
      );
      expect(
        RbacGuard.canAccess(UserRole.staffGudang, AppRoutes.financeProcurement),
        isFalse,
      );
      expect(
        RbacGuard.canAccess(UserRole.finance, AppRoutes.financeProcurement),
        isTrue,
      );
      expect(
        RbacGuard.canAccess(UserRole.finance, AppRoutes.ownerProcurement),
        isFalse,
      );
      expect(
        RbacGuard.canAccess(UserRole.kasir, AppRoutes.supplierManagement),
        isFalse,
      );
      expect(
        RbacGuard.canAccess(UserRole.owner, AppRoutes.supplierManagement),
        isTrue,
      );
      expect(
        RbacGuard.canAccess(UserRole.owner, AppRoutes.customerManagement),
        isTrue,
      );
    },
  );

  testWidgets(
    'Owner Supplier, Customer, Procurement, and User screens render without overflow on 360x800 viewport',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const DobrakMandiriApp(enableRemoteSync: false));
      await tester.pumpAndSettle();

      await _signInViaForm(tester, 'owner@dobrakmandiri.id');
      expect(find.text('Approval PO'), findsOneWidget);

      await tester.tap(find.text('Master Supplier'));
      await tester.pumpAndSettle();
      expect(find.text('Master Data Supplier'), findsOneWidget);
      expect(find.text('PT Indocement Tunggal Prakarsa'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Master Data Pelanggan'));
      await tester.pumpAndSettle();
      expect(find.text('Master Data Pelanggan'), findsOneWidget);
      expect(find.text('CV. Karya Mandiri Kontraktor'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Approval Pengadaan (PO)'));
      await tester.pumpAndSettle();
      expect(find.text('Approval Pengadaan (Owner)'), findsOneWidget);
      expect(find.text('PO-20261205-014'), findsOneWidget);
    },
  );

  test(
    'ProcurementRepository hydrates pengadaan + pengadaan_item prices and handles Finance PATCH/POST + 422 fallback cleanly',
    () async {
      final apiClient = ApiClient(readToken: () => 'jwt-finance');
      var decisionAttempts = 0;
      var backendStatus = 'DIAJUKAN';

      final adapter = _MockDioAdapter((options, body) {
        // Verify Finance procurement load never hits /gudang/supplier when includeSuppliers is false,
        // and hydrates detail when list omits `pengadaan_item` prices.
        if (options.path == ApiEndpoints.financeProcurement &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': [
              {
                'id_pengadaan': 55,
                'nomor_pengadaan': 'PO-20261206-055',
                'status': backendStatus,
                'tanggal_pengajuan': '2026-12-06T09:00:00Z',
                'supplier': {
                  'id_supplier': 1,
                  'nama_supplier': 'PT Semen Jaya',
                },
                'pengaju': {'name': 'Budi Gudang'},
              },
            ],
          });
        }

        if (options.path == ApiEndpoints.financeProcurementById(55) &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': {
              'id_pengadaan': 55,
              'nomor_pengadaan': 'PO-20261206-055',
              'status': backendStatus,
              'pengadaan_item': [
                {
                  'id_pengadaan_item': 901,
                  'id_produk': 10,
                  'nama_produk': 'Semen Tiga Roda 50 Kg',
                  'satuan': 'sak',
                  'jumlah_diminta': '50',
                  'harga_satuan': '61000.00',
                },
              ],
            },
          });
        }

        if (options.path == ApiEndpoints.financeProcurementDecide(55)) {
          decisionAttempts++;
          // Simulate Laravel route requiring POST (405 on PATCH) + expecting SETUJUI ("Keputusan tidak dikenal.")
          if (options.method == 'PATCH') {
            return _jsonResponse({
              'success': false,
              'message': 'Method Not Allowed',
            }, statusCode: 405);
          }
          if (options.method == 'POST' && body['keputusan'] != 'SETUJUI') {
            return _jsonResponse({
              'success': false,
              'message': 'Data yang dikirim tidak valid.',
              'errors': {
                'keputusan': ['Keputusan tidak dikenal.'],
              },
            }, statusCode: 422);
          }
          if (options.method == 'POST' && body['keputusan'] == 'SETUJUI') {
            backendStatus = 'DISETUJUI';
            return _jsonResponse({
              'success': true,
              'data': {'id_pengadaan': 55, 'status': 'DISETUJUI'},
            });
          }
        }

        throw StateError(
          'Unexpected request: ${options.method} ${options.path}',
        );
      });
      apiClient.dio.httpClientAdapter = adapter;

      final cashierRepo = CashierRepository(enableRemoteSync: false);
      final procRepo = ProcurementRepository(
        cashierRepository: cashierRepo,
        apiClient: apiClient,
        enableRemoteSync: true,
      );

      final orders = await procRepo.fetchProcurements(
        endpoint: ApiEndpoints.financeProcurement,
      );
      expect(orders, hasLength(1));
      expect(orders.first.items, hasLength(1));
      expect(orders.first.items.first.perkiraanHarga, 61000);
      expect(orders.first.totalEstimasi, 3050000);

      final verified = await procRepo.financeVerifyOrder(
        '55',
        approve: true,
        verifierName: 'Nadia Finance',
      );
      expect(verified.status, ProcurementStatus.verifikasiFinance);
      expect(decisionAttempts, greaterThanOrEqualTo(3));

      // Verify refresh preserves Owner stage (`Verifikasi Finance`) even when backend DB stored `DISETUJUI`
      final refreshed = await procRepo.fetchProcurements(
        endpoint: ApiEndpoints.financeProcurement,
      );
      expect(refreshed.first.status, ProcurementStatus.verifikasiFinance);
    },
  );

  test(
    'Fresh Owner session surfaces backend DISETUJUI (Finance-verified) PO for Owner approval and persists finalization',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final apiClient = ApiClient(readToken: () => 'jwt-owner');
      final adapter = _MockDioAdapter((options, body) {
        if (options.path == ApiEndpoints.ownerProcurement &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': false,
            'message': 'Not Found',
          }, statusCode: 404);
        }
        if (options.path == ApiEndpoints.financeProcurement &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': [
              {
                'id_pengadaan': 88,
                'nomor_pengadaan': 'PGD/2026/12/0001',
                'status': 'DISETUJUI',
                'supplier': {
                  'id_supplier': 1,
                  'nama_supplier': 'PT Semen Nusantara',
                },
                'pengadaan_item': [
                  {
                    'id_pengadaan_item': 1,
                    'id_produk': 5,
                    'nama_produk': 'Kosen',
                    'satuan': 'unit',
                    'jumlah_diminta': 5,
                    'harga_satuan': 200000,
                  },
                ],
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.ownerProcurementDecide(88)) {
          return _jsonResponse({'success': false}, statusCode: 404);
        }
        if (options.path == ApiEndpoints.financeProcurementDecide(88)) {
          return _jsonResponse({
            'success': false,
            'message': 'Sudah diputuskan Finance.',
          }, statusCode: 422);
        }
        throw StateError('Unexpected: ${options.method} ${options.path}');
      });
      apiClient.dio.httpClientAdapter = adapter;

      final repo1 = ProcurementRepository(
        cashierRepository: CashierRepository(enableRemoteSync: false),
        apiClient: apiClient,
        prefs: prefs,
        enableRemoteSync: true,
      );
      final loaded1 = await repo1.fetchProcurements(
        endpoint: ApiEndpoints.ownerProcurement,
      );
      expect(loaded1.single.status, ProcurementStatus.verifikasiFinance);
      expect(repo1.isPendingOwnerApproval(loaded1.single), isTrue);

      final approved = await repo1.ownerApproveOrder(
        '88',
        approve: true,
        approverName: 'Hendra Owner',
      );
      expect(approved.status, ProcurementStatus.disetujui);

      // Simulate fresh login / restart with persisted SharedPreferences
      final repo2 = ProcurementRepository(
        cashierRepository: CashierRepository(enableRemoteSync: false),
        apiClient: apiClient,
        prefs: prefs,
        enableRemoteSync: true,
      );
      final loaded2 = await repo2.fetchProcurements(
        endpoint: ApiEndpoints.ownerProcurement,
      );
      expect(loaded2.single.status, ProcurementStatus.disetujui);
      expect(repo2.isPendingOwnerApproval(loaded2.single), isFalse);
    },
  );

  test(
    'PayrollModel and PayrollRepository integrate all 5 /finance/payroll and /user/payroll/history endpoints',
    () async {
      final apiClient = ApiClient(readToken: () => 'jwt-finance-payroll');
      var slipStatus = 'DRAFT';

      final adapter = _MockDioAdapter((options, body) {
        if (options.path == ApiEndpoints.users && options.method == 'GET') {
          return _jsonResponse({'success': true, 'data': []});
        }
        if (options.path == ApiEndpoints.financePayroll &&
            options.method == 'GET') {
          expect(options.queryParameters['periode_bulan'], 12);
          expect(options.queryParameters['periode_tahun'], 2026);
          return _jsonResponse({
            'success': true,
            'data': [
              {
                'id': 11,
                'nomor_slip': 'PAY-202612-0011',
                'user_id': 7,
                'user': {'name': 'Dedi Kurniawan', 'role': 'DRIVER'},
                'periode_bulan': 12,
                'periode_tahun': 2026,
                'gaji_pokok': '3500000.00',
                'total_insentif': '650000.00',
                'total_potongan': '50000.00',
                'gaji_bersih': '4100000.00',
                'status': slipStatus,
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.financePayrollGenerate &&
            options.method == 'POST') {
          expect(body['user_id'], 7);
          expect(body['periode_bulan'], 12);
          expect(body['periode_tahun'], 2026);
          expect(body['gaji_pokok'], 3500000);
          expect(body['total_potongan'], 50000);
          return _jsonResponse({
            'success': true,
            'data': {
              'id': 12,
              'nomor_slip': 'PAY-202612-0012',
              'user_id': 7,
              'nama_karyawan': 'Dedi Kurniawan',
              'role_karyawan': 'DRIVER',
              'periode_bulan': 12,
              'periode_tahun': 2026,
              'gaji_pokok': 3500000,
              'total_insentif': 250000,
              'total_potongan': 50000,
              'gaji_bersih': 3700000,
              'status': 'VERIFIKASI_FINANCE',
              'catatan': body['catatan'],
            },
          });
        }
        if (options.path == ApiEndpoints.financePayrollById(11) &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': {
              'id': 11,
              'nomor_slip': 'PAY-202612-0011',
              'user_id': 7,
              'nama_karyawan': 'Dedi Kurniawan',
              'role_karyawan': 'DRIVER',
              'periode_bulan': 12,
              'periode_tahun': 2026,
              'gaji_pokok': 3500000,
              'total_insentif': 650000,
              'total_potongan': 50000,
              'gaji_bersih': 4100000,
              'status': slipStatus,
              'rincian_insentif': [
                {'keterangan': 'Delivery INV-20261205-001', 'nominal': 400000},
                {'keterangan': 'Delivery INV-20261206-003', 'nominal': 250000},
              ],
            },
          });
        }
        if (options.path == ApiEndpoints.financePayrollPay(11) &&
            options.method == 'POST') {
          slipStatus = 'DIBAYAR';
          return _jsonResponse({
            'success': true,
            'data': {
              'id': 11,
              'nomor_slip': 'PAY-202612-0011',
              'user_id': 7,
              'nama_karyawan': 'Dedi Kurniawan',
              'role_karyawan': 'DRIVER',
              'periode_bulan': 12,
              'periode_tahun': 2026,
              'gaji_pokok': 3500000,
              'total_insentif': 650000,
              'total_potongan': 50000,
              'gaji_bersih': 4100000,
              'status': 'DIBAYAR',
              'tanggal_dibayar': '2026-12-07T14:00:00Z',
            },
          });
        }
        if (options.path == ApiEndpoints.userPayrollHistory &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': [
              {
                'id': 11,
                'nomor_slip': 'PAY-202612-0011',
                'user_id': 7,
                'nama_karyawan': 'Dedi Kurniawan',
                'role_karyawan': 'DRIVER',
                'periode_bulan': 12,
                'periode_tahun': 2026,
                'gaji_pokok': 3500000,
                'total_insentif': 650000,
                'total_potongan': 50000,
                'gaji_bersih': 4100000,
                'status': 'DIBAYAR',
              },
            ],
          });
        }
        throw StateError('Unexpected: ${options.method} ${options.path}');
      });
      apiClient.dio.httpClientAdapter = adapter;

      final authRepo = AuthRepository(
        apiClient: apiClient,
        enableRemoteSync: false,
      );
      final repo = PayrollRepository(
        authRepository: authRepo,
        apiClient: apiClient,
        enableRemoteSync: true,
      );

      final list = await repo.fetchPayrolls(month: 12, year: 2026);
      expect(list, hasLength(1));
      expect(list.first.nomorSlip, 'PAY-202612-0011');
      expect(list.first.gajiBersih, 4100000);
      expect(list.first.status, PayrollStatus.draft);

      final generated = await repo.generatePayroll(
        userId: 7,
        periodeBulan: 12,
        periodeTahun: 2026,
        gajiPokok: 3500000,
        totalPotongan: 50000,
        catatan: 'Gaji Desember',
      );
      expect(generated.nomorSlip, 'PAY-202612-0012');
      expect(generated.status, PayrollStatus.verifikasiFinance);

      final detailed = await repo.fetchPayrollDetail(11);
      expect(detailed.incentiveDetails, hasLength(2));
      expect(detailed.incentiveDetails.first.amount, 400000);

      final paid = await repo.payPayroll(11);
      expect(paid.status, PayrollStatus.dibayar);

      final myHistory = await repo.fetchMyPayrollHistory();
      expect(myHistory, hasLength(1));
      expect(myHistory.first.isPaid, isTrue);
    },
  );

  testWidgets(
    'PayrollScreen and DriverPayrollHistoryScreen render database-empty state without overflow on 360x800',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const DobrakMandiriApp(enableRemoteSync: false));
      await tester.pumpAndSettle();

      await _signInViaForm(tester, 'gudang@dobrakmandiri.id');
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      final mySlipItem = find.text('Slip Gaji Saya');
      await tester.ensureVisible(mySlipItem);
      await tester.tap(mySlipItem);
      await tester.pumpAndSettle();

      expect(find.text('Riwayat Slip Gaji Saya'), findsOneWidget);
      expect(
        find.text('Belum ada riwayat slip gaji untuk akun ini.'),
        findsOneWidget,
      );

      // Switch to Finance session and verify it does not show fabricated employee data.
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      final logoutBtn = find.text('Keluar dari ERP');
      await tester.ensureVisible(logoutBtn);
      await tester.tap(logoutBtn);
      await tester.pumpAndSettle();

      await _signInViaForm(tester, 'finance@dobrakmandiri.id');
      await tester.scrollUntilVisible(find.text('Kelola Payroll'), 200);
      await tester.tap(find.text('Kelola Payroll'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('payroll_generate_fab')),
        findsOneWidget,
      );
      expect(
        find.text('Belum ada slip gaji untuk filter ini.'),
        findsOneWidget,
      );
    },
  );

  test(
    'ProcurementRepository.getOrders does not throw RangeError after fetchSuppliers returns 1 supplier',
    () async {
      final apiClient = ApiClient(readToken: () => 'jwt-owner');
      apiClient.dio.httpClientAdapter = _MockDioAdapter((options, _) {
        if (options.path == ApiEndpoints.suppliers) {
          return _jsonResponse({
            'success': true,
            'data': [
              {'id_supplier': 1, 'nama_supplier': 'PT Tunggal'},
            ],
          });
        }
        throw StateError('Unexpected: ${options.path}');
      });

      final repo = ProcurementRepository(
        cashierRepository: CashierRepository(enableRemoteSync: false),
        apiClient: apiClient,
        enableRemoteSync: true,
      );
      await repo.fetchSuppliers();
      expect(repo.getSuppliers(), hasLength(1));
      expect(repo.getOrders(), hasLength(3));
    },
  );

  test(
    'Owner approval succeeds cleanly on legacy DISETUJUI row when /owner/pengadaan/{id}/putuskan returns 422 berstatus Disetujui',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final apiClient = ApiClient(readToken: () => 'jwt-owner');
      var ownerDecideCalls = 0;

      apiClient.dio.httpClientAdapter = _MockDioAdapter((options, _) {
        if (options.path == ApiEndpoints.ownerProcurement &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': [
              {
                'id_pengadaan': 1,
                'nomor_pengadaan': 'PGD/2026/12/0001',
                'status': 'DISETUJUI',
                'supplier': {
                  'id_supplier': 1,
                  'nama_supplier': 'PT Semen Nusantara Abadi',
                },
                'pengadaan_item': [
                  {
                    'id_pengadaan_item': 1,
                    'id_produk': 1,
                    'nama_produk': 'Kosen',
                    'satuan': 'unit',
                    'jumlah_diminta': 5,
                    'harga_satuan': 200000,
                  },
                ],
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.ownerProcurementDecide(1)) {
          ownerDecideCalls++;
          return _jsonResponse({
            'success': false,
            'message':
                'Pengadaan berstatus Disetujui tidak dapat diputuskan pada tahap ini (harus VERIFIKASI_FINANCE).',
          }, statusCode: 422);
        }
        throw StateError('Unexpected: ${options.method} ${options.path}');
      });

      final repo = ProcurementRepository(
        cashierRepository: CashierRepository(enableRemoteSync: false),
        apiClient: apiClient,
        prefs: prefs,
        enableRemoteSync: true,
      );
      await repo.fetchProcurements(endpoint: ApiEndpoints.ownerProcurement);
      final approved = await repo.ownerApproveOrder(
        '1',
        approve: true,
        approverName: 'Owner',
      );
      expect(approved.status, ProcurementStatus.disetujui);
      expect(ownerDecideCalls, 1);
    },
  );

  test(
    'receiveGoods falls back cleanly when backend requires items[] or top-level scalar jumlah_diterima',
    () async {
      final apiClient = ApiClient(readToken: () => 'jwt-gudang');
      var receiveCalls = 0;

      apiClient.dio.httpClientAdapter = _MockDioAdapter((options, body) {
        if (options.path == ApiEndpoints.procurement &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': [
              {
                'id_pengadaan': 10,
                'nomor_pengadaan': 'PGD/2026/12/0001',
                'status': 'DISETUJUI',
                'disetujui_finance_oleh': 2,
                'disetujui_owner_oleh': 5,
                'supplier': {'id_supplier': 1, 'nama_supplier': 'PT Semen'},
                'pengadaan_item': [
                  {
                    'id_pengadaan_item': 3,
                    'id_produk': 5,
                    'nama_produk': 'Besi 4 mm',
                    'satuan': 'unit',
                    'jumlah_diminta': 20,
                    'harga_satuan': 4800,
                  },
                ],
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.procurementReceive(10) &&
            options.method == 'POST') {
          receiveCalls++;
          final hasItemArray =
              (body['item'] is List && (body['item'] as List).isNotEmpty) ||
              (body['barang'] is List && (body['barang'] as List).isNotEmpty);
          if (!hasItemArray) {
            return _jsonResponse({
              'success': false,
              'message': 'Data yang dikirim tidak valid.',
              'errors': {
                'barang': ['Minimal satu barang wajib diisi.'],
              },
            }, statusCode: 422);
          }
          if (!body.containsKey('jumlah_diterima')) {
            return _jsonResponse({
              'success': false,
              'message': 'Data yang dikirim tidak valid.',
              'errors': {
                'jumlah_diterima': ['Jumlah diterima wajib diisi.'],
              },
            }, statusCode: 422);
          }
          expect(body['tanggal_penerimaan'], matches(r'^\d{4}-\d{2}-\d{2}$'));
          expect(body['nomor_surat_jalan'], 'SJ-TEST-01');
          expect(body['jumlah_diterima'], 20);
          final firstItem = (body['item'] as List).first as Map;
          expect(firstItem['jumlah'], 20);
          expect(firstItem['jumlah_diterima'], 20);
          expect(firstItem['harga_modal'], 4800);
          return _jsonResponse({'success': true, 'data': {}});
        }
        throw StateError('Unexpected: ${options.method} ${options.path}');
      });

      final repo = ProcurementRepository(
        cashierRepository: CashierRepository(enableRemoteSync: false),
        apiClient: apiClient,
        enableRemoteSync: true,
      );
      await repo.fetchProcurements(endpoint: ApiEndpoints.procurement);
      final received = await repo.receiveGoods(
        '10',
        receiverName: 'Petugas Gudang',
        deliveryNote: 'SJ-TEST-01',
      );
      expect(received.status, ProcurementStatus.selesaiDiterima);
      expect(received.items.single.jumlahDiterima, 20);
      expect(receiveCalls, 1);
    },
  );

  test(
    'receiveGoods preserves meaningful validation error instead of fallback missing-items error',
    () async {
      final apiClient = ApiClient(readToken: () => 'jwt-gudang');
      apiClient.dio.httpClientAdapter = _MockDioAdapter((options, body) {
        if (options.path == ApiEndpoints.procurement &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': [
              {
                'id_pengadaan': 10,
                'nomor_pengadaan': 'PGD/2026/12/0001',
                'status': 'DISETUJUI',
                'supplier': {'id_supplier': 1, 'nama_supplier': 'PT Semen'},
                'pengadaan_item': [
                  {
                    'id_pengadaan_item': 3,
                    'id_produk': 5,
                    'nama_produk': 'Besi 4 mm',
                    'satuan': 'unit',
                    'jumlah_diminta': 20,
                    'harga_satuan': 4800,
                  },
                ],
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.procurementReceive(10) &&
            options.method == 'POST') {
          final map = body ?? const <String, dynamic>{};
          if (!map.containsKey('item')) {
            return _jsonResponse({
              'success': false,
              'message': 'Data yang dikirim tidak valid.',
              'errors': {
                'item': ['Minimal satu barang wajib diisi.'],
              },
            }, statusCode: 422);
          }
          return _jsonResponse({
            'success': false,
            'message': 'Data yang dikirim tidak valid.',
            'errors': {
              'tanggal_penerimaan': ['Tanggal penerimaan tidak valid.'],
            },
          }, statusCode: 422);
        }
        throw StateError('Unexpected: ${options.method} ${options.path}');
      });

      final repo = ProcurementRepository(
        cashierRepository: CashierRepository(enableRemoteSync: false),
        apiClient: apiClient,
        enableRemoteSync: true,
      );
      await repo.fetchProcurements(endpoint: ApiEndpoints.procurement);
      expect(
        () => repo.receiveGoods('10', receiverName: 'Petugas Gudang'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.detailedMessage,
            'detailedMessage',
            contains('Tanggal penerimaan tidak valid.'),
          ),
        ),
      );
    },
  );

  testWidgets(
    'Gudang Goods Receipt confirmation dialog submits without quantity inputs on 360x800',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(const DobrakMandiriApp(enableRemoteSync: false));
      await tester.pumpAndSettle();

      await _signInViaForm(tester, 'gudang@dobrakmandiri.id');
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pengadaan Barang (PO)'));
      await tester.pumpAndSettle();

      final grButton = find.byKey(const ValueKey('goods_receipt_PO-003'));
      await tester.scrollUntilVisible(
        grButton,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(grButton);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('goods_receipt_qty_POI-3')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey('goods_receipt_confirm_button')),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Goods Receipt selesai untuk PO-20261204-009. Stok gudang diperbarui!',
        ),
        findsOneWidget,
      );
    },
  );

  test(
    'receiveGoods auto-posts DRAFT penerimaan via /posting and refresh stays Selesai Diterima when /sisa is 0',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final apiClient = ApiClient(readToken: () => 'jwt-gudang');
      var receiptCreated = 0;
      var receiptPosted = 0;

      apiClient.dio.httpClientAdapter = _MockDioAdapter((options, body) {
        if (options.path == ApiEndpoints.procurement &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': [
              {
                'id_pengadaan': 10,
                'nomor_pengadaan': 'PGD/2026/12/0001',
                'status': 'DISETUJUI',
                'disetujui_finance_oleh': 2,
                'disetujui_owner_oleh': 5,
                'supplier': {'id_supplier': 1, 'nama_supplier': 'PT Semen'},
                'pengadaan_item': [
                  {
                    'id_pengadaan_item': 3,
                    'id_produk': 5,
                    'nama_produk': 'Besi 4 mm',
                    'satuan': 'unit',
                    'jumlah_diminta': 20,
                    'harga_satuan': 4800,
                  },
                ],
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.procurementById(10) &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': {'id_pengadaan': 10, 'penerimaan': []},
          });
        }
        if (options.path == ApiEndpoints.procurementReceipts &&
            options.method == 'GET') {
          return _jsonResponse({'success': true, 'data': []});
        }
        if (options.path == ApiEndpoints.procurementReceive(10) &&
            options.method == 'POST') {
          receiptCreated++;
          return _jsonResponse({
            'success': true,
            'data': {
              'id_penerimaan': 77,
              'id_pengadaan': 10,
              'status': 'DRAFT',
              'posted_at': null,
            },
          }, statusCode: 201);
        }
        if (options.path == ApiEndpoints.postProcurementReceipt(77) &&
            options.method == 'POST') {
          receiptPosted++;
          return _jsonResponse({
            'success': true,
            'data': {
              'id_penerimaan': 77,
              'status': 'POSTED',
              'posted_at': '2026-12-07T22:20:00Z',
            },
          });
        }
        if (options.path == ApiEndpoints.procurementRemaining(10) &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': receiptPosted > 0
                ? {'sisa': 0, 'total_diterima': 20}
                : {'sisa': 20, 'total_diterima': 0},
          });
        }
        throw StateError('Unexpected: ${options.method} ${options.path}');
      });

      final repo = ProcurementRepository(
        cashierRepository: CashierRepository(enableRemoteSync: false),
        apiClient: apiClient,
        prefs: prefs,
        enableRemoteSync: true,
      );
      await repo.fetchProcurements(endpoint: ApiEndpoints.procurement);
      final received = await repo.receiveGoods(
        '10',
        receiverName: 'Petugas Gudang',
      );
      expect(receiptCreated, 1);
      expect(receiptPosted, 1);
      expect(received.status, ProcurementStatus.selesaiDiterima);

      final refreshed = await repo.fetchProcurements(
        endpoint: ApiEndpoints.procurement,
      );
      expect(refreshed.single.status, ProcurementStatus.selesaiDiterima);
    },
  );

  test(
    'receiveGoods posts existing DRAFT penerimaan instead of creating a duplicate draft',
    () async {
      final apiClient = ApiClient(readToken: () => 'jwt-gudang');
      var createCalls = 0;
      var postCalls = 0;

      apiClient.dio.httpClientAdapter = _MockDioAdapter((options, body) {
        if (options.path == ApiEndpoints.procurement &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': [
              {
                'id_pengadaan': 11,
                'nomor_pengadaan': 'PGD/2026/12/0002',
                'status': 'DISETUJUI',
                'supplier': {'id_supplier': 1, 'nama_supplier': 'PT Semen'},
                'pengadaan_item': [
                  {
                    'id_pengadaan_item': 4,
                    'id_produk': 5,
                    'nama_produk': 'Besi 4 mm',
                    'satuan': 'unit',
                    'jumlah_diminta': 10,
                    'harga_satuan': 4800,
                  },
                ],
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.procurementById(11) &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': {
              'id_pengadaan': 11,
              'penerimaan': [
                {
                  'id_penerimaan': 88,
                  'id_pengadaan': 11,
                  'status': 'DRAFT',
                  'posted_at': null,
                },
              ],
            },
          });
        }
        if (options.path == ApiEndpoints.procurementRemaining(11) &&
            options.method == 'GET') {
          return _jsonResponse({
            'success': true,
            'data': {'sisa': 10, 'total_diterima': 0},
          });
        }
        if (options.path == ApiEndpoints.procurementReceive(11) &&
            options.method == 'POST') {
          createCalls++;
          return _jsonResponse({'success': true, 'data': {}});
        }
        if (options.path == ApiEndpoints.postProcurementReceipt(88) &&
            options.method == 'POST') {
          postCalls++;
          return _jsonResponse({
            'success': true,
            'data': {
              'id_penerimaan': 88,
              'status': 'POSTED',
              'posted_at': '2026-12-07T22:25:00Z',
            },
          });
        }
        throw StateError('Unexpected: ${options.method} ${options.path}');
      });

      final repo = ProcurementRepository(
        cashierRepository: CashierRepository(enableRemoteSync: false),
        apiClient: apiClient,
        enableRemoteSync: true,
      );
      await repo.fetchProcurements(endpoint: ApiEndpoints.procurement);
      final received = await repo.receiveGoods(
        '11',
        receiverName: 'Petugas Gudang',
      );
      expect(createCalls, 0);
      expect(postCalls, 1);
      expect(received.status, ProcurementStatus.selesaiDiterima);
    },
  );

  test(
    'AppPalette Light and Dark tokens satisfy WCAG AA 4.5:1 text and 3.0:1 control contrast',
    () {
      double contrastRatio(Color a, Color b) {
        final la = a.computeLuminance();
        final lb = b.computeLuminance();
        final lighter = la > lb ? la : lb;
        final darker = la > lb ? lb : la;
        return (lighter + 0.05) / (darker + 0.05);
      }

      for (final palette in [AppPalette.light, AppPalette.dark]) {
        expect(
          contrastRatio(palette.onPrimary, palette.primary),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrastRatio(palette.onDanger, palette.danger),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrastRatio(palette.onSuccess, palette.success),
          greaterThanOrEqualTo(4.5),
        );
        for (final bg in [
          palette.background,
          palette.surface,
          palette.surfaceMuted,
        ]) {
          expect(
            contrastRatio(palette.textPrimary, bg),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrastRatio(palette.textSecondary, bg),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrastRatio(palette.textMuted, bg),
            greaterThanOrEqualTo(4.5),
          );
        }
        expect(
          contrastRatio(palette.controlBorder, palette.surface),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          contrastRatio(
            palette.primary,
            Color.alphaBlend(palette.primarySoft, palette.surface),
          ),
          greaterThanOrEqualTo(4.5),
        );
      }
    },
  );

  testWidgets(
    'Multi-role screens hold up in Dark Mode and 200% text scale on 360x800 mobile viewport',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      await tester.pumpWidget(const DobrakMandiriApp(enableRemoteSync: false));
      await tester.pumpAndSettle();

      // Toggle Dark Mode on LoginScreen
      await tester.tap(find.byKey(const ValueKey('theme_toggle_button')));
      await tester.pumpAndSettle();

      // Sign in as Owner and navigate across Owner, Kasir, Gudang, and Finance modules via grouped drawer
      await _signInViaForm(tester, 'owner@dobrakmandiri.id');
      expect(find.text('Owner Executive Dashboard'), findsOneWidget);

      Future<void> openViaDrawer(String menuTitle) async {
        await tester.tap(find.byIcon(Icons.menu));
        await tester.pumpAndSettle();
        final item = find.text(menuTitle);
        await tester.scrollUntilVisible(
          item,
          120,
          scrollable: find.descendant(
            of: find.byType(Drawer),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.ensureVisible(item);
        await tester.pumpAndSettle();
        await tester.tap(item);
        await tester.pumpAndSettle();
      }

      await openViaDrawer('Kasir POS Checkout');
      expect(find.text('Kasir POS • TB. Dobrak Mandiri'), findsOneWidget);

      await openViaDrawer('Stock Opname Gudang');
      expect(find.text('Stock Opname Gudang'), findsOneWidget);

      await openViaDrawer('Laporan Laba Rugi');
      expect(find.text('Laporan Laba Rugi (P&L)'), findsOneWidget);

      await openViaDrawer('Pengeluaran Operasional');
      expect(find.text('Catat Pengeluaran Operasional'), findsOneWidget);

      await openViaDrawer('Manajemen User & RBAC');
      expect(find.text('Manajemen User & RBAC'), findsOneWidget);
    },
  );
}
