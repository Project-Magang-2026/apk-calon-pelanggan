import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/constants.dart';

/// Model preset ikon & nama aplikasi di Home Screen Android (sesuai AndroidManifest.xml).
class LauncherIconPreset {
  final String id;
  final String label;
  final String subtitle;

  const LauncherIconPreset({
    required this.id,
    required this.label,
    required this.subtitle,
  });
}

/// Mengelola pengaturan identitas aplikasi (Nama Aplikasi, Logo, Alamat Kantor,
/// serta Preset Ikon & Nama Home Screen Android) yang dapat diubah oleh role Admin
/// dan tersinkron otomatis ke seluruh perangkat melalui Cloud Firestore
/// (`app_settings/branding`) + cache lokal.
class AppBrandingService extends ChangeNotifier {
  static final AppBrandingService _instance = AppBrandingService._internal();
  factory AppBrandingService() => _instance;
  AppBrandingService._internal();

  static const String _collectionName = 'app_settings';
  static const String _docId = 'branding';

  static const String _keyAppName = 'branding_app_name';
  static const String _keyOfficeAddress = 'branding_office_address';
  static const String _keyLogoBase64 = 'branding_logo_base64';
  static const String _keyLauncherPreset = 'branding_launcher_preset';

  static const MethodChannel _launcherChannel = MethodChannel(
    'com.example.flutter_aplikasi/launcher_icon',
  );

  /// Daftar preset yang terdaftar di AndroidManifest.xml & MainActivity.kt
  static const List<LauncherIconPreset> launcherPresets = [
    LauncherIconPreset(
      id: 'default',
      label: 'Mi-Media Management',
      subtitle: 'Ikon & nama bawaan aplikasi',
    ),
    LauncherIconPreset(
      id: 'alt1',
      label: 'Mi-Media Ops',
      subtitle: 'Preset alternatif 1 (ic_launcher_alt1)',
    ),
    LauncherIconPreset(
      id: 'alt2',
      label: 'MMD Field',
      subtitle: 'Preset alternatif 2 (ic_launcher_alt2)',
    ),
  ];

  String _appName = AppConstants.appName;
  String _officeAddress = '';
  String? _logoBase64;
  Uint8List? _logoBytes;
  String _launcherPreset = 'default';

StreamSubscription? _subscription;
  bool _initialized = false;

  String get appName =>
      _appName.trim().isEmpty ? AppConstants.appName : _appName.trim();
  String get officeAddress => _officeAddress.trim();
  Uint8List? get logoBytes => _logoBytes;
  bool get hasCustomLogo => _logoBytes != null && _logoBytes!.isNotEmpty;
  String get launcherPreset => _launcherPreset;

  String _normalizePreset(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    final exists = launcherPresets.any((p) => p.id == clean);
    return exists ? clean : 'default';
  }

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
      final cachedPreset = prefs.getString(_keyLauncherPreset);

      if (cachedName != null && cachedName.trim().isNotEmpty) {
        _appName = cachedName.trim();
      }
      if (cachedAddress != null) {
        _officeAddress = cachedAddress.trim();
      }
      _launcherPreset = _normalizePreset(cachedPreset);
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
          final remotePreset = _normalizePreset(
            data['launcherPreset']?.toString(),
          );

          final bool presetChanged = remotePreset != _launcherPreset;

          _appName = remoteName.isEmpty ? AppConstants.appName : remoteName;
          _officeAddress = remoteAddress;
          _launcherPreset = remotePreset;
          _setLogoBase64(remoteLogo);
          _persistLocalCache();
          notifyListeners();

