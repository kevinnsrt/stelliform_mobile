import 'package:flutter/foundation.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/finance/data/models/payroll_model.dart';
import 'package:stelliform_mobile/features/finance/data/payroll_repository.dart';

/// State controller managing Finance/Owner payroll workflows and Driver/Staff self-service payslips.
class PayrollController extends ChangeNotifier {
  /// Creates a [PayrollController] backed by [repository].
  PayrollController({required PayrollRepository repository})
    : _repository = repository;

  final PayrollRepository _repository;

  int? _filterMonth;
  int? _filterYear;
  String? _filterStatus;
  String? _selectedRoleFilter;
  int _employeeMonth = DateTime.now().month;
  int _employeeYear = DateTime.now().year;
  List<PayrollEmployeeModel> _employees = const [];
  List<String> _availableRoles = const [];

  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _isMyHistoryLoading = false;
  String? _errorMessage;
  ApiException? _lastException;
  IncentivePreviewModel? _incentivePreview;
  List<PayrollModel> _visiblePayrolls = const [];

  /// Active month filter (`1..12`), or `null` for all months.
  int? get filterMonth => _filterMonth;

  /// Active year filter, or `null` for all years.
  int? get filterYear => _filterYear;

  /// Active status filter (`DRAFT`, `VERIFIKASI_FINANCE`, `DIBAYAR`), or `null`.
  String? get filterStatus => _filterStatus;

  /// Whether finance payroll list is currently loading.
  bool get isLoading => _isLoading;

  /// Whether generate/pay mutation is in flight.
  bool get isSubmitting => _isSubmitting;

  /// Whether self-service driver/user payroll history is loading.
  bool get isMyHistoryLoading => _isMyHistoryLoading;

  /// Latest validation or server error message.
  String? get errorMessage => _errorMessage;

  /// Latest structured [ApiException] for SnackBar presentation.
  ApiException? get lastException => _lastException;

  IncentivePreviewModel? get incentivePreview => _incentivePreview;
  String? get selectedRoleFilter => _selectedRoleFilter;
  int get employeeMonth => _employeeMonth;
  int get employeeYear => _employeeYear;
  List<PayrollEmployeeModel> get employees => List.unmodifiable(_employees);
  List<String> get availableRoles => List.unmodifiable(_availableRoles);

