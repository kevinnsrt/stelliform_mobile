import 'package:flutter/foundation.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';

/// Shared store identity settings (`nama_toko`, `alamat_toko`, `telepon_toko`)
/// synced with `GET/PUT /api/v1/sistem/pengaturan` and used on POS receipts.
class StoreSettingsStore extends ChangeNotifier {
  StoreSettingsStore._();

  static final StoreSettingsStore instance = StoreSettingsStore._();

  String _namaToko = 'TB. Dobrak Mandiri';
  String _alamatToko = 'Jl. Raya Kalimalang No. 88, Bekasi Barat';
  String _teleponToko = '';

  static String get namaToko => instance._namaToko;
  static String get alamatToko => instance._alamatToko;
  static String get teleponToko => instance._teleponToko;

  Future<void> load(ApiClient api) async {
    try {
      final res = await api.get<Map<String, dynamic>>(
        ApiEndpoints.storeSettings,
      );
      final data = ApiClient.unwrapData(res.data);
      final nilai = data is Map<String, dynamic> ? data['nilai'] : null;
      if (nilai is Map<String, dynamic>) {
        _applyMap(nilai);
      }
    } catch (_) {
      // Keep default/cached store identity on offline or non-privileged reads.
    }
  }

  Future<void> save(
    ApiClient api, {
    required String namaToko,
    required String alamatToko,
    String? teleponToko,
  }) async {
    final res = await api.put<Map<String, dynamic>>(
      ApiEndpoints.storeSettings,
      data: {
        'nama_toko': namaToko.trim(),
        'alamat_toko': alamatToko.trim(),
        if (teleponToko != null) 'telepon_toko': teleponToko.trim(),
      },
    );
    final data = ApiClient.unwrapData(res.data);
    final nilai = data is Map<String, dynamic> ? data['nilai'] : null;
    if (nilai is Map<String, dynamic>) {
      _applyMap(nilai);
    } else {
      _namaToko = namaToko.trim();
      _alamatToko = alamatToko.trim();
      _teleponToko = (teleponToko ?? '').trim();
      notifyListeners();
    }
  }

  void _applyMap(Map<String, dynamic> nilai) {
    final name = (nilai['nama_toko'] ?? '').toString().trim();
    final addr = (nilai['alamat_toko'] ?? '').toString().trim();
    final phone = (nilai['telepon_toko'] ?? '').toString().trim();
    if (name.isNotEmpty) _namaToko = name;
    if (addr.isNotEmpty) _alamatToko = addr;
    _teleponToko = phone;
    notifyListeners();
  }
}
