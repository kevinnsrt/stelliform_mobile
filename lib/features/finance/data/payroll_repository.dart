import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/auth/data/auth_repository.dart';
import 'package:stelliform_mobile/features/finance/data/models/payroll_model.dart';

/// Repository synchronizing employee & driver payroll slips with
/// `/api/v1/finance/payroll*` and `/api/v1/user/payroll/history`.
class PayrollRepository {
  /// Creates a [PayrollRepository].
  PayrollRepository({
    required AuthRepository authRepository,
    ApiClient? apiClient,
    this.enableRemoteSync = true,
  }) : _authRepository = authRepository,
       _apiClient = apiClient;

  final AuthRepository _authRepository;
  final ApiClient? _apiClient;

  /// Whether payroll reads and mutations call the remote Laravel REST API.
  final bool enableRemoteSync;

  final List<PayrollModel> _payrolls = [
    PayrollModel(
      id: 1,
      nomorSlip: 'PAY-202611-0001',
      userId: 1,
      namaKaryawan: 'Siti Rahayu',
      roleKaryawan: 'KASIR',
      periodeBulan: 11,
      periodeTahun: 2026,
      gajiPokok: 3800000,
      totalInsentif: 350000,
      totalPotongan: 0,
      gajiBersih: 4150000,
      status: PayrollStatus.dibayar,
      tanggalDibayar: DateTime(2026, 11, 25, 10, 0),
    ),
    const PayrollModel(
      id: 2,
      nomorSlip: 'PAY-202611-0002',
      userId: 2,
      namaKaryawan: 'Budi Santoso',
      roleKaryawan: 'GUDANG',
      periodeBulan: 11,
      periodeTahun: 2026,
      gajiPokok: 3600000,
      totalInsentif: 450000,
      totalPotongan: 150000,
      gajiBersih: 3900000,
      status: PayrollStatus.verifikasiFinance,
      catatan: 'Potongan kasbon operasional 150rb',
    ),
    const PayrollModel(
      id: 3,
      nomorSlip: 'PAY-202611-0003',
      userId: 3,
      namaKaryawan: 'Dedi Kurniawan',
      roleKaryawan: 'DRIVER',
      periodeBulan: 11,
      periodeTahun: 2026,
      gajiPokok: 3500000,
      totalInsentif: 700000,
      totalPotongan: 0,
      gajiBersih: 4200000,
      status: PayrollStatus.draft,
      catatan: 'Termasuk bonus 18 pengantaran selesai POD',
      incentiveDetails: [
        PayrollIncentiveItem(
          title: 'Pengantaran INV-20261126-001',
          subtitle: 'CV. Karya Mandiri Kontraktor',
          amount: 450000,
        ),
        PayrollIncentiveItem(
          title: 'Pengantaran INV-20261125-019',
          subtitle: 'Bapak Hendro Susilo',
          amount: 250000,
        ),
      ],
    ),
    PayrollModel(
      id: 4,
      nomorSlip: 'PAY-202611-0004',
      userId: 4,
      namaKaryawan: 'Nadia Permata',
      roleKaryawan: 'FINANCE',
      periodeBulan: 11,
      periodeTahun: 2026,
      gajiPokok: 4500000,
      totalInsentif: 200000,
      totalPotongan: 0,
      gajiBersih: 4700000,
      status: PayrollStatus.dibayar,
      tanggalDibayar: DateTime(2026, 11, 25, 10, 5),
    ),
  ];

  List<PayrollModel> _myHistory = [];
  List<AuthUser>? _cachedEmployees;

  /// Returns cached payroll slips ordered newest-first.
  List<PayrollModel> getPayrolls() => List.unmodifiable(_payrolls);

  /// Returns cached self-service payroll history for [currentUser].
  List<PayrollModel> getMyPayrollHistory({AuthUser? currentUser}) {
    if (_myHistory.isNotEmpty) {
      return List.unmodifiable(_myHistory);
    }
    if (currentUser != null) {
      final matching = _payrolls
          .where(
            (p) =>
                (currentUser.numericId != null &&
                    p.userId == currentUser.numericId) ||
                p.namaKaryawan.toLowerCase() == currentUser.name.toLowerCase(),
          )
          .toList(growable: false);
      if (matching.isNotEmpty) {
        return matching.reversed.toList(growable: false);
      }
    }
    return [_payrolls[2]];
  }

  /// Returns employee candidates for the "Buat Draf Gaji" dialog.
  List<AuthUser> getEmployeeOptions() =>
      _cachedEmployees ?? _authRepository.getRegisteredUsers();

