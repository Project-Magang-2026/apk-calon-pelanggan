import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/customer_model.dart';
typedef PackagePriceMap = Map<String, int>;

class ApiService {
  static const String baseUrl = 'https://revisi-project.onrender.com';

  static Map<String, String> get _jsonHeaders => const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  static List<CustomerModel> _parseCustomerList(String responseBody) {
    final decoded = jsonDecode(responseBody);
    final List<dynamic> rawList = decoded is List
        ? decoded
        : (decoded['data'] ?? decoded['customers'] ?? []);

    final List<CustomerModel> result = [];
    for (final item in rawList) {
      if (item is Map<String, dynamic>) {
        result.add(CustomerModel.fromJson(item));
      }
    }
    return result;
  }

  /// Cek koneksi ke server backend (dipakai oleh SettingsScreen)
  static Future<bool> testConnection([String? customUrl]) async {
    try {
      final targetUrl = (customUrl != null && customUrl.trim().isNotEmpty)
          ? customUrl.trim()
          : baseUrl;
      final response = await http
          .get(Uri.parse('$targetUrl/api/customers'), headers: _jsonHeaders)
          .timeout(const Duration(seconds: 8));
      return response.statusCode >= 200 && response.statusCode < 500;
    } catch (e) {
      debugPrint('[ApiService] testConnection error: $e');
      return false;
    }
  }

  /// Ambil semua data pelanggan
  static Future<List<CustomerModel>> fetchAllCustomers() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/customers'), headers: _jsonHeaders)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return _parseCustomerList(response.body);
      }
      debugPrint('[ApiService] fetchAllCustomers status: ${response.statusCode}');
    } catch (e) {
      debugPrint('[ApiService] fetchAllCustomers error: $e');
    }
    return [];
  }

  /// Ambil daftar tugas khusus tim teknisi tertentu
  static Future<List<CustomerModel>> fetchJobsForTechnician(
    String technicianName,
  ) async {
    try {
      final uri = Uri.parse('$baseUrl/api/customers').replace(
        queryParameters: {'technician': technicianName},
      );
      final response = await http
          .get(uri, headers: _jsonHeaders)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return _parseCustomerList(response.body);
      }
      debugPrint(
        '[ApiService] fetchJobsForTechnician status: ${response.statusCode}',
      );
    } catch (e) {
      debugPrint('[ApiService] fetchJobsForTechnician error: $e');
    }
    return [];
  }

  /// Ambil daftar paket resmi yang sinkron dengan website
  static Future<PackagePriceMap> fetchPackages() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/packages'), headers: _jsonHeaders)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final List<dynamic> list = decoded is List
            ? decoded
            : (decoded['data'] ?? decoded['packages'] ?? []);

        final Map<String, int> result = {};
        for (final item in list) {
          if (item is Map<String, dynamic>) {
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
      final Map<String, dynamic> body = {
        'payment_status': paymentStatus,
        'is_package_verified': isPackageVerified,
      };
      if (paymentMethod != null) body['payment_method'] = paymentMethod;
      if (updatedPackage != null) body['selected_package'] = updatedPackage;
      if (updatedPrice != null) body['package_price'] = updatedPrice;

      final response = await http
          .patch(
            Uri.parse('$baseUrl/api/customers/$customerId/verify-payment'),
            headers: _jsonHeaders,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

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
      final Map<String, dynamic> body = {
        'scheduled_date': scheduledDate,
        'scheduled_time_slot': scheduledTimeSlot,
        'assigned_technician': assignedTechnician,
      };
      if (adminNotes != null) body['admin_notes'] = adminNotes;

      final response = await http
          .patch(
            Uri.parse('$baseUrl/api/customers/$customerId/schedule'),
            headers: _jsonHeaders,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] scheduleTechnician error: $e');
      return false;
    }
  }

  /// Teknisi: Mulai pekerjaan instalasi
  static Future<bool> startInstallation(String customerId) async {
    try {
      final response = await http
          .patch(
            Uri.parse('$baseUrl/api/customers/$customerId/start'),
            headers: _jsonHeaders,
          )
          .timeout(const Duration(seconds: 15));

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
      final Map<String, dynamic> body = {
        'modem_serial_number': modemSerialNumber,
        'odp_port_used': odpPortUsed,
        'optical_attenuation_dbm': opticalAttenuationDbm,
      };
      if (installationPhotoUrl != null) {
        body['installation_photo_url'] = installationPhotoUrl;
      }

      final response = await http
          .patch(
            Uri.parse('$baseUrl/api/customers/$customerId/report'),
            headers: _jsonHeaders,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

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
      final Map<String, dynamic> body = {};
      if (adminFeedback != null) body['admin_feedback'] = adminFeedback;

      final response = await http
          .patch(
            Uri.parse('$baseUrl/api/customers/$customerId/approve'),
            headers: _jsonHeaders,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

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
      final Map<String, dynamic> body = {
        'revision_reason': revisionReason,
        'admin_feedback': revisionReason,
      };

      final response = await http
          .patch(
            Uri.parse('$baseUrl/api/customers/$customerId/revision'),
            headers: _jsonHeaders,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('[ApiService] requestRevision error: $e');
      return false;
    }
  }
}