import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_repository.dart';
import 'package:stelliform_mobile/features/scm/data/models/procurement_model.dart';

/// Repository managing Master Suppliers and Multi-level Procurement workflows
/// backed by the `pengadaan` (header) and `pengadaan_item` (line items) tables:
/// Gudang (`Diajukan`) -> Finance (`Verifikasi Finance`) -> Owner (`Disetujui`) -> Goods Receipt.
class ProcurementRepository {
  /// Creates a [ProcurementRepository].
  ProcurementRepository({
    required CashierRepository cashierRepository,
    ApiClient? apiClient,
    SharedPreferences? prefs,
    this.enableRemoteSync = true,
  }) : _cashierRepository = cashierRepository,
       _apiClient = apiClient,
       _prefs = prefs {
    final saved = _prefs?.getStringList(_ownerApprovedPrefKey);
    if (saved != null) {
      _ownerFinalizedIds.addAll(saved);
    }
    final savedReceived = _prefs?.getStringList(_receivedPoPrefKey);
    if (savedReceived != null) {
      _receivedOrderIds.addAll(savedReceived);
    }
  }

  static const String _ownerApprovedPrefKey = 'dm_owner_approved_po_ids';
  static const String _receivedPoPrefKey = 'dm_received_po_ids';

  final CashierRepository _cashierRepository;
  final ApiClient? _apiClient;
  final SharedPreferences? _prefs;

  /// Whether procurement & supplier mutations hit the remote REST API.
  final bool enableRemoteSync;

  final Set<String> _financeForwardedIds = {};
  final Set<String> _ownerFinalizedIds = {};
  final Set<String> _receivedOrderIds = {};
  String _preferredDecisionMethod = 'PATCH';
  String? _cachedApproveKeputusan;
  String? _cachedRejectKeputusan;

  static const List<SupplierModel> _seedSuppliers = [
    SupplierModel(
      id: 'SUP-001',
      namaSupplier: 'PT Indocement Tunggal Prakarsa',
      kontakPerson: 'Bpk. Gunawan',
      telepon: '021-8899-1100',
      email: 'order@indocement-dist.id',
      alamat: 'Jl. Mayor Oking Jayaatmaja No. 1, Citeureup',
      catatan: 'Pemasok resmi Semen Tiga Roda & Mortar',
      isActive: true,
    ),
    SupplierModel(
      id: 'SUP-002',
      namaSupplier: 'CV Sinar Baja Konstruksi',
      kontakPerson: 'Ibu Ratna',
      telepon: '021-5544-2211',
      email: 'sales@sinarbaja.id',
      alamat: 'Kawasan Industri Jababeka Blok K-12, Bekasi',
      catatan: 'Besi beton SNI, pipa PVC, & material struktur',
      isActive: true,
    ),
    SupplierModel(
      id: 'SUP-003',
      namaSupplier: 'PT Keramik Roman Nusantara',
      kontakPerson: 'Bpk. Darmawan',
      telepon: '021-7766-3322',
      email: 'distribusi@romanceramics.co.id',
      alamat: 'Jl. Raya Serang Km 24, Tangerang',
      catatan: 'Keramik & granit lantai/dinding',
      isActive: true,
    ),
    SupplierModel(
      id: 'SUP-004',
      namaSupplier: 'UD Pasir Lumajang Jaya',
      kontakPerson: 'Bpk. Slamet',
      telepon: '0813-4455-6677',
      email: 'armada@pasirlumajang.id',
      alamat: 'Pool Tambang Pasir Selatan, Bekasi Timur',
      catatan: 'Pasir cor, batu split, & sirtu curah',
      isActive: true,
    ),
  ];

  final List<SupplierModel> _suppliers = List.of(_seedSuppliers);

  final List<ProcurementOrderModel> _orders = [
    ProcurementOrderModel(
      idPengadaan: 'PO-001',
      nomorPengadaan: 'PO-20261206-001',
      supplier: _seedSuppliers[0],
      namaPengaju: 'Budi Santoso',
      tanggalPengajuan: DateTime(2026, 12, 6, 8, 15),
      status: ProcurementStatus.diajukan,
      alasan: 'Stok Semen Tiga Roda di bawah batas minimum (12 sak).',
      items: const [
        ProcurementItemModel(
          idItem: 'POI-1',
          idProduk: 'PRD-001',
          namaProduk: 'Semen Tiga Roda 50 Kg',
          sku: 'SMN-TR-50',
          satuan: 'Sak',
          jumlahDiminta: 100,
          perkiraanHarga: 58000,
        ),
      ],
    ),
    ProcurementOrderModel(
      idPengadaan: 'PO-002',
      nomorPengadaan: 'PO-20261205-014',
      supplier: _seedSuppliers[1],
      namaPengaju: 'Budi Santoso',
      tanggalPengajuan: DateTime(2026, 12, 5, 14, 30),
      status: ProcurementStatus.verifikasiFinance,
      alasan: 'Restock Besi Beton 10mm untuk pesanan proyek Ruko Galaxy.',
      disetujuiFinanceOleh: 'Nadia Permata',
      tanggalVerifikasiFinance: DateTime(2026, 12, 5, 16, 10),
      items: const [
        ProcurementItemModel(
          idItem: 'POI-2',
          idProduk: 'PRD-008',
          namaProduk: 'Besi Beton SNI 10mm Full (12m)',
          sku: 'BSI-SNI-10',
          satuan: 'Batang',
          jumlahDiminta: 60,
          perkiraanHarga: 72000,
        ),
      ],
    ),
    ProcurementOrderModel(
      idPengadaan: 'PO-003',
      nomorPengadaan: 'PO-20261204-009',
      supplier: _seedSuppliers[3],
      namaPengaju: 'Budi Santoso',
      tanggalPengajuan: DateTime(2026, 12, 4, 9, 45),
      status: ProcurementStatus.disetujui,
      alasan: 'Pasir cor menipis jelang pengiriman akhir pekan.',
      disetujuiFinanceOleh: 'Nadia Permata',
      tanggalVerifikasiFinance: DateTime(2026, 12, 4, 11, 20),
      disetujuiOwnerOleh: 'Hendra Wijaya',
      tanggalApprovalOwner: DateTime(2026, 12, 4, 13, 0),
      items: const [
        ProcurementItemModel(
          idItem: 'POI-3',
          idProduk: 'PRD-004',
          namaProduk: 'Pasir Lumajang Super Cor',
          sku: 'PSR-LMJ-01',
          satuan: 'Kubik',
          jumlahDiminta: 12,
          perkiraanHarga: 310000,
        ),
      ],
    ),
  ];

