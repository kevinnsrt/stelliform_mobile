import 'package:flutter/foundation.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/features/auth/data/auth_models.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_models.dart';
import 'package:stelliform_mobile/features/owner/data/owner_models.dart';
import 'package:stelliform_mobile/features/owner/data/owner_repository.dart';

/// Controller driving [OwnerDashboardScreen] analytics and [UserManagementScreen].
class OwnerController extends ChangeNotifier {
  /// Creates an [OwnerController] backed by [repository].
  OwnerController({required OwnerRepository repository})
    : _repository = repository;

  final OwnerRepository _repository;

  AnalyticsPeriod _selectedPeriod = AnalyticsPeriod.thisMonth;
  bool _isRefreshing = false;
  bool _isUsersLoading = false;
  bool _isCustomersLoading = false;
  String _customerSearch = '';
  String? _errorMessage;
  ApiException? _lastException;

  /// Selected analytics reporting period.
  AnalyticsPeriod get selectedPeriod => _selectedPeriod;

  /// Whether analytics refresh is currently running.
  bool get isRefreshing => _isRefreshing;

  /// Whether staff user directory is currently loading.
  bool get isUsersLoading => _isUsersLoading;

  /// Latest user administration or analytics error message.
  String? get errorMessage => _errorMessage;

  /// Latest structured [ApiException] for SnackBars and dialogs.
  ApiException? get lastException => _lastException;

  /// Live executive analytics snapshot compiled from store modules.
  OwnerDashboardSnapshot get snapshot =>
      _repository.fetchSnapshot(_selectedPeriod);

  /// Registered employee accounts for User Management.
  List<AuthUser> get staffUsers => _repository.getStaffUsers();

  /// Whether customer directory is currently loading.
  bool get isCustomersLoading => _isCustomersLoading;

  /// Active search query for customer management.
  String get customerSearch => _customerSearch;

  /// Master customers filtered by [customerSearch].
  List<CustomerOption> get filteredCustomers {
    final all = _repository.getCustomers();
    final q = _customerSearch.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all
        .where(
          (c) =>
              c.name.toLowerCase().contains(q) ||
              (c.phone ?? '').toLowerCase().contains(q) ||
              (c.address ?? '').toLowerCase().contains(q),
        )
        .toList(growable: false);
  }

  /// Updates search query for Customer Management.
  void setCustomerSearch(String query) {
    _customerSearch = query;
    notifyListeners();
  }

  /// Changes the analytics reporting period and triggers remote sync if enabled.
  void setPeriod(AnalyticsPeriod period) {
    _selectedPeriod = period;
    notifyListeners();
    if (_repository.enableRemoteSync) {
      refreshAnalytics();
    }
  }

  /// Refreshes executive analytics KPIs from backend `/finance/*` endpoints.
  Future<void> refreshAnalytics() async {
    _isRefreshing = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      if (_repository.enableRemoteSync) {
        await _repository.fetchRemoteSnapshot(_selectedPeriod);
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
    } catch (_) {
      _errorMessage = 'Gagal memuat analitik eksekutif.';
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  /// Loads employee directory from `GET /api/v1/sistem/user`.
  Future<void> loadUsers() async {
    if (!_repository.enableRemoteSync) return;
    _isUsersLoading = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.fetchStaffUsers();
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
    } catch (_) {
      _errorMessage = 'Gagal memuat daftar karyawan dari server.';
    } finally {
      _isUsersLoading = false;
      notifyListeners();
    }
  }

  /// Creates a new RBAC employee account.
  Future<bool> addUser({
    required String name,
    required String email,
    required UserRole role,
    required String branchName,
    required String phone,
    String initialPassword = 'password123',
  }) async {
    if (name.trim().isEmpty || email.trim().isEmpty) {
      _errorMessage = 'Nama lengkap dan email wajib diisi.';
      notifyListeners();
      return false;
    }
    if (initialPassword.trim().length < 6) {
      _errorMessage = 'Password minimal 6 karakter.';
      notifyListeners();
      return false;
    }

    _isUsersLoading = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.createStaffUser(
        name: name,
        email: email,
        role: role,
        branchName: branchName,
        phone: phone,
        initialPassword: initialPassword,
      );
      return true;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      return false;
    } on FormatException catch (error) {
      _errorMessage = error.message;
      return false;
    } catch (_) {
      _errorMessage = 'Gagal menambahkan karyawan baru.';
      return false;
    } finally {
      _isUsersLoading = false;
      notifyListeners();
    }
  }

  /// Enables or disables a staff member's access.
  Future<bool> toggleUserActive(AuthUser user) async {
    _errorMessage = null;
    _lastException = null;
    try {
      await _repository.toggleUserActive(user, !user.isActive);
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      notifyListeners();
      return false;
    }
  }

  /// Reassigns an employee's [UserRole].
  Future<bool> updateUserRole(AuthUser user, UserRole nextRole) async {
    _errorMessage = null;
    _lastException = null;
    try {
      await _repository.updateUserRole(user, nextRole);
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      notifyListeners();
      return false;
    }
  }

  /// Loads master customer directory from `/api/v1/kasir/pelanggan`.
  Future<void> loadCustomers() async {
    if (!_repository.enableRemoteSync) return;
    _isCustomersLoading = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.fetchCustomers();
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
    } catch (_) {
      _errorMessage = 'Gagal memuat data pelanggan.';
    } finally {
      _isCustomersLoading = false;
      notifyListeners();
    }
  }

  /// Creates a new master customer record.
  Future<bool> addCustomer({
    required String name,
    String phone = '',
    String address = '',
    String notes = '',
  }) async {
    if (name.trim().isEmpty) {
      _errorMessage = 'Nama pelanggan wajib diisi.';
      notifyListeners();
      return false;
    }

    _isCustomersLoading = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.createCustomer(
        CustomerOption(
          id: 0,
          name: name.trim(),
          phone: phone.trim(),
          address: address.trim(),
          notes: notes.trim(),
          isActive: true,
        ),
      );
      return true;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      return false;
    } finally {
      _isCustomersLoading = false;
      notifyListeners();
    }
  }

  /// Updates an existing master customer record.
  Future<bool> updateCustomer(CustomerOption customer) async {
    _isCustomersLoading = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.updateCustomer(customer);
      return true;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      return false;
    } finally {
      _isCustomersLoading = false;
      notifyListeners();
    }
  }

  /// Toggles active flag on a master customer.
  Future<bool> toggleCustomerActive(CustomerOption customer) =>
      updateCustomer(customer.copyWith(isActive: !customer.isActive));

  /// Resets owner dashboard filters and cached directory/analytics on logout.
  void resetState() {
    _selectedPeriod = AnalyticsPeriod.thisMonth;
    _customerSearch = '';
    _errorMessage = null;
    _lastException = null;
    _repository.clearCache();
    notifyListeners();
  }
}
