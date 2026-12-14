import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/customer_model.dart';
import '../models/package_model.dart';
import '../models/user_model.dart';
import '../utils/constants.dart';
import 'api_service.dart';
import 'auth_service.dart';
import 'notification_center_service.dart';
import 'settings_service.dart';

class CustomerRepository extends ChangeNotifier {
  static final CustomerRepository _instance = CustomerRepository._internal();
  factory CustomerRepository() => _instance;
  CustomerRepository._internal();

  final List<CustomerModel> _customers = [];
  final List<PackageModel> _packages = [];
  Timer? _refreshTimer;
  bool _isLoading = false;
  bool _isLoadingPackages = false;
  String? _lastError;
  String? _activeTechnicianName;

  List<CustomerModel> get allCustomers => List.unmodifiable(_customers);
  List<CustomerModel> get customers => allCustomers;
  List<PackageModel> get packages => List.unmodifiable(_packages);
  bool get isLoading => _isLoading;
  bool get isLoadingPackages => _isLoadingPackages;
  String? get lastError => _lastError;

  // ==================== PENGATURAN BACKEND ====================

  /// URL backend yang sedang dipakai (dari cache SettingsService).
  String get baseUrl => SettingsService().getApiBaseUrlSync();

  /// Simpan URL backend baru (dipakai untuk semua request API berikutnya).
  Future<void> setBaseUrl(String url) async {
    await SettingsService().setApiBaseUrl(url);
    notifyListeners();
  }

  // ==================== FETCH DATA DARI API ====================

  /// Alias dari [fetchAllCustomers] untuk dipakai di dashboard Admin/Leader.
  Future<void> fetchCustomers() => fetchAllCustomers();

  /// Admin: Ambil semua paket (aktif & nonaktif) dari server.
  Future<void> fetchPackages() async {
    _isLoadingPackages = true;
    notifyListeners();

    try {
      final remotePackages = await ApiService.fetchAdminPackages();
      _packages
        ..clear()
        ..addAll(remotePackages);
      _lastError = null;
      debugPrint('[CustomerRepository] Loaded ${_packages.length} packages');
    } catch (e) {
      _lastError = e.toString().replaceFirst('Exception: ', '');
      debugPrint('[CustomerRepository] Gagal fetch paket: $e');
    } finally {
      _isLoadingPackages = false;
      notifyListeners();
    }
  }

  /// Admin: Tambah paket baru.
  Future<bool> addPackage({
    required String name,
    required int speedMbps,
    required num price,
    String description = '',
    List<String> features = const [],
    bool isActive = true,
    bool isPopular = false,
    bool isPromo = false,
  }) async {
    final pkg = PackageModel(
      id: '',
      name: name,
      speed: PackageModel.formatSpeedLabel(speedMbps),
      description: description,
      features: features,
      price: price.round(),
      isActive: isActive,
      isPopular: isPopular,
      isPromo: isPromo,
    );
    final success = await ApiService.createPackage(pkg);
    if (success) await fetchPackages();
    return success;
  }

  /// Admin: Ubah data paket.
  Future<bool> updatePackage({
    required String id,
    required String name,
    required int speedMbps,
    required num price,
    String description = '',
    List<String> features = const [],
    bool isActive = true,
    bool? isPopular,
    bool? isPromo,
  }) async {
    PackageModel? existing;
    for (final p in _packages) {
      if (p.id == id) {
        existing = p;
        break;
      }
    }
    final pkg = PackageModel(
      id: id,
      name: name,
      speed: PackageModel.formatSpeedLabel(speedMbps),
      description: description,
      features: features,
      price: price.round(),
      isActive: isActive,
      isPopular: isPopular ?? existing?.isPopular ?? false,
      isPromo: isPromo ?? existing?.isPromo ?? false,
    );
    final success = await ApiService.updatePackage(pkg);
    if (success) await fetchPackages();
    return success;
  }

