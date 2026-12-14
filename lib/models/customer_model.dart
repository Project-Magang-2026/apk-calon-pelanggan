import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/constants.dart';
import 'package:flutter/foundation.dart';


enum PaymentStatus {
  belumBayar,
  sudahBayar,
}

extension PaymentStatusExtension on PaymentStatus {
  String get label {
    switch (this) {
      case PaymentStatus.belumBayar:
        return 'Belum Bayar';
      case PaymentStatus.sudahBayar:
        return 'Lunas';
    }
  }
}

class CustomerModel {
  final String id;
  final String registrationCode;
  final String fullName;
  final String phoneNumber;
  final String address;
  final String selectedPackageId;
  String selectedPackage;

  final double latitude;
  final double longitude;
  final DateTime createdAt;

  CustomerStatus status;

  final String nearestOdpCode;
  final double distanceToOdpMeter;

  bool isPackageVerified;
  PaymentStatus? _paymentStatus;
  PaymentStatus get paymentStatus => _paymentStatus ?? PaymentStatus.belumBayar;
  set paymentStatus(PaymentStatus value) => _paymentStatus = value;

  String? paymentMethod;
  int packagePrice;
  DateTime? paymentDate;

  DateTime? scheduledDate;
  String? scheduledTimeSlot;
  String? assignedTechnician;
  String? adminNotes;

  String? modemSerialNumber;
  String? odpPortUsed;
  double? opticalAttenuationDbm;
  String? installationPhotoUrl;
  DateTime? reportSubmittedAt;

  String? adminFeedback;
  bool needsRevision;
  DateTime? completedAt;

CustomerModel({
    required this.id,
    required this.registrationCode,
    required this.fullName,
    required this.phoneNumber,
    required this.address,
    this.selectedPackageId = '',
    required this.selectedPackage,
    required this.latitude,
    required this.longitude,
    required this.createdAt,
    this.status = CustomerStatus.menungguJadwal,
    required this.nearestOdpCode,
    required this.distanceToOdpMeter,
    this.isPackageVerified = false,
    PaymentStatus? paymentStatus = PaymentStatus.belumBayar,
    this.paymentMethod,
    this.packagePrice = 320000,
    this.paymentDate,
    this.scheduledDate,
    this.scheduledTimeSlot,
    this.assignedTechnician,
    this.adminNotes,
    this.modemSerialNumber,
    this.odpPortUsed,
    this.opticalAttenuationDbm,
    this.installationPhotoUrl,
    this.reportSubmittedAt,
    this.adminFeedback,
    this.needsRevision = false,
    this.completedAt,
  }) : _paymentStatus = paymentStatus ?? PaymentStatus.belumBayar;

  bool get isReadyForTechnician =>
      isPackageVerified && paymentStatus == PaymentStatus.sudahBayar;

bool get isAttenuationAcceptable {
    if (opticalAttenuationDbm == null) return false;
    return opticalAttenuationDbm! >= -25.5 && opticalAttenuationDbm! <= -14.0;
  }

