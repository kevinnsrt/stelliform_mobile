import 'package:flutter/material.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';

/// Master Supplier model mapping Laravel `supplier` table.
class SupplierModel {
  /// Creates a [SupplierModel].
  const SupplierModel({
    required this.id,
    required this.namaSupplier,
    this.kontakPerson = '',
    this.telepon = '',
    this.email = '',
    this.alamat = '',
    this.catatan = '',
    this.isActive = true,
  });

  /// Stringified supplier ID (`id_supplier`).
  final String id;

  /// Supplier company / vendor name (`nama_supplier`).
  final String namaSupplier;

  /// PIC / contact person (`kontak_person`).
  final String kontakPerson;

  /// Phone / WhatsApp (`telepon`).
  final String telepon;

  /// Email address (`email`).
  final String email;

  /// Warehouse / office address (`alamat`).
  final String alamat;

  /// Optional internal notes (`catatan`).
  final String catatan;

  /// Active status flag (`is_active`).
  final bool isActive;

  /// Integer primary key `id_supplier` when synced with backend.
  int? get numericId => int.tryParse(id);

  /// Parses a [SupplierModel] from JSON.
  factory SupplierModel.fromJson(Map<String, dynamic> json) {
    return SupplierModel(
      id: (json['id_supplier'] ?? json['id'] ?? '').toString(),
      namaSupplier: (json['nama_supplier'] ?? json['name'] ?? '').toString(),
      kontakPerson: (json['kontak_person'] ?? '').toString(),
      telepon: (json['telepon'] ?? json['phone'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      alamat: (json['alamat'] ?? json['address'] ?? '').toString(),
      catatan: (json['catatan'] ?? '').toString(),
      isActive: _parseBool(json['is_active'], fallback: true),
    );
  }

  /// Serializes this supplier for API create/update calls.
  Map<String, dynamic> toJson() {
    return {
      'nama_supplier': namaSupplier.trim(),
      if (kontakPerson.trim().isNotEmpty) 'kontak_person': kontakPerson.trim(),
      if (telepon.trim().isNotEmpty) 'telepon': telepon.trim(),
      if (email.trim().isNotEmpty) 'email': email.trim(),
      if (alamat.trim().isNotEmpty) 'alamat': alamat.trim(),
      if (catatan.trim().isNotEmpty) 'catatan': catatan.trim(),
      'is_active': isActive,
    };
  }

  /// Returns a copy with selectively updated fields.
  SupplierModel copyWith({
    String? id,
    String? namaSupplier,
    String? kontakPerson,
    String? telepon,
    String? email,
    String? alamat,
    String? catatan,
    bool? isActive,
  }) {
    return SupplierModel(
      id: id ?? this.id,
      namaSupplier: namaSupplier ?? this.namaSupplier,
      kontakPerson: kontakPerson ?? this.kontakPerson,
      telepon: telepon ?? this.telepon,
      email: email ?? this.email,
      alamat: alamat ?? this.alamat,
      catatan: catatan ?? this.catatan,
      isActive: isActive ?? this.isActive,
    );
  }
}

/// Multi-level procurement approval workflow states.
enum ProcurementStatus {
  diajukan,
  verifikasiFinance,
  disetujui,
  diterimaSebagian,
  ditolak,
  selesaiDiterima;

  /// Canonical Indonesian workflow label.
  String get label => switch (this) {
    ProcurementStatus.diajukan => 'Diajukan',
    ProcurementStatus.verifikasiFinance => 'Verifikasi Finance',
    ProcurementStatus.disetujui => 'Disetujui',
    ProcurementStatus.diterimaSebagian => 'Diterima Sebagian',
    ProcurementStatus.ditolak => 'Ditolak',
    ProcurementStatus.selesaiDiterima => 'Selesai Diterima',
  };

  /// Detailed next-step guidance for the active stage.
  String get stageDescription => switch (this) {
    ProcurementStatus.diajukan => 'Menunggu Verifikasi Finance',
    ProcurementStatus.verifikasiFinance => 'Menunggu Approval Owner',
    ProcurementStatus.disetujui => 'Siap Penerimaan Barang (Goods Receipt)',
    ProcurementStatus.diterimaSebagian =>
      'Diterima Sebagian — Menunggu Susulan Supplier',
    ProcurementStatus.ditolak => 'Pengajuan PO Ditolak',
    ProcurementStatus.selesaiDiterima => 'Barang Sudah Masuk Stok Gudang',
  };

  /// Canonical backend status string.
  String get backendCode => switch (this) {
    ProcurementStatus.diajukan => 'DIAJUKAN',
    ProcurementStatus.verifikasiFinance => 'VERIFIKASI_FINANCE',
    ProcurementStatus.disetujui => 'DISETUJUI',
    ProcurementStatus.diterimaSebagian => 'DITERIMA_SEBAGIAN',
    ProcurementStatus.ditolak => 'DITOLAK',
    ProcurementStatus.selesaiDiterima => 'SELESAI',
  };

  /// Semantic status color.
  Color get color => colorFor(AppPalette.light);

  /// Adaptive semantic status color for the active [AppPalette].
  Color colorFor(AppPalette palette) => switch (this) {
    ProcurementStatus.diajukan => palette.info,
    ProcurementStatus.verifikasiFinance => palette.warning,
    ProcurementStatus.disetujui => palette.success,
    ProcurementStatus.diterimaSebagian => palette.warning,
    ProcurementStatus.ditolak => palette.danger,
    ProcurementStatus.selesaiDiterima => palette.primary,
  };

  /// Soft translucent badge background color.
  Color get softColor => softColorFor(AppPalette.light);

  /// Adaptive soft translucent badge background color for [palette].
  Color softColorFor(AppPalette palette) => switch (this) {
    ProcurementStatus.diajukan => palette.infoSoft,
    ProcurementStatus.verifikasiFinance => palette.warningSoft,
    ProcurementStatus.disetujui => palette.successSoft,
    ProcurementStatus.diterimaSebagian => palette.warningSoft,
    ProcurementStatus.ditolak => palette.dangerSoft,
    ProcurementStatus.selesaiDiterima => palette.primarySoft,
  };

  /// Parses backend or local status string into [ProcurementStatus].
  static ProcurementStatus fromBackend(String? raw) {
    final normalized = (raw ?? '')
        .trim()
        .toUpperCase()
        .replaceAll('-', '_')
        .replaceAll(' ', '_');
    switch (normalized) {
      case 'VERIFIKASI_FINANCE':
      case 'DISETUJUI_FINANCE':
      case 'MENUNGGU_OWNER':
      case 'FORWARDED_TO_OWNER':
        return ProcurementStatus.verifikasiFinance;
      case 'DISETUJUI':
      case 'APPROVED':
      case 'SETUJU':
        return ProcurementStatus.disetujui;
      case 'DITERIMA_SEBAGIAN':
      case 'PARTIAL':
        return ProcurementStatus.diterimaSebagian;
      case 'DITOLAK':
      case 'REJECTED':
      case 'TOLAK':
        return ProcurementStatus.ditolak;
      case 'SELESAI':
      case 'SELESAI_DITERIMA':
      case 'SELESAI_PENUH':
      case 'DITERIMA':
      case 'DITERIMA_PENUH':
      case 'TERIMA_PENUH':
      case 'TERPENUHI':
      case 'SUDAH_DITERIMA':
      case 'CLOSED':
      case 'TUTUP':
      case 'COMPLETED':
      case 'DONE':
      case 'POSTED':
        return ProcurementStatus.selesaiDiterima;
      case 'DIAJUKAN':
      case 'MENUNGGU_FINANCE':
      case 'MENUNGGU_PERSETUJUAN':
      case 'MENUNGGU':
      case 'PENDING':
      case 'DRAFT':
      default:
        return ProcurementStatus.diajukan;
    }
  }
}

/// Requested building material line item mapping the `pengadaan_item` table.
class ProcurementItemModel {
  /// Creates a [ProcurementItemModel].
  const ProcurementItemModel({
    required this.idProduk,
    required this.namaProduk,
    required this.sku,
    required this.satuan,
    required this.jumlahDiminta,
    required this.perkiraanHarga,
    this.idItem,
    this.jumlahDiterima = 0,
    this.sisaBelumDiterima,
    this.catatanPenerimaan,
    this.subtotalOverride,
  });

  /// Line item ID when persisted remotely (`id_pengadaan_item` / `id_item`).
  final String? idItem;

  /// Target SKU product ID (`id_produk`).
  final String idProduk;

  /// Product name snapshot.
  final String namaProduk;

  /// SKU code.
  final String sku;

  /// Synchronized inventory unit label (`Sak`, `Meter`, `Kubik`, `Biji`, `Dus`, `Batang`).
  final String satuan;

  /// Requested PO quantity (`jumlah_diminta`).
  final double jumlahDiminta;

  /// Received physical quantity during Goods Receipt (`jumlah_diterima`).
  final double jumlahDiterima;

  /// Estimated unit purchase price in IDR (`perkiraan_harga` / `harga_satuan` / `harga`).
  final double perkiraanHarga;

  /// Explicit remaining quantity from backend (`sisa_belum_diterima`), if provided.
  final double? sisaBelumDiterima;

  /// Warehouse shortage/damage note recorded during partial receipt (`catatan_penerimaan`).
  final String? catatanPenerimaan;

  /// Optional explicit backend subtotal when unit price is omitted.
  final double? subtotalOverride;

  /// Estimated line subtotal (`jumlahDiminta * perkiraanHarga` or explicit backend subtotal).
  double get estimasiSubtotal {
    final computed = jumlahDiminta * perkiraanHarga;
    if (computed > 0) return computed;
    return subtotalOverride ?? 0;
  }

  /// Remaining unreceived quantity.
  double get sisaDiterima =>
      sisaBelumDiterima ??
      (jumlahDiminta - jumlahDiterima).clamp(0, double.infinity);

  /// Formats [jumlahDiminta] concisely with unit.
  String get formattedQuantity {
    final qtyText = jumlahDiminta % 1 == 0
        ? jumlahDiminta.toInt().toString()
        : jumlahDiminta.toStringAsFixed(1);
    return '$qtyText $satuan';
  }

  /// Hydrates a [ProcurementItemModel] from `pengadaan_item` table JSON.
  factory ProcurementItemModel.fromJson(Map<String, dynamic> json) {
    final produk = json['produk'] as Map<String, dynamic>?;
    final qty = _parseDouble(
      json['jumlah_diminta'] ??
          json['jumlah'] ??
          json['qty'] ??
          json['kuantitas'],
      fallback: 1,
    );
    final rawSubtotal = _parseDouble(
      json['subtotal'] ??
          json['sub_total'] ??
          json['total_harga'] ??
          json['estimasi_subtotal'],
    );
    var unitPrice = _parseFirstPositive([
      json['perkiraan_harga'],
      json['harga_pengadaan'],
      json['harga_perkiraan'],
      json['harga_satuan'],
      json['harga_beli'],
      json['harga_disetujui'],
      json['estimasi_harga'],
      json['harga'],
      json['nominal'],
    ]);
    if (unitPrice <= 0 && rawSubtotal > 0 && qty > 0) {
      unitPrice = rawSubtotal / qty;
    }
    if (unitPrice <= 0) {
      unitPrice = _parseFirstPositive([
        produk?['harga_modal'],
        produk?['harga_beli'],
        produk?['harga'],
      ]);
    }

    return ProcurementItemModel(
      idItem: (json['id_pengadaan_item'] ?? json['id_item'] ?? json['id'])
          ?.toString(),
      idProduk: (json['id_produk'] ?? produk?['id_produk'] ?? '').toString(),
      namaProduk:
          (json['nama_produk_snapshot'] ??
                  json['nama_produk'] ??
                  produk?['nama_produk'] ??
                  'Produk #${json['id_produk'] ?? ''}')
              .toString(),
      sku: (json['kode_sku'] ?? produk?['kode_sku'] ?? '-').toString(),
      satuan: (json['satuan'] ?? produk?['satuan'] ?? 'unit').toString(),
      jumlahDiminta: qty,
      jumlahDiterima: _parseDouble(
        json['jumlah_diterima'] ??
            json['qty_diterima'] ??
            json['total_diterima'] ??
            json['sudah_diterima'],
      ),
      sisaBelumDiterima:
          (json['sisa_belum_diterima'] ?? json['sisa']) != null
          ? _parseDouble(json['sisa_belum_diterima'] ?? json['sisa'])
          : null,
      catatanPenerimaan: json['catatan_penerimaan']?.toString(),
      perkiraanHarga: unitPrice,
      subtotalOverride: rawSubtotal > 0 ? rawSubtotal : null,
    );
  }

  /// Serializes this PO line for API requests (`pengadaan_item`).
  Map<String, dynamic> toPayload() {
    return {
      if (idItem != null && int.tryParse(idItem!) != null)
        'id_pengadaan_item': int.parse(idItem!),
      'id_produk': int.tryParse(idProduk) ?? idProduk,
      'jumlah_diminta': jumlahDiminta,
      'perkiraan_harga': perkiraanHarga,
      'harga_satuan': perkiraanHarga,
      'satuan': satuan.toLowerCase(),
    };
  }

  /// Returns a copy with updated received quantity, note, or unit price.
  ProcurementItemModel copyWith({
    double? jumlahDiterima,
    double? sisaBelumDiterima,
    String? catatanPenerimaan,
    double? perkiraanHarga,
  }) {
    return ProcurementItemModel(
      idItem: idItem,
      idProduk: idProduk,
      namaProduk: namaProduk,
      sku: sku,
      satuan: satuan,
      jumlahDiminta: jumlahDiminta,
      jumlahDiterima: jumlahDiterima ?? this.jumlahDiterima,
      sisaBelumDiterima: sisaBelumDiterima ?? this.sisaBelumDiterima,
      catatanPenerimaan: catatanPenerimaan ?? this.catatanPenerimaan,
      perkiraanHarga: perkiraanHarga ?? this.perkiraanHarga,
      subtotalOverride: subtotalOverride,
    );
  }
}

/// Multi-level Purchase Order record mapping `pengadaan` + `pengadaan_item` tables.
class ProcurementOrderModel {
  /// Creates a [ProcurementOrderModel].
  const ProcurementOrderModel({
    required this.idPengadaan,
    required this.nomorPengadaan,
    required this.supplier,
    required this.namaPengaju,
    required this.tanggalPengajuan,
    required this.status,
    required this.items,
    this.alasan = '',
    this.catatanPenolakan,
    this.disetujuiFinanceOleh,
    this.tanggalVerifikasiFinance,
    this.disetujuiOwnerOleh,
    this.tanggalApprovalOwner,
    this.diterimaOleh,
    this.tanggalDiterima,
    this.catatanPenerimaan,
    this.catatanFinance,
    this.statusTindakLanjut,
    this.headerTotalEstimasi,
    this.itemCount,
  });

  /// Primary PO identifier (`id_pengadaan`).
  final String idPengadaan;

  /// Human-readable PO document code (`nomor_pengadaan`), e.g. `PO-20261206-001`.
  final String nomorPengadaan;

  /// Selected target supplier.
  final SupplierModel supplier;

  /// Gudang requester name.
  final String namaPengaju;

  /// Initial PO submission timestamp.
  final DateTime tanggalPengajuan;

  /// Current multi-level workflow status.
  final ProcurementStatus status;

  /// Itemized requested products from `pengadaan_item`.
  final List<ProcurementItemModel> items;

  /// Business reason / urgency justification (`alasan`).
  final String alasan;

  /// Mandatory rejection note when status is [ProcurementStatus.ditolak].
  final String? catatanPenolakan;

  /// Finance officer who verified & forwarded the PO to Owner.
  final String? disetujuiFinanceOleh;

  /// Timestamp when Finance verified the PO.
  final DateTime? tanggalVerifikasiFinance;

  /// Owner who performed final approval.
  final String? disetujuiOwnerOleh;

  /// Timestamp when Owner approved the PO.
  final DateTime? tanggalApprovalOwner;

  /// Warehouse officer who completed Goods Receipt.
  final String? diterimaOleh;

  /// Timestamp when goods were received into stock.
  final DateTime? tanggalDiterima;

  /// Optional delivery/surat jalan note recorded on Goods Receipt.
  final String? catatanPenerimaan;

  /// Finance follow-up confirmation note for partial receipts (`catatan_finance`).
  final String? catatanFinance;

  /// Follow-up workflow state (`MENUNGGU_FINANCE`, `DIKONFIRMASI_SUPPLIER`).
  final String? statusTindakLanjut;

  /// Optional header total parsed from `pengadaan` when `pengadaan_item` is not yet eager-loaded.
  final double? headerTotalEstimasi;

  /// Optional item count parsed from `pengadaan_item_count` / `item_count`.
  final int? itemCount;

  /// Integer primary key `id_pengadaan` when synced remotely.
  int? get numericId => int.tryParse(idPengadaan);

  /// Total estimated PO value in IDR.
  double get totalEstimasi {
    final sum = items.fold<double>(
      0,
      (total, item) => total + item.estimasiSubtotal,
    );
    if (sum > 0) return sum;
    return headerTotalEstimasi ?? 0;
  }

  /// Count of distinct product lines requested.
  int get totalItemCount => items.isNotEmpty ? items.length : (itemCount ?? 0);

  /// Whether line item prices are missing/need detail hydration.
  bool get needsItemHydration =>
      items.isEmpty || items.every((item) => item.perkiraanHarga <= 0);

  /// Total units requested across all items.
  double get totalDiminta =>
      items.fold<double>(0, (sum, item) => sum + item.jumlahDiminta);

  /// Total units received across all items.
  double get totalDiterima =>
      items.fold<double>(0, (sum, item) => sum + item.jumlahDiterima);

  /// Concise received/ordered progress label (e.g. `80/100`).
  String get progressLabel {
    final rec = totalDiterima % 1 == 0
        ? totalDiterima.toInt().toString()
        : totalDiterima.toStringAsFixed(1);
    final req = totalDiminta % 1 == 0
        ? totalDiminta.toInt().toString()
        : totalDiminta.toStringAsFixed(1);
    return '$rec/$req';
  }

  /// Whether all requested items already meet or exceed their ordered quantities.
  bool get isFullyReceived =>
      items.isNotEmpty &&
      items.every(
        (item) =>
            item.jumlahDiminta > 0 && item.jumlahDiterima >= item.jumlahDiminta,
      );

  /// Parses a [ProcurementOrderModel] from backend `pengadaan` + `pengadaan_item` JSON.
  factory ProcurementOrderModel.fromJson(Map<String, dynamic> json) {
    final supplierMap = json['supplier'] as Map<String, dynamic>?;
    final pengajuMap =
        (json['pengaju'] ?? json['user'] ?? json['pembuat'])
            as Map<String, dynamic>?;
    final rawItems =
        (json['pengadaan_item'] ??
                json['pengadaan_items'] ??
                json['pengadaanItem'] ??
                json['item'] ??
                json['items'] ??
                json['detail'] ??
                json['details'])
            as List? ??
        const [];
    final rawReceiptSource =
        json['penerimaan'] ?? json['penerimaans'] ?? json['riwayat_penerimaan'];
    final receipts = rawReceiptSource is List
        ? rawReceiptSource.whereType<Map<String, dynamic>>().toList(
            growable: false,
          )
        : rawReceiptSource is Map<String, dynamic>
        ? [rawReceiptSource]
        : const <Map<String, dynamic>>[];
    Map<String, dynamic>? postedReceipt;
    for (final receipt in receipts) {
      final rStatus = (receipt['status'] ?? '').toString().trim().toUpperCase();
      if (rStatus == 'POSTED' ||
          rStatus == 'SELESAI' ||
          rStatus == 'DITERIMA' ||
          receipt['posted_at'] != null) {
        postedReceipt = receipt;
      }
    }

    final parsedItems = rawItems
        .whereType<Map<String, dynamic>>()
        .map(ProcurementItemModel.fromJson)
        .toList(growable: false);
    var status = ProcurementStatus.fromBackend(
      (json['status'] ?? json['status_label'])?.toString(),
    );
    final allItemsReceived =
        parsedItems.isNotEmpty &&
        parsedItems.every(
          (item) =>
              item.jumlahDiminta > 0 &&
              item.jumlahDiterima >= item.jumlahDiminta,
        );
    if (status == ProcurementStatus.disetujui && allItemsReceived) {
      status = ProcurementStatus.selesaiDiterima;
    }

    final parsedHeaderTotal = _parseFirstPositive([
      json['total_estimasi'],
      json['total_harga'],
      json['total_perkiraan'],
      json['estimasi_total'],
      json['total_biaya'],
      json['total_pengadaan'],
      json['total'],
    ]);

    final parsedItemCount =
        (json['pengadaan_item_count'] ??
                json['item_count'] ??
                json['total_item'])
            as num?;

    final receiptUser = postedReceipt?['pengguna'] ?? postedReceipt?['user'];
    final receiptUserName = receiptUser is Map<String, dynamic>
        ? (receiptUser['name'] ?? receiptUser['nama'])?.toString()
        : null;

    return ProcurementOrderModel(
      idPengadaan: (json['id_pengadaan'] ?? json['id'] ?? '').toString(),
      nomorPengadaan:
          (json['nomor_pengadaan'] ?? 'PO-${json['id_pengadaan'] ?? 'NEW'}')
              .toString(),
      supplier: supplierMap != null
          ? SupplierModel.fromJson(supplierMap)
          : SupplierModel(
              id: (json['id_supplier'] ?? '0').toString(),
              namaSupplier: (json['nama_supplier'] ?? 'Supplier').toString(),
            ),
      namaPengaju:
          (json['nama_pengaju'] ??
                  pengajuMap?['name'] ??
                  pengajuMap?['nama'] ??
                  'Staff Gudang')
              .toString(),
      tanggalPengajuan:
          DateTime.tryParse((json['tanggal_pengajuan'] ?? '').toString()) ??
          DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
      status: status,
      items: parsedItems,
      alasan: (json['alasan'] ?? json['catatan'] ?? '').toString(),
      catatanPenolakan:
          (json['catatan_penolakan'] ??
                  json['alasan_penolakan'] ??
                  json['catatan_keputusan'])
              ?.toString(),
      disetujuiFinanceOleh:
          (json['disetujui_finance_oleh'] ?? json['pemutus']?['name'])
              ?.toString(),
      tanggalVerifikasiFinance: DateTime.tryParse(
        (json['tanggal_verifikasi_finance'] ?? json['tanggal_keputusan'] ?? '')
            .toString(),
      ),
      disetujuiOwnerOleh: json['disetujui_owner_oleh']?.toString(),
      tanggalApprovalOwner: DateTime.tryParse(
        (json['tanggal_approval_owner'] ?? '').toString(),
      ),
      diterimaOleh:
          (json['diterima_oleh'] ??
                  receiptUserName ??
                  (postedReceipt != null
                      ? postedReceipt['id_pengguna']?.toString()
                      : null))
              ?.toString(),
      tanggalDiterima: DateTime.tryParse(
        (json['tanggal_diterima'] ??
                postedReceipt?['posted_at'] ??
                postedReceipt?['tanggal_penerimaan'] ??
                '')
            .toString(),
      ),
      catatanPenerimaan:
          (json['catatan_penerimaan'] ??
                  postedReceipt?['nomor_surat_jalan'] ??
                  postedReceipt?['catatan'])
              ?.toString(),
      catatanFinance: json['catatan_finance']?.toString(),
      statusTindakLanjut: json['status_tindak_lanjut']?.toString(),
      headerTotalEstimasi: parsedHeaderTotal > 0 ? parsedHeaderTotal : null,
      itemCount: parsedItemCount?.toInt(),
    );
  }

  /// Returns a copy with selectively updated workflow fields.
  ProcurementOrderModel copyWith({
    ProcurementStatus? status,
    List<ProcurementItemModel>? items,
    String? catatanPenolakan,
    String? disetujuiFinanceOleh,
    DateTime? tanggalVerifikasiFinance,
    String? disetujuiOwnerOleh,
    DateTime? tanggalApprovalOwner,
    String? diterimaOleh,
    DateTime? tanggalDiterima,
    String? catatanPenerimaan,
    String? catatanFinance,
    String? statusTindakLanjut,
    double? headerTotalEstimasi,
  }) {
    return ProcurementOrderModel(
      idPengadaan: idPengadaan,
      nomorPengadaan: nomorPengadaan,
      supplier: supplier,
      namaPengaju: namaPengaju,
      tanggalPengajuan: tanggalPengajuan,
      status: status ?? this.status,
      items: items ?? this.items,
      alasan: alasan,
      catatanPenolakan: catatanPenolakan ?? this.catatanPenolakan,
      disetujuiFinanceOleh: disetujuiFinanceOleh ?? this.disetujuiFinanceOleh,
      tanggalVerifikasiFinance:
          tanggalVerifikasiFinance ?? this.tanggalVerifikasiFinance,
      disetujuiOwnerOleh: disetujuiOwnerOleh ?? this.disetujuiOwnerOleh,
      tanggalApprovalOwner: tanggalApprovalOwner ?? this.tanggalApprovalOwner,
      diterimaOleh: diterimaOleh ?? this.diterimaOleh,
      tanggalDiterima: tanggalDiterima ?? this.tanggalDiterima,
      catatanPenerimaan: catatanPenerimaan ?? this.catatanPenerimaan,
      catatanFinance: catatanFinance ?? this.catatanFinance,
      statusTindakLanjut: statusTindakLanjut ?? this.statusTindakLanjut,
      headerTotalEstimasi: headerTotalEstimasi ?? this.headerTotalEstimasi,
      itemCount: itemCount,
    );
  }
}

double _parseDouble(dynamic value, {double fallback = 0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}

double _parseFirstPositive(List<dynamic> candidates) {
  for (final candidate in candidates) {
    final parsed = _parseDouble(candidate);
    if (parsed > 0) return parsed;
  }
  return 0;
}

bool _parseBool(dynamic value, {bool fallback = true}) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final lower = value.trim().toLowerCase();
    if (lower == 'true' || lower == '1') return true;
    if (lower == 'false' || lower == '0') return false;
  }
  return fallback;
}
