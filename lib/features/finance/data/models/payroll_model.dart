import 'package:flutter/material.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/features/scm/data/pengiriman_model.dart';

/// Payroll slip workflow states synchronized with Laravel backend.
enum PayrollStatus {
  menungguApprovalOwner,
  disetujuiOwner,
  dicairkan,
  draft,
  verifikasiFinance,
  dibayar;

  /// Canonical backend string.
  String get backendCode => switch (this) {
    PayrollStatus.menungguApprovalOwner => 'MENUNGGU_APPROVAL_OWNER',
    PayrollStatus.disetujuiOwner => 'DISETUJUI_OWNER',
    PayrollStatus.dicairkan => 'DICAIRKAN',
    PayrollStatus.draft => 'DRAFT',
    PayrollStatus.verifikasiFinance => 'VERIFIKASI_FINANCE',
    PayrollStatus.dibayar => 'DIBAYAR',
  };

  /// Badge text shown on cards and detail sheets.
  String get label => switch (this) {
    PayrollStatus.menungguApprovalOwner => 'Menunggu Approval Owner',
    PayrollStatus.disetujuiOwner => 'Disetujui Owner',
    PayrollStatus.dicairkan => 'Dicairkan',
    PayrollStatus.draft => 'Draf',
    PayrollStatus.verifikasiFinance => 'Verifikasi Finance',
    PayrollStatus.dibayar => 'Dibayar',
  };

  /// Semantic status color.
  Color colorFor(AppPalette palette) => switch (this) {
    PayrollStatus.menungguApprovalOwner || PayrollStatus.draft => palette.warning,
    PayrollStatus.disetujuiOwner ||
    PayrollStatus.verifikasiFinance => palette.info,
    PayrollStatus.dicairkan || PayrollStatus.dibayar => palette.primary,
  };

  /// Soft translucent background paired with [colorFor].
  Color softColorFor(AppPalette palette) => switch (this) {
    PayrollStatus.menungguApprovalOwner ||
    PayrollStatus.draft => palette.warningSoft,
    PayrollStatus.disetujuiOwner ||
    PayrollStatus.verifikasiFinance => palette.infoSoft,
    PayrollStatus.dicairkan || PayrollStatus.dibayar => palette.primarySoft,
  };

  /// Parses a backend `status` string safely into [PayrollStatus].
  static PayrollStatus fromBackend(String? raw) {
    final normalized = (raw ?? '')
        .trim()
        .toUpperCase()
        .replaceAll('-', '_')
        .replaceAll(' ', '_');
    return switch (normalized) {
      'MENUNGGU_APPROVAL_OWNER' => PayrollStatus.menungguApprovalOwner,
      'DISETUJUI_OWNER' => PayrollStatus.disetujuiOwner,
      'DICAIRKAN' => PayrollStatus.dicairkan,
      'VERIFIKASI_FINANCE' ||
      'TERVERIFIKASI' ||
      'VERIFIED' => PayrollStatus.verifikasiFinance,
      'DIBAYAR' || 'PAID' || 'LUNAS' || 'SELESAI' => PayrollStatus.dibayar,
      'DRAFT' => PayrollStatus.draft,
      _ => PayrollStatus.menungguApprovalOwner,
    };
  }
}

/// Line detail of delivery commission / bonus returned on `GET /finance/payroll/{id}`.
class PayrollIncentiveItem {
  /// Creates a [PayrollIncentiveItem].
  const PayrollIncentiveItem({
    required this.title,
    required this.amount,
    this.subtitle,
  });

  /// Delivery / commission reference title (`nomor_struk`, `keterangan`, etc.).
  final String title;

  /// Optional supporting subtitle (date, destination, or delivery qty).
  final String? subtitle;

  /// Commission amount in IDR.
  final double amount;