  Future<void> fetchPayrollEmployees({String? search}) async {
    _isLoading = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();
    try {
      final directory = await _repository.fetchPayrollEmployees(
        role: _selectedRoleFilter,
        bulan: _employeeMonth,
        tahun: _employeeYear,
        search: search,
      );
      _employees = directory.employees;
      // Gabungkan role agar chip tidak hilang saat request difilter dan
      // backend tidak mengirim ulang `available_roles`.
      _availableRoles = <String>{
        ..._availableRoles,
        ...directory.availableRoles,
      }.toList(growable: false);
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      _employees = const [];
    } catch (_) {
      _errorMessage = 'Gagal memuat daftar karyawan payroll.';
      _employees = const [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> filterEmployees({String? role, int? month, int? year}) async {
    _selectedRoleFilter = role;
    if (month != null) _employeeMonth = month;
    if (year != null) _employeeYear = year;
    await fetchPayrollEmployees();
  }

  Future<IncentivePreviewModel?> previewIncentive({
    required int userId,
    required int month,
    required int year,
  }) async {
    try {
      _incentivePreview = await _repository.previewIncentive(
        userId: userId,
        month: month,
        year: year,
      );
      _errorMessage = null;
      notifyListeners();
      return _incentivePreview;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      notifyListeners();
      return null;
    }
  }

  /// Currently loaded/filtered payroll slips for Finance & Owner.
  List<PayrollModel> get payrolls {
    if (_visiblePayrolls.isNotEmpty ||
        _filterMonth != null ||
        _filterYear != null ||
        _filterStatus != null) {
      return List.unmodifiable(_visiblePayrolls);
    }
    return _repository.getPayrolls();
  }

  /// Self-service payslip history for [currentUser].
  List<PayrollModel> myPayrollHistoryFor(AuthUser? currentUser) =>
      _repository.getMyPayrollHistory(currentUser: currentUser);

  /// Default cached self-service payslip history.
  List<PayrollModel> get myPayrollHistory => _repository.getMyPayrollHistory();

  /// Total net payout (`gaji_bersih`) across currently displayed slips.
  double get totalPayrollAmount =>
      payrolls.fold<double>(0, (sum, p) => sum + p.gajiBersih);

  /// Count of disbursed (`DIBAYAR`) slips in the active list.
  int get paidCount => payrolls.where((p) => p.isPaid).length;

  /// Updates period/status filters and triggers [fetchPayrolls].
  Future<void> applyFilters({int? month, int? year, String? status}) {
    _filterMonth = month;
    _filterYear = year;
    _filterStatus = (status == null || status.isEmpty) ? null : status;
    return fetchPayrolls();
  }

  /// Loads payroll slips from `GET /api/v1/finance/payroll`.
  Future<void> fetchPayrolls() async {
    _isLoading = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      _visiblePayrolls = await _repository.fetchPayrolls(
        month: _filterMonth,
        year: _filterYear,
        status: _filterStatus,
      );
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
    } catch (_) {
      _errorMessage = 'Gagal memuat data penggajian dari server.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Generates a draft payroll (`POST /api/v1/finance/payroll/generate`).
  Future<PayrollModel?> generatePayroll({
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
    if (userId <= 0) {
      _errorMessage = 'Pilih karyawan atau isi ID karyawan yang valid.';
      notifyListeners();
      return null;
    }
    if (gajiPokok < 0 ||
        totalPotongan < 0 ||
        (totalInsentif != null && totalInsentif < 0)) {
      _errorMessage =
          'Nominal gaji, insentif, dan potongan tidak boleh negatif.';
      notifyListeners();
      return null;
    }

    _isSubmitting = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      final created = await _repository.generatePayroll(
        userId: userId,
        periodeBulan: periodeBulan,
        periodeTahun: periodeTahun,
        gajiPokok: gajiPokok,
        totalPotongan: totalPotongan,
        totalInsentif: totalInsentif,
        catatan: catatan,
        fallbackEmployeeName: fallbackEmployeeName,
        fallbackRole: fallbackRole,
      );
      _visiblePayrolls = _repository.getPayrolls();
      return created;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      return null;
    } catch (_) {
      _errorMessage = 'Gagal membuat draf slip gaji.';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Hydrates itemized delivery commission details (`GET /api/v1/finance/payroll/{id}`).
  Future<PayrollModel?> fetchPayrollDetail(int id) async {
    try {
      final detailed = await _repository.fetchPayrollDetail(id);
      _visiblePayrolls = _repository.getPayrolls();
      notifyListeners();
      return detailed;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      notifyListeners();
      return null;
    }
  }

  /// Approves payroll slip as Owner (`POST /api/v1/finance/payroll/{id}/approve`).
  Future<bool> approvePayroll(int id) async {
    _isSubmitting = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.approvePayrollByOwner(id);
      _visiblePayrolls = await _repository.fetchPayrolls(
        month: _filterMonth,
        year: _filterYear,
        status: _filterStatus,
      );
      return true;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      return false;
    } catch (_) {
      _errorMessage = 'Gagal menyetujui pengajuan penggajian.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Executes payout (`POST /api/v1/finance/payroll/{id}/cairkan`), setting status to `DICAIRKAN`.
  Future<bool> payPayroll(int id) async {
    _isSubmitting = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.payPayroll(id);
      _visiblePayrolls = await _repository.fetchPayrolls(
        month: _filterMonth,
        year: _filterYear,
        status: _filterStatus,
      );
      return true;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      return false;
    } catch (_) {
      _errorMessage = 'Gagal memproses pencairan gaji.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Loads self-service employee/driver payslip history (`GET /api/v1/user/payroll/history`).
  Future<void> fetchMyPayrollHistory({AuthUser? currentUser}) async {
    _isMyHistoryLoading = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.fetchMyPayrollHistory(currentUser: currentUser);
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
    } catch (_) {
      _errorMessage = 'Gagal memuat riwayat slip gaji Anda.';
    } finally {
      _isMyHistoryLoading = false;
      notifyListeners();
    }
  }

  /// Resets payroll filters and cached payroll lists on logout.
  void resetState() {
    _filterMonth = null;
    _filterYear = null;
    _filterStatus = null;
    _selectedRoleFilter = null;
    _employees = const [];
    _availableRoles = const [];
    _incentivePreview = null;
    _visiblePayrolls = const [];
    _errorMessage = null;
    _lastException = null;
    _repository.clearCache();
    notifyListeners();
  }
}