  /// Returns all master suppliers.
  List<SupplierModel> getSuppliers() => List.unmodifiable(_suppliers);

  /// Returns active master suppliers for dropdown selectors.
  List<SupplierModel> getActiveSuppliers() =>
      _suppliers.where((s) => s.isActive).toList(growable: false);

  /// Returns all procurement orders ordered newest-first.
  List<ProcurementOrderModel> getOrders() =>
      List.unmodifiable(_orders.reversed);

  /// Whether [order] is still awaiting Owner's final approval.
  ///
  /// Backends without a distinct `VERIFIKASI_FINANCE` enum persist `DISETUJUI`
  /// right after Finance verification; treat those rows as pending Owner review
  /// until Owner finalizes them locally or via `disetujui_owner_oleh`.
  bool isPendingOwnerApproval(ProcurementOrderModel order) {
    if (order.status == ProcurementStatus.verifikasiFinance) return true;
    if (order.status == ProcurementStatus.disetujui &&
        order.disetujuiOwnerOleh == null &&
        !_ownerFinalizedIds.contains(order.idPengadaan)) {
      return true;
    }
    return false;
  }

  /// Fetches live suppliers from `GET /api/v1/gudang/supplier`.
  Future<List<SupplierModel>> fetchSuppliers({String? search}) async {
    final trimmed = search?.trim() ?? '';
    if (!enableRemoteSync || _apiClient == null) {
      if (trimmed.isEmpty) return getSuppliers();
      final q = trimmed.toLowerCase();
      return _suppliers
          .where(
            (s) =>
                s.namaSupplier.toLowerCase().contains(q) ||
                s.kontakPerson.toLowerCase().contains(q) ||
                s.telepon.toLowerCase().contains(q),
          )
          .toList(growable: false);
    }

    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.suppliers,
        queryParameters: {
          'per_page': 100,
          if (trimmed.isNotEmpty) 'search': trimmed,
        },
      );
      final rawList = ApiClient.unwrapList(res.data);
      final fetched = rawList
          .map(SupplierModel.fromJson)
          .toList(growable: false);
      if (trimmed.isEmpty && fetched.isNotEmpty) {
        _suppliers
          ..clear()
          ..addAll(fetched);
      }
      return fetched;
    } on ApiException catch (error) {
      // Finance & non-Gudang roles do not own supplier master permissions; keep fallback list.
      if (error.statusCode == 403 || error.statusCode == 404) {
        return getSuppliers();
      }
      rethrow;
    }
  }

  /// Creates a new supplier (`POST /api/v1/gudang/supplier`).
  Future<SupplierModel> createSupplier(SupplierModel draft) async {
    if (enableRemoteSync && _apiClient != null) {
      final res = await _apiClient.post<Map<String, dynamic>>(
        ApiEndpoints.suppliers,
        data: draft.toJson(),
      );
      final data = ApiClient.unwrapData(res.data);
      if (data is Map<String, dynamic>) {
        final created = SupplierModel.fromJson(data);
        _suppliers.add(created);
        return created;
      }
    }

    final created = draft.copyWith(
      id: 'SUP-${(_suppliers.length + 1).toString().padLeft(3, '0')}',
    );
    _suppliers.add(created);
    return created;
  }

  /// Updates an existing supplier (`PUT /api/v1/gudang/supplier/{id}`).
  Future<SupplierModel> updateSupplier(SupplierModel updated) async {
    if (enableRemoteSync && _apiClient != null && updated.numericId != null) {
      final res = await _apiClient.put<Map<String, dynamic>>(
        ApiEndpoints.supplierById(updated.numericId!),
        data: updated.toJson(),
      );
      final data = ApiClient.unwrapData(res.data);
      if (data is Map<String, dynamic>) {
        final synced = SupplierModel.fromJson(data);
        _replaceSupplier(synced);
        return synced;
      }
    }

    _replaceSupplier(updated);
    return updated;
  }

  /// Fetches live procurement orders (`pengadaan` + `pengadaan_item`), hydrating
  /// item rows & prices from the detail endpoint whenever list items omit prices.
  Future<List<ProcurementOrderModel>> fetchProcurements({
    String endpoint = ApiEndpoints.procurement,
  }) async {
    if (!enableRemoteSync || _apiClient == null) {
      return getOrders();
    }

    Response<Map<String, dynamic>> res;
    String activeEndpoint = endpoint;
    try {
      res = await _apiClient.get<Map<String, dynamic>>(
        activeEndpoint,
        queryParameters: {'per_page': 50},
      );
    } on ApiException catch (error) {
      if ((error.statusCode == 404 || error.statusCode == 403) &&
          activeEndpoint == ApiEndpoints.ownerProcurement) {
        activeEndpoint = ApiEndpoints.financeProcurement;
        try {
          res = await _apiClient.get<Map<String, dynamic>>(
            activeEndpoint,
            queryParameters: {'per_page': 50},
          );
        } on ApiException catch (fallbackError) {
          if (fallbackError.statusCode == 404 ||
              fallbackError.statusCode == 403) {
            activeEndpoint = ApiEndpoints.procurement;
            res = await _apiClient.get<Map<String, dynamic>>(
              activeEndpoint,
              queryParameters: {'per_page': 50},
            );
          } else {
            rethrow;
          }
        }
      } else {
        rethrow;
      }
    }

    final rawList = ApiClient.unwrapList(res.data);
    final hydrated = <ProcurementOrderModel>[];

    for (final raw in rawList) {
      var order = ProcurementOrderModel.fromJson(raw);

      // Hydrate `pengadaan_item` rows & prices from detail endpoint when omitted by list.
      if (order.needsItemHydration && order.numericId != null) {
        final detailed = await _tryFetchProcurementDetail(
          order.numericId!,
          preferFinanceEndpoint:
              activeEndpoint == ApiEndpoints.financeProcurement,
        );
        if (detailed != null && detailed.items.isNotEmpty) {
          order = order.copyWith(
            items: detailed.items,
            headerTotalEstimasi: detailed.headerTotalEstimasi,
            status: detailed.status == ProcurementStatus.selesaiDiterima
                ? detailed.status
                : null,
            diterimaOleh: detailed.diterimaOleh,
            tanggalDiterima: detailed.tanggalDiterima,
            catatanPenerimaan: detailed.catatanPenerimaan,
          );
        }
      }

      if (order.status == ProcurementStatus.disetujui &&
          order.numericId != null) {
        final remainingDone = await _checkRemainingCompleted(order.numericId!);
        if (remainingDone == true) {
          order = order.copyWith(status: ProcurementStatus.selesaiDiterima);
          await _recordReceivedOrder(order.idPengadaan);
        } else if (remainingDone == false) {
          if (_receivedOrderIds.remove(order.idPengadaan)) {
            await _persistReceivedIds();
          }
        } else if (_receivedOrderIds.contains(order.idPengadaan)) {
          order = order.copyWith(status: ProcurementStatus.selesaiDiterima);
        }
      } else if (order.status == ProcurementStatus.selesaiDiterima) {
        await _recordReceivedOrder(order.idPengadaan);
      }

      if (_financeForwardedIds.contains(order.idPengadaan) &&
          order.status == ProcurementStatus.disetujui) {
        order = order.copyWith(status: ProcurementStatus.verifikasiFinance);
      } else if (endpoint != ApiEndpoints.procurement &&
          order.status == ProcurementStatus.disetujui &&
          order.disetujuiOwnerOleh == null &&
          !_ownerFinalizedIds.contains(order.idPengadaan)) {
        order = order.copyWith(status: ProcurementStatus.verifikasiFinance);
      }
      hydrated.add(order);
    }

    _orders
      ..clear()
      ..addAll(hydrated.reversed);
    return getOrders();
  }

  Future<ProcurementOrderModel?> _tryFetchProcurementDetail(
    int id, {
    required bool preferFinanceEndpoint,
  }) async {
    final endpoints = preferFinanceEndpoint
        ? [
            ApiEndpoints.financeProcurementById(id),
            ApiEndpoints.procurementById(id),
          ]
        : [
            ApiEndpoints.procurementById(id),
            ApiEndpoints.financeProcurementById(id),
          ];

    for (final path in endpoints) {
      try {
        final detailRes = await _apiClient!.get<Map<String, dynamic>>(path);
        final data = ApiClient.unwrapData(detailRes.data);
        if (data is Map<String, dynamic>) {
          return ProcurementOrderModel.fromJson(data);
        }
      } on ApiException {
        // Try alternate detail endpoint cleanly.
      }
    }
    return null;
  }

  /// Stage 1 (Gudang): Submits a new Purchase Order (`pengadaan` + `pengadaan_item`)
  /// with initial status `Diajukan`.
  Future<ProcurementOrderModel> submitPurchaseOrder({
    required SupplierModel supplier,
    required List<ProcurementItemModel> items,
    required String alasan,
    required String requestedBy,
  }) async {
    final now = DateTime.now();
    final poNumber =
        'PO-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${(_orders.length + 1).toString().padLeft(3, '0')}';

    if (enableRemoteSync && _apiClient != null) {
      final res = await _apiClient.post<Map<String, dynamic>>(
        ApiEndpoints.procurement,
        data: {
          'id_supplier': supplier.numericId ?? supplier.id,
          'alasan': alasan.trim(),
          'item': items.map((item) => item.toPayload()).toList(),
        },
      );
      final data = ApiClient.unwrapData(res.data);
      if (data is Map<String, dynamic>) {
        var created = ProcurementOrderModel.fromJson(data);
        if (created.items.isEmpty) {
          created = created.copyWith(items: List.unmodifiable(items));
        }
        _orders.add(created);
        return created;
      }
    }

    final created = ProcurementOrderModel(
      idPengadaan: 'PO-${(_orders.length + 1).toString().padLeft(3, '0')}',
      nomorPengadaan: poNumber,
      supplier: supplier,
      namaPengaju: requestedBy,
      tanggalPengajuan: now,
      status: ProcurementStatus.diajukan,
      alasan: alasan.trim(),
      items: List.unmodifiable(items),
    );
    _orders.add(created);
    return created;
  }

  /// Stage 2 (Finance): Approves & forwards PO (`Diajukan` -> `Verifikasi Finance`)
  /// or rejects (`Ditolak`) with mandatory reason note.
  Future<ProcurementOrderModel> financeVerifyOrder(
    String idPengadaan, {
    required bool approve,
    required String verifierName,
    String? rejectionNote,
    Map<String, double>? updatedUnitPrices,
  }) async {
    final index = _orders.indexWhere((o) => o.idPengadaan == idPengadaan);
    if (index == -1) {
      throw StateError('Pengajuan PO $idPengadaan tidak ditemukan.');
    }
    var current = _orders[index];
    if (current.status != ProcurementStatus.diajukan) {
      throw StateError(
        'Hanya PO berstatus Diajukan yang bisa diverifikasi Finance.',
      );
    }

    if (updatedUnitPrices != null && updatedUnitPrices.isNotEmpty) {
      final patchedItems = current.items
          .map((item) {
            final key = item.idItem ?? item.idProduk;
            final nextPrice =
                updatedUnitPrices[key] ?? updatedUnitPrices[item.idProduk];
            if (nextPrice != null && nextPrice > 0) {
              return item.copyWith(perkiraanHarga: nextPrice);
            }
            return item;
          })
          .toList(growable: false);
      current = current.copyWith(items: patchedItems);
    }

    final cleanNote = rejectionNote?.trim();
    if (!approve && (cleanNote == null || cleanNote.isEmpty)) {
      throw const FormatException('Catatan alasan penolakan wajib diisi.');
    }

    if (enableRemoteSync && _apiClient != null && current.numericId != null) {
      final itemPayload = current.items
          .map((item) => item.toPayload())
          .toList(growable: false);

      final candidates = approve
          ? _orderedCandidates(_cachedApproveKeputusan, const [
              'VERIFIKASI_FINANCE',
              'DISETUJUI',
              'SETUJUI',
              'setujui',
              'APPROVE',
              'approve',
              'TERIMA',
              'terima',
              'DISETUJUI_PENUH',
              'disetujui',
              'SETUJU',
              'ACC',
              'acc',
            ])
          : _orderedCandidates(_cachedRejectKeputusan, const [
              'DITOLAK',
              'TOLAK',
              'tolak',
              'REJECT',
              'reject',
              'ditolak',
            ]);

      final payloads = candidates
          .map(
            (keputusan) => <String, dynamic>{
              'keputusan': keputusan,
              'disetujui': approve,
              if (cleanNote != null && cleanNote.isNotEmpty) ...{
                'catatan': cleanNote,
                'catatan_penolakan': cleanNote,
                'alasan': cleanNote,
              },
              if (approve && itemPayload.isNotEmpty) 'item': itemPayload,
            },
          )
          .toList(growable: false);

      final acceptedPayload = await _sendDecisionWithFallback(
        path: ApiEndpoints.financeProcurementDecide(current.numericId!),
        payloadVariants: payloads,
      );
      final acceptedKeputusan = acceptedPayload?['keputusan'] as String?;
      if (acceptedKeputusan != null) {
        if (approve) {
          _cachedApproveKeputusan = acceptedKeputusan;
        } else {
          _cachedRejectKeputusan = acceptedKeputusan;
        }
      }
    }

    if (approve) {
      _financeForwardedIds.add(current.idPengadaan);
    } else {
      _financeForwardedIds.remove(current.idPengadaan);
    }

    final updated = current.copyWith(
      status: approve
          ? ProcurementStatus.verifikasiFinance
          : ProcurementStatus.ditolak,
      disetujuiFinanceOleh: approve ? verifierName : null,
      tanggalVerifikasiFinance: approve ? DateTime.now() : null,
      catatanPenolakan: approve ? null : cleanNote,
    );
    _orders[index] = updated;
    return updated;
  }

  /// Stage 3 (Owner): Final approval (`Verifikasi Finance` -> `Disetujui`)
  /// or rejection (`Ditolak`) with note.
  Future<ProcurementOrderModel> ownerApproveOrder(
    String idPengadaan, {
    required bool approve,
    required String approverName,
    String? rejectionNote,
  }) async {
    final index = _orders.indexWhere((o) => o.idPengadaan == idPengadaan);
    if (index == -1) {
      throw StateError('Pengajuan PO $idPengadaan tidak ditemukan.');
    }
    final current = _orders[index];
    if (current.status != ProcurementStatus.verifikasiFinance &&
        current.status != ProcurementStatus.disetujui) {
      throw StateError(
        'Hanya PO berstatus Verifikasi Finance yang dapat diputuskan Owner.',
      );
    }

    final cleanNote = rejectionNote?.trim();
    if (!approve && (cleanNote == null || cleanNote.isEmpty)) {
      throw const FormatException('Catatan alasan penolakan wajib diisi.');
    }

    if (enableRemoteSync && _apiClient != null && current.numericId != null) {
      final candidates = approve
          ? _orderedCandidates(_cachedApproveKeputusan, const [
              'DISETUJUI',
              'SETUJUI',
              'setujui',
              'APPROVE',
              'approve',
              'TERIMA',
              'terima',
              'disetujui',
            ])
          : _orderedCandidates(_cachedRejectKeputusan, const [
              'DITOLAK',
              'TOLAK',
              'tolak',
              'REJECT',
              'reject',
              'ditolak',
            ]);

      final payloads = candidates
          .map(
            (keputusan) => <String, dynamic>{
              'keputusan': keputusan,
              'disetujui': approve,
              if (cleanNote != null && cleanNote.isNotEmpty) ...{
                'catatan': cleanNote,
                'catatan_penolakan': cleanNote,
                'alasan': cleanNote,
              },
            },
          )
          .toList(growable: false);

      try {
        await _sendDecisionWithFallback(
          path: ApiEndpoints.ownerProcurementDecide(current.numericId!),
          payloadVariants: payloads,
        );
      } on ApiException catch (error) {
        final detail = error.detailedMessage.toLowerCase();
        // shortcut: legacy DB row already sits at DISETUJUI before VERIFIKASI_FINANCE was added on backend; finalize locally when Owner approves
        final alreadyDisetujuiOnServer =
            approve &&
            (detail.contains('berstatus disetujui') ||
                detail.contains('sudah disetujui'));
        if (alreadyDisetujuiOnServer) {
          // Proceed cleanly to record local Owner finalization in SharedPreferences.
        } else if (error.statusCode == 404) {
          try {
            await _sendDecisionWithFallback(
              path: ApiEndpoints.financeProcurementDecide(current.numericId!),
              payloadVariants: payloads,
            );
          } on ApiException catch (financeError) {
            final alreadyDecidedOnBackend =
                approve &&
                (financeError.statusCode == 400 ||
                    financeError.statusCode == 409 ||
                    financeError.statusCode == 422);
            if (!alreadyDecidedOnBackend) rethrow;
          }
        } else {
          rethrow;
        }
      }
    }

    _financeForwardedIds.remove(current.idPengadaan);
    if (approve) {
      _ownerFinalizedIds.add(current.idPengadaan);
      await _prefs?.setStringList(
        _ownerApprovedPrefKey,
        _ownerFinalizedIds.toList(growable: false),
      );
    } else {
      _ownerFinalizedIds.remove(current.idPengadaan);
      await _prefs?.setStringList(
        _ownerApprovedPrefKey,
        _ownerFinalizedIds.toList(growable: false),
      );
    }

    final updated = current.copyWith(
      status: approve ? ProcurementStatus.disetujui : ProcurementStatus.ditolak,
      disetujuiOwnerOleh: approve ? approverName : null,
      tanggalApprovalOwner: approve ? DateTime.now() : null,
      catatanPenolakan: approve ? null : cleanNote,
    );
    _orders[index] = updated;
    return updated;
  }

  List<String> _orderedCandidates(String? preferred, List<String> defaults) {
    if (preferred == null) return defaults;
    return [preferred, ...defaults.where((c) => c != preferred)];
  }

  /// Sends a decision request using [_preferredDecisionMethod] (`PATCH`/`POST`/`PUT`)
  /// across compatible Laravel `keputusan` payload variants, remembering what works.
  Future<Map<String, dynamic>?> _sendDecisionWithFallback({
    required String path,
    required List<Map<String, dynamic>> payloadVariants,
  }) async {
    final apiClient = _apiClient!;
    final methodOrder = [
      _preferredDecisionMethod,
      ...['PATCH', 'POST', 'PUT'].where((m) => m != _preferredDecisionMethod),
    ];

    ApiException? lastError;

    for (final payload in payloadVariants) {
      var triedMinimalPayload = false;
      var activePayload = payload;

      while (true) {
        var nextPayloadFallback = false;

        for (final method in methodOrder) {
          try {
            switch (method) {
              case 'POST':
                await apiClient.post<Map<String, dynamic>>(
                  path,
                  data: activePayload,
                );
                break;
              case 'PUT':
                await apiClient.put<Map<String, dynamic>>(
                  path,
                  data: activePayload,
                );
                break;
              default:
                await apiClient.patch<Map<String, dynamic>>(
                  path,
                  data: activePayload,
                );
            }
            _preferredDecisionMethod = method;
            return activePayload;
          } on ApiException catch (error) {
            lastError = error;
            // Wrong HTTP verb for route -> try next verb with same payload.
            if (error.statusCode == 405 || error.statusCode == 404) {
              continue;
            }
            if (error.statusCode == 422 || error.statusCode == 400) {
              final detail = error.detailedMessage.toLowerCase();
              // Workflow state rejection should fail immediately rather than retrying decision keywords.
              if (detail.contains('berstatus') ||
                  detail.contains('tahap ini') ||
                  detail.contains('hanya pengadaan')) {
                rethrow;
              }
              // If extra fields like `item` or `disetujui` caused validation error
              // (not `keputusan`), retry once with minimal `{keputusan, catatan}`.
              if (!detail.contains('keputusan') &&
                  !triedMinimalPayload &&
                  (activePayload.containsKey('item') ||
                      activePayload.containsKey('disetujui'))) {
                triedMinimalPayload = true;
                activePayload = {
                  'keputusan': activePayload['keputusan'],
                  if (activePayload.containsKey('catatan'))
                    'catatan': activePayload['catatan'],
                };
                nextPayloadFallback = true;
                break;
              }
              break;
            }
            rethrow;
          }
        }

        if (!nextPayloadFallback) {
          break;
        }
      }
    }

    if (lastError != null) {
      throw lastError;
    }
    return null;
  }

  /// Post-Approval Goods Receipt (Gudang): Receives approved PO items into warehouse stock.
  Future<ProcurementOrderModel> receiveGoods(
    String idPengadaan, {
    required String receiverName,
    String? deliveryNote,
  }) async {
    final index = _orders.indexWhere((o) => o.idPengadaan == idPengadaan);
    if (index == -1) {
      throw StateError('PO $idPengadaan tidak ditemukan.');
    }
    final current = _orders[index];
    if (current.status != ProcurementStatus.disetujui ||
        current.isFullyReceived) {
      throw StateError(
        'Goods Receipt hanya dapat diproses untuk PO Disetujui yang belum selesai diterima.',
      );
    }

    if (enableRemoteSync && _apiClient != null && current.numericId != null) {
      final poId = current.numericId!;
      final existing = await _findExistingReceiptForOrder(poId);
      final remainingDone = existing?.isPosted == true
          ? await _checkRemainingCompleted(poId)
          : null;

      if (existing != null && existing.isPosted && remainingDone != false) {
        // Already posted on backend; avoid creating a duplicate penerimaan row.
      } else if (existing != null &&
          existing.isDraft &&
          existing.receiptId != null) {
        final posted = await _postDraftReceipt(
          receiptId: existing.receiptId!,
          procurementId: poId,
        );
        if (!posted) {
          throw ApiException(
            'Draf penerimaan (#${existing.receiptId}) sudah ada, namun endpoint posting stok tidak ditemukan.',
            statusCode: 404,
          );
        }
      } else {
        final res = await _postReceiptWithFallback(
          path: ApiEndpoints.procurementReceive(poId),
          order: current,
          deliveryNote: deliveryNote?.trim(),
        );
        final created = _parseReceiptRecord(ApiClient.unwrapData(res.data));
        if (created != null && created.receiptId != null && created.isDraft) {
          final posted = await _postDraftReceipt(
            receiptId: created.receiptId!,
            procurementId: poId,
          );
          if (!posted) {
            throw ApiException(
              'Penerimaan tersimpan sebagai DRAFT (#${created.receiptId}), namun endpoint posting stok tidak ditemukan.',
              statusCode: 404,
            );
          }
        }
      }
    }

    _financeForwardedIds.remove(current.idPengadaan);
    await _recordReceivedOrder(current.idPengadaan);

    final updatedItems = current.items
        .map((item) {
          _cashierRepository.incrementProductStock(
            item.idProduk,
            item.jumlahDiminta,
          );
          return item.copyWith(jumlahDiterima: item.jumlahDiminta);
        })
        .toList(growable: false);

    final updated = current.copyWith(
      status: ProcurementStatus.selesaiDiterima,
      items: updatedItems,
      diterimaOleh: receiverName,
      tanggalDiterima: DateTime.now(),
      catatanPenerimaan: deliveryNote?.trim(),
    );
    _orders[index] = updated;
    return updated;
  }

  Future<void> _recordReceivedOrder(String idPengadaan) async {
    if (_receivedOrderIds.add(idPengadaan)) {
      await _persistReceivedIds();
    }
  }

  Future<void> _persistReceivedIds() async {
    await _prefs?.setStringList(
      _receivedPoPrefKey,
      _receivedOrderIds.toList(growable: false),
    );
  }

  ({int? receiptId, bool isDraft, bool isPosted})? _parseReceiptRecord(
    dynamic raw,
  ) {
    if (raw is! Map<String, dynamic>) return null;
    final nested = raw['penerimaan'] ?? raw['draft'];
    final map = nested is Map<String, dynamic> ? nested : raw;
    final receiptId = int.tryParse(
      (map['id_penerimaan'] ?? map['id'] ?? '').toString(),
    );
    final status = (map['status'] ?? '').toString().trim().toUpperCase();
    final hasPostedAt =
        map['posted_at'] != null &&
        map['posted_at'].toString().trim().isNotEmpty;
    final isPosted =
        hasPostedAt ||
        status == 'POSTED' ||
        status == 'SELESAI' ||
        status == 'DITERIMA' ||
        status == 'FINAL';
    final isDraft =
        !isPosted &&
        (status == 'DRAFT' ||
            status == 'OPEN' ||
            (receiptId != null && map.containsKey('status') && status.isEmpty));
    if (receiptId == null && !isDraft && !isPosted) return null;
    return (receiptId: receiptId, isDraft: isDraft, isPosted: isPosted);
  }

  Future<({int? receiptId, bool isDraft, bool isPosted})?>
  _findExistingReceiptForOrder(int procurementId) async {
    final apiClient = _apiClient;
    if (apiClient == null) return null;

    ({int? receiptId, bool isDraft, bool isPosted})? pickFromList(List items) {
      ({int? receiptId, bool isDraft, bool isPosted})? draftCandidate;
      for (final raw in items.whereType<Map<String, dynamic>>()) {
        final rawPoId = raw['id_pengadaan']?.toString();
        if (rawPoId != null && rawPoId != '$procurementId') continue;
        final rec = _parseReceiptRecord(raw);
        if (rec == null) continue;
        if (rec.isPosted) return rec;
        if (rec.isDraft && rec.receiptId != null) {
          draftCandidate = rec;
        }
      }
      return draftCandidate;
    }

    try {
      final detailRes = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.procurementById(procurementId),
      );
      final data = ApiClient.unwrapData(detailRes.data);
      if (data is Map<String, dynamic>) {
        final rawList =
            data['penerimaan'] ??
            data['penerimaans'] ??
            data['riwayat_penerimaan'];
        if (rawList is List) {
          final found = pickFromList(rawList);
          if (found != null) return found;
        } else if (rawList is Map<String, dynamic>) {
          final found = _parseReceiptRecord(rawList);
          if (found != null) return found;
        }
      }
    } on ApiException catch (error) {
      if (error.isUnauthorized) rethrow;
    }

    try {
      final listRes = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.procurementReceipts,
        queryParameters: {'id_pengadaan': procurementId},
      );
      final list = ApiClient.unwrapList(listRes.data);
      return pickFromList(list);
    } on ApiException catch (error) {
      if (error.isUnauthorized) rethrow;
      return null;
    }
  }

  /// Checks `/gudang/pengadaan/{id}/sisa` to determine if all items are fully received.
  /// Returns `null` when the endpoint is unavailable or status is indeterminate.
  Future<bool?> _checkRemainingCompleted(int procurementId) async {
    final apiClient = _apiClient;
    if (apiClient == null) return null;

    try {
      final res = await apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.procurementRemaining(procurementId),
      );
      final data = ApiClient.unwrapData(res.data);

      bool? evaluateItemList(List items, {num? headerReceived}) {
        final rows = items.whereType<Map<String, dynamic>>().toList(
          growable: false,
        );
        if (rows.isEmpty) return null;
        var allZeroRemaining = true;
        var anyReceived = (headerReceived ?? 0) > 0;
        for (final row in rows) {
          final sisa = _readNum(
            row['sisa'] ??
                row['sisa_diterima'] ??
                row['qty_sisa'] ??
                row['belum_diterima'],
          );
          final diterima = _readNum(
            row['jumlah_diterima'] ??
                row['total_diterima'] ??
                row['sudah_diterima'] ??
                row['diterima'],
          );
          final diminta = _readNum(row['jumlah_diminta'] ?? row['jumlah']);
          if ((diterima ?? 0) > 0 || ((diminta ?? 0) > 0 && sisa == 0)) {
            anyReceived = true;
          }
          if (sisa == null || sisa > 0) {
            allZeroRemaining = false;
          }
        }
        return anyReceived && allZeroRemaining;
      }

      if (data is List) {
        return evaluateItemList(data);
      }
      if (data is Map<String, dynamic>) {
        if (data['semua_diterima'] == true ||
            data['selesai'] == true ||
            data['bisa_diterima'] == false) {
          return true;
        }
        final statusStr = (data['status'] ?? '')
            .toString()
            .trim()
            .toUpperCase();
        if (statusStr == 'SELESAI' ||
            statusStr == 'SELESAI_DITERIMA' ||
            statusStr == 'DITERIMA' ||
            statusStr == 'DITERIMA_PENUH' ||
            statusStr == 'TUTUP') {
          return true;
        }
        final headerReceived = _readNum(
          data['total_diterima'] ?? data['jumlah_diterima'],
        );
        final rawItemsCandidate =
            data['item'] ??
            data['items'] ??
            (data['sisa'] is List ? data['sisa'] : null) ??
            data['detail'] ??
            data['pengadaan_item'];
        if (rawItemsCandidate is List) {
          return evaluateItemList(
            rawItemsCandidate,
            headerReceived: headerReceived,
          );
        }
        final totalRemaining = _readNum(
          data['sisa_total'] ?? data['total_sisa'] ?? data['sisa'],
        );
        if (totalRemaining != null) {
          if (totalRemaining > 0) return false;
          if ((headerReceived ?? 0) > 0) return true;
        }
      }
      return null;
    } on ApiException catch (error) {
      if (error.isUnauthorized) rethrow;
      return null;
    }
  }

  num? _readNum(dynamic value) {
    if (value is num) return value;
    if (value is String) return num.tryParse(value.trim());
    return null;
  }

  /// Posts a `DRAFT` Goods Receipt so backend commits stock and updates PO progress.
  Future<bool> _postDraftReceipt({
    required int receiptId,
    int? procurementId,
  }) async {
    final apiClient = _apiClient!;
    final routes = [
      ApiEndpoints.postProcurementReceipt(receiptId),
      if (procurementId != null)
        ApiEndpoints.postNestedProcurementReceipt(procurementId, receiptId),
    ];

    for (final path in routes) {
      Response<Map<String, dynamic>>? postRes;
      try {
        postRes = await apiClient.post<Map<String, dynamic>>(
          path,
          data: const <String, dynamic>{},
        );
      } on ApiException catch (error) {
        if (error.statusCode == 405) {
          try {
            postRes = await apiClient.patch<Map<String, dynamic>>(
              path,
              data: const <String, dynamic>{},
            );
          } on ApiException catch (patchErr) {
            if (patchErr.statusCode == 404) continue;
            rethrow;
          }
        } else if (error.statusCode == 404) {
          continue;
        } else {
          rethrow;
        }
      }

      final parsed = _parseReceiptRecord(ApiClient.unwrapData(postRes.data));
      if (parsed != null && parsed.isDraft) {
        throw const ApiException(
          'Server memproses permintaan posting, tetapi status penerimaan masih DRAFT.',
          statusCode: 422,
        );
      }
      return true;
    }

    return false;
  }

  /// Sends Goods Receipt aligned with `penerimaan` + `penerimaan_item` schema
  /// while preserving non-generic validation errors if later fallbacks fail.
  Future<Response<Map<String, dynamic>>> _postReceiptWithFallback({
    required String path,
    required ProcurementOrderModel order,
    String? deliveryNote,
  }) async {
    final apiClient = _apiClient!;
    final hasNote = deliveryNote != null && deliveryNote.isNotEmpty;
    final now = DateTime.now();
    final receiptDate =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    num totalQty = 0;

    final mappedItems = order.items
        .map((item) {
          final idItemInt = item.idItem != null
              ? int.tryParse(item.idItem!)
              : null;
          final idProduk = int.tryParse(item.idProduk) ?? item.idProduk;
          final rawQty = item.jumlahDiminta;
          final qty = rawQty % 1 == 0 ? rawQty.toInt() : rawQty;
          totalQty += qty;
          return <String, dynamic>{
            if (idItemInt != null) ...{
              'id_pengadaan_item': idItemInt,
              'id_item': idItemInt,
            },
            'id_produk': idProduk,
            'jumlah': qty,
            'jumlah_diterima': qty,
            'jumlah_terima': qty,
            'qty_diterima': qty,
            if (item.perkiraanHarga > 0)
              'harga_modal': item.perkiraanHarga.round(),
          };
        })
        .toList(growable: false);

    final formattedTotalQty = totalQty % 1 == 0
        ? totalQty.toInt()
        : totalQty.toDouble();

    final baseHeader = <String, dynamic>{
      'tanggal_penerimaan': receiptDate,
      if (hasNote) ...{
        'nomor_surat_jalan': deliveryNote,
        'catatan': deliveryNote,
      },
    };

    final arrayPayloads = [
      <String, dynamic>{
        ...baseHeader,
        'id_pengadaan': order.numericId!,
        if (order.supplier.numericId != null)
          'id_supplier': order.supplier.numericId,
        if (mappedItems.isNotEmpty) 'jumlah_diterima': formattedTotalQty,
        'item': mappedItems,
      },
      <String, dynamic>{...baseHeader, 'item': mappedItems},
      <String, dynamic>{
        ...baseHeader,
        if (mappedItems.isNotEmpty) 'jumlah_diterima': formattedTotalQty,
        'items': mappedItems,
      },
      <String, dynamic>{
        ...baseHeader,
        if (mappedItems.isNotEmpty) 'jumlah_diterima': formattedTotalQty,
        'barang': mappedItems,
      },
    ];

    bool isMissingItemsError(ApiException err) =>
        err.detailedMessage.toLowerCase().contains('minimal satu barang');

    ApiException? bestError;
    void recordError(ApiException error) {
      if (bestError == null ||
          (isMissingItemsError(bestError!) && !isMissingItemsError(error))) {
        bestError = error;
      }
    }

    for (final payload in arrayPayloads) {
      try {
        return await apiClient.post<Map<String, dynamic>>(path, data: payload);
      } on ApiException catch (error) {
        recordError(error);
        if (error.statusCode == 405) {
          try {
            return await apiClient.patch<Map<String, dynamic>>(
              path,
              data: payload,
            );
          } on ApiException catch (patchErr) {
            recordError(patchErr);
            if (patchErr.statusCode == 422 || patchErr.statusCode == 400) {
              continue;
            }
            rethrow;
          }
        }
        if (error.statusCode == 422 || error.statusCode == 400) {
          continue;
        }
        rethrow;
      }
    }

    throw bestError ??
        const ApiException(
          'Gagal mengirim penerimaan barang.',
          statusCode: 422,
        );
  }

  void _replaceSupplier(SupplierModel supplier) {
    final idx = _suppliers.indexWhere((s) => s.id == supplier.id);
    if (idx != -1) {
      _suppliers[idx] = supplier;
    } else {
      _suppliers.add(supplier);
    }
  }

  /// Clears cached procurement orders and suppliers on logout.
  void clearCache() {
    if (!enableRemoteSync) return;
    _orders.clear();
    _suppliers.clear();
  }
}
