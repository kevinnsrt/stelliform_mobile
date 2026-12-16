import '../../../../app/utils/currency_formatter.dart';
import '../../../../app/utils/date_formatter.dart';
import '../cashier_models.dart';
import 'package:stelliform_mobile/features/owner/data/store_settings_store.dart';
import '../../../scm/data/pengiriman_model.dart';

/// Itemized POS receipt line mapping backend `detail_transaksi`.
class TransactionItemModel {
  /// Creates a [TransactionItemModel].
  const TransactionItemModel({
    required this.idDetail,
    required this.namaProdukSnapshot,
    required this.jumlah,
    required this.hargaSatuan,
    required this.subTotal,
    required this.statusBarang,
    this.idProduk,
    this.satuan = 'pcs',
  });

  /// Backend primary key `id_detail` (stringified for flexible local/remote IDs).
  final String idDetail;

  /// Optional linked backend product ID `id_produk`.
  final String? idProduk;

  /// Product name snapshot captured at checkout (`nama_produk_snapshot`).
  final String namaProdukSnapshot;

  /// Unit label (`pcs`, `sak`, `batang`, etc.).
  final String satuan;

  /// Purchased quantity (`jumlah`).
  final double jumlah;

  /// Unit price in IDR (`harga_satuan`).
  final double hargaSatuan;

  /// Line subtotal in IDR (`sub_total`).
  final double subTotal;

  /// Backend item delivery status (`DIAMBIL`, `MENUNGGU_DIANTAR`, `SUDAH_DIANTAR`, `GAGAL_DIANTAR`, or human-readable label).
  final String statusBarang;

  /// Human-readable fulfillment status badge label.
  String get statusBarangLabel {
    switch (statusBarang.trim().toUpperCase()) {
      case 'DIAMBIL':
      case 'AMBIL LANGSUNG':
      case 'AMBIL_LANGSUNG':
        return 'Ambil Langsung';
      case 'MENUNGGU_DIANTAR':
      case 'PERLU DIKIRIM':
      case 'PERLU_DIKIRIM':
        return 'Perlu Dikirim';
      case 'SUDAH_DIANTAR':
      case 'SELESAI':
        return 'Sudah Diantar';
      case 'GAGAL_DIANTAR':
        return 'Gagal Diantar';
      default:
        return statusBarang.trim().isEmpty ? 'Ambil Langsung' : statusBarang;
    }
  }

  /// Whether this line item requires delivery instead of direct pickup.
  bool get isDelivery {
    final normalized = statusBarang.trim().toUpperCase();
    return normalized == 'MENUNGGU_DIANTAR' ||
        normalized == 'PERLU DIKIRIM' ||
        normalized == 'PERLU_DIKIRIM' ||
        normalized == 'SUDAH_DIANTAR' ||
        normalized == 'GAGAL_DIANTAR';
  }

  /// Formats [jumlah] cleanly without trailing `.0` for whole numbers.
  String get formattedQuantity {
    if (jumlah == jumlah.roundToDouble()) {
      return '${jumlah.toInt()} $satuan';
    }
    return '${jumlah.toStringAsFixed(1)} $satuan';
  }

