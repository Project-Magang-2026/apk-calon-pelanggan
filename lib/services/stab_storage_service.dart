import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'stab_pdf_service.dart';

/// Service sinkronisasi data template STAB & TTD Digital antara Admin dan Teknisi.
/// Menggunakan Cloud Firestore (koleksi `stab_documents`) + cache lokal SharedPreferences.
class StabStorageService {
  static const String _collectionName = 'stab_documents';
  static const String _localPrefix = 'stab_doc_cache_';

  static String _docKey(String customerId) =>
      customerId.trim().replaceAll('/', '_');

  /// Simpan data STAB (oleh Admin atau Teknisi).
  /// Mengembalikan `true` jika berhasil tersinkron ke Firestore, `false` jika hanya tersimpan lokal.
  static Future<bool> saveStabData({
    required String customerId,
    required StabFormData data,
    required String updatedBy,
  }) async {
    final key = _docKey(customerId);
    data.updatedBy = updatedBy;
    data.updatedAt = DateTime.now();
    if (updatedBy == 'admin') {
      data.savedByAdmin = true;
    }

    final payload = data.toMap();

    // Simpan ke cache lokal dulu agar tetap cepat & aman saat offline
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_localPrefix$key', jsonEncode(payload));
    } catch (e) {
      debugPrint('[StabStorageService] Gagal simpan cache lokal: $e');
    }

    // Sinkronkan ke Firestore agar perangkat lain (Teknisi / Admin) langsung menerima
    try {
      await FirebaseFirestore.instance
          .collection(_collectionName)
          .doc(key)
          .set(payload, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('[StabStorageService] Gagal simpan ke Firestore: $e');
      return false;
    }
  }

  /// Ambil data STAB tersimpan untuk [customerId].
  /// Memprioritaskan data terbaru dari Firestore, dengan fallback ke cache lokal.
  static Future<StabFormData?> loadStabData(String customerId) async {
    final key = _docKey(customerId);

    // 1. Coba baca dari Firestore (sinkron antar HP Admin & Teknisi)
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection(_collectionName)
          .doc(key)
          .get();
      if (snapshot.exists && snapshot.data() != null) {
        final remoteMap = snapshot.data()!;
        final parsed = StabFormData.fromMap(remoteMap);

        // Perbarui cache lokal
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('$_localPrefix$key', jsonEncode(remoteMap));
        } catch (_) {}

        return parsed;
      }
    } catch (e) {
      debugPrint('[StabStorageService] Gagal baca Firestore: $e');
    }

    // 2. Fallback ke cache lokal
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_localPrefix$key');
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        return StabFormData.fromMap(map);
      }
    } catch (e) {
      debugPrint('[StabStorageService] Gagal baca cache lokal: $e');
    }

    return null;
  }
}