  /// Admin: Hapus paket.
  Future<bool> deletePackage(String packageId) async {
    final success = await ApiService.deletePackage(packageId);
    if (success) await fetchPackages();
    return success;
  }

  /// Admin: Hapus data pelanggan.
  Future<bool> deleteCustomer(String customerId) async {
    final success = await ApiService.deleteCustomer(customerId);
    if (success) {
      _customers.removeWhere((c) => c.id == customerId);
      notifyListeners();
      await fetchAllCustomers();
    }
    return success;
  }

  /// Admin: Ganti paket pelanggan berdasarkan ID paket.
  Future<bool> updateCustomerPackage(
    String customerId,
    String newPackageId,
  ) async {
    CustomerModel? customer;
    for (final c in _customers) {
      if (c.id == customerId) {
        customer = c;
        break;
      }
    }
    if (customer == null) return false;

    if (_packages.isEmpty) await fetchPackages();

    PackageModel? pkg;
    for (final p in _packages) {
      if (p.id == newPackageId) {
        pkg = p;
        break;
      }
    }
    if (pkg == null) return false;

    return changeCustomerPackage(
      customer: customer,
      newPackageId: pkg.id,
    );
  }

  /// Leader: Assign teknisi & jadwal (alias dari [scheduleAndAssignTechnician]).
  Future<bool> assignTechnician({
    required String customerId,
    required String technicianName,
    required DateTime scheduledDate,
    required String timeSlot,
    String? adminNotes,
  }) {
    return scheduleAndAssignTechnician(
      customerId: customerId,
      scheduledDate: scheduledDate,
      scheduledTimeSlot: timeSlot,
      assignedTechnician: technicianName,
      adminNotes: (adminNotes == null || adminNotes.isEmpty) ? null : adminNotes,
    );
  }

  // Timestamp terakhir sync notifikasi untuk throttle (maksimal 1x/menit)
DateTime? _lastNotifSyncTime;
static const Duration _notifSyncThrottle = Duration(minutes: 1);

Future<void> fetchAllCustomers() async {
  _activeTechnicianName = null;
  _isLoading = true;
  notifyListeners();
  try {
    final remoteCustomers = await ApiService.fetchAllCustomers();
    _customers
      ..clear()
      ..addAll(remoteCustomers);
    _lastError = null;
    debugPrint('[CustomerRepository] Loaded ${_customers.length} customers');
    
    // Throttle sync notifikasi: hanya sync jika sudah lewat 1 menit
    // atau jika ini adalah fetch pertama kali
    final now = DateTime.now();
    final shouldSync = _lastNotifSyncTime == null ||
        now.difference(_lastNotifSyncTime!) >= _notifSyncThrottle;
    
    if (shouldSync) {
      final currentRole = AuthService().currentUser?.role;
      if (currentRole == UserRole.admin || currentRole == UserRole.leader) {
        await NotificationCenterService().syncFromCustomers(
          role: currentRole!,
          customers: _customers,
        );
      } else {
        await NotificationCenterService().syncFromCustomers(
          role: UserRole.admin,
          customers: _customers,
        );
        await NotificationCenterService().syncFromCustomers(
          role: UserRole.leader,
          customers: _customers,
        );
      }
      _lastNotifSyncTime = now;
    } else {
      debugPrint('[CustomerRepository] Skip notif sync (throttled, last sync: ${_lastNotifSyncTime})');
    }
  } catch (e) {
    _lastError = e.toString().replaceFirst('Exception: ', '');
    debugPrint('[CustomerRepository] Gagal fetch dari API: $e');
  } finally {
    _isLoading = false;
    notifyListeners();
  }
}