  CustomerModel copyWith({
    CustomerStatus? status,
    String? selectedPackageId,
    String? selectedPackage,
    bool? isPackageVerified,
    PaymentStatus? paymentStatus,
    String? paymentMethod,
    int? packagePrice,
    DateTime? paymentDate,
    DateTime? scheduledDate,
    String? scheduledTimeSlot,
    String? assignedTechnician,
    String? adminNotes,
    String? modemSerialNumber,
    String? odpPortUsed,
    double? opticalAttenuationDbm,
    String? installationPhotoUrl,
    DateTime? reportSubmittedAt,
    String? adminFeedback,
    bool? needsRevision,
    DateTime? completedAt,
  }) {
return CustomerModel(
      id: id,
      registrationCode: registrationCode,
      fullName: fullName,
      phoneNumber: phoneNumber,
      address: address,
      selectedPackageId: selectedPackageId ?? this.selectedPackageId,
      selectedPackage: selectedPackage ?? this.selectedPackage,
      latitude: latitude,
      longitude: longitude,
      createdAt: createdAt,
      status: status ?? this.status,
      nearestOdpCode: nearestOdpCode,
      distanceToOdpMeter: distanceToOdpMeter,
      isPackageVerified: isPackageVerified ?? this.isPackageVerified,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      packagePrice: packagePrice ?? this.packagePrice,
      paymentDate: paymentDate ?? this.paymentDate,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      scheduledTimeSlot: scheduledTimeSlot ?? this.scheduledTimeSlot,
      assignedTechnician: assignedTechnician ?? this.assignedTechnician,
      adminNotes: adminNotes ?? this.adminNotes,
      modemSerialNumber: modemSerialNumber ?? this.modemSerialNumber,
      odpPortUsed: odpPortUsed ?? this.odpPortUsed,
      opticalAttenuationDbm: opticalAttenuationDbm ?? this.opticalAttenuationDbm,
      installationPhotoUrl: installationPhotoUrl ?? this.installationPhotoUrl,
      reportSubmittedAt: reportSubmittedAt ?? this.reportSubmittedAt,
      adminFeedback: adminFeedback ?? this.adminFeedback,
      needsRevision: needsRevision ?? this.needsRevision,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  // ========== FIRESTORE (fromMap / toMap) ==========
  
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'registrationCode': registrationCode,
      'fullName': fullName,
      'phoneNumber': phoneNumber,
      'address': address,
      'selectedPackageId': selectedPackageId,
      'selectedPackageName': selectedPackage,
      'latitude': latitude,
      'longitude': longitude,
      'createdAt': Timestamp.fromDate(createdAt),
      'status': status.name,
      'nearestOdpCode': nearestOdpCode,
      'distanceToOdpMeter': distanceToOdpMeter,
      'isPackageVerified': isPackageVerified,
      'paymentStatus': paymentStatus.name,
      'paymentMethod': paymentMethod,
      'packagePrice': packagePrice,
      'paymentDate': paymentDate != null ? Timestamp.fromDate(paymentDate!) : null,
      'scheduledDate': scheduledDate != null ? Timestamp.fromDate(scheduledDate!) : null,
      'scheduledTimeSlot': scheduledTimeSlot,
      'assignedTechnician': assignedTechnician,
      'adminNotes': adminNotes,
      'modemSerialNumber': modemSerialNumber,
      'odpPortUsed': odpPortUsed,
      'opticalAttenuationDbm': opticalAttenuationDbm,
      'installationPhotoUrl': installationPhotoUrl,
      'reportSubmittedAt': reportSubmittedAt != null ? Timestamp.fromDate(reportSubmittedAt!) : null,
      'adminFeedback': adminFeedback,
      'needsRevision': needsRevision,
      'completedAt': completedAt != null ? Timestamp.fromDate(completedAt!) : null,
    };
  }

  factory CustomerModel.fromMap(Map<String, dynamic> map, {String? id}) {
    return CustomerModel(
      id: id ?? (map['id'] as String? ?? ''),
      registrationCode: map['registrationCode'] as String? ?? '',
      fullName: map['fullName'] as String? ?? '',
      phoneNumber: map['phoneNumber'] as String? ?? '',
      address: map['address'] as String? ?? '',
      selectedPackageId: map['selectedPackageId'] as String? ?? '',
      selectedPackage: (map['selectedPackageName'] as String?) ??
          (map['selectedPackage'] as String?) ??
          '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      createdAt: _parseDateTime(map['createdAt']) ?? DateTime.now(),
      status: CustomerStatusExtension.fromBackendString(
            (map['status'] ?? '').toString(),
          ) ??
          (() {
            // Status tidak dikenali — log warning agar developer tahu
            // harus menambahkan enum baru di CustomerStatus
            debugPrint(
              '[CustomerModel] Status tidak dikenali dari backend: "${map['status']}", fallback ke menungguJadwal. '
              'Tambahkan enum baru di CustomerStatus & CustomerStatusExtension.aliases jika ini status resmi.',
            );
            return CustomerStatus.menungguJadwal;
          })(),
      nearestOdpCode: map['nearestOdpCode'] as String? ?? 'ODP-MANUAL-CHECK',
      distanceToOdpMeter: (map['distanceToOdpMeter'] as num?)?.toDouble() ?? 0.0,
      isPackageVerified: map['isPackageVerified'] as bool? ?? false,
      paymentStatus: PaymentStatus.values.firstWhere(
        (p) => p.name == map['paymentStatus'],
        orElse: () => PaymentStatus.belumBayar,
      ),
      paymentMethod: map['paymentMethod'] as String?,
      packagePrice: (map['packagePrice'] as num?)?.toInt() ?? 320000,
      paymentDate: _parseDateTime(map['paymentDate']),
      scheduledDate: _parseDateTime(map['scheduledDate']),
      scheduledTimeSlot: map['scheduledTimeSlot'] as String?,
      assignedTechnician: map['assignedTechnician'] as String?,
      adminNotes: map['adminNotes'] as String?,
      modemSerialNumber: map['modemSerialNumber'] as String?,
      odpPortUsed: map['odpPortUsed'] as String?,
      opticalAttenuationDbm: (map['opticalAttenuationDbm'] as num?)?.toDouble(),
      installationPhotoUrl: map['installationPhotoUrl'] as String?,
      reportSubmittedAt: _parseDateTime(map['reportSubmittedAt']),
      adminFeedback: map['adminFeedback'] as String?,
      needsRevision: map['needsRevision'] as bool? ?? false,
      completedAt: _parseDateTime(map['completedAt']),
    );
  }