  /// Parses an incentive breakdown line safely from JSON.
  factory PayrollIncentiveItem.fromJson(Map<String, dynamic> json) {
    final title =
        (json['keterangan'] ??
                json['deskripsi'] ??
                json['nomor_pengiriman'] ??
                json['nomor_struk'] ??
                json['judul'] ??
                'Insentif Pengantaran #${json['id_transaksi'] ?? json['id'] ?? ''}')
            .toString()
            .trim();
    final dateText =
        (json['tanggal'] ??
                json['tanggal_pengantaran'] ??
                json['waktu_selesai'] ??
                '')
            .toString()
            .trim();
    final customer = (json['pelanggan'] ?? json['nama_pelanggan'] ?? '')
        .toString()
        .trim();
    final subtitleParts = [
      if (dateText.isNotEmpty) dateText,
      if (customer.isNotEmpty) customer,
    ];

    return PayrollIncentiveItem(
      title: title.isEmpty ? 'Komisi Pengantaran' : title,
      subtitle: subtitleParts.isEmpty ? null : subtitleParts.join(' • '),
      amount: _parseDouble(
        json['insentif_driver'] ??
            json['nominal'] ??
            json['jumlah_insentif'] ??
            json['insentif'] ??
            json['komisi'] ??
            json['jumlah'] ??
            json['amount'],
      ),
    );
  }
}

/// Employee & driver payroll slip model mapped to Laravel `/finance/payroll` & `/user/payroll/history`.
class PayrollModel {
  /// Creates a [PayrollModel].
  const PayrollModel({
    required this.id,
    required this.nomorSlip,
    required this.userId,
    required this.namaKaryawan,
    required this.roleKaryawan,
    required this.periodeBulan,
    required this.periodeTahun,
    required this.gajiPokok,
    required this.totalInsentif,
    required this.totalPotongan,
    required this.gajiBersih,
    required this.status,
    this.tanggalDibayar,
    this.catatan,
    this.incentiveDetails = const [],
    this.riwayatDelivery = const [],
  });

  /// Database primary key `id`.
  final int id;

  /// Formatted payslip document number (`PAY-YYYYMM-XXXX`).
  final String nomorSlip;

  /// Target employee `user_id`.
  final int userId;

  /// Employee name (`nama_karyawan` / `user.name`).
  final String namaKaryawan;

  /// Employee role caption (`role_karyawan` / `user.role`).
  final String roleKaryawan;

  /// Billing month (`1..12`).
  final int periodeBulan;

  /// Billing year (e.g. `2026`).
  final int periodeTahun;

  /// Monthly base salary in IDR (`gaji_pokok`).
  final double gajiPokok;

  /// Total delivery incentives/bonuses in IDR (`total_insentif`).
  final double totalInsentif;

  /// Total kasbon/late deductions in IDR (`total_potongan`).
  final double totalPotongan;

  /// Net take-home pay (`gaji_bersih`).
  final double gajiBersih;

  /// Workflow status (`DRAFT`, `VERIFIKASI_FINANCE`, `DIBAYAR`).
  final PayrollStatus status;

  /// Timestamp when Finance disbursed salary (`tanggal_dibayar`).
  final DateTime? tanggalDibayar;

  /// Optional notes (`catatan`).
  final String? catatan;

  /// Itemized delivery commissions hydrated from `GET /finance/payroll/{id}`.
  final List<PayrollIncentiveItem> incentiveDetails;

  final List<PengirimanModel> riwayatDelivery;

  /// Whether salary payout has completed.
  bool get isPaid =>
      status == PayrollStatus.dibayar || status == PayrollStatus.dicairkan;

  /// Whether Owner can approve this payroll slip.
  bool get canOwnerApprove =>
      status == PayrollStatus.menungguApprovalOwner ||
      status == PayrollStatus.draft ||
      status == PayrollStatus.verifikasiFinance;

  /// Whether Finance can disburse this payroll slip.
  bool get canDisburse => status == PayrollStatus.disetujuiOwner;

  /// Indonesian month + year period title (e.g. `November 2026`).
  String get periodLabel => '${monthName(periodeBulan)} $periodeTahun';

  /// Indonesian month label for `1..12`.
  static String monthName(int month) {
    const names = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    if (month < 1 || month > 12) return 'Bulan $month';
    return names[month - 1];
  }

  /// Alias for [PayrollModel.fromJson].
  factory PayrollModel.fromMap(Map<String, dynamic> map) =>
      PayrollModel.fromJson(map);

