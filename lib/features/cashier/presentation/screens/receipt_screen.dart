import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/app/config/routes.dart';
import 'package:stelliform_mobile/app/utils/currency_formatter.dart';
import 'package:stelliform_mobile/app/utils/date_formatter.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/erp_bottom_nav_bar.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/core/widgets/status_pill_badge.dart';
import 'package:stelliform_mobile/features/cashier/controllers/cashier_controller.dart';
import 'package:stelliform_mobile/features/cashier/data/cashier_models.dart';
import 'package:stelliform_mobile/features/cashier/data/models/transaction_model.dart';
import 'package:stelliform_mobile/features/cashier/utils/whatsapp_receipt_helper.dart';
import 'package:stelliform_mobile/features/owner/data/store_settings_store.dart';

/// Executive digital POS transaction receipt screen with WhatsApp (`wa.me`) and Copy actions.
class ReceiptScreen extends StatelessWidget {
  const ReceiptScreen({super.key, this.receipt, this.invoiceNumber});

  final TransactionReceipt? receipt;
  final String? invoiceNumber;

  @override
  Widget build(BuildContext context) {
    final cashier = context.watch<CashierController>();
    final activeReceipt = receipt ?? cashier.resolveReceipt(invoiceNumber);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Struk Transaksi POS'),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Kembali ke Kasir',
            icon: const Icon(Icons.point_of_sale_rounded),
            onPressed: () => ErpNavPaths.go(context, AppRoutes.posCheckout),
          ),
        ],
      ),
      drawer: const ErpNavigationDrawer(currentPath: AppRoutes.receipt),
      bottomNavigationBar: const ErpBottomNavBar(
        currentPath: AppRoutes.receipt,
      ),
      body: activeReceipt == null
          ? ErpEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Belum ada struk transaksi yang dipilih.',
              subtitle:
                  'Selesaikan pembayaran di Kasir POS atau buka riwayat transaksi untuk melihat struk.',
              actionLabel: 'Buat Transaksi POS',
              actionIcon: Icons.point_of_sale_rounded,
              onAction: () => ErpNavPaths.go(context, AppRoutes.posCheckout),
            )
          : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ReceiptCard(receipt: activeReceipt),
                      const SizedBox(height: 16),
                      CustomButton(
                        key: const ValueKey('receipt_send_whatsapp'),
                        label: 'Kirim ke WhatsApp',
                        icon: Icons.chat_rounded,
                        variant: CustomButtonVariant.executive,
                        onPressed: () {
                          final shareText = TransactionModel.fromReceipt(
                            activeReceipt,
                          ).toShareableText();
                          WhatsAppReceiptHelper.sendReceiptToWhatsApp(
                            context,
                            receiptText: shareText,
                            customerPhone: activeReceipt.customerPhone,
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: CustomButton(
                              key: const ValueKey('receipt_copy_text'),
                              label: 'Salin Struk',
                              variant: CustomButtonVariant.outline,
                              icon: Icons.copy_rounded,
                              onPressed: () async {
                                final shareText = TransactionModel.fromReceipt(
                                  activeReceipt,
                                ).toShareableText();
                                try {
                                  await Clipboard.setData(
                                    ClipboardData(text: shareText),
                                  );
                                } catch (_) {}
                                if (!context.mounted) return;
                                ScaffoldMessenger.maybeOf(context)
                                  ?..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Struk digital disalin ke clipboard.',
                                      ),
                                    ),
                                  );
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: CustomButton(
                              key: const ValueKey('receipt_done_button'),
                              label: 'Selesai',
                              variant: CustomButtonVariant.secondary,
                              icon: Icons.check_rounded,
                              onPressed: () => ErpNavPaths.go(
                                context,
                                AppRoutes.posCheckout,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({required this.receipt});

  final TransactionReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final isDelivery =
        receipt.fulfillmentType == FulfillmentType.deliveryService;

    return AppSurfaceCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: palette.successBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.check_circle_rounded,
                  color: palette.successIcon,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      StoreSettingsStore.namaToko.toUpperCase(),
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                    Text(
                      StoreSettingsStore.alamatToko,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textSecondary,
                      ),
                    ),
                    Text(
                      receipt.invoiceNumber,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: palette.primary,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: StatusPillBadge(
                  label: receipt.fulfillmentType.label,
                  color: isDelivery ? palette.info : palette.success,
                  backgroundColor: isDelivery
                      ? palette.infoBg
                      : palette.successBg,
                ),
              ),
            ],
          ),
          const Divider(height: 28),
          _InfoRow(
            label: 'Tanggal',
            value: DateFormatter.formatDateTime(receipt.createdAt),
          ),
          _InfoRow(label: 'Kasir', value: receipt.cashierName),
          _InfoRow(label: 'Pelanggan', value: receipt.customerName),
          _InfoRow(
            label: 'Pembayaran',
            value: receipt.bankName != null
                ? '${receipt.paymentMethod.label} (${receipt.bankName})'
                : receipt.paymentMethod.label,
          ),
          if (receipt.tempoDueDate != null)
            _InfoRow(
              label: 'Jatuh Tempo',
              value: DateFormatter.formatShortDate(receipt.tempoDueDate!),
            ),
          if (isDelivery) ...[
            if (receipt.deliveryOrderId != null)
              _InfoRow(
                label: 'No. Surat Jalan',
                value: receipt.deliveryOrderId!,
              ),
            if (receipt.deliveryAddress != null)
              _InfoRow(label: 'Alamat Kirim', value: receipt.deliveryAddress!),
          ],
          const Divider(height: 24),
          Text(
            'Rincian Material',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          if (receipt.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Ringkasan transaksi tersimpan pada arsip kasir.',
                style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
              ),
            )
          else
            ...receipt.items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.product.name,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          Text(
                            '${item.unitOption.unit.formatQuantity(item.quantity)} x ${CurrencyFormatter.formatIdr(item.unitOption.price)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      CurrencyFormatter.formatIdr(item.subtotal),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const Divider(height: 24),
          _SummaryRow(
            label: 'Subtotal Barang',
            value: CurrencyFormatter.formatIdr(receipt.subtotal),
          ),
          if (receipt.deliveryFee > 0)
            _SummaryRow(
              label: 'Biaya Pengiriman',
              value: CurrencyFormatter.formatIdr(receipt.deliveryFee),
            ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: palette.primarySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: _SummaryRow(
              label: 'Grand Total',
              value: CurrencyFormatter.formatIdr(receipt.grandTotal),
              isTotal: true,
            ),
          ),
          const SizedBox(height: 10),
          _SummaryRow(
            label: receipt.paymentMethod == PaymentMethod.tempo
                ? 'Status Piutang'
                : 'Dibayar',
            value: receipt.paymentMethod == PaymentMethod.tempo
                ? 'Belum Lunas (Tempo)'
                : CurrencyFormatter.formatIdr(receipt.amountPaid),
          ),
          if (receipt.changeAmount > 0)
            _SummaryRow(
              label: 'Kembalian',
              value: CurrencyFormatter.formatIdr(receipt.changeAmount),
            ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.isTotal = false,
  });

  final String label;
  final String value;
  final bool isTotal;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: isTotal ? 0 : 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: isTotal ? 15 : 13,
                fontWeight: isTotal ? FontWeight.w700 : FontWeight.w500,
                color: isTotal ? palette.textPrimary : palette.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isTotal ? 16.5 : 13.5,
              fontWeight: FontWeight.w800,
              color: isTotal ? palette.primary : palette.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