  /// Hydrates a [TransactionItemModel] from backend `detail` or normalized `items` JSON.
  factory TransactionItemModel.fromJson(Map<String, dynamic> json) {
    final produkMap = json['produk'] as Map<String, dynamic>?;
    final idDetail = (json['id_detail'] ?? json['id'] ?? '').toString();
    final idProduk = (json['id_produk'] ?? produkMap?['id_produk'])?.toString();
    final rawName =
        (json['nama_produk_snapshot'] ??
                json['nama_produk'] ??
                produkMap?['nama_produk'] ??
                'Produk #${idProduk ?? idDetail}')
            .toString();
    final rawSatuan = (json['satuan'] ?? produkMap?['satuan'] ?? 'pcs')
        .toString()
        .trim();
    final qty = _parseDouble(json['jumlah'], fallback: 1);
    final unitPrice = _parseDouble(json['harga_satuan']);
    final parsedSubtotal = _parseDouble(
      json['sub_total'],
      fallback: qty * unitPrice,
    );
    final rawStatus = (json['status_barang'] ?? 'DIAMBIL').toString().trim();

    return TransactionItemModel(
      idDetail: idDetail,
      idProduk: idProduk,
      namaProdukSnapshot: rawName,
      satuan: rawSatuan.isEmpty ? 'pcs' : rawSatuan,
      jumlah: qty,
      hargaSatuan: unitPrice,
      subTotal: parsedSubtotal,
      statusBarang: rawStatus.isEmpty ? 'DIAMBIL' : rawStatus,
    );
  }

  /// Serializes this item line to JSON.
  Map<String, dynamic> toJson() {
    return {
      'id_detail': idDetail,
      if (idProduk != null) 'id_produk': idProduk,
      'nama_produk_snapshot': namaProdukSnapshot,
      'satuan': satuan,
      'jumlah': jumlah,
      'harga_satuan': hargaSatuan,
      'sub_total': subTotal,
      'status_barang': statusBarang,
    };
  }
}

/// Complete POS transaction model mapping backend `transaksi` + `detail_transaksi`.
class TransactionModel {
  /// Creates a [TransactionModel].
  const TransactionModel({
    required this.idTransaksi,
    required this.nomorStruk,
    required this.tanggalTransaksi,
    required this.totalPembayaran,
    required this.jenisPembayaran,
    required this.statusPembayaran,
    required this.jumlahBayar,
    required this.kembalian,
    required this.biayaAngkut,
    required this.namaPelanggan,
    required this.namaKasir,
    this.catatan,
    this.statusPesanan,
    this.referensiPembayaran,
    this.teleponPelanggan,
    this.alamatPelanggan,
    this.detailCount,
    this.pengiriman,
    this.items = const [],
  });

  /// Backend transaction identifier `id_transaksi`.
  final String idTransaksi;

  /// Store receipt / invoice number (`nomor_struk`).
  final String nomorStruk;

  /// Timestamp of transaction (`tanggal_transaksi`).
  final DateTime tanggalTransaksi;

  /// Grand total billed (`total_pembayaran`).
  final double totalPembayaran;

  /// Normalized payment type (`TUNAI`, `QRIS`, `TRANSFER`, `TEMPO`).
  final String jenisPembayaran;

  /// Payment status (`LUNAS` or `BELUM_LUNAS`).
  final String statusPembayaran;

  /// Amount paid by customer (`jumlah_bayar`).
  final double jumlahBayar;

  /// Change given to customer (`kembalian`).
  final double kembalian;

  /// Freight / shipping cost (`biaya_angkut`).
  final double biayaAngkut;

  /// Optional cashier / order notes (`catatan`).
  final String? catatan;

  /// Order lifecycle status (`BERJALAN` / `SELESAI`).
  final String? statusPesanan;

  /// Payment reference or bank name (`referensi_pembayaran`).
  final String? referensiPembayaran;

  /// Customer display name (`pelanggan.nama_pelanggan` / `nama_pelanggan`).
  final String namaPelanggan;

  /// Optional customer phone number.
  final String? teleponPelanggan;

  /// Optional customer delivery address.
  final String? alamatPelanggan;

  /// Cashier display name (`pengguna.nama` / `nama_kasir`).
  final String namaKasir;

  /// Item count reported by backend `withCount('detail')` when `items` are omitted.
  final int? detailCount;

  /// Itemized lines (`items` / `detail`).
  final List<TransactionItemModel> items;

  final PengirimanModel? pengiriman;

  /// Merchandise subtotal computed from [items] when loaded, otherwise derived from [totalPembayaran].
  double get subtotal {
    if (items.isNotEmpty) {
      return items.fold<double>(0, (sum, item) => sum + item.subTotal);
    }
    return totalPembayaran;
  }

