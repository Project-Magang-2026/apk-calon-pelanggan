import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  // Singleton pattern
  static final SettingsService _instance = SettingsService._internal();
  factory SettingsService() => _instance;
  SettingsService._internal();

  // Keys untuk SharedPreferences
  static const String _keyApiBaseUrl = 'api_base_url';
  static const String _keyIsFirstLaunch = 'is_first_launch';

  // Default URL (fallback kalau belum pernah diset)
  // Ganti sesuai kebutuhan default Anda
  static const String defaultApiUrl = 'https://revisi-project.onrender.com';

  // Cache URL di memory (biar ga bolak-balik baca storage)
  String? _cachedUrl;

  /// Ambil URL backend yang tersimpan
  Future<String> getApiBaseUrl() async {
    // Return dari cache kalau sudah ada
    if (_cachedUrl != null) return _cachedUrl!;

    final prefs = await SharedPreferences.getInstance();
    _cachedUrl = prefs.getString(_keyApiBaseUrl) ?? defaultApiUrl;
    return _cachedUrl!;
  }

  /// Ambil URL secara synchronous (pakai cache)
  /// ⚠️ Pastikan sudah panggil getApiBaseUrl() minimal sekali sebelumnya
  String getApiBaseUrlSync() {
    return _cachedUrl ?? defaultApiUrl;
  }

  /// Simpan URL backend baru
  Future<void> setApiBaseUrl(String url) async {
    // Bersihkan URL (trim, hapus slash di akhir)
    String cleanUrl = url.trim();
    if (cleanUrl.endsWith('/')) {
      cleanUrl = cleanUrl.substring(0, cleanUrl.length - 1);
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyApiBaseUrl, cleanUrl);
    _cachedUrl = cleanUrl;
  }

  /// Reset URL ke default
  Future<void> resetToDefault() async {
    await setApiBaseUrl(defaultApiUrl);
  }

  /// Cek apakah ini pertama kali aplikasi dibuka
  Future<bool> isFirstLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsFirstLaunch) ?? true;
  }

  /// Tandai sudah bukan pertama kali buka
  Future<void> markLaunched() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsFirstLaunch, false);
  }
}