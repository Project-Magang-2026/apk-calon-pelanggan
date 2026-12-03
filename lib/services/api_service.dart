import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/package_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/customer_model.dart';
import 'settings_service.dart';

typedef PackagePriceMap = Map<String, int>;

class ApiService {
  static const String defaultProductionUrl = 'https://revisi-project.onrender.com';
  static const String defaultAdminApiKey = 'change-this-in-production-32chars!';
  static const String _apiKeyPrefKey = 'admin_api_key';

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

  static Future<Map<String, String>> _authHeaders() async {
    final apiKey = await getAdminApiKey();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'X-API-Key': apiKey,
    };
  }

  static Map<String, String> get _publicHeaders => const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  static List<CustomerModel> _parseCustomerList(String responseBody) {
    final decoded = jsonDecode(responseBody);
    if (decoded == null) return [];

    dynamic rawData;
    if (decoded is List) {
      rawData = decoded;
    } else if (decoded is Map) {
      rawData = decoded['data'] ?? decoded['customers'] ?? decoded['items'];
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
      throw Exception('HTTP 401: X-API-Key tidak cocok dengan ADMIN_API_KEY di Render');
    }
    throw Exception('HTTP ${response.statusCode} pada $url');
  }

  /// Teknisi: Ambil daftar tugas khusus tim teknisi tertentu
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

    debugPrint('[ApiService] GET $url -> ${response.statusCode}');

    if (response.statusCode == 200) {
      return _parseCustomerList(response.body);
    }
    throw Exception('HTTP ${response.statusCode} pada $url');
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
            : (decoded is Map ? (decoded['data'] ?? decoded['packages']) : null);

        if (rawList is! List) return {};

        final Map<String, int> result = {};
        for (final item in rawList) {
          if (item is Map) {
            final name = (item['name'] ??
                    item['nama_paket'] ??
                    item['package_name'] ??
                    item['title'] ??
                    '')
                .toString()
                .trim();

            final rawPrice = item['price'] ??
                item['harga'] ??
                item['package_price'] ??
                0;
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
          .whereType()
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

  /// Admin: Approve pendaftaran awal ATAU update status pembayaran di akhir
  static Future<bool> verifyPayment({
    required String customerId,
    required String paymentStatus,
    required bool isPackageVerified,
    String? paymentMethod,
    String? updatedPackage,
    int? updatedPrice,
  }) async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final Map<String, dynamic> body = {
        'payment_status': paymentStatus,
        'paymentStatus': paymentStatus,
        'is_package_verified': isPackageVerified,
        'isPackageVerified': isPackageVerified,
      };
      if (paymentMethod != null) {
        body['payment_method'] = paymentMethod;
        body['paymentMethod'] = paymentMethod;
      }
      if (updatedPackage != null) {
        body['selected_package'] = updatedPackage;
        body['selectedPackage'] = updatedPackage;
        body['selectedPackageName'] = updatedPackage;
      }
      if (updatedPrice != null) {
        body['package_price'] = updatedPrice;
        body['packagePrice'] = updatedPrice;
      }

      final response = await http
          .put(
            Uri.parse('$baseUrl/api/admin/customers/$customerId/verify-payment'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));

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
        'scheduled_date': scheduledDate,
        'scheduledDate': scheduledDate,
        'scheduled_time_slot': scheduledTimeSlot,
        'scheduledTimeSlot': scheduledTimeSlot,
        'assigned_technician': assignedTechnician,
        'assignedTechnician': assignedTechnician,
      };
      if (adminNotes != null) {
        body['admin_notes'] = adminNotes;
        body['adminNotes'] = adminNotes;
      }

      final response = await http
          .put(
            Uri.parse('$baseUrl/api/admin/customers/$customerId/schedule'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));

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
      final response = await http
          .put(
            Uri.parse('$baseUrl/api/technician/jobs/$customerId/start'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));

      debugPrint('[ApiService] PUT start -> ${response.statusCode}');
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] startInstallation error: $e');
      return false;
    }
  }

  /// Teknisi: Kirim laporan redaman OPM, SN Modem, dan foto bukti ke Leader
  static Future<bool> submitTechnicianReport({
    required String customerId,
    required String modemSerialNumber,
    required String odpPortUsed,
    required double opticalAttenuationDbm,
    String? installationPhotoUrl,
  }) async {
    try {
      final baseUrl = await _getBaseUrl();
      final headers = await _authHeaders();
      final Map<String, dynamic> body = {
        'modem_serial_number': modemSerialNumber,
        'modemSerialNumber': modemSerialNumber,
        'odp_port_used': odpPortUsed,
        'odpPortUsed': odpPortUsed,
        'optical_attenuation_dbm': opticalAttenuationDbm,
        'opticalAttenuationDbm': opticalAttenuationDbm,
      };
      if (installationPhotoUrl != null) {
        body['installation_photo_url'] = installationPhotoUrl;
        body['installationPhotoUrl'] = installationPhotoUrl;
      }

      final response = await http
          .put(
            Uri.parse('$baseUrl/api/technician/jobs/$customerId/submit-report'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));

      debugPrint('[ApiService] PUT submit-report -> ${response.statusCode}');
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] submitTechnicianReport error: $e');
      return false;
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
        body['admin_feedback'] = adminFeedback;
        body['adminFeedback'] = adminFeedback;
      }

      final response = await http
          .put(
            Uri.parse('$baseUrl/api/admin/customers/$customerId/approve'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));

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
      final Map<String, dynamic> body = {
        'revision_reason': revisionReason,
        'revisionReason': revisionReason,
        'admin_feedback': revisionReason,
        'adminFeedback': revisionReason,
      };

      final response = await http
          .put(
            Uri.parse('$baseUrl/api/admin/customers/$customerId/request-revision'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));

      debugPrint('[ApiService] PUT request-revision -> ${response.statusCode}');
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] requestRevision error: $e');
      return false;
    }
  }
}