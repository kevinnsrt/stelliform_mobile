/// Delivery / proof-of-delivery resource returned by Laravel `pengiriman` APIs.
class PengirimanModel {
  const PengirimanModel({
    required this.idPengiriman,
    required this.nomorPengiriman,
    required this.idTransaksi,
    required this.namaPenerima,
    required this.alamatTujuan,
    required this.biayaAngkut,
    required this.insentifDriver,
    required this.status,
    this.driverId,
    this.assignedBy,
    this.teleponPenerima,
    this.fotoPod,
    this.ttdPenerima,
    this.waktuBerangkat,
    this.waktuSelesai,
    this.catatan,
    this.transaksi,
    this.driver,
  });

  final int? idPengiriman;
  final String nomorPengiriman;
  final int? idTransaksi;
  final int? driverId;
  final int? assignedBy;
  final String namaPenerima;
  final String? teleponPenerima;
  final String alamatTujuan;
  final double biayaAngkut;
  final double insentifDriver;
  final String status;
  final String? fotoPod;
  final String? ttdPenerima;
  final DateTime? waktuBerangkat;
  final DateTime? waktuSelesai;
  final String? catatan;
  final PengirimanTransaction? transaksi;
  final PengirimanDriver? driver;

  factory PengirimanModel.fromJson(Map<String, dynamic> json) {
    final tx = _asMap(json['transaksi']);
    final driverMap = _asMap(json['driver']);
    return PengirimanModel(
      idPengiriman: _asInt(json['id_pengiriman']),
      nomorPengiriman: (json['nomor_pengiriman'] ?? '').toString(),
      idTransaksi: _asInt(json['id_transaksi'] ?? tx?['id_transaksi']),
      driverId: _asInt(json['driver_id']),
      assignedBy: _asInt(json['assigned_by']),
      namaPenerima: (json['nama_penerima'] ?? '').toString(),
      teleponPenerima: _asString(json['telepon_penerima']),
      alamatTujuan: (json['alamat_tujuan'] ?? '').toString(),
      biayaAngkut: _asDouble(json['biaya_angkut']),
      insentifDriver: _asDouble(json['insentif_driver']),
      status: (json['status'] ?? 'MENUNGGU_KURIR').toString(),
      fotoPod: _asString(json['foto_pod']),
      ttdPenerima: _asString(json['ttd_penerima']),
      waktuBerangkat: _asDate(json['waktu_berangkat']),
      waktuSelesai: _asDate(json['waktu_selesai']),
      catatan: _asString(json['catatan']),
      transaksi: tx == null ? null : PengirimanTransaction.fromJson(tx),
      driver: driverMap == null ? null : PengirimanDriver.fromJson(driverMap),
    );
  }
}

class PengirimanTransaction {
  const PengirimanTransaction({
    this.idTransaksi,
    this.nomorStruk,
    this.pelanggan,
    this.items = const [],
  });

  final int? idTransaksi;
  final String? nomorStruk;
  final Map<String, dynamic>? pelanggan;
  final List<Map<String, dynamic>> items;

  factory PengirimanTransaction.fromJson(Map<String, dynamic> json) {
    final details = json['detail'] ?? json['detail_transaksi'];
    return PengirimanTransaction(
      idTransaksi: _asInt(json['id_transaksi']),
      nomorStruk: _asString(json['nomor_struk']),
      pelanggan: _asMap(json['pelanggan']),
      items: details is List
          ? details.whereType<Map<String, dynamic>>().toList(growable: false)
          : const [],
    );
  }
}

class PengirimanDriver {
  const PengirimanDriver({this.id, this.name, this.phone});
  final int? id;
  final String? name;
  final String? phone;

  factory PengirimanDriver.fromJson(Map<String, dynamic> json) =>
      PengirimanDriver(
        id: _asInt(json['id']),
        name: _asString(json['name']),
        phone: _asString(json['phone']),
      );
}

Map<String, dynamic>? _asMap(dynamic value) =>
    value is Map<String, dynamic> ? value : null;
String? _asString(dynamic value) => value?.toString();
int? _asInt(dynamic value) =>
    value is num ? value.toInt() : int.tryParse('$value');
double _asDouble(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
DateTime? _asDate(dynamic value) => DateTime.tryParse('$value');
