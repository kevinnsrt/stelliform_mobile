import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/features/auth/data/auth_repository.dart';
import 'package:stelliform_mobile/features/finance/data/models/payroll_model.dart';
import 'package:stelliform_mobile/features/finance/data/payroll_repository.dart';

class _PayrollApiAdapter implements HttpClientAdapter {
  _PayrollApiAdapter({this.body});

  final Map<String, dynamic>? body;
  final requests = <RequestOptions>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.path == ApiEndpoints.payrollEmployees) {
      return _response(
        body ??
            {
              'success': true,
              'data': {
                'available_roles': ['GUDANG', 'OWNER'],
                'data': [
                  {
                    'id': 42,
                    'name': 'Petugas Gudang',
                    'email': 'gudang@example.test',
                    'role': 'GUDANG',
                    'jumlah_aktivitas': 2,
                    'jumlah_pengantaran': 2,
                    'total_insentif': 50000,
                  },
                ],
              },
            },
      );
    }
    throw StateError('Unexpected ${options.method} ${options.path}');
  }

  ResponseBody _response(Map<String, dynamic> body, {int statusCode = 200}) =>
      ResponseBody.fromString(
        jsonEncode(body),
        statusCode,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
}

void main() {
  test('PayrollEmployeeModel maps API employee and delivery aggregates', () {
    final employee = PayrollEmployeeModel.fromJson({
      'id': 42,
      'name': 'Driver Test',
      'email': 'driver@example.test',
      'phone': '08123456789',
      'role': 'DRIVER',
      'gaji_pokok': '3500000.00',
      'jumlah_pengantaran': 7,
      'total_insentif': '175000.00',
      'status_penggajian': 'DRAFT',
      'payroll': {
        'id': 10,
        'nomor_slip': 'PAY-202612-0010',
        'user_id': 42,
        'periode_bulan': 12,
        'periode_tahun': 2026,
        'gaji_pokok': '3500000.00',
        'total_insentif': '175000.00',
        'total_potongan': '0.00',
        'gaji_bersih': '3675000.00',
        'status': 'DRAFT',
      },
    });

    expect(employee.id, 42);
    expect(employee.role, 'DRIVER');
    expect(employee.jumlahPengantaran, 7);
    expect(employee.totalInsentif, 175000);
    expect(employee.payroll?.nomorSlip, 'PAY-202612-0010');
  });

  test(
    'employee picker reads roles and users from payroll directory endpoint',
    () async {
      final adapter = _PayrollApiAdapter();
      final client = ApiClient(
        readToken: () => 'token',
        httpClientAdapter: adapter,
      );
      final repository = PayrollRepository(
        authRepository: AuthRepository(enableRemoteSync: false),
        apiClient: client,
      );

      final directory = await repository.fetchPayrollEmployees(
        role: 'GUDANG',
        bulan: 12,
        tahun: 2026,
      );

      expect(adapter.requests.map((request) => request.path), [
        ApiEndpoints.payrollEmployees,
      ]);
      expect(adapter.requests.single.queryParameters, {
        'role': 'GUDANG',
        'bulan': 12,
        'tahun': 2026,
      });
      expect(directory.availableRoles, ['GUDANG', 'OWNER']);
      expect(directory.employees.single.id, 42);
      expect(directory.employees.single.role, 'GUDANG');
      expect(directory.employees.single.totalInsentif, 50000);
    },
  );

  test('PayrollEmployeeModel accepts id_user/nama and nested role objects', () {
    final employee = PayrollEmployeeModel.fromJson({
      'id_user': 77,
      'nama_lengkap': 'Budi Gudang',
      'role': {'value': 'GUDANG'},
      'telepon': '08123',
      'jumlah_aktivitas': '4',
      'insentif': '12000',
    });

    expect(employee.id, 77);
    expect(employee.name, 'Budi Gudang');
    expect(employee.role, 'GUDANG');
    expect(employee.phone, '08123');
    expect(employee.jumlahPengantaran, 4);
    expect(employee.totalInsentif, 12000);
  });

  test(
    'employee picker derives roles from users when available_roles is absent',
    () async {
      final adapter = _PayrollApiAdapter(
        body: {
          'success': true,
          'data': {
            'users': [
              {
                'id_user': 88,
                'nama': 'Sari Kasir',
                'role': 'KASIR',
                'jumlah_pengantaran': 0,
                'total_insentif': 0,
              },
            ],
          },
        },
      );
      final client = ApiClient(
        readToken: () => 'token',
        httpClientAdapter: adapter,
      );
      final repository = PayrollRepository(
        authRepository: AuthRepository(enableRemoteSync: false),
        apiClient: client,
      );

      final directory = await repository.fetchPayrollEmployees(
        role: 'Semua',
        bulan: 12,
        tahun: 2026,
      );

      expect(adapter.requests.single.queryParameters, {
        'bulan': 12,
        'tahun': 2026,
      });
      expect(directory.availableRoles, ['KASIR']);
      expect(directory.employees.single.id, 88);
      expect(directory.employees.single.name, 'Sari Kasir');
    },
  );
}
