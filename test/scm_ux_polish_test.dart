import 'dart:async';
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
import 'package:stelliform_mobile/features/cashier/data/cashier_repository.dart';
import 'package:stelliform_mobile/features/scm/controllers/procurement_controller.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';
import 'package:stelliform_mobile/features/scm/data/procurement_repository.dart';
import 'package:stelliform_mobile/features/scm/data/scm_models.dart';
import 'package:stelliform_mobile/features/scm/data/scm_repository.dart';
import 'package:stelliform_mobile/features/scm/presentation/screens/delivery_dispatch_screen.dart';
import 'package:stelliform_mobile/features/scm/presentation/screens/procurement_screen.dart';
import 'package:stelliform_mobile/features/scm/presentation/screens/stock_opname_screen.dart';

class _ScmTestAdapter implements HttpClientAdapter {
  _ScmTestAdapter(this.handler);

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

ResponseBody _jsonResponse(Map<String, dynamic> body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  testWidgets(
    'DeliveryDispatchScreen keeps Semua (N) count stable when switching status filter',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthController(
        repository: AuthRepository(enableRemoteSync: false),
      );
      await tester.runAsync(
        () => auth.login(
          email: 'gudang@dobrakmandiri.id',
          password: 'password123',
        ),
      );

      final client = ApiClient(
        readToken: () => 'test-token',
        httpClientAdapter: _ScmTestAdapter((options) async {
          if (options.path == ApiEndpoints.deliveries) {
            final status = options.queryParameters['status'];
            if (status == 'MENUNGGU_KURIR') {
              return _jsonResponse({'success': true, 'data': []});
            }
            return _jsonResponse({
              'success': true,
              'data': [
                {
                  'id_pengiriman': 1,
                  'nomor_pengiriman': 'DLV-001',
                  'nama_penerima': 'Bapak A',
                  'alamat_tujuan': 'Jl. A',
                  'status': 'DALAM_PERJALANAN',
                },
                {
                  'id_pengiriman': 2,
                  'nomor_pengiriman': 'DLV-002',
                  'nama_penerima': 'Bapak B',
                  'alamat_tujuan': 'Jl. B',
                  'status': 'DELIVERED',
                },
              ],
            });
          }
          return _jsonResponse({'success': true, 'data': []});
        }),
      );

      final scm = ScmController(
        repository: ScmRepository(
          cashierRepository: CashierRepository(enableRemoteSync: false),
          apiClient: client,
          enableRemoteSync: true,
        ),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeController()),
            ChangeNotifierProvider<AuthController>.value(value: auth),
            ChangeNotifierProvider<ScmController>.value(value: scm),
          ],
          child: const MaterialApp(home: DeliveryDispatchScreen()),
        ),
      );
      await tester.runAsync(
        () => scm.loadWarehouseData(
          includeInventory: false,
          includeOpname: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Semua (2)'), findsOneWidget);
      expect(find.text(DeliveryStatus.pending.label), findsOneWidget);

      await tester.tap(find.text(DeliveryStatus.pending.label));
      await tester.pumpAndSettle();

      expect(scm.deliveries, isEmpty);
      expect(find.text('Semua (2)'), findsOneWidget);
      expect(find.text('Semua (0)'), findsNothing);
    },
  );

  testWidgets(
    'StockOpnameScreen renders dynamic category pills and 10-item pagination without overflow',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final auth = AuthController(
        repository: AuthRepository(enableRemoteSync: false),
      );
      await tester.runAsync(
        () => auth.login(
          email: 'gudang@dobrakmandiri.id',
          password: 'password123',
        ),
      );

      final productsJson = List.generate(
        12,
        (i) => {
          'id_produk': i + 1,
          'kode_sku': 'SKU-${i + 1}',
          'nama_produk': 'Material Uji ${i + 1}',
          'satuan': 'Sak',
          'stok_tersedia': 50,
          'stok_minimum': 10,
          'harga_jual': 50000,
          'kategori': {
            'nama_kategori': i < 11 ? 'Semen & Mortar' : 'Pasir & Batu',
          },
        },
      );

      final client = ApiClient(
        readToken: () => 'test-token',
        httpClientAdapter: _ScmTestAdapter((options) async {
          if (options.path == ApiEndpoints.products) {
            return _jsonResponse({'success': true, 'data': productsJson});
          }
          if (options.path == ApiEndpoints.categories) {
            return _jsonResponse({
              'success': true,
              'data': [
                {'nama_kategori': 'Semen & Mortar'},
                {'nama_kategori': 'Pasir & Batu'},
              ],
            });
          }
          return _jsonResponse({'success': true, 'data': []});
        }),
      );

      final cashierRepo = CashierRepository(
        apiClient: client,
        enableRemoteSync: true,
      );
      final scm = ScmController(
        repository: ScmRepository(
          cashierRepository: cashierRepo,
          apiClient: client,
          enableRemoteSync: true,
        ),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeController()),
            ChangeNotifierProvider<AuthController>.value(value: auth),
            ChangeNotifierProvider<ScmController>.value(value: scm),
          ],
          child: const MaterialApp(home: StockOpnameScreen()),
        ),
      );
      await tester.runAsync(
        () => scm.loadWarehouseData(includeDeliveries: false),
      );
      await tester.pumpAndSettle();

      expect(find.text('Semua'), findsOneWidget);
      expect(find.text('Semen & Mortar'), findsOneWidget);
      expect(find.text('Pasir & Batu'), findsOneWidget);
      expect(find.text('Material Uji 1'), findsOneWidget);
      expect(find.text('Material Uji 11'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Halaman 1 dari 2'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Halaman 1 dari 2'), findsOneWidget);

      final nextBtn = find.byKey(const ValueKey('stock_next_page_button'));
      await tester.ensureVisible(nextBtn);
      await tester.tap(nextBtn);
      await tester.pumpAndSettle();

      expect(find.text('Halaman 2 dari 2'), findsOneWidget);
      expect(find.text('Material Uji 11'), findsOneWidget);

      final pasirChip = find.text('Pasir & Batu');
      await tester.ensureVisible(pasirChip);
      await tester.tap(pasirChip);
      await tester.pumpAndSettle();

      expect(find.text('Halaman 1 dari 1'), findsOneWidget);
      expect(find.text('Material Uji 12'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ProcurementScreen resets supplier & product after add and shows loading on submit',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthController(
        repository: AuthRepository(enableRemoteSync: false),
      );
      await tester.runAsync(
        () => auth.login(
          email: 'gudang@dobrakmandiri.id',
          password: 'password123',
        ),
      );

      final submitCompleter = Completer<ResponseBody>();
      final client = ApiClient(
        readToken: () => 'test-token',
        httpClientAdapter: _ScmTestAdapter((options) async {
          if (options.path == ApiEndpoints.procurement &&
              options.method == 'POST') {
            return submitCompleter.future;
          }
          if (options.path == ApiEndpoints.suppliers) {
            return _jsonResponse({
              'success': true,
              'data': [
                {
                  'id_supplier': 1,
                  'nama_supplier': 'PT Semen Jaya',
                  'kontak_person': 'Budi',
                  'telepon': '08123',
                  'alamat': 'Bekasi',
                  'is_active': true,
                },
              ],
            });
          }
          return _jsonResponse({'success': true, 'data': []});
        }),
      );

      final cashierRepo = CashierRepository(enableRemoteSync: false);
      final scm = ScmController(
        repository: ScmRepository(
          cashierRepository: cashierRepo,
          enableRemoteSync: false,
        ),
      );
      final procurement = ProcurementController(
        repository: ProcurementRepository(
          cashierRepository: cashierRepo,
          apiClient: client,
          enableRemoteSync: true,
        ),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeController()),
            ChangeNotifierProvider<AuthController>.value(value: auth),
            ChangeNotifierProvider<ScmController>.value(value: scm),
            ChangeNotifierProvider<ProcurementController>.value(
              value: procurement,
            ),
          ],
          child: const MaterialApp(home: ProcurementScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('gudang_new_po_fab')));
      await tester.pumpAndSettle();

      // Select supplier
      await tester.tap(find.byKey(const ValueKey('po_supplier_empty')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PT Semen Jaya').last);
      await tester.pumpAndSettle();

      // Select product
      await tester.tap(find.byKey(const ValueKey('po_product_empty')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Semen Tiga Roda').last);
      await tester.pumpAndSettle();

      // Enter qty
      await tester.enterText(find.byType(TextFormField).first, '10');
      await tester.pumpAndSettle();

      // Add item
      await tester.tap(find.byKey(const ValueKey('po_add_item_button')));
      await tester.pumpAndSettle();

      // Supplier & product dropdowns are reset (empty state keys present)
      expect(find.byKey(const ValueKey('po_supplier_empty')), findsOneWidget);
      expect(find.byKey(const ValueKey('po_product_empty')), findsOneWidget);
      expect(find.text('Supplier: PT Semen Jaya'), findsOneWidget);

      // Submit PO and verify loading indicator
      final submitBtn = find.byKey(const ValueKey('po_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pump();

      expect(
        find.descendant(
          of: submitBtn,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );

      submitCompleter.complete(
        _jsonResponse({
          'success': true,
          'data': {
            'id_pengadaan': 99,
            'nomor_pengadaan': 'PO-2026-099',
            'id_supplier': 1,
            'status': 'DIAJUKAN',
            'item': [],
          },
        }),
      );
      await tester.pumpAndSettle();
    },
  );
}