  // ========== GO BACKEND API (fromJson / toJson) ==========
  
  // ========== GO BACKEND API (fromJson / toJson) ==========

  factory CustomerModel.fromJson(Map<String, dynamic> json) {
    T? getField<T>(List<String> keys, [T? defaultValue]) {
      for (final key in keys) {
        if (json[key] != null) {
          final val = json[key];
          if (T == String) return val.toString() as T;
          if (T == int) {
            if (val is num) return val.toInt() as T;
            final parsed = int.tryParse(val.toString());
            if (parsed != null) return parsed as T;
          }
          if (T == double) {
            if (val is num) return val.toDouble() as T;
            final parsed = double.tryParse(val.toString());
            if (parsed != null) return parsed as T;
          }
          if (T == bool) {
            if (val is bool) return val as T;
            if (val is num) return (val != 0) as T;
            final str = val.toString().trim().toLowerCase();
            if (str == 'true' || str == '1') return true as T;
            if (str == 'false' || str == '0') return false as T;
          }
          if (val is T) return val;
        }
      }
      return defaultValue;
    }

    CustomerStatus parseStatus(String? raw) {
      final parsed = CustomerStatusExtension.fromBackendString(raw);
      if (parsed != null) return parsed;
      // Status tidak dikenali — log warning agar developer tahu
      // harus menambahkan enum baru di CustomerStatus
      debugPrint(
        '[CustomerModel.fromJson] Status tidak dikenali dari backend: "$raw", fallback ke menungguJadwal. '
        'Tambahkan alias di CustomerStatusExtension.aliases jika ini status resmi.',
      );
      return CustomerStatus.menungguJadwal;
    }

    PaymentStatus parsePayment(String? raw) {
      final p = (raw ?? '').trim().toLowerCase();
      if (p == 'sudahbayar' ||
          p == 'sudah_bayar' ||
          p == 'lunas' ||
          p == 'paid') {
        return PaymentStatus.sudahBayar;
      }
      return PaymentStatus.belumBayar;
    }

    final status = parseStatus(getField<String>(['status']));
    final paymentStatus = parsePayment(
      getField<String>(['paymentStatus', 'payment_status']),
    );

    return CustomerModel(
      id: getField<String>(['id', 'ID']) ?? '',
      registrationCode: getField<String>([
            'registrationCode',
            'registration_code',
            'id_registrasi',
            'kode_registrasi',
          ]) ??
          '',
      fullName: getField<String>([
            'fullName',
            'full_name',
            'nama',
            'nama_lengkap',
          ]) ??
          '',
      phoneNumber: getField<String>([
            'phoneNumber',
            'phone_number',
            'no_hp',
            'telepon',
          ]) ??
          '',
      address: getField<String>(['address', 'alamat']) ?? '',
      selectedPackageId: getField<String>([
  'selectedPackageId',
  'selected_package_id',
]) ?? '',
selectedPackage: getField<String>([
  'selectedPackageName',
  'selectedPackage',
  'selected_package',
  'package_name',
  'paket',
]) ?? '',
      latitude: getField<double>(['latitude', 'lat']) ?? 0.0,
      longitude: getField<double>(['longitude', 'lng', 'lon']) ?? 0.0,
      createdAt:
          _parseApiDateTime(json['createdAt'] ?? json['created_at']) ??
              DateTime.now(),
      status: status,
      nearestOdpCode:
          getField<String>(['nearestOdpCode', 'nearest_odp_code']) ??
              'ODP-MANUAL-CHECK',
      distanceToOdpMeter:
          getField<double>(['distanceToOdpMeter', 'distance_to_odp_meter']) ??
              0.0,
      isPackageVerified:
          getField<bool>(['isPackageVerified', 'is_package_verified']) ?? false,
      paymentStatus: paymentStatus,
      paymentMethod: getField<String>(['paymentMethod', 'payment_method']),
      packagePrice:
          getField<int>(['packagePrice', 'package_price', 'harga']) ?? 320000,
      paymentDate:
          _parseApiDateTime(json['paymentDate'] ?? json['payment_date']),
      scheduledDate:
          _parseApiDateTime(json['scheduledDate'] ?? json['scheduled_date']),
      scheduledTimeSlot:
          getField<String>(['scheduledTimeSlot', 'scheduled_time_slot']),
      assignedTechnician:
          getField<String>(['assignedTechnician', 'assigned_technician']),
      adminNotes: getField<String>(['adminNotes', 'admin_notes']),
      modemSerialNumber:
          getField<String>(['modemSerialNumber', 'modem_serial_number']),
      odpPortUsed: getField<String>(['odpPortUsed', 'odp_port_used']),
      opticalAttenuationDbm: getField<double>(
        ['opticalAttenuationDbm', 'optical_attenuation_dbm'],
      ),
      installationPhotoUrl:
          getField<String>(['installationPhotoUrl', 'installation_photo_url']),
      reportSubmittedAt: _parseApiDateTime(
        json['reportSubmittedAt'] ?? json['report_submitted_at'],
      ),
      adminFeedback: getField<String>(['adminFeedback', 'admin_feedback']),
      needsRevision:
          getField<bool>(['needsRevision', 'needs_revision']) ?? false,
      completedAt:
          _parseApiDateTime(json['completedAt'] ?? json['completed_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'registrationCode': registrationCode,
      'fullName': fullName,
      'phoneNumber': phoneNumber,
      'address': address,
      'selectedPackageId': selectedPackageId,
      'selectedPackageName': selectedPackage,
      'selectedPackage': selectedPackage,
      'latitude': latitude,
      'longitude': longitude,
      'createdAt': createdAt.toIso8601String(),
      'status': status.name,
      'nearestOdpCode': nearestOdpCode,
      'distanceToOdpMeter': distanceToOdpMeter,
      'isPackageVerified': isPackageVerified,
      'paymentStatus': paymentStatus.name,
      'paymentMethod': paymentMethod,
      'packagePrice': packagePrice,
      'paymentDate': paymentDate?.toIso8601String(),
      'scheduledDate': scheduledDate?.toIso8601String(),
      'scheduledTimeSlot': scheduledTimeSlot,
      'assignedTechnician': assignedTechnician,
      'adminNotes': adminNotes,
      'modemSerialNumber': modemSerialNumber,
      'odpPortUsed': odpPortUsed,
      'opticalAttenuationDbm': opticalAttenuationDbm,
      'installationPhotoUrl': installationPhotoUrl,
      'reportSubmittedAt': reportSubmittedAt?.toIso8601String(),
      'adminFeedback': adminFeedback,
      'needsRevision': needsRevision,
      'completedAt': completedAt?.toIso8601String(),
    };
  }

  // ========== DATE PARSERS ==========
  
  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }

  static DateTime? _parseApiDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return null;
      
      if (trimmed.startsWith('0001-01-01')) return null;
      
      final isoDate = DateTime.tryParse(trimmed);
      if (isoDate != null) return isoDate.toLocal();
      
      try {
        final parts = trimmed.split(' ');
        if (parts.length == 2) {
          final dateParts = parts[0].split('-');
          final timeParts = parts[1].split(':');
          if (dateParts.length == 3 && timeParts.isNotEmpty) {
            return DateTime(
              int.parse(dateParts[0]),
              int.parse(dateParts[1]),
              int.parse(dateParts[2]),
              int.parse(timeParts[0]),
              timeParts.length > 1 ? int.parse(timeParts[1]) : 0,
              timeParts.length > 2 ? int.parse(timeParts[2].split('.')[0]) : 0,
            );
          }
        }
        if (parts.length == 1 && parts[0].contains('-')) {
          final dateParts = parts[0].split('-');
          if (dateParts.length == 3) {
            return DateTime(
              int.parse(dateParts[0]),
              int.parse(dateParts[1]),
              int.parse(dateParts[2]),
            );
          }
        }
      } catch (_) {}
    }
    return null;
  }
}