  /// Number of line items in this transaction.
  int get totalItemCount {
    if (items.isNotEmpty) return items.length;
    return detailCount ?? 0;
  }

  /// Whether itemized lines are already present in memory.
  bool get hasLoadedItems => items.isNotEmpty;

  /// Whether this transaction is settled.
  bool get isPaid => statusPembayaran.trim().toUpperCase() == 'LUNAS';

  /// Parses an integer [idTransaksi] when synced with backend auto-increment IDs.
  int? get numericId => int.tryParse(idTransaksi);

  /// Hydrates a [TransactionModel] from backend JSON (`transaksi` + optional `detail`/`items`).
  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    final pelangganMap = json['pelanggan'] as Map<String, dynamic>?;
    final penggunaMap =
        (json['pengguna'] ?? json['kasir']) as Map<String, dynamic>?;

    final rawItems = (json['items'] ?? json['detail']) as List?;
    final parsedItems = rawItems == null
        ? const <TransactionItemModel>[]
        : rawItems
              .whereType<Map<String, dynamic>>()
              .map(TransactionItemModel.fromJson)
              .toList(growable: false);

    final statusPembayaran = (json['status_pembayaran'] ?? 'LUNAS')
        .toString()
        .trim()
        .toUpperCase();
    final rawMethod = (json['jenis_pembayaran'] ?? 'TUNAI')
        .toString()
        .trim()
        .toUpperCase();
    final normalizedMethod =
        (rawMethod == 'TEMPO' ||
            (rawMethod == 'TUNAI' && statusPembayaran == 'BELUM_LUNAS'))
        ? 'TEMPO'
        : rawMethod;

    final total = _parseDouble(json['total_pembayaran']);
    final rawDetailCount = json['detail_count'] ?? json['total_item'];
    final rawDelivery = json['pengiriman'];

