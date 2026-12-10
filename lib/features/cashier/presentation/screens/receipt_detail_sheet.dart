import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/network/feature_flags.dart';
import 'package:stelliform_mobile/features/cashier/data/models/transaction_model.dart';
import 'package:stelliform_mobile/features/scm/data/pengiriman_model.dart';

/// Opens an interactive, scrollable receipt detail modal bottom sheet for [transaction].
///
/// If itemized line items are missing and [onLoadDetail] is supplied, the sheet
/// automatically hydrates full line details (`detail_transaksi`) on mount.
Future<void> showReceiptDetailSheet(
  BuildContext context, {
  required TransactionModel transaction,
  Future<TransactionModel?> Function(String transactionId)? onLoadDetail,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return ReceiptDetailSheet(
        transaction: transaction,
        onLoadDetail: onLoadDetail,
      );
    },
  );
}

/// Interactive POS receipt detail modal bottom sheet mapping `transaksi` &
/// `detail_transaksi` records with Light & Dark theme support.
class ReceiptDetailSheet extends StatefulWidget {
  /// Creates a [ReceiptDetailSheet].
  const ReceiptDetailSheet({
    required this.transaction,
    this.onLoadDetail,
    super.key,
  });

  /// Initial transaction model (header + optional line items).
  final TransactionModel transaction;

  /// Optional async loader to fetch full line items when omitted from list payload.
  final Future<TransactionModel?> Function(String transactionId)? onLoadDetail;

  @override
  State<ReceiptDetailSheet> createState() => _ReceiptDetailSheetState();
}

class _ReceiptDetailSheetState extends State<ReceiptDetailSheet> {
  late TransactionModel _transaction;
  bool _isLoadingDetail = false;
  bool _copiedDigitalReceipt = false;

  @override
  void initState() {
    super.initState();
    _transaction = widget.transaction;
    if (!_transaction.hasLoadedItems && widget.onLoadDetail != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _hydrateDetail();
      });
    }
  }

  Future<void> _hydrateDetail() async {
    setState(() => _isLoadingDetail = true);
    try {
      final detailed = await widget.onLoadDetail!.call(
        _transaction.idTransaksi,
      );
      if (mounted && detailed != null) {
        setState(() => _transaction = detailed);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingDetail = false);
      }
    }
  }

  Future<void> _shareDigitalReceipt() async {
    setState(() => _copiedDigitalReceipt = true);
    try {
      await Clipboard.setData(
        ClipboardData(text: _transaction.toShareableText()),
      );
    } catch (_) {
      // Safe fallback when platform clipboard channel is unavailable in headless/test hosts.
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text(
          'Struk digital disalin ke clipboard (siap dibagikan ke WhatsApp / PDF).',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(top: BorderSide(color: palette.border)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _StoreHeader(transaction: _transaction),
                const SizedBox(height: 16),
                Divider(height: 1, color: palette.border),
                const SizedBox(height: 14),
                _MetadataSection(transaction: _transaction),
                const SizedBox(height: 16),
                Divider(height: 1, color: palette.border),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Daftar Item (${_transaction.totalItemCount})',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    if (_isLoadingDetail)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_isLoadingDetail && !_transaction.hasLoadedItems)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Memuat rincian item struk...',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  )
                else if (_transaction.items.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surfaceMuted,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: palette.border),
                    ),
                    child: Text(
                      'Detail item belum tersedia untuk transaksi ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  )
                else
                  ..._transaction.items.map(
                    (item) => _ReceiptItemTile(item: item),
                  ),
                const SizedBox(height: 12),
                Divider(height: 1, color: palette.border),
                const SizedBox(height: 14),
                _PaymentSummarySection(transaction: _transaction),
                if (_transaction.pengiriman != null) ...[
                  const SizedBox(height: 12),
                  _DeliverySummarySection(delivery: _transaction.pengiriman!),
                ],
                if (_transaction.catatan != null &&
                    _transaction.catatan!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.surfaceMuted,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.sticky_note_2_outlined,
                          size: 16,
                          color: palette.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Catatan: ${_transaction.catatan!}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                const LockedFeatureButton(
                  key: ValueKey('sheet_locked_thermal_print'),
                  label: 'Cetak Struk Thermal Bluetooth',
                  useDialog: true,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const ValueKey('sheet_share_digital_receipt'),
                  onPressed: _shareDigitalReceipt,
                  icon: Icon(
                    _copiedDigitalReceipt
                        ? Icons.check_circle_outline_rounded
                        : Icons.share_outlined,
                    size: 18,
                  ),
                  label: Text(
                    _copiedDigitalReceipt
                        ? 'Struk Digital Disalin (Siap Dibagikan)'
                        : 'Bagikan Struk Digital (PDF / WhatsApp)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  key: const ValueKey('sheet_close_receipt_detail'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeliverySummarySection extends StatelessWidget {
  const _DeliverySummarySection({required this.delivery});

  final PengirimanModel delivery;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Informasi Pengiriman',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          _MetaRow(label: 'Nomor Pengiriman', value: delivery.nomorPengiriman),
          const SizedBox(height: 5),
          _MetaRow(label: 'Status', value: delivery.status),
          const SizedBox(height: 5),
          _MetaRow(label: 'Alamat Tujuan', value: delivery.alamatTujuan),
          const SizedBox(height: 5),
          _MetaRow(
            label: 'Biaya Angkut',
            value: CurrencyFormatter.formatIdr(delivery.biayaAngkut),
          ),
        ],
      ),
    );
  }
}

class _StoreHeader extends StatelessWidget {
  const _StoreHeader({required this.transaction});

  final TransactionModel transaction;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: palette.primarySoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: palette.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Icon(
                Icons.receipt_long_rounded,
                color: palette.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Stelliform by Dobrak Mandiri',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Jl. Raya Industri Bangunan No. 88, Surabaya',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _PaymentMethodPill(method: transaction.jenisPembayaran),
          ],
        ),
      ],
    );
  }
}

