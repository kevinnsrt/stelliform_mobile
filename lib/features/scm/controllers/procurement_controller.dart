import 'package:flutter/foundation.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/features/scm/data/models/procurement_model.dart';
import 'package:stelliform_mobile/features/scm/data/procurement_repository.dart';

/// Reactive controller orchestrating Master Suppliers and 3-stage Procurement Approvals:
/// `Diajukan` (Gudang) -> `Verifikasi Finance` (Finance) -> `Disetujui` (Owner) -> Goods Receipt.
class ProcurementController extends ChangeNotifier {
  /// Creates a [ProcurementController] backed by [repository].
  ProcurementController({required ProcurementRepository repository})
    : _repository = repository;

  final ProcurementRepository _repository;

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  ApiException? _lastException;
  String _supplierSearch = '';

  /// Whether procurement/supplier data is loading remotely.
  bool get isLoading => _isLoading;

  /// Whether a PO/supplier write action is running.
  bool get isSubmitting => _isSubmitting;

  /// Latest validation or API error message.
  String? get errorMessage => _errorMessage;

  /// Latest structured [ApiException] for SnackBars.
  ApiException? get lastException => _lastException;

  /// Current search filter for Master Supplier Management.
  String get supplierSearch => _supplierSearch;

  /// All Purchase Orders ordered newest-first.
  List<ProcurementOrderModel> get allOrders => _repository.getOrders();

  /// Stage 2 Queue (Finance): POs with status `Diajukan`.
  List<ProcurementOrderModel> get financePendingQueue => allOrders
      .where((o) => o.status == ProcurementStatus.diajukan)
      .toList(growable: false);

  /// Partial receipt POs awaiting or undergoing Finance supplier follow-up.
  List<ProcurementOrderModel> get partialFollowUpQueue => allOrders
      .where((o) => o.status == ProcurementStatus.diterimaSebagian)
      .toList(growable: false);

  /// Stage 3 Queue (Owner): POs awaiting final Owner approval.
  List<ProcurementOrderModel> get ownerPendingQueue => allOrders
      .where(_repository.isPendingOwnerApproval)
      .toList(growable: false);

  /// Whether [order] should show Owner approval/rejection actions.
  bool canOwnerDecide(ProcurementOrderModel order) =>
      _repository.isPendingOwnerApproval(order);

  /// Approved POs ready for warehouse Goods Receipt (`Disetujui`).
  List<ProcurementOrderModel> get approvedForReceiptQueue => allOrders
      .where((o) => o.status == ProcurementStatus.disetujui)
      .toList(growable: false);

  /// All registered suppliers.
  List<SupplierModel> get suppliers => _repository.getSuppliers();

  /// Active suppliers selectable during PO submission.
  List<SupplierModel> get activeSuppliers => _repository.getActiveSuppliers();

  /// Suppliers filtered by [supplierSearch].
  List<SupplierModel> get filteredSuppliers {
    final q = _supplierSearch.trim().toLowerCase();
    if (q.isEmpty) return suppliers;
    return suppliers
        .where(
          (s) =>
              s.namaSupplier.toLowerCase().contains(q) ||
              s.kontakPerson.toLowerCase().contains(q) ||
              s.telepon.toLowerCase().contains(q) ||
              s.alamat.toLowerCase().contains(q),
        )
        .toList(growable: false);
  }

  /// Updates the supplier search query.
  void setSupplierSearch(String query) {
    _supplierSearch = query;
    notifyListeners();
  }