  /// Parses a [PayrollModel] safely from Laravel JSON (handling num & string decimals).
  factory PayrollModel.fromJson(Map<String, dynamic> json) {
    final userMap = (json['user'] ?? json['karyawan']) as Map<String, dynamic>?;
    final id = _parseInt(json['id'] ?? json['id_payroll']);
    final userId = _parseInt(json['user_id'] ?? userMap?['id']);
    final month = _parseInt(
      json['periode_bulan'] ?? json['bulan'],
      fallback: DateTime.now().month,
    ).clamp(1, 12);
    final year = _parseInt(
      json['periode_tahun'] ?? json['tahun'],
      fallback: DateTime.now().year,
    );

    final baseSalary = _parseDouble(json['gaji_pokok']);
    final incentive = _parseDouble(
      json['total_insentif'] ?? json['tunjangan'] ?? json['insentif'],
    );
    final deductions = _parseDouble(json['total_potongan'] ?? json['potongan']);
    final netPay =
        json.containsKey('gaji_bersih') && json['gaji_bersih'] != null
        ? _parseDouble(json['gaji_bersih'])
        : (baseSalary + incentive - deductions);

    final rawDetails =
        (json['rincian_insentif'] ??
                json['detail_insentif'] ??
                json['insentif_pengantaran'] ??
                json['detail'] ??
                json['items'])
            as List?;
    final parsedDetails = rawDetails == null
        ? const <PayrollIncentiveItem>[]
        : rawDetails
              .whereType<Map<String, dynamic>>()
              .map(PayrollIncentiveItem.fromJson)
              .toList(growable: false);
    final rawDeliveries = json['riwayat_delivery'];
    final deliveries = rawDeliveries is List
        ? rawDeliveries
              .whereType<Map<String, dynamic>>()
              .map(PengirimanModel.fromJson)
              .toList(growable: false)
        : const <PengirimanModel>[];
    final deliveryDetails = rawDeliveries is List
        ? rawDeliveries
              .whereType<Map<String, dynamic>>()
              .map(PayrollIncentiveItem.fromJson)
              .toList(growable: false)
        : parsedDetails;

    final rawSlip = (json['nomor_slip'] ?? '').toString().trim();
    final fallbackSlip =
        'PAY-$year${month.toString().padLeft(2, '0')}-${id.toString().padLeft(4, '0')}';

    return PayrollModel(
      id: id,
      nomorSlip: rawSlip.isEmpty ? fallbackSlip : rawSlip,
      userId: userId,
      namaKaryawan:
          _firstNonEmpty([
            json['nama_karyawan'],
            userMap?['name'],
            userMap?['nama'],
          ]) ??
          'Karyawan #$userId',
      roleKaryawan:
          _firstNonEmpty([
            json['role_karyawan'],
            userMap?['role'],
            json['jabatan'],
          ]) ??
          'Karyawan',
      periodeBulan: month,
      periodeTahun: year,
      gajiPokok: baseSalary,
      totalInsentif: incentive,
      totalPotongan: deductions,
      gajiBersih: netPay,
      status: PayrollStatus.fromBackend(json['status']?.toString()),
      tanggalDibayar: DateTime.tryParse(
        (json['tanggal_dibayar'] ?? '').toString(),
      ),
      catatan: _firstNonEmpty([json['catatan']]),
      incentiveDetails: deliveryDetails.isNotEmpty
          ? deliveryDetails
          : parsedDetails,
      riwayatDelivery: deliveries,
    );
  }

  /// Returns a copy with selectively updated status, paid date, or details.
  PayrollModel copyWith({
    PayrollStatus? status,
    DateTime? tanggalDibayar,
    List<PayrollIncentiveItem>? incentiveDetails,
  }) {
    return PayrollModel(
      id: id,
      nomorSlip: nomorSlip,
      userId: userId,
      namaKaryawan: namaKaryawan,
      roleKaryawan: roleKaryawan,
      periodeBulan: periodeBulan,
      periodeTahun: periodeTahun,
      gajiPokok: gajiPokok,
      totalInsentif: totalInsentif,
      totalPotongan: totalPotongan,
      gajiBersih: gajiBersih,
      status: status ?? this.status,
      tanggalDibayar: tanggalDibayar ?? this.tanggalDibayar,
      catatan: catatan,
      incentiveDetails: incentiveDetails ?? this.incentiveDetails,
      riwayatDelivery: riwayatDelivery,
    );
  }
}