          if (presetChanged) {
            _applyLauncherPresetNative(_launcherPreset);
          }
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
      await prefs.setString(_keyLauncherPreset, _launcherPreset);
      if (_logoBase64 != null && _logoBase64!.isNotEmpty) {
        await prefs.setString(_keyLogoBase64, _logoBase64!);
      } else {
        await prefs.remove(_keyLogoBase64);
      }
    } catch (e) {
      debugPrint('[AppBrandingService] Gagal simpan cache lokal: $e');
    }
  }

  /// Menerapkan preset ikon & nama Home Screen ke Android via MethodChannel.
  Future<void> _applyLauncherPresetNative(String preset) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _launcherChannel.invokeMethod('setLauncherPreset', {
        'preset': _normalizePreset(preset),
      });
    } catch (e) {
      debugPrint('[AppBrandingService] Gagal ubah ikon launcher Android: $e');
    }
  }

  /// Kompresi & resize logo (maks 384px) agar selalu ringan dan aman di bawah batas 1 MB Firestore.
  /// Kompresi & resize logo (maks 384px) agar selalu ringan dan aman di bawah batas 1 MB Firestore.
  /// Mengembalikan `null` jika input kosong atau tidak bisa di-decode, agar caller
  /// tidak melakukan base64Encode terhadap bytes kosong (yang boros CPU & memori).
  static Uint8List? optimizeLogoBytes(Uint8List rawBytes) {
    // Guard: tolak input kosong agar tidak terjadi base64Encode("")
    // yang akan tersimpan sebagai logoBase64: "" di Firestore
    if (rawBytes.isEmpty) {
      debugPrint('[AppBrandingService] optimizeLogoBytes: input kosong, return null');
      return null;
    }
    try {
      final decoded = img.decodeImage(rawBytes);
      if (decoded == null) {
        debugPrint('[AppBrandingService] optimizeLogoBytes: decode gagal, return null');
        return null;
      }
      final resized = decoded.width > 384
          ? img.copyResize(decoded, width: 384)
          : decoded;
      final pngBytes = Uint8List.fromList(img.encodePng(resized, level: 6));
      if (pngBytes.lengthInBytes <= 450 * 1024) {
        return pngBytes;
      }
      // Fallback ke JPEG kualitas 85 jika PNG masih terlalu besar (> 450 KB)
      return Uint8List.fromList(img.encodeJpg(resized, quality: 85));
    } catch (_) {
      // Decode/encode gagal total, return null agar caller tidak encode bytes rusak
      debugPrint('[AppBrandingService] optimizeLogoBytes: exception, return null');
      return null;
    }
  }

  /// Simpan pengaturan branding baru oleh Admin.
  /// Mengembalikan `true` jika berhasil tersinkron ke Firestore.
  Future<bool> saveBranding({
    required String appName,
    required String officeAddress,
    Uint8List? newLogoBytes,
    bool resetLogoToDefault = false,
    String? launcherPreset,
  }) async {
    final cleanName =
        appName.trim().isEmpty ? AppConstants.appName : appName.trim();
    final cleanAddress = officeAddress.trim();
    final nextPreset = launcherPreset != null
        ? _normalizePreset(launcherPreset)
        : _launcherPreset;

    String? nextLogoBase64 = _logoBase64;
    if (resetLogoToDefault) {
      nextLogoBase64 = null;
    } else if (newLogoBytes != null && newLogoBytes.isNotEmpty) {
      final optimized = optimizeLogoBytes(newLogoBytes) ?? newLogoBytes;
      nextLogoBase64 = base64Encode(optimized);
    }

    final bool shouldApplyNative = nextPreset != _launcherPreset;

    _appName = cleanName;
    _officeAddress = cleanAddress;
    _launcherPreset = nextPreset;
    _setLogoBase64(nextLogoBase64);
    await _persistLocalCache();
    notifyListeners();

    if (shouldApplyNative) {
      await _applyLauncherPresetNative(_launcherPreset);
    }

    try {
      await FirebaseFirestore.instance
          .collection(_collectionName)
          .doc(_docId)
          .set({
        'appName': _appName,
        'officeAddress': _officeAddress,
        'logoBase64': _logoBase64,
        'launcherPreset': _launcherPreset,
        'updatedAtIso': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('[AppBrandingService] Gagal simpan ke Firestore: $e');
      return false;
    }
  }

  /// Kembalikan nama aplikasi, alamat kantor, logo, dan preset launcher ke bawaan awal.
  Future<bool> resetToDefault() {
    return saveBranding(
      appName: AppConstants.appName,
      officeAddress: '',
      resetLogoToDefault: true,
      launcherPreset: 'default',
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