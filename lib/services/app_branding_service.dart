import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/constants.dart';

/// Mengelola pengaturan identitas aplikasi (Nama Aplikasi, Logo, Alamat Kantor)
/// yang dapat diubah oleh role Admin dan tersinkron otomatis ke seluruh perangkat
/// melalui Cloud Firestore (`app_settings/branding`) + cache lokal.
class AppBrandingService extends ChangeNotifier {
  static final AppBrandingService _instance = AppBrandingService._internal();
  factory AppBrandingService() => _instance;
  AppBrandingService._internal();

  static const String _collectionName = 'app_settings';
  static const String _docId = 'branding';

  static const String _keyAppName = 'branding_app_name';
  static const String _keyOfficeAddress = 'branding_office_address';
  static const String _keyLogoBase64 = 'branding_logo_base64';

  String _appName = AppConstants.appName;
  String _officeAddress = '';
  String? _logoBase64;
  Uint8List? _logoBytes;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subscription;
  bool _initialized = false;

  String get appName =>
      _appName.trim().isEmpty ? AppConstants.appName : _appName.trim();
  String get officeAddress => _officeAddress.trim();
  Uint8List? get logoBytes => _logoBytes;
  bool get hasCustomLogo => _logoBytes != null && _logoBytes!.isNotEmpty;

  /// Inisialisasi saat startup aplikasi:
  /// 1. Muat cache lokal secara instan.
  /// 2. Dengarkan perubahan real-time dari Firestore `app_settings/branding`.
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    await _loadFromLocalCache();
    _listenToFirestore();
  }

  Future<void> _loadFromLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedName = prefs.getString(_keyAppName);
      final cachedAddress = prefs.getString(_keyOfficeAddress);
      final cachedLogo = prefs.getString(_keyLogoBase64);

      if (cachedName != null && cachedName.trim().isNotEmpty) {
        _appName = cachedName.trim();
      }
      if (cachedAddress != null) {
        _officeAddress = cachedAddress.trim();
      }
      _setLogoBase64(cachedLogo);
      notifyListeners();
    } catch (e) {
      debugPrint('[AppBrandingService] Gagal baca cache lokal: $e');
    }
  }

  void _listenToFirestore() {
    try {
      _subscription?.cancel();
      _subscription = FirebaseFirestore.instance
          .collection(_collectionName)
          .doc(_docId)
          .snapshots()
          .listen(
        (snapshot) {
          if (!snapshot.exists || snapshot.data() == null) return;
          final data = snapshot.data()!;
          final remoteName = (data['appName'] ?? '').toString().trim();
          final remoteAddress = (data['officeAddress'] ?? '').toString().trim();
          final remoteLogo = data['logoBase64']?.toString();

          _appName = remoteName.isEmpty ? AppConstants.appName : remoteName;
          _officeAddress = remoteAddress;
          _setLogoBase64(remoteLogo);
          _persistLocalCache();
          notifyListeners();
        },
        onError: (e) {
          debugPrint('[AppBrandingService] Firestore listener error: $e');
        },
      );
    } catch (e) {
      debugPrint('[AppBrandingService] Gagal mulai listener Firestore: $e');
    }
  }

  void _setLogoBase64(String? b64) {
    if (b64 == null || b64.trim().isEmpty) {
      _logoBase64 = null;
      _logoBytes = null;
      return;
    }
    try {
      final decoded = base64Decode(b64.trim());
      if (decoded.isNotEmpty) {
        _logoBase64 = b64.trim();
        _logoBytes = decoded;
      }
    } catch (_) {
      _logoBase64 = null;
      _logoBytes = null;
    }
  }

  Future<void> _persistLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyAppName, _appName);
      await prefs.setString(_keyOfficeAddress, _officeAddress);
      if (_logoBase64 != null && _logoBase64!.isNotEmpty) {
        await prefs.setString(_keyLogoBase64, _logoBase64!);
      } else {
        await prefs.remove(_keyLogoBase64);
      }
    } catch (e) {
      debugPrint('[AppBrandingService] Gagal simpan cache lokal: $e');
    }
  }

  /// Kompresi & resize logo (maks 512px) agar selalu ringan disimpan di Firestore.
  static Uint8List? optimizeLogoBytes(Uint8List rawBytes) {
    try {
      final decoded = img.decodeImage(rawBytes);
      if (decoded == null) return rawBytes;
      final resized = decoded.width > 512
          ? img.copyResize(decoded, width: 512)
          : decoded;
      return Uint8List.fromList(img.encodePng(resized, level: 6));
    } catch (_) {
      return rawBytes;
    }
  }

  /// Simpan pengaturan branding baru oleh Admin.
  /// Mengembalikan `true` jika berhasil tersinkron ke Firestore.
  Future<bool> saveBranding({
    required String appName,
    required String officeAddress,
    Uint8List? newLogoBytes,
    bool resetLogoToDefault = false,
  }) async {
    final cleanName =
        appName.trim().isEmpty ? AppConstants.appName : appName.trim();
    final cleanAddress = officeAddress.trim();

    String? nextLogoBase64 = _logoBase64;
    if (resetLogoToDefault) {
      nextLogoBase64 = null;
    } else if (newLogoBytes != null && newLogoBytes.isNotEmpty) {
      final optimized = optimizeLogoBytes(newLogoBytes) ?? newLogoBytes;
      nextLogoBase64 = base64Encode(optimized);
    }

    _appName = cleanName;
    _officeAddress = cleanAddress;
    _setLogoBase64(nextLogoBase64);
    await _persistLocalCache();
    notifyListeners();

    try {
      await FirebaseFirestore.instance
          .collection(_collectionName)
          .doc(_docId)
          .set({
        'appName': _appName,
        'officeAddress': _officeAddress,
        'logoBase64': _logoBase64,
        'updatedAtIso': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('[AppBrandingService] Gagal simpan ke Firestore: $e');
      return false;
    }
  }

  /// Kembalikan nama aplikasi, alamat kantor, dan logo ke bawaan awal.
  Future<bool> resetToDefault() {
    return saveBranding(
      appName: AppConstants.appName,
      officeAddress: '',
      resetLogoToDefault: true,
    );
  }

  /// Ambil bytes logo aktif (custom jika ada, atau fallback ke asset default)
  /// untuk dipakai pada generator PDF STAB.
  Future<Uint8List?> getLogoBytesForPdf() async {
    if (_logoBytes != null && _logoBytes!.isNotEmpty) {
      return _logoBytes;
    }
    try {
      final data = await rootBundle.load('assets/images/logo_mimedia.png');
      return data.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }
}

/// Widget logo dinamis yang otomatis mengikuti perubahan logo dari [AppBrandingService].
class AppBrandLogo extends StatelessWidget {
  final double height;
  final BoxFit fit;

  const AppBrandLogo({
    super.key,
    required this.height,
    this.fit = BoxFit.contain,
  });

  @override
  Widget build(BuildContext context) {
    final branding = AppBrandingService();
    return ListenableBuilder(
      listenable: branding,
      builder: (context, _) {
        final bytes = branding.logoBytes;
        if (bytes != null && bytes.isNotEmpty) {
          return Image.memory(
            bytes,
            height: height,
            fit: fit,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => Image.asset(
              'assets/images/logo_mimedia.png',
              height: height,
              fit: fit,
            ),
          );
        }
        return Image.asset(
          'assets/images/logo_mimedia.png',
          height: height,
          fit: fit,
        );
      },
    );
  }
}