  /// Refreshes employee options from `/sistem/user` when permitted (e.g. Owner/Finance).
  Future<List<AuthUser>> fetchEmployeeOptions() async {
    if (!enableRemoteSync || _apiClient == null) {
      return getEmployeeOptions();
    }
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.users,
        queryParameters: {'per_page': 100},
      );
      final list = ApiClient.unwrapList(
        res.data,
      ).map(AuthUser.fromJson).toList(growable: false);
      if (list.isNotEmpty) {
        _cachedEmployees = list;
      }
    } on ApiException {
      // Non-Owner roles may lack /sistem/user permission; keep registered options silently.
    }
    return getEmployeeOptions();
  }

  /// Fetches payroll list (`GET /api/v1/finance/payroll`) with optional filters.
  Future<List<PayrollModel>> fetchPayrolls({
    int? month,
    int? year,
    String? status,
  }) async {
    if (!enableRemoteSync || _apiClient == null) {
      return getPayrolls()
          .where((p) {
            final matchesMonth = month == null || p.periodeBulan == month;
            final matchesYear = year == null || p.periodeTahun == year;
            final matchesStatus =
                status == null ||
                status.isEmpty ||
                p.status.backendCode == status.toUpperCase();
            return matchesMonth && matchesYear && matchesStatus;
          })
          .toList(growable: false);
    }

    final res = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.financePayroll,
      queryParameters: {
        'per_page': 50,
        if (month != null) 'periode_bulan': month,
        if (year != null) 'periode_tahun': year,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    final rawList = ApiClient.unwrapList(res.data);
    final parsed = rawList.map(PayrollModel.fromJson).toList(growable: false);
    _payrolls
      ..clear()
      ..addAll(parsed);
    return parsed;
  }

  /// Generates a new draft payroll (`POST /api/v1/finance/payroll/generate`).
  Future<PayrollModel> generatePayroll({
    required int userId,
    required int periodeBulan,
    required int periodeTahun,
    required double gajiPokok,
    double totalPotongan = 0,
    String catatan = '',
    String? fallbackEmployeeName,
    String? fallbackRole,
  }) async {
    if (enableRemoteSync && _apiClient != null) {
      final res = await _apiClient.post<Map<String, dynamic>>(
        ApiEndpoints.financePayrollGenerate,
        data: {
          'user_id': userId,
          'periode_bulan': periodeBulan,
          'periode_tahun': periodeTahun,
          'gaji_pokok': gajiPokok,
          'total_potongan': totalPotongan,
          if (catatan.trim().isNotEmpty) 'catatan': catatan.trim(),
        },
      );
      final data = ApiClient.unwrapData(res.data);
      if (data is Map<String, dynamic>) {
        final created = PayrollModel.fromJson(data);
        _upsertPayroll(created);
        return created;
      }
    }

    final nextId = _payrolls.isEmpty
        ? 1
        : _payrolls.map((p) => p.id).reduce((a, b) => a > b ? a : b) + 1;
    final slip =
        'PAY-$periodeTahun${periodeBulan.toString().padLeft(2, '0')}-${nextId.toString().padLeft(4, '0')}';
    final created = PayrollModel(
      id: nextId,
      nomorSlip: slip,
      userId: userId,
      namaKaryawan: fallbackEmployeeName ?? 'Karyawan #$userId',
      roleKaryawan: fallbackRole ?? 'KARYAWAN',
      periodeBulan: periodeBulan,
      periodeTahun: periodeTahun,
      gajiPokok: gajiPokok,
      totalInsentif: 0,
      totalPotongan: totalPotongan,
      gajiBersih: gajiPokok - totalPotongan,
      status: PayrollStatus.draft,
      catatan: catatan.trim().isEmpty ? null : catatan.trim(),
    );
    _upsertPayroll(created);
    return created;
  }

  /// Fetches full payroll detail & delivery commission lines (`GET /api/v1/finance/payroll/{id}`).
  Future<PayrollModel> fetchPayrollDetail(int id) async {
    if (!enableRemoteSync || _apiClient == null) {
      return _payrolls.firstWhere(
        (p) => p.id == id,
        orElse: () => throw StateError('Slip gaji #$id tidak ditemukan.'),
      );
    }

    final res = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.financePayrollById(id),
    );
    final data = ApiClient.unwrapData(res.data);
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Detail slip gaji tidak valid.');
    }
    final detailed = PayrollModel.fromJson(data);
    _upsertPayroll(detailed);
    _replaceMyHistory(detailed);
    return detailed;
  }

  /// Executes payout disbursement (`POST /api/v1/finance/payroll/{id}/bayar`).
  Future<PayrollModel> payPayroll(int id) async {
    if (enableRemoteSync && _apiClient != null) {
      final res = await _apiClient.post<Map<String, dynamic>>(
        ApiEndpoints.financePayrollPay(id),
      );
      final data = ApiClient.unwrapData(res.data);
      if (data is Map<String, dynamic>) {
        final updated = PayrollModel.fromJson(data);
        _upsertPayroll(updated);
        return updated;
      }
    }

    final idx = _payrolls.indexWhere((p) => p.id == id);
    if (idx == -1) {
      throw StateError('Slip gaji #$id tidak ditemukan.');
    }
    final updated = _payrolls[idx].copyWith(
      status: PayrollStatus.dibayar,
      tanggalDibayar: DateTime.now(),
    );
    _payrolls[idx] = updated;
    return updated;
  }

  /// Fetches self-service payroll history (`GET /api/v1/user/payroll/history`).
  Future<List<PayrollModel>> fetchMyPayrollHistory({
    AuthUser? currentUser,
  }) async {
    if (!enableRemoteSync || _apiClient == null) {
      _myHistory = getMyPayrollHistory(currentUser: currentUser);
      return _myHistory;
    }

    final res = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.userPayrollHistory,
      queryParameters: {'per_page': 50},
    );
    final rawList = ApiClient.unwrapList(res.data);
    _myHistory = rawList.map(PayrollModel.fromJson).toList(growable: false);
    return List.unmodifiable(_myHistory);
  }

  void _upsertPayroll(PayrollModel model) {
    final idx = _payrolls.indexWhere((p) => p.id == model.id);
    if (idx != -1) {
      _payrolls[idx] = model;
    } else {
      _payrolls.insert(0, model);
    }
  }

  void _replaceMyHistory(PayrollModel model) {
    final idx = _myHistory.indexWhere((p) => p.id == model.id);
    if (idx != -1) {
      _myHistory[idx] = model;
    }
  }
}