  /// Loads suppliers and PO list from backend when remote sync is enabled.
  Future<void> loadAll({
    String procurementEndpoint = ApiEndpoints.procurement,
    bool includeSuppliers = true,
  }) async {
    if (!_repository.enableRemoteSync) return;
    _isLoading = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      if (includeSuppliers) {
        await _repository.fetchSuppliers();
      }
      await _repository.fetchProcurements(endpoint: procurementEndpoint);
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
    } catch (_) {
      _errorMessage = 'Gagal memuat data pengadaan & supplier.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Stage 1 (Gudang): Submits a new Purchase Order (`Diajukan`).
  Future<ProcurementOrderModel?> submitPurchaseOrder({
    required SupplierModel supplier,
    required List<ProcurementItemModel> items,
    required String alasan,
    required String requestedBy,
  }) async {
    if (items.isEmpty) {
      _errorMessage = 'Tambahkan minimal satu produk ke daftar pengadaan.';
      notifyListeners();
      return null;
    }

    _isSubmitting = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      return await _repository.submitPurchaseOrder(
        supplier: supplier,
        items: items,
        alasan: alasan,
        requestedBy: requestedBy,
      );
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      return null;
    } catch (_) {
      _errorMessage = 'Gagal mengirim pengajuan pengadaan.';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Stage 2 (Finance): Approves & forwards PO to Owner (`Verifikasi Finance`) or rejects (`Ditolak`).
  Future<bool> decideAsFinance({
    required String idPengadaan,
    required bool approve,
    required String verifierName,
    String? rejectionNote,
    Map<String, double>? updatedUnitPrices,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.financeVerifyOrder(
        idPengadaan,
        approve: approve,
        verifierName: verifierName,
        rejectionNote: rejectionNote,
        updatedUnitPrices: updatedUnitPrices,
      );
      return true;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      return false;
    } on FormatException catch (error) {
      _errorMessage = error.message;
      return false;
    } on StateError catch (error) {
      _errorMessage = error.message;
      return false;
    } catch (error) {
      _errorMessage = 'Gagal memproses verifikasi Finance: $error';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Stage 3 (Owner): Approves PO (`Disetujui`) for Goods Receipt or rejects (`Ditolak`).
  Future<bool> decideAsOwner({
    required String idPengadaan,
    required bool approve,
    required String approverName,
    String? rejectionNote,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.ownerApproveOrder(
        idPengadaan,
        approve: approve,
        approverName: approverName,
        rejectionNote: rejectionNote,
      );
      return true;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      return false;
    } on FormatException catch (error) {
      _errorMessage = error.message;
      return false;
    } on StateError catch (error) {
      _errorMessage = error.message;
      return false;
    } catch (error) {
      _errorMessage = 'Gagal memproses persetujuan Owner: $error';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Post-Approval Goods Receipt (Gudang): Marks PO received (full or partial) and increments stock.
  Future<bool> receiveApprovedOrder({
    required String idPengadaan,
    required String receiverName,
    String? deliveryNote,
    List<Map<String, dynamic>>? receivedItems,
  }) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.receiveGoods(
        idPengadaan,
        receiverName: receiverName,
        deliveryNote: deliveryNote,
        receivedItems: receivedItems,
      );
      return true;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      return false;
    } on StateError catch (error) {
      _errorMessage = error.message;
      return false;
    } catch (error) {
      _errorMessage = 'Gagal memproses penerimaan barang: $error';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Finance/Owner Follow-up for partial Goods Receipt (`DITERIMA_SEBAGIAN`).
  Future<bool> submitFinanceFollowUp({
    required String idPengadaan,
    required String catatanFinance,
  }) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.submitFinanceFollowUp(
        idPengadaan,
        catatanFinance: catatanFinance,
      );
      return true;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      return false;
    } on FormatException catch (error) {
      _errorMessage = error.message;
      return false;
    } on StateError catch (error) {
      _errorMessage = error.message;
      return false;
    } catch (error) {
      _errorMessage = 'Gagal menyimpan tindak lanjut supplier: $error';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Creates a new Master Supplier.
  Future<bool> addSupplier({
    required String namaSupplier,
    String kontakPerson = '',
    String telepon = '',
    String email = '',
    String alamat = '',
    String catatan = '',
  }) async {
    if (namaSupplier.trim().isEmpty) {
      _errorMessage = 'Nama supplier wajib diisi.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.createSupplier(
        SupplierModel(
          id: '',
          namaSupplier: namaSupplier.trim(),
          kontakPerson: kontakPerson.trim(),
          telepon: telepon.trim(),
          email: email.trim(),
          alamat: alamat.trim(),
          catatan: catatan.trim(),
          isActive: true,
        ),
      );
      return true;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Updates an existing Master Supplier or toggles its `is_active` state.
  Future<bool> updateSupplier(SupplierModel supplier) async {
    _isSubmitting = true;
    _errorMessage = null;
    _lastException = null;
    notifyListeners();

    try {
      await _repository.updateSupplier(supplier);
      return true;
    } on ApiException catch (error) {
      _lastException = error;
      _errorMessage = error.detailedMessage;
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Toggles active status on a Master Supplier.
  Future<bool> toggleSupplierActive(SupplierModel supplier) =>
      updateSupplier(supplier.copyWith(isActive: !supplier.isActive));

  /// Resets procurement filters and cached orders/suppliers on logout.
  void resetState() {
    _supplierSearch = '';
    _errorMessage = null;
    _lastException = null;
    _repository.clearCache();
    notifyListeners();
  }
}