  List<String> _technicianIdentities(String technicianName) {
    final identities = <String>[];
    final seen = <String>{};
    void add(String? raw) {
      final clean = (raw ?? '').trim();
      if (clean.isNotEmpty && seen.add(clean.toLowerCase())) {
        identities.add(clean);
      }
    }

    add(technicianName);
    final currentUser = AuthService().currentUser;
    if (currentUser != null && currentUser.isTechnician) {
      add(currentUser.fullName);
      add(currentUser.username);
    }
    return identities;
  }

  Future<void> fetchJobsForTechnician(String technicianName) async {
    _activeTechnicianName = technicianName;
    _isLoading = true;
    notifyListeners();

    try {
      final identities = _technicianIdentities(technicianName);
      List<CustomerModel> jobs = [];

      // 1. Coba ambil semua pelanggan terlebih dahulu agar penugasan
      // multi-teknisi (format "Teknisi A, Teknisi B") tetap terbaca.
      bool loadedFromAll = false;
      try {
        final allCustomers = await ApiService.fetchAllCustomers();
        jobs = _filterJobsForTechnician(allCustomers, technicianName);
        loadedFromAll = true;
      } catch (e) {
        debugPrint(
          '[CustomerRepository] fetchAllCustomers untuk teknisi tidak diizinkan ($e), lanjut ke /api/technician/jobs',
        );
      }

      // 2. Jika endpoint /api/admin/customers tidak bisa diakses role teknisi,
      // gunakan endpoint khusus /api/technician/jobs/:name (coba semua alias
      // identitas akun: fullName, teamName, username).
    // 2. Jika endpoint /api/admin/customers tidak bisa diakses role teknisi,
    // gunakan endpoint khusus /api/technician/jobs/:name (coba semua alias
    // identitas akun: fullName, teamName, username).
    if (!loadedFromAll) {
      final mergedById = <String, CustomerModel>{};
      Object? lastTechErr;
      bool anySuccess = false;
      for (final identity in identities) {
        try {
          final fetched = await ApiService.fetchJobsForTechnician(identity);
          anySuccess = true;
          for (final job in fetched) {
            mergedById[job.id] = job;
          }
        } catch (e) {
          lastTechErr = e;
        }
      }
      if (!anySuccess && lastTechErr != null) {
        // Jangan throw exception ke caller. Set _lastError langsung agar
        // TechnicianDashboardScreen bisa menampilkan pesan error dengan tombol
        // "Coba Lagi". Throw exception akan menyebabkan flow melompat ke catch
        // block luar yang meng-override _lastError dengan pesan generic.
        _lastError = lastTechErr.toString().replaceFirst('Exception: ', '');
        _customers.clear();
        debugPrint('[CustomerRepository] Gagal fetch jobs untuk semua alias teknisi: $_lastError');
        return;
      }
      jobs = mergedById.values.toList();
    }

      _customers
        ..clear()
        ..addAll(jobs);
      _lastError = null;
      debugPrint(
        '[CustomerRepository] Loaded ${jobs.length} jobs for $technicianName (identities: $identities)',
      );
      await NotificationCenterService().syncFromCustomers(
        role: UserRole.technician,
        customers: _customers,
        technicianName: technicianName,
      );
    } catch (e) {
      _lastError = e.toString().replaceFirst('Exception: ', '');
      debugPrint('[CustomerRepository] Gagal fetch jobs: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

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

  void clearSessionData() {
    stopAutoRefresh();
    _customers.clear();
    _activeTechnicianName = null;
    _lastError = null;
    notifyListeners();
  }

  // ==================== QUERY / FILTER ====================

  List<CustomerModel> getCustomersByStatus(CustomerStatus status) {
    return _customers.where((c) => c.status == status).toList();
  }

  List<CustomerModel> getJobsForTechnician(String technicianName) {
    return _filterJobsForTechnician(_customers, technicianName);
  }

  List<CustomerModel> _filterJobsForTechnician(
    List<CustomerModel> source,
    String technicianName,
  ) {
    final targets = _technicianIdentities(technicianName)
        .map((e) => e.toLowerCase())
        .toList();
    if (targets.isEmpty) return [];

    return source.where((c) {
      final isValidStatus = c.status == CustomerStatus.dijadwalkan ||
          c.status == CustomerStatus.progresInstalasi ||
          c.status == CustomerStatus.menungguVerifikasi ||
          c.status == CustomerStatus.selesai;
      if (!isValidStatus || c.assignedTechnician == null) return false;

      final assignedRaw = c.assignedTechnician!.trim().toLowerCase();
      if (assignedRaw.isEmpty) return false;

      final parts = assignedRaw
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      for (final target in targets) {
        for (final part in parts) {
          if (part == target || part.contains(target) || target.contains(part)) {
            return true;
          }
        }
        if (assignedRaw.contains(target)) return true;
      }
      return false;
    }).toList();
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

  /// Admin: Ganti paket pelanggan kapan saja sebelum lunas tanpa mengubah status lain
  Future<bool> changeCustomerPackage({
    required CustomerModel customer,
    required String newPackageId,
  }) async {
    return verifyPackageAndPayment(
      customerId: customer.id,
      isPackageVerified: customer.isPackageVerified,
      paymentStatus: customer.paymentStatus,
      paymentMethod: customer.paymentMethod,
      updatedPackageId: newPackageId,
    );
  }

  /// Admin: Approve pendaftaran awal ATAU update status pembayaran di tahap akhir
  Future<bool> verifyPackageAndPayment({
    required String customerId,
    required bool isPackageVerified,
    required PaymentStatus paymentStatus,
    String? updatedPackageId,
    String? paymentMethod,
  }) async {
    final success = await ApiService.verifyPayment(
      customerId: customerId,
      paymentStatus: paymentStatus.name,
      isPackageVerified: isPackageVerified,
      paymentMethod: paymentMethod,
      updatedPackageId: updatedPackageId,
    );

    if (success) {
      await fetchAllCustomers();
    }

    return success;
  }

  /// Leader: Jadwalkan & assign teknisi (tanpa perlu menunggu lunas)
  Future<bool> scheduleAndAssignTechnician({
    required String customerId,
    required DateTime scheduledDate,
    required String scheduledTimeSlot,
    required String assignedTechnician,
    String? adminNotes,
  }) async {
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

  Future<void> _refreshAfterTechnicianAction() async {
    if (_activeTechnicianName != null && _activeTechnicianName!.isNotEmpty) {
      await fetchJobsForTechnician(_activeTechnicianName!);
    } else {
      await fetchAllCustomers();
    }
  }

  /// Teknisi: Mulai instalasi
  Future<bool> startInstallation(String customerId) async {
    final success = await ApiService.startInstallation(customerId);
    if (success) {
      await _refreshAfterTechnicianAction();
    }
    return success;
  }

  /// Teknisi: Submit laporan ke Leader
  Future<({bool success, String? error})> submitTechnicianReport({
    required String customerId,
    required String modemSerialNumber,
    required String odpPortUsed,
    required double opticalAttenuationDbm,
    String? installationPhotoUrl,
  }) async {
    if (opticalAttenuationDbm < -25.5 || opticalAttenuationDbm > -14.0) {
      return (
        success: false,
        error: 'Nilai redaman harus di antara -25.5 dBm hingga -14.0 dBm.',
      );
    }

    final result = await ApiService.submitTechnicianReport(
      customerId: customerId,
      modemSerialNumber: modemSerialNumber,
      odpPortUsed: odpPortUsed,
      opticalAttenuationDbm: opticalAttenuationDbm,
      installationPhotoUrl: installationPhotoUrl,
    );

    if (result.success) {
      _lastError = null;
      await _refreshAfterTechnicianAction();
    } else {
      _lastError = result.error;
    }
    return result;
  }

  /// Leader: Approve laporan teknisi (sesuai SOP -> status Selesai)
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

  /// Leader: Minta revisi laporan teknisi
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

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }
}