    return TransactionModel(
      idTransaksi: (json['id_transaksi'] ?? json['id'] ?? '').toString(),
      nomorStruk: (json['nomor_struk'] ?? '').toString(),
      tanggalTransaksi:
          DateTime.tryParse((json['tanggal_transaksi'] ?? '').toString()) ??
          DateTime.now(),
      totalPembayaran: total,
      jenisPembayaran: normalizedMethod.isEmpty ? 'TUNAI' : normalizedMethod,
      statusPembayaran: statusPembayaran.isEmpty ? 'LUNAS' : statusPembayaran,
      jumlahBayar: _parseDouble(
        json['jumlah_bayar'],
        fallback: normalizedMethod == 'TEMPO' ? 0.0 : total,
      ),
      kembalian: _parseDouble(json['kembalian']),
      biayaAngkut: _parseDouble(json['biaya_angkut']),
      catatan: _nullableString(json['catatan']),
      statusPesanan: _nullableString(json['status_pesanan']),
      referensiPembayaran: _nullableString(json['referensi_pembayaran']),
      namaPelanggan:
          _nullableString(json['nama_pelanggan']) ??
          _nullableString(pelangganMap?['nama_pelanggan']) ??
          'Pelanggan Umum',
      teleponPelanggan:
          _nullableString(json['telepon_pelanggan']) ??
          _nullableString(pelangganMap?['telepon']),
      alamatPelanggan:
          _nullableString(json['alamat_pelanggan']) ??
          _nullableString(pelangganMap?['alamat']),
      namaKasir:
          _nullableString(json['nama_kasir']) ??
          _nullableString(penggunaMap?['nama']) ??
          _nullableString(penggunaMap?['name']) ??
          'Kasir',
      detailCount: (rawDetailCount as num?)?.toInt() ?? parsedItems.length,
      items: parsedItems,
      pengiriman: rawDelivery is Map<String, dynamic>
          ? PengirimanModel.fromJson(rawDelivery)
          : null,
    );
  }

  /// Converts an existing [TransactionReceipt] into a [TransactionModel].
  factory TransactionModel.fromReceipt(TransactionReceipt receipt) {
    final mappedItems = receipt.items
        .asMap()
        .entries
        .map((entry) {
          final index = entry.key;
          final cartItem = entry.value;
          final defaultStatus =
              receipt.fulfillmentType == FulfillmentType.deliveryService
              ? 'MENUNGGU_DIANTAR'
              : 'DIAMBIL';
          return TransactionItemModel(
            idDetail: '${cartItem.detailId ?? (index + 1)}',
            idProduk: cartItem.product.id,
            namaProdukSnapshot: cartItem.product.name,
            satuan:
                cartItem.unitOption.customLabel ??
                cartItem.unitOption.unit.symbol,
            jumlah: cartItem.quantity,
            hargaSatuan: cartItem.unitOption.price,
            subTotal: cartItem.subtotal,
            statusBarang: cartItem.itemStatus ?? defaultStatus,
          );
        })
        .toList(growable: false);

    final methodLabel = switch (receipt.paymentMethod) {
      PaymentMethod.cash => 'TUNAI',
      PaymentMethod.qris => 'QRIS',
      PaymentMethod.transfer => 'TRANSFER',
      PaymentMethod.tempo => 'TEMPO',
    };

    return TransactionModel(
      idTransaksi: receipt.transactionId?.toString() ?? receipt.invoiceNumber,
      nomorStruk: receipt.invoiceNumber,
      tanggalTransaksi: receipt.createdAt,
      totalPembayaran: receipt.grandTotal,
      jenisPembayaran: methodLabel,
      statusPembayaran:
          receipt.paymentStatus ??
          (receipt.paymentMethod == PaymentMethod.tempo
              ? 'BELUM_LUNAS'
              : 'LUNAS'),
      jumlahBayar: receipt.amountPaid,
      kembalian: receipt.changeAmount,
      biayaAngkut: receipt.deliveryFee,
      catatan: receipt.notes,
      statusPesanan: receipt.orderStatus,
      referensiPembayaran: receipt.bankName,
      namaPelanggan: receipt.customerName,
      teleponPelanggan: receipt.customerPhone,
      alamatPelanggan: receipt.deliveryAddress,
      namaKasir: receipt.cashierName,
      detailCount: mappedItems.length,
      items: mappedItems,
      pengiriman: receipt.pengiriman,
    );
  }

  /// Converts this transaction into a [TransactionReceipt] for detail reuse.
  TransactionReceipt toReceipt() {
    final method = switch (jenisPembayaran.toUpperCase()) {
      'QRIS' => PaymentMethod.qris,
      'TRANSFER' => PaymentMethod.transfer,
      'TEMPO' => PaymentMethod.tempo,
      _ => PaymentMethod.cash,
    };
    final hasDeliveryItem = items.any((item) => item.isDelivery);
    final mappedCartItems = items
        .map((item) {
          final unit = ProductUnit.fromString(item.satuan);
          final option = ProductUnitOption(
            unit: unit,
            price: item.hargaSatuan,
            customLabel: item.satuan,
          );
          final product = ProductItem(
            id: item.idProduk ?? item.idDetail,
            sku: '',
            name: item.namaProdukSnapshot,
            category: 'Material',
            baseUnit: unit,
            rawUnitLabel: item.satuan,
            stockQuantity: 0,
            minStockThreshold: 0,
            unitOptions: [option],
          );
          return CartItem(
            product: product,
            unitOption: option,
            quantity: item.jumlah,
            detailId: int.tryParse(item.idDetail),
            itemStatus: item.statusBarang,
          );
        })
        .toList(growable: false);

    return TransactionReceipt(
      transactionId: numericId,
      invoiceNumber: nomorStruk,
      createdAt: tanggalTransaksi,
      cashierName: namaKasir,
      items: mappedCartItems,
      subtotal: subtotal,
      deliveryFee: biayaAngkut,
      grandTotal: totalPembayaran,
      paymentMethod: method,
      paymentStatus: statusPembayaran,
      orderStatus: statusPesanan,
      amountPaid: jumlahBayar,
      changeAmount: kembalian,
      fulfillmentType: hasDeliveryItem || biayaAngkut > 0
          ? FulfillmentType.deliveryService
          : FulfillmentType.directPickup,
      customerName: namaPelanggan,
      customerPhone: teleponPelanggan,
      deliveryAddress: alamatPelanggan,
      bankName: referensiPembayaran,
      notes: catatan,
      pengiriman: pengiriman,
    );
  }

  /// Returns a copy with updated [items] or metadata.
  TransactionModel copyWith({
    List<TransactionItemModel>? items,
    int? detailCount,
  }) {
    final resolvedItems = items ?? this.items;
    return TransactionModel(
      idTransaksi: idTransaksi,
      nomorStruk: nomorStruk,
      tanggalTransaksi: tanggalTransaksi,
      totalPembayaran: totalPembayaran,
      jenisPembayaran: jenisPembayaran,
      statusPembayaran: statusPembayaran,
      jumlahBayar: jumlahBayar,
      kembalian: kembalian,
      biayaAngkut: biayaAngkut,
      catatan: catatan,
      statusPesanan: statusPesanan,
      referensiPembayaran: referensiPembayaran,
      namaPelanggan: namaPelanggan,
      teleponPelanggan: teleponPelanggan,
      alamatPelanggan: alamatPelanggan,
      namaKasir: namaKasir,
      detailCount:
          detailCount ??
          (resolvedItems.isNotEmpty ? resolvedItems.length : this.detailCount),
      items: resolvedItems,
      pengiriman: pengiriman,
    );
  }

  /// Formats a human-readable receipt text block for WhatsApp / clipboard sharing.
  String toShareableText() {
    final buffer = StringBuffer()
      ..writeln(StoreSettingsStore.namaToko.toUpperCase())
      ..writeln(StoreSettingsStore.alamatToko)
      ..writeln('----------------------------------------')
      ..writeln('No. Struk   : $nomorStruk')
      ..writeln(
        'Tanggal     : ${DateFormatter.formatDateTime(tanggalTransaksi)}',
      )
      ..writeln('Kasir       : $namaKasir')
      ..writeln('Pelanggan   : $namaPelanggan')
      ..writeln('Pembayaran  : $jenisPembayaran ($statusPembayaran)')
      ..writeln('----------------------------------------');

    for (final item in items) {
      buffer
        ..writeln('${item.namaProdukSnapshot} [${item.statusBarangLabel}]')
        ..writeln(
          '  ${item.formattedQuantity} x ${CurrencyFormatter.formatIdr(item.hargaSatuan)} = ${CurrencyFormatter.formatIdr(item.subTotal)}',
        );
    }

    buffer
      ..writeln('----------------------------------------')
      ..writeln('Subtotal    : ${CurrencyFormatter.formatIdr(subtotal)}');
    if (biayaAngkut > 0) {
      buffer.writeln(
        'Biaya Angkut: ${CurrencyFormatter.formatIdr(biayaAngkut)}',
      );
    }
    buffer
      ..writeln('TOTAL       : ${CurrencyFormatter.formatIdr(totalPembayaran)}')
      ..writeln('Dibayar     : ${CurrencyFormatter.formatIdr(jumlahBayar)}')
      ..writeln('Kembalian   : ${CurrencyFormatter.formatIdr(kembalian)}');
    if (catatan != null && catatan!.trim().isNotEmpty) {
      buffer.writeln('Catatan     : ${catatan!.trim()}');
    }
    buffer.writeln('Terima kasih telah berbelanja di Dobrak Mandiri!');
    return buffer.toString();
  }
}

double _parseDouble(dynamic value, {double fallback = 0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

String? _nullableString(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}
