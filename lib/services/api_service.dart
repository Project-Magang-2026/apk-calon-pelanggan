import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/customer_model.dart';
import '../models/package_model.dart';
import '../models/poster_model.dart';
import 'settings_service.dart';

typedef PackagePriceMap = Map<String, int>;
typedef HeaderMap = Map<String, String>;

class ApiService {
  static const String defaultProductionUrl =
      'https://revisi-project.onrender.com';
  static const String defaultAdminApiKey = 'dev-local-only-key-32chars!';
  static const String _apiKeyPrefKey = 'admin_api_key';
  static const String _authTokenPrefKey = 'auth_bearer_token';

  static Future<String?> getAuthToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_authTokenPrefKey);
    if (token != null && token.trim().isNotEmpty) {
      return token.trim();
    }
    return null;
  }

  static Future<void> setAuthToken(String? token) async {
    final prefs = await SharedPreferences.getInstance();
    if (token == null || token.trim().isEmpty) {
      await prefs.remove(_authTokenPrefKey);
    } else {
      await prefs.setString(_authTokenPrefKey, token.trim());
    }
  }

  /// Login resmi ke backend Go Fiber (POST /api/auth/login)
  static Future<({bool success, String? token, Map<String, dynamic>? user, String? error})>
      login({
    required String username,
    required String password,
  }) async {
    try {
      final baseUrl = await _getBaseUrl();
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/auth/login'),
            headers: _publicHeaders,
            body: jsonEncode({
              'username': username.trim(),
              'password': password.trim(),
            }),
          )
          .timeout(const Duration(seconds: 30));

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 && decoded is Map && decoded['success'] == true) {
        final token = (decoded['token'] ?? '').toString().trim();
        final userRaw = decoded['user'];
        if (token.isNotEmpty && userRaw is Map) {
          await setAuthToken(token);
          return (
            success: true,
            token: token,
            user: Map<String, dynamic>.from(userRaw),
            error: null,
          );
        }
      }

      return (
        success: false,
        token: null,
        user: null,
        error: _extractServerError(response),
      );
    } on TimeoutException {
      return (
        success: false,
        token: null,
        user: null,
        error: 'Koneksi ke server timeout. Coba lagi.',
      );
    } catch (e) {
      debugPrint('[ApiService] login error: $e');
      return (
        success: false,
        token: null,
        user: null,
        error: 'Tidak dapat terhubung ke server.',
      );
    }
  }

  /// Logout dari backend & hapus token lokal
  static Future<void> logout() async {
    final oldToken = await getAuthToken();
    await setAuthToken(null);
    if (oldToken == null || oldToken.isEmpty) return;
    try {
      final baseUrl = await _getBaseUrl();
      await http
          .post(
            Uri.parse('$baseUrl/api/auth/logout'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $oldToken',
            },
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  static Future<HeaderMap> _authHeaders() => buildAuthHeaders();

  /// Header autentikasi untuk dipakai oleh ApiService & StorageService.
  /// Prioritas: Bearer Token hasil login, fallback X-API-Key hanya jika token kosong.
  static Future<HeaderMap> buildAuthHeaders({bool includeJsonContentType = true}) async {
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (includeJsonContentType) {
      headers['Content-Type'] = 'application/json';
    }

    final token = await getAuthToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    } else {
      final apiKey = await getAdminApiKey();
      headers['X-API-Key'] = apiKey;
    }
    return headers;
  }

  static String _normalizeBaseUrl(String raw) {
    var url = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (url.toLowerCase().endsWith('/api')) {
      url = url.substring(0, url.length - 4);
    }
    if (url.isEmpty ||
        url.contains('localhost') ||
        url.contains('127.0.0.1') ||
        url.contains('10.0.2.2')) {
      return defaultProductionUrl;
    }
    return url;
  }

  static Future<String> _getBaseUrl() async {
    final savedUrl = await SettingsService().getApiBaseUrl();
    return _normalizeBaseUrl(savedUrl);
  }

  /// Dipakai oleh service lain yang butuh base URL backend.
  static Future<String> getPublicBaseUrl() async {
    final savedUrl = await SettingsService().getApiBaseUrl();
    return _normalizeBaseUrl(savedUrl);
  }

  static Future<String> getAdminApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_apiKeyPrefKey);
    if (saved != null && saved.trim().isNotEmpty) {
      return saved.trim();
    }
    return defaultAdminApiKey;
  }

  static Future<void> setAdminApiKey(String apiKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiKeyPrefKey, apiKey.trim());
  }

  static HeaderMap get _publicHeaders => const {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  static String _extractServerError(http.Response response) {
    String msg = 'HTTP ${response.statusCode}';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final detail =
            decoded['error'] ?? decoded['message'] ?? decoded['detail'];
        if (detail != null && detail.toString().trim().isNotEmpty) {
          msg = 'HTTP ${response.statusCode}: ${detail.toString().trim()}';
        }
      }
    } catch (_) {
      final raw = response.body.trim();
      if (raw.isNotEmpty && raw.length <= 180) {
        msg = 'HTTP ${response.statusCode}: $raw';
      }
    }
    return msg;
  }

  static List<CustomerModel> _parseCustomerList(String responseBody) {
    final decoded = jsonDecode(responseBody);
    if (decoded == null) return [];

    dynamic rawData;
    if (decoded is List) {
      rawData = decoded;
    } else if (decoded is Map) {
      rawData = decoded['data'] ??
          decoded['customers'] ??
          decoded['jobs'] ??
          decoded['items'];
    }

    if (rawData is! List) return [];

    final List<CustomerModel> result = [];
    for (final item in rawData) {
      if (item is Map<String, dynamic>) {
        result.add(CustomerModel.fromJson(item));
      } else if (item is Map) {
        result.add(CustomerModel.fromJson(Map<String, dynamic>.from(item)));
      }
    }
    return result;
  }

  /// Publik: Ambil daftar paket aktif sebagai object PackageModel
  static Future<List<PackageModel>> fetchActivePackages() async {
    try {
      final baseUrl = await _getBaseUrl();

      final response = await http
          .get(Uri.parse('$baseUrl/api/packages'), headers: _publicHeaders)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        final dynamic rawList = decoded is List
            ? decoded
            : (decoded is Map
                  ? (decoded['data'] ?? decoded['packages'])
                  : null);

        if (rawList is! List) return [];

        return rawList
            .whereType<Map>()
            .map((e) => PackageModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }

      debugPrint(
        '[ApiService] fetchActivePackages status: ${response.statusCode}',
      );
    } catch (e) {
      debugPrint('[ApiService] fetchActivePackages error: $e');
    }

    return [];
  }

  /// Cek koneksi & validitas X-API-Key ke server backend
  static Future<bool> testConnection([String? customUrl]) async {
    try {
      final targetUrl = (customUrl != null && customUrl.trim().isNotEmpty)
          ? _normalizeBaseUrl(customUrl)
          : await _getBaseUrl();
      final headers = await _authHeaders();
      final response = await http
          .get(Uri.parse('$targetUrl/api/admin/customers'), headers: headers)
          .timeout(const Duration(seconds: 45));

      debugPrint(
        '[ApiService] testConnection $targetUrl -> ${response.statusCode}',
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] testConnection error: $e');
      return false;
    }
  }

  /// Admin & Leader: Ambil semua data pelanggan
  static Future<List<CustomerModel>> fetchAllCustomers() async {
    final baseUrl = await _getBaseUrl();
    final headers = await _authHeaders();
    final url = '$baseUrl/api/admin/customers';

    final response = await http
        .get(Uri.parse(url), headers: headers)
        .timeout(const Duration(seconds: 45));

    debugPrint('[ApiService] GET $url -> ${response.statusCode}');

    if (response.statusCode == 200) {
      return _parseCustomerList(response.body);
    }
    if (response.statusCode == 401) {
      throw Exception(
        'HTTP 401: X-API-Key tidak cocok dengan ADMIN_API_KEY di Render',
      );
    }
    throw Exception('HTTP ${response.statusCode} pada $url');
  }

  /// Teknisi: Ambil daftar tugas khusus teknisi tertentu
  static Future<List<CustomerModel>> fetchJobsForTechnician(
    String technicianName,
  ) async {
    final baseUrl = await _getBaseUrl();
    final headers = await _authHeaders();
    final encodedTech = Uri.encodeComponent(technicianName.trim());
    final url = '$baseUrl/api/technician/jobs/$encodedTech';

    final response = await http
        .get(Uri.parse(url), headers: headers)
        .timeout(const Duration(seconds: 45));

    if (response.statusCode == 200) {
      final list = _parseCustomerList(response.body);
      debugPrint(
        '[ApiService] GET $url -> 200 (${list.length} jobs) body=${response.body.length > 300 ? '${response.body.substring(0, 300)}...' : response.body}',
      );
      return list;
    }
    debugPrint(
      '[ApiService] GET $url -> ${response.statusCode}: ${response.body}',
    );
    throw Exception(_extractServerError(response));
  }

  /// Publik: Ambil daftar paket aktif yang sinkron dengan website
  static Future<PackagePriceMap> fetchPackages() async {
    try {
      final baseUrl = await _getBaseUrl();
      final response = await http
          .get(Uri.parse('$baseUrl/api/packages'), headers: _publicHeaders)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded == null) return {};

        final dynamic rawList = decoded is List
            ? decoded
            : (decoded is Map
                  ? (decoded['data'] ?? decoded['packages'])
                  : null);

        if (rawList is! List) return {};

        final Map<String, int> result = {};
        for (final item in rawList) {
          if (item is Map) {
            final name =
                (item['name'] ??
                        item['nama_paket'] ??
                        item['package_name'] ??
                        item['title'] ??
                        '')
                    .toString()
                    .trim();

            final rawPrice =
                item['price'] ?? item['harga'] ?? item['package_price'] ?? 0;
            final price = rawPrice is num
                ? rawPrice.toInt()
                : int.tryParse(rawPrice.toString()) ?? 0;

            if (name.isNotEmpty) {
              result[name] = price;
            }
          }
        }
        return result;
      }
      debugPrint('[ApiService] fetchPackages status: ${response.statusCode}');
    } catch (e) {
      debugPrint('[ApiService] fetchPackages error: $e');
    }
    return {};
  }

  /// Admin: Ambil semua paket website (aktif maupun nonaktif)
  static Future<List<PackageModel>> fetchAdminPackages() async {
    final baseUrl = await _getBaseUrl();
    final headers = await _authHeaders();
    final url = '$baseUrl/api/admin/packages';

    final response = await http
        .get(Uri.parse(url), headers: headers)
        .timeout(const Duration(seconds: 30));

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      final dynamic rawList = decoded is List
          ? decoded
          : (decoded is Map ? (decoded['data'] ?? decoded['packages']) : null);
      if (rawList is! List) return [];
      return rawList
          .whereType<Map>()
          .map((e) => PackageModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    throw Exception('HTTP ${response.statusCode} saat mengambil paket');
  }

  /// Admin: Tambah paket baru ke website
  static Future<bool> createPackage(PackageModel pkg) async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/admin/packages'),
            headers: headers,
            body: jsonEncode(pkg.toJson()),
          )
          .timeout(const Duration(seconds: 30));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] createPackage error: $e');
      return false;
    }
  }

  /// Admin: Ubah paket yang ada di website
  static Future<bool> updatePackage(PackageModel pkg) async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final response = await http
          .put(
            Uri.parse('$baseUrl/api/admin/packages/${pkg.id}'),
            headers: headers,
            body: jsonEncode(pkg.toJson()),
          )
          .timeout(const Duration(seconds: 30));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] updatePackage error: $e');
      return false;
    }
  }

  /// Admin: Hapus paket dari website
  static Future<bool> deletePackage(String packageId) async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final response = await http
          .delete(
            Uri.parse('$baseUrl/api/admin/packages/$packageId'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] deletePackage error: $e');
      return false;
    }
  }

  /// Admin: Hapus data pelanggan
  static Future<bool> deleteCustomer(String customerId) async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final response = await http
          .delete(
            Uri.parse('$baseUrl/api/admin/customers/$customerId'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));
      debugPrint(
        '[ApiService] DELETE customer $customerId -> ${response.statusCode}',
      );
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] deleteCustomer error: $e');
      return false;
    }
  }

  /// Admin: Approve pendaftaran awal ATAU update status pembayaran di akhir
  static Future<bool> verifyPayment({
    required String customerId,
    required String paymentStatus,
    required bool isPackageVerified,
    String? paymentMethod,
    String? updatedPackageId,
  }) async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();

      final Map<String, dynamic> body = {
        'paymentStatus': paymentStatus,
        'isPackageVerified': isPackageVerified,
      };

      if (paymentMethod != null) {
        body['paymentMethod'] = paymentMethod;
      }

      if (updatedPackageId != null && updatedPackageId.isNotEmpty) {
        body['updatedPackageId'] = updatedPackageId;
      }

      final response = await http
          .put(
            Uri.parse(
              '$baseUrl/api/admin/customers/$customerId/verify-payment',
            ),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 45));

      debugPrint('[ApiService] PUT verify-payment -> ${response.statusCode}');

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] verifyPayment error: $e');
      return false;
    }
  }

  /// Leader: Jadwalkan & tugaskan teknisi lapangan
  static Future<bool> scheduleTechnician({
    required String customerId,
    required String scheduledDate,
    required String scheduledTimeSlot,
    required String assignedTechnician,
    String? adminNotes,
  }) async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final Map<String, dynamic> body = {
        'scheduledDate': scheduledDate,
        'scheduledTimeSlot': scheduledTimeSlot,
        'assignedTechnician': assignedTechnician,
      };

      if (adminNotes != null) {
        body['adminNotes'] = adminNotes;
      }
      final response = await http
          .put(
            Uri.parse('$baseUrl/api/admin/customers/$customerId/schedule'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 45));

      debugPrint('[ApiService] PUT schedule -> ${response.statusCode}');
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] scheduleTechnician error: $e');
      return false;
    }
  }

  /// Teknisi: Mulai pekerjaan instalasi
  static Future<bool> startInstallation(String customerId) async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final encodedId = Uri.encodeComponent(customerId.trim());
      final response = await http
          .put(
            Uri.parse('$baseUrl/api/technician/jobs/$encodedId/start'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 45));

      debugPrint(
        '[ApiService] PUT start -> ${response.statusCode}: ${response.body}',
      );
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] startInstallation error: $e');
      return false;
    }
  }

  /// Teknisi: Kirim laporan redaman OPM, SN Modem, dan foto bukti ke Leader
  static Future<({bool success, String? error})> submitTechnicianReport({
    required String customerId,
    required String modemSerialNumber,
    required String odpPortUsed,
    required double opticalAttenuationDbm,
    String? installationPhotoUrl,
  }) async {
    final cleanId = customerId.trim();
    if (cleanId.isEmpty) {
      return (
        success: false,
        error:
            'ID pelanggan tidak ditemukan. Muat ulang halaman lalu coba lagi.',
      );
    }

    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final Map<String, dynamic> body = {
        'modemSerialNumber': modemSerialNumber,
        'odpPortUsed': odpPortUsed,
        'opticalAttenuationDbm': opticalAttenuationDbm,
      };

if (installationPhotoUrl != null && installationPhotoUrl.isNotEmpty) {
        body['installationPhotoUrl'] = installationPhotoUrl;
      }

      final encodedId = Uri.encodeComponent(cleanId);
      final url = '$baseUrl/api/technician/jobs/$encodedId/submit-report';
      final encodedBody = jsonEncode(body);

      debugPrint(
        '[ApiService] PUT $url (payload: ${(encodedBody.length / 1024).toStringAsFixed(1)} KB)',
      );

      final response = await http
          .put(Uri.parse(url), headers: headers, body: encodedBody)
          .timeout(const Duration(seconds: 60));

      debugPrint(
        '[ApiService] PUT submit-report -> ${response.statusCode}: ${response.body}',
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return (success: true, error: null);
      }

      return (success: false, error: _extractServerError(response));
    } on TimeoutException {
      return (
        success: false,
        error:
            'Waktu koneksi habis (timeout). Server Render sedang bangun atau sinyal lambat, coba kirim ulang.',
      );
    } catch (e) {
      debugPrint('[ApiService] submitTechnicianReport error: $e');
      return (success: false, error: 'Gagal terhubung ke server: $e');
    }
  }

  /// Leader: Setujui laporan instalasi sesuai SOP
  static Future<bool> approveReport({
    required String customerId,
    String? adminFeedback,
  }) async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final Map<String, dynamic> body = {};
      if (adminFeedback != null) {
        body['adminFeedback'] = adminFeedback;
      }

      final response = await http
          .put(
            Uri.parse('$baseUrl/api/admin/customers/$customerId/approve'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 45));

      debugPrint('[ApiService] PUT approve -> ${response.statusCode}');
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] approveReport error: $e');
      return false;
    }
  }

  /// Leader: Minta revisi laporan instalasi ke teknisi
  static Future<bool> requestRevision({
    required String customerId,
    required String revisionReason,
  }) async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final Map<String, dynamic> body = {'revisionReason': revisionReason};

      final response = await http
          .put(
            Uri.parse(
              '$baseUrl/api/admin/customers/$customerId/request-revision',
            ),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 45));

      debugPrint('[ApiService] PUT request-revision -> ${response.statusCode}');
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] requestRevision error: $e');
      return false;
    }
  }

 // ==================== POSTER / BROSUR WEB ====================

  /// Admin: Ambil data poster promo yang sedang aktif/nonaktif
  static Future<PosterModel?> fetchPromoPoster() async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/api/admin/poster'), headers: headers)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['success'] == true && decoded['data'] != null) {
          final data = decoded['data'];
          if (data is Map) {
            // Jika imageUrl kosong, anggap belum ada poster yang diupload
            final imgUrl = (data['imageUrl'] ?? data['image_url'] ?? '').toString().trim();
            if (imgUrl.isEmpty) return null;
            return PosterModel.fromJson(Map<String, dynamic>.from(data));
          }
        }
      }
      debugPrint('[ApiService] fetchPromoPoster status: ${response.statusCode}');
    } catch (e) {
      debugPrint('[ApiService] fetchPromoPoster error: $e');
    }
    return null;
  }

  /// Admin: Simpan / Update poster promo (URL gambar, judul, status aktif)
  static Future<bool> savePromoPoster({
    required String imageUrl,
    required String title,
    required bool isActive,
  }) async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final body = {
        'imageUrl': imageUrl,
        'title': title,
        'isActive': isActive,
      };
      final response = await http
          .put(
            Uri.parse('$baseUrl/api/admin/poster'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] savePromoPoster error: $e');
      return false;
    }
  }

  /// Admin: Hapus poster promo dari database
  static Future<bool> deletePromoPoster() async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final response = await http
          .delete(
            Uri.parse('$baseUrl/api/admin/poster'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] deletePromoPoster error: $e');
      return false;
    }
  }
}
