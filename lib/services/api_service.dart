import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/customer_model.dart';

class ApiService {
  // GANTI DENGAN URL BACKEND GO ANDA YANG SUDAH DEPLOY
  static const String baseUrl = "https://revisi-project.onrender.com";
  static const Duration _timeout = Duration(seconds: 15);

  static Future<List<CustomerModel>> fetchAllCustomers() async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/api/admin/customers'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(_timeout);
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        
        // Backend Go return: {"success": true, "data": [...], "count": ...}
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
            headers: {'Accept': 'application/json'},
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
            headers: {'Accept': 'application/json'},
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
            headers: {'Content-Type': 'application/json'},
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

  /// Admin: Jadwalkan teknisi & assign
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
            headers: {'Content-Type': 'application/json'},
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
            headers: {'Content-Type': 'application/json'},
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
            headers: {'Content-Type': 'application/json'},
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
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(_timeout);

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] startInstallation error: $e');
      return false;
    }
  }

  /// Teknisi: Submit laporan hasil instalasi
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
            headers: {'Content-Type': 'application/json'},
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
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}