class _MetadataSection extends StatelessWidget {
  const _MetadataSection({required this.transaction});

  final TransactionModel transaction;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _MetaRow(
          label: 'Nomor Struk',
          value: transaction.nomorStruk,
          isBold: true,
        ),
        const SizedBox(height: 6),
        _MetaRow(
          label: 'Tanggal & Waktu',
          value: DateFormatter.formatDateTime(transaction.tanggalTransaksi),
        ),
        const SizedBox(height: 6),
        _MetaRow(label: 'Kasir', value: transaction.namaKasir),
        const SizedBox(height: 6),
        _MetaRow(label: 'Pelanggan', value: transaction.namaPelanggan),
        if (transaction.teleponPelanggan != null &&
            transaction.teleponPelanggan!.isNotEmpty) ...[
          const SizedBox(height: 6),
          _MetaRow(label: 'Telepon', value: transaction.teleponPelanggan!),
        ],
        if (transaction.alamatPelanggan != null &&
            transaction.alamatPelanggan!.isNotEmpty) ...[
          const SizedBox(height: 6),
          _MetaRow(label: 'Alamat Kirim', value: transaction.alamatPelanggan!),
        ],
        const SizedBox(height: 6),
        _MetaRow(
          label: 'Status Bayar',
          value: transaction.statusPembayaran == 'LUNAS'
              ? 'LUNAS'
              : 'BELUM LUNAS',
        ),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.label,
    required this.value,
    this.isBold = false,
  });

  final String label;
  final String value;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
          child: Text(
            label,
            style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
              color: palette.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ReceiptItemTile extends StatelessWidget {
  const _ReceiptItemTile({required this.item});

  final TransactionItemModel item;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final isDelivery = item.isDelivery;
    final statusColor = isDelivery ? palette.warning : palette.success;
    final statusBg = isDelivery ? palette.warningSoft : palette.successSoft;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: palette.surfaceMuted,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    item.namaProdukSnapshot,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    item.statusBarangLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${item.formattedQuantity} × ${CurrencyFormatter.formatIdr(item.hargaSatuan)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: palette.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  CurrencyFormatter.formatIdr(item.subTotal),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentSummarySection extends StatelessWidget {
  const _PaymentSummarySection({required this.transaction});

  final TransactionModel transaction;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Column(
      children: [
        _AmountRow(
          label: 'Subtotal Barang',
          amount: CurrencyFormatter.formatIdr(transaction.subtotal),
        ),
        if (transaction.biayaAngkut > 0) ...[
          const SizedBox(height: 6),
          _AmountRow(
            label: 'Biaya Angkut',
            amount: CurrencyFormatter.formatIdr(transaction.biayaAngkut),
          ),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: palette.primarySoft,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: palette.primary.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Total Pembayaran',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              Text(
                CurrencyFormatter.formatIdr(transaction.totalPembayaran),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: palette.primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _AmountRow(
          label: 'Jumlah Bayar (${transaction.jenisPembayaran})',
          amount: CurrencyFormatter.formatIdr(transaction.jumlahBayar),
        ),
        const SizedBox(height: 6),
        _AmountRow(
          label: 'Kembalian',
          amount: CurrencyFormatter.formatIdr(transaction.kembalian),
          valueColor: transaction.kembalian > 0 ? palette.success : null,
        ),
      ],
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.amount,
    this.valueColor,
  });

  final String label;
  final String amount;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          amount,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: valueColor ?? palette.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _PaymentMethodPill extends StatelessWidget {
  const _PaymentMethodPill({required this.method});

  final String method;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final upper = method.trim().toUpperCase();
    final (Color bg, Color fg) = switch (upper) {
      'TUNAI' => (palette.successSoft, palette.success),
      'QRIS' => (palette.infoSoft, palette.info),
      'TRANSFER' => (palette.primarySoft, palette.primary),
      'TEMPO' => (palette.warningSoft, palette.warning),
      _ => (palette.surfaceMuted, palette.textSecondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        upper,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
