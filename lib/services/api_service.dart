import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/customer_model.dart';

class ApiService {
  static const String baseUrl = "https://revisi-project.onrender.com";

  // Samakan dengan ADMIN_API_KEY di Render (atau kirim via --dart-define=ADMIN_API_KEY=...)
  static const String apiKey = String.fromEnvironment(
    'ADMIN_API_KEY',
    defaultValue: 'change-this-in-production-32chars!',
  );

  static const Duration _timeout = Duration(seconds: 20);

  static Map<String, String> _headers({bool isJson = false}) {
    return {
      'Accept': 'application/json',
      'X-API-Key': apiKey,
      if (isJson) 'Content-Type': 'application/json',
    };
  }

  static Future<List<CustomerModel>> fetchAllCustomers() async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/api/admin/customers'),
            headers: _headers(),
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        final bool isSuccess = data['success'] ?? false;
        if (!isSuccess) {
          throw Exception(data['error'] ?? 'Response tidak valid dari server');
        }

        final List<dynamic> list = data['data'] ?? [];
        return list.map((json) => CustomerModel.fromJson(json)).toList();
      }
      throw Exception('Gagal memuat data pelanggan (${response.statusCode})');
    } catch (e) {
      debugPrint('[ApiService] fetchAllCustomers error: $e');
      rethrow;
    }
  }

  /// Ambil detail customer by ID
  static Future<CustomerModel?> getCustomerById(String id) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/api/admin/customers/$id'),
            headers: _headers(),
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return CustomerModel.fromJson(data['data']);
      }
      return null;
    } catch (e) {
      debugPrint('[ApiService] getCustomerById error: $e');
      return null;
    }
  }

  /// Ambil jobs untuk teknisi tertentu
  static Future<List<CustomerModel>> fetchJobsForTechnician(
      String technicianName) async {
    try {
      final encodedName = Uri.encodeComponent(technicianName);
      final response = await http
          .get(
            Uri.parse('$baseUrl/api/technician/jobs/$encodedName'),
            headers: _headers(),
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List<dynamic> list = data['data'] ?? [];
        return list.map((json) => CustomerModel.fromJson(json)).toList();
      }
      throw Exception('Gagal memuat jobs teknisi (${response.statusCode})');
    } catch (e) {
      debugPrint('[ApiService] fetchJobsForTechnician error: $e');
      rethrow;
    }
  }

  // ==================== ADMIN WORKFLOW ====================

  /// Admin: Verifikasi pembayaran & sortir paket
  static Future<bool> verifyPayment({
    required String customerId,
    required String paymentStatus,
    required bool isPackageVerified,
    String? paymentMethod,
    String? updatedPackage,
    int? updatedPrice,
  }) async {
    try {
      final response = await http
          .put(
            Uri.parse('$baseUrl/api/admin/customers/$customerId/verify-payment'),
            headers: _headers(isJson: true),
            body: jsonEncode({
              'paymentStatus': paymentStatus,
              'paymentMethod': paymentMethod,
              'isPackageVerified': isPackageVerified,
              'updatedPackage': updatedPackage,
              'updatedPrice': updatedPrice,
            }),
          )
          .timeout(_timeout);

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] verifyPayment error: $e');
      return false;
    }
  }

  /// Admin: Jadwalkan teknisi & assign (format scheduledDate: YYYY-MM-DD)
  static Future<bool> scheduleTechnician({
    required String customerId,
    required String scheduledDate,
    required String scheduledTimeSlot,
    required String assignedTechnician,
    String? adminNotes,
  }) async {
    try {
      final response = await http
          .put(
            Uri.parse('$baseUrl/api/admin/customers/$customerId/schedule'),
            headers: _headers(isJson: true),
            body: jsonEncode({
              'scheduledDate': scheduledDate,
              'scheduledTimeSlot': scheduledTimeSlot,
              'assignedTechnician': assignedTechnician,
              'adminNotes': adminNotes,
            }),
          )
          .timeout(_timeout);

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] scheduleTechnician error: $e');
      return false;
    }
  }

  /// Admin: Approve laporan teknisi
  static Future<bool> approveReport({
    required String customerId,
    String? adminFeedback,
  }) async {
    try {
      final response = await http
          .put(
            Uri.parse('$baseUrl/api/admin/customers/$customerId/approve'),
            headers: _headers(isJson: true),
            body: jsonEncode({
              'adminFeedback': adminFeedback ?? 'Laporan disetujui.',
            }),
          )
          .timeout(_timeout);

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] approveReport error: $e');
      return false;
    }
  }

  /// Admin: Minta revisi laporan
  static Future<bool> requestRevision({
    required String customerId,
    required String revisionReason,
  }) async {
    try {
      final response = await http
          .put(
            Uri.parse(
                '$baseUrl/api/admin/customers/$customerId/request-revision'),
            headers: _headers(isJson: true),
            body: jsonEncode({
              'revisionReason': revisionReason,
            }),
          )
          .timeout(_timeout);

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] requestRevision error: $e');
      return false;
    }
  }

  // ==================== TECHNICIAN WORKFLOW ====================

  /// Teknisi: Mulai instalasi
  static Future<bool> startInstallation(String customerId) async {
    try {
      final response = await http
          .put(
            Uri.parse('$baseUrl/api/technician/jobs/$customerId/start'),
            headers: _headers(isJson: true),
          )
          .timeout(_timeout);

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] startInstallation error: $e');
      return false;
    }
  }

  /// Teknisi: Submit laporan hasil instalasi (redaman wajib -25.5 s/d -14.0 dBm)
  static Future<bool> submitTechnicianReport({
    required String customerId,
    required String modemSerialNumber,
    required String odpPortUsed,
    required double opticalAttenuationDbm,
    String? installationPhotoUrl,
  }) async {
    try {
      final response = await http
          .put(
            Uri.parse(
                '$baseUrl/api/technician/jobs/$customerId/submit-report'),
            headers: _headers(isJson: true),
            body: jsonEncode({
              'modemSerialNumber': modemSerialNumber,
              'odpPortUsed': odpPortUsed,
              'opticalAttenuationDbm': opticalAttenuationDbm,
              'installationPhotoUrl': installationPhotoUrl ?? '',
            }),
          )
          .timeout(_timeout);

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] submitTechnicianReport error: $e');
      return false;
    }
  }

  // ==================== UTILITY ====================

  /// Test koneksi ke backend (health check)
  static Future<bool> testConnection() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}