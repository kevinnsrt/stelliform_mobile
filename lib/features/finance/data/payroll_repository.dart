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
  }) : _apiClient = apiClient;

  final ApiClient? _apiClient;

  /// Whether payroll reads and mutations call the remote Laravel REST API.
  final bool enableRemoteSync;

  final List<PayrollModel> _payrolls = [];

  List<PayrollModel> _myHistory = [];

  /// Clears cached payroll slips and personal payroll history on logout.
  void clearCache() {
    _payrolls.clear();
    _myHistory.clear();
  }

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
    return const [];
  }

  /// Returns employee candidates for the "Buat Draf Gaji" dialog.
  Future<PayrollEmployeeDirectory> fetchPayrollEmployees({
    String? role,
    int? bulan,
    int? tahun,
    String? search,
  }) async {
    if (!enableRemoteSync || _apiClient == null) {
      return const PayrollEmployeeDirectory(availableRoles: [], employees: []);
    }
    final response = await _apiClient.get<dynamic>(
      ApiEndpoints.payrollEmployees,
      queryParameters: {
        if (role != null &&
            role.trim().isNotEmpty &&
            !{'SEMUA', 'ALL'}.contains(role.trim().toUpperCase()))
          'role': role.trim(),
        if (bulan != null) 'bulan': bulan,
        if (tahun != null) 'tahun': tahun,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      },
    );

    final payload = ApiClient.unwrapData(response.data);
    final rawEmployees = _extractEmployeeList(payload);
    final employees = rawEmployees
        .whereType<Map<String, dynamic>>()
        .map(PayrollEmployeeModel.fromJson)
        .toList(growable: false);

    final parsedRoles = _extractRoleList(
      payload is Map<String, dynamic>
          ? (payload['available_roles'] ??
                payload['roles'] ??
                payload['role_options'])
          : null,
    );
    final availableRoles = parsedRoles.isNotEmpty
        ? parsedRoles
        : _deriveRolesFromEmployees(employees);

    if (payload is! Map<String, dynamic> && payload is! List) {
      throw const ApiException(
        'Format respons daftar karyawan payroll tidak dikenali.',
      );
    }

    return PayrollEmployeeDirectory(
      availableRoles: availableRoles,
      employees: employees,
    );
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

  /// Previews delivered-trip incentives using `/finance/payroll/preview-insentif`.
  Future<IncentivePreviewModel> previewIncentive({
    required int userId,
    required int month,
    required int year,
  }) async {
    if (!enableRemoteSync || _apiClient == null) {
      final slips = getPayrolls().where(
        (item) =>
            item.userId == userId &&
            item.periodeBulan == month &&
            item.periodeTahun == year,
      );
      return IncentivePreviewModel(
        jumlahTrip: 0,
        totalInsentif: slips.isEmpty ? 0 : slips.first.totalInsentif,
        deliveries: const [],
      );
    }
    final response = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.payrollIncentivePreview,
      queryParameters: {'user_id': userId, 'bulan': month, 'tahun': year},
    );
    final data = ApiClient.unwrapData(response.data);
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Pratinjau insentif tidak valid.');
    }
    return IncentivePreviewModel.fromJson(data);
  }

  /// Generates a new draft payroll (`POST /api/v1/finance/payroll/generate`).
  Future<PayrollModel> generatePayroll({
    required int userId,
    required int periodeBulan,
    required int periodeTahun,
    required double gajiPokok,
    double totalPotongan = 0,
    double? totalInsentif,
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
          if (totalInsentif != null) 'total_insentif': totalInsentif,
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
      totalInsentif: totalInsentif ?? 0,
      totalPotongan: totalPotongan,
      gajiBersih: gajiPokok + (totalInsentif ?? 0) - totalPotongan,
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

  /// Executes Owner approval (`POST /api/v1/finance/payroll/{id}/approve`).
  Future<PayrollModel> approvePayrollByOwner(int id) async {
    if (enableRemoteSync && _apiClient != null) {
      final res = await _apiClient.post<Map<String, dynamic>>(
        ApiEndpoints.financePayrollApprove(id),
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
      status: PayrollStatus.disetujuiOwner,
    );
    _payrolls[idx] = updated;
    return updated;
  }

  /// Executes payout disbursement (`POST /api/v1/finance/payroll/{id}/cairkan`).
  Future<PayrollModel> payPayroll(int id) async {
    if (enableRemoteSync && _apiClient != null) {
      final res = await _apiClient.post<Map<String, dynamic>>(
        ApiEndpoints.financePayrollCairkan(id),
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
      status: PayrollStatus.dicairkan,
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

/// Extracts employee rows from common Laravel response shapes:
/// `{data: [...]}`, `{karyawan: [...]}`, `{users: [...]}`, or nested maps.
List<dynamic> _extractEmployeeList(dynamic payload, [int depth = 0]) {
  if (depth > 4) return const [];
  if (payload is List) return payload;
  if (payload is Map) {
    final found = <List<dynamic>>[];
    for (final key in const [
      'karyawan',
      'users',
      'employees',
      'data',
      'items',
      'records',
    ]) {
      final value = payload[key];
      if (value is List) {
        found.add(value);
      } else if (value is Map) {
        final nested = _extractEmployeeList(value, depth + 1);
        if (nested.isNotEmpty) found.add(nested);
      }
    }
    for (final list in found) {
      if (list.isNotEmpty) return list;
    }
    return found.isEmpty ? const [] : found.first;
  }
  return const [];
}

/// Normalizes role values returned as strings or `{value/name: ...}` objects.
List<String> _extractRoleList(dynamic raw) {
  final roles = <String>{};

  void add(dynamic value) {
    final text = _normalizeRole(value);
    if (text.isNotEmpty) roles.add(text);
  }

  if (raw is List) {
    for (final item in raw) {
      add(item);
    }
  } else if (raw is Map) {
    for (final value in raw.values) {
      add(value);
    }
  } else {
    add(raw);
  }

  return roles.toList(growable: false);
}

/// Fallback when backend does not send `available_roles`: read roles from rows.
List<String> _deriveRolesFromEmployees(List<PayrollEmployeeModel> employees) {
  final roles = <String>{};
  for (final employee in employees) {
    final role = _normalizeRole(employee.role);
    if (role.isNotEmpty) roles.add(role);
  }
  final list = roles.toList(growable: false);
  list.sort();
  return list;
}

String _normalizeRole(dynamic value) {
  if (value is Map) {
    final nested = value['value'] ?? value['name'] ?? value['role'];
    return (nested ?? '').toString().trim().toUpperCase();
  }
  return (value ?? '').toString().trim().toUpperCase();
}