/// Finance preview of completed trips and their calculated incentive total.
class IncentivePreviewModel {
  const IncentivePreviewModel({
    required this.jumlahTrip,
    required this.totalInsentif,
    required this.deliveries,
  });

  final int jumlahTrip;
  final double totalInsentif;
  final List<PengirimanModel> deliveries;

  factory IncentivePreviewModel.fromJson(Map<String, dynamic> json) {
    final raw = json['riwayat_delivery'];
    return IncentivePreviewModel(
      jumlahTrip: _parseInt(json['jumlah_trip'] ?? json['jumlah_pengantaran']),
      totalInsentif: _parseDouble(json['total_insentif']),
      deliveries: raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(PengirimanModel.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}

/// Employee directory row with payroll and delivery totals for a selected period.
class PayrollEmployeeModel {
  const PayrollEmployeeModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.gajiPokok,
    required this.jumlahPengantaran,
    required this.totalInsentif,
    required this.statusPenggajian,
    this.payroll,
  });

  final int id;
  final String name;
  final String email;
  final String? phone;
  final String role;
  final double gajiPokok;
  final int jumlahPengantaran;
  final double totalInsentif;
  final String statusPenggajian;
  final PayrollModel? payroll;

  factory PayrollEmployeeModel.fromJson(Map<String, dynamic> json) {
    final rawPayroll = json['payroll'] ?? json['slip'];
    final id = _parseInt(
      _firstNonNull([
        json['id'],
        json['id_user'],
        json['user_id'],
        json['id_pengguna'],
      ]),
    );
    final name =
        _firstNonEmpty([
          json['name'],
          json['nama'],
          json['nama_lengkap'],
          json['nama_user'],
        ]) ??
        'Karyawan #$id';
    final role = _roleText(
      _firstNonNull([
        json['role'],
        json['role_name'],
        json['jabatan'],
        json['peran'],
      ]),
    );

    return PayrollEmployeeModel(
      id: id,
      name: name,
      email: _firstNonEmpty([json['email'], json['email_user']]) ?? '',
      phone: _firstNonEmpty([json['phone'], json['telepon']]),
      role: role,
      gajiPokok: _parseDouble(json['gaji_pokok'] ?? json['gajiPokok']),
      jumlahPengantaran: _parseInt(
        _firstNonNull([
          json['jumlah_pengantaran'],
          json['jumlah_aktivitas'],
          json['jumlah_trip'],
        ]),
      ),
      totalInsentif: _parseDouble(
        _firstNonNull([
          json['total_insentif'],
          json['insentif'],
          json['total_insentif_pengantaran'],
        ]),
      ),
      statusPenggajian:
          _firstNonEmpty([json['status_penggajian'], json['status']]) ??
          'BELUM_DIPROSES',
      payroll: rawPayroll is Map<String, dynamic>
          ? PayrollModel.fromJson(rawPayroll)
          : null,
    );
  }
}

/// Employee directory and the distinct roles available in the users table.
class PayrollEmployeeDirectory {
  const PayrollEmployeeDirectory({
    required this.availableRoles,
    required this.employees,
  });

  final List<String> availableRoles;
  final List<PayrollEmployeeModel> employees;
}

double _parseDouble(dynamic value, {double fallback = 0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}

int _parseInt(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

String? _firstNonEmpty(List<dynamic> candidates) {
  for (final candidate in candidates) {
    if (candidate == null) continue;
    final text = candidate.toString().trim();
    if (text.isNotEmpty) return text;
  }
  return null;
}

dynamic _firstNonNull(List<dynamic> candidates) {
  for (final candidate in candidates) {
    if (candidate != null) return candidate;
  }
  return null;
}

String _roleText(dynamic value) {
  if (value is Map) {
    final nested = value['value'] ?? value['name'] ?? value['role'];
    return (nested ?? '').toString().trim().toUpperCase();
  }
  return (value ?? '').toString().trim().toUpperCase();
}
