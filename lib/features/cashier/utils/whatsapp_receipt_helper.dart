import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Helpers to normalize Indonesian phone numbers and open digital receipts in WhatsApp.
abstract final class WhatsAppReceiptHelper {
  /// Normalizes [rawPhone] (`08...` -> `628...`, strips spaces, `-`, and `+`).
  static String? normalizeIndonesianPhone(String? rawPhone) {
    if (rawPhone == null || rawPhone.trim().isEmpty) return null;
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    if (digits.startsWith('0')) {
      return '62${digits.substring(1)}';
    }
    return digits;
  }

  /// Builds `https://wa.me/<phone>?text=<encoded>` (or `https://wa.me/?text=<encoded>`).
  static Uri buildWhatsAppUri({required String receiptText, String? phone}) {
    final normalized = normalizeIndonesianPhone(phone);
    final query = <String, String>{'text': receiptText};
    return normalized != null
        ? Uri.https('wa.me', '/$normalized', query)
        : Uri.https('wa.me', '/', query);
  }

  /// Opens WhatsApp with [receiptText], prompting for an optional number when [customerPhone] is empty.
  static Future<void> sendReceiptToWhatsApp(
    BuildContext context, {
    required String receiptText,
    String? customerPhone,
  }) async {
    var targetPhone = normalizeIndonesianPhone(customerPhone);

    if (targetPhone == null) {
      final result = await _promptOptionalPhone(context);
      if (result == null || !context.mounted) return;
      targetPhone = normalizeIndonesianPhone(result);
    }

    final uri = buildWhatsAppUri(receiptText: receiptText, phone: targetPhone);
    var launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }

    if (!launched && context.mounted) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Tidak dapat membuka WhatsApp. Gunakan tombol Salin Struk sebagai alternatif.',
            ),
          ),
        );
    }
  }

  static Future<String?> _promptOptionalPhone(BuildContext context) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kirim Struk ke WhatsApp'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nomor pelanggan belum terdaftar. Masukkan nomor WhatsApp tujuan atau pilih kontak langsung di WhatsApp.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Nomor WhatsApp (Opsional)',
                hintText: 'Contoh: 081234567890',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(''),
            child: const Text('Pilih di WhatsApp'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
  }
}
