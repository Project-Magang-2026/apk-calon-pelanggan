import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/customer_model.dart';
import '../utils/constants.dart';
import 'api_service.dart';
import 'geo_calculation_service.dart';

class CustomerRepository extends ChangeNotifier {
  static final CustomerRepository _instance = CustomerRepository._internal();
  factory CustomerRepository() => _instance;
  CustomerRepository._internal();

  final List<CustomerModel> _customers = [];
  Timer? _refreshTimer;

  List<CustomerModel> get allCustomers => List.unmodifiable(_customers);

  // ==================== FETCH DATA DARI API ====================

  /// Load semua data customer dari backend (Admin)
  Future<void> fetchAllCustomers() async {
    try {
      final remoteCustomers = await ApiService.fetchAllCustomers();
      _customers
        ..clear()
        ..addAll(remoteCustomers);
      notifyListeners();
      debugPrint('[CustomerRepository] Loaded ${_customers.length} customers');
    } catch (e) {
      debugPrint('[CustomerRepository] Gagal fetch dari API: $e');
    }
  }

  /// Load jobs untuk teknisi tertentu
  Future<void> fetchJobsForTechnician(String technicianName) async {
    try {
      final jobs = await ApiService.fetchJobsForTechnician(technicianName);
      _customers
        ..clear()
        ..addAll(jobs);
      notifyListeners();
      debugPrint('[CustomerRepository] Loaded ${jobs.length} jobs for $technicianName');
    } catch (e) {
      debugPrint('[CustomerRepository] Gagal fetch jobs: $e');
    }
  }

  /// Auto-refresh polling (pengganti real-time stream Firebase)
  void startAutoRefresh({String? technicianName}) {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (technicianName != null) {
        fetchJobsForTechnician(technicianName);
      } else {
        fetchAllCustomers();
      }
    });
  }

  void stopAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  // ==================== QUERY / FILTER ====================

  List<CustomerModel> getCustomersByStatus(CustomerStatus status) {
    return _customers.where((c) => c.status == status).toList();
  }

  List<CustomerModel> getJobsForTechnician(String technicianName) {
    return _customers
        .where((c) =>
            (c.status == CustomerStatus.dijadwalkan ||
                c.status == CustomerStatus.progresInstalasi ||
                c.status == CustomerStatus.menungguVerifikasi ||
                c.status == CustomerStatus.selesai) &&
            (c.assignedTechnician != null &&
                c.assignedTechnician!
                    .toLowerCase()
                    .contains(technicianName.toLowerCase())))
        .toList();
  }

  CustomerModel? findByCodeOrPhone(String query) {
    final cleanQuery = query.trim().toLowerCase();
    try {
      return _customers.firstWhere(
        (c) =>
            c.registrationCode.toLowerCase() == cleanQuery ||
            c.phoneNumber.replaceAll('-', '').contains(cleanQuery),
      );
    } catch (_) {
      return null;
    }
  }

  // ==================== WORKFLOW METHODS (PANGGIL API) ====================

  /// Admin: Verifikasi pembayaran & sortir paket
  Future<bool> verifyPackageAndPayment({
    required String customerId,
    required bool isPackageVerified,
    required PaymentStatus paymentStatus,
    String? updatedPackage,
    int? updatedPrice,
    String? paymentMethod,
  }) async {
    final success = await ApiService.verifyPayment(
      customerId: customerId,
      paymentStatus: paymentStatus.name,
      isPackageVerified: isPackageVerified,
      paymentMethod: paymentMethod,
      updatedPackage: updatedPackage,
      updatedPrice: updatedPrice,
    );

    if (success) {
      await fetchAllCustomers();
    }
    return success;
  }

  /// Admin: Jadwalkan & assign teknisi
  Future<bool> scheduleAndAssignTechnician({
    required String customerId,
    required DateTime scheduledDate,
    required String scheduledTimeSlot,
    required String assignedTechnician,
    PaymentStatus? paymentStatus,
    String? paymentMethod,
    String? selectedPackage,
    int? packagePrice,
    bool isPackageVerified = true,
    String? adminNotes,
  }) async {
    // Cek syarat: harus sudah bayar
    final idx = _customers.indexWhere((c) => c.id == customerId);
    if (idx != -1) {
      final customer = _customers[idx];
      final effectivePaymentStatus = paymentStatus ?? customer.paymentStatus;
      if (effectivePaymentStatus != PaymentStatus.sudahBayar) {
        return false;
      }
    }

    final formattedDate =
        '${scheduledDate.year}-${scheduledDate.month.toString().padLeft(2, '0')}-${scheduledDate.day.toString().padLeft(2, '0')}';

    final success = await ApiService.scheduleTechnician(
      customerId: customerId,
      scheduledDate: formattedDate,
      scheduledTimeSlot: scheduledTimeSlot,
      assignedTechnician: assignedTechnician,
      adminNotes: adminNotes,
    );

    if (success) {
      await fetchAllCustomers();
    }
    return success;
  }

  /// Teknisi: Mulai instalasi
  Future<bool> startInstallation(String customerId) async {
    final success = await ApiService.startInstallation(customerId);
    if (success) {
      await fetchAllCustomers();
    }
    return success;
  }

  /// Teknisi: Submit laporan ke admin
  Future<bool> submitTechnicianReport({
    required String customerId,
    required String modemSerialNumber,
    required String odpPortUsed,
    required double opticalAttenuationDbm,
    String? installationPhotoUrl,
  }) async {
    if (opticalAttenuationDbm < -25.5 || opticalAttenuationDbm > -14.0) {
      return false;
    }

    final success = await ApiService.submitTechnicianReport(
      customerId: customerId,
      modemSerialNumber: modemSerialNumber,
      odpPortUsed: odpPortUsed,
      opticalAttenuationDbm: opticalAttenuationDbm,
      installationPhotoUrl: installationPhotoUrl,
    );

    if (success) {
      await fetchAllCustomers();
    }
    return success;
  }

  /// Admin: Approve laporan teknisi
  Future<bool> approveInstallationReport(
    String customerId, {
    String? adminFeedback,
  }) async {
    final success = await ApiService.approveReport(
      customerId: customerId,
      adminFeedback: adminFeedback,
    );

    if (success) {
      await fetchAllCustomers();
    }
    return success;
  }

  /// Admin: Minta revisi laporan
  Future<bool> requestRevisionForReport(
    String customerId, {
    required String revisionReason,
  }) async {
    final success = await ApiService.requestRevision(
      customerId: customerId,
      revisionReason: revisionReason,
    );

    if (success) {
      await fetchAllCustomers();
    }
    return success;
  }

  /// Backward-compatible wrapper
  bool completeInstallation({
    required String customerId,
    required String modemSerialNumber,
    required String odpPortUsed,
    required double opticalAttenuationDbm,
    String? installationPhotoUrl,
  }) {
    submitTechnicianReport(
      customerId: customerId,
      modemSerialNumber: modemSerialNumber,
      odpPortUsed: odpPortUsed,
      opticalAttenuationDbm: opticalAttenuationDbm,
      installationPhotoUrl: installationPhotoUrl,
    );
    return true;
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }
}