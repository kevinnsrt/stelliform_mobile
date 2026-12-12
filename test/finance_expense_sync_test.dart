import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_repository.dart';
import 'package:stelliform_mobile/features/finance/controllers/finance_controller.dart';
import 'package:stelliform_mobile/features/finance/data/finance_models.dart';
import 'package:stelliform_mobile/features/finance/data/finance_repository.dart';

class _FinanceTestAdapter implements HttpClientAdapter {
  _FinanceTestAdapter(this.handler);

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
    'FinanceController syncs /finance/pengeluaran CRUD and real operatingExpenses in P&L',
    () async {
      final serverExpenses = <Map<String, dynamic>>[];

      final client = ApiClient(
        readToken: () => 'token',
        httpClientAdapter: _FinanceTestAdapter((options) async {
          if (options.path == ApiEndpoints.financeExpenses &&
              options.method == 'POST') {
            final item = {
              'id': 10,
              'tanggal': options.data['tanggal'],
              'kategori': options.data['kategori'],
              'deskripsi': options.data['deskripsi'],
              'keterangan': options.data['keterangan'],
              'nominal': options.data['nominal'],
              'pencatat': {'id': 5, 'name': 'Nadia Finance'},
            };
            serverExpenses.add(item);
            return _json({'success': true, 'data': item}, statusCode: 201);
          }
          if (options.path == ApiEndpoints.financeExpenses &&
              options.method == 'GET') {
            final total = serverExpenses.fold<double>(
              0,
              (s, e) => s + (e['nominal'] as num).toDouble(),
            );
            return _json({
              'success': true,
              'data': {
                'items': serverExpenses,
                'total_nominal': total,
                'jumlah': serverExpenses.length,
              },
            });
          }
          if (options.path == ApiEndpoints.financeExpenseById('10') &&
              options.method == 'DELETE') {
            serverExpenses.clear();
            return _json({'success': true, 'data': null});
          }
          if (options.path == ApiEndpoints.financeRevenue) {
            return _json({
              'success': true,
              'data': {'omzet': 5000000, 'jumlah_transaksi': 12},
            });
          }
          if (options.path == ApiEndpoints.financeGrossProfit) {
            final op = serverExpenses.fold<double>(
              0,
              (s, e) => s + (e['nominal'] as num).toDouble(),
            );
            return _json({
              'success': true,
              'data': {
                'hpp': 3000000,
                'pengeluaran_operasional': op,
                'hpp_cakupan': 100.0,
                'hpp_lengkap': true,
              },
            });
          }
          if (options.path == ApiEndpoints.financeDashboard) {
            return _json({
              'success': true,
              'data': {
                'piutang_berjalan': {'nilai': 250000},
              },
            });
          }
          return _json({'success': true, 'data': []});
        }),
      );

      final repo = FinanceRepository(
        cashierRepository: CashierRepository(enableRemoteSync: false),
        apiClient: client,
        enableRemoteSync: true,
      );
      final controller = FinanceController(repository: repo);

      await controller.loadFinanceData();
      expect(controller.expenses, isEmpty);
      expect(controller.pnlSummary.operatingExpenses, 0);
      expect(controller.pnlSummary.netProfit, 2000000);

      final added = await controller.submitExpense(
        title: 'Solar Armada',
        category: ExpenseCategory.fuelAndFleet,
        amount: 450000,
        recordedBy: 'Nadia Finance',
        notes: 'Full tank',
      );
      expect(added, isTrue);
      expect(controller.expenses, hasLength(1));
      expect(controller.expenses.first.id, '10');
      expect(controller.pnlSummary.operatingExpenses, 450000);
      expect(controller.pnlSummary.netProfit, 1550000);

      final deleted = await controller.deleteExpense('10');
      expect(deleted, isTrue);
      expect(controller.expenses, isEmpty);
      expect(controller.pnlSummary.operatingExpenses, 0);
      expect(controller.pnlSummary.netProfit, 2000000);
    },
  );
}
