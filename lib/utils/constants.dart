import 'package:material_ui/material_ui.dart';

class AppConstants {
  static const String appName = 'Mi-Media Ops';
  static const String companyName = 'PT. Mitra Media Data';

  // ==================== BRAND COLORS (LOGO MI-MEDIA) ====================
  /// Lingkaran & teks "Mi-" / "PT. MITRA MEDIA DATA"
  static const Color brandNavy = Color(0xFF1E2285);
  static const Color brandNavyDark = Color(0xFF13165C);
  static const Color brandNavySoft = Color(0xFFEEF0FA);

  /// Teks "Media" — khusus aksen merek, peringatan, & aksi destruktif
  static const Color brandRed = Color(0xFFE10B17);
  static const Color brandRedSoft = Color(0xFFFEF2F2);

  // ==================== SWIFTUI NEUTRAL SURFACES ====================
  /// iOS System Grouped Background
  static const Color canvasBackground = Color(0xFFF2F2F7);

  /// Kartu utama, AppBar, dan BottomSheet
  static const Color surfacePrimary = Color(0xFFFFFFFF);

  /// Input field & kontainer sekunder
  static const Color surfaceSecondary = Color(0xFFF9FAFB);

  /// Garis batas tipis 1px pengganti bayangan tebal
  static const Color hairlineBorder = Color(0xFFE5E7EB);
  static const Color hairlineBorderStrong = Color(0xFFD1D5DB);

  // ==================== TYPOGRAPHY COLORS ====================
  /// Teks "INTERNET SERVICE PROVIDER" — judul & data utama
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textTertiary = Color(0xFF9CA3AF);

  // ==================== SEMANTIC STATUS COLORS ====================
  static const Color statusSuccess = Color(0xFF15803D);
  static const Color statusSuccessBg = Color(0xFFDCFCE7);

  static const Color statusWarning = Color(0xFFB45309);
  static const Color statusWarningBg = Color(0xFFFEF3C7);

  static const Color statusInfo = brandNavy;
  static const Color statusInfoBg = brandNavySoft;

  static const Color statusDanger = brandRed;
  static const Color statusDangerBg = brandRedSoft;

  // ==================== CUSTOMER LIFECYCLE STATUS COLORS ====================
  static const Color statusWaitingColor = Color(0xFF4B5563);
  static const Color statusWaitingBg = Color(0xFFF3F4F6);

  static const Color statusScheduledColor = brandNavy;
  static const Color statusScheduledBg = brandNavySoft;

  static const Color statusProgressColor = Color(0xFF0369A1);
  static const Color statusProgressBg = Color(0xFFE0F2FE);

  static const Color statusVerificationColor = statusWarning;
  static const Color statusVerificationBg = statusWarningBg;

  static const Color statusCompletedColor = statusSuccess;
  static const Color statusCompletedBg = statusSuccessBg;

  // ==================== BACKWARD-COMPATIBLE ALIASES ====================
  static const Color primaryColor = brandNavy;
  static const Color secondaryColor = brandRed;
  static const Color backgroundColor = canvasBackground;
  static const Color cardColor = surfacePrimary;
}

class AppStyle {
  static const double radiusCard = 16.0;
  static const double radiusControl = 12.0;
  static const double radiusSheet = 20.0;
  static const double radiusPill = 999.0;

  /// Dekorasi kartu datar minimalis ala SwiftUI dengan garis batas 1px
  static BoxDecoration card({
    Color? color,
    Color? borderColor,
    double borderWidth = 1.0,
    double radius = radiusCard,
  }) {
    return BoxDecoration(
      color: color ?? AppConstants.surfacePrimary,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? AppConstants.hairlineBorder,
        width: borderWidth,
      ),
    );
  }

  /// Dekorasi area grup/input sekunder
  static BoxDecoration groupedWell({
    Color? color,
    Color? borderColor,
    double radius = radiusControl,
  }) {
    return BoxDecoration(
      color: color ?? AppConstants.surfaceSecondary,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? AppConstants.hairlineBorder,
        width: 1.0,
      ),
    );
  }

  /// Angka sejajar presisi untuk harga, tanggal, dan nilai redaman dBm
  static const TextStyle tabularNumber = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

enum CustomerStatus {
  menungguJadwal,
  dijadwalkan,
  progresInstalasi,
  menungguVerifikasi,
  selesai,
  dibatalkan,  // <-- DITAMBAHKAN: untuk pelanggan yang ditolak/dibatalkan oleh Admin
}

extension CustomerStatusExtension on CustomerStatus {
  String get label {
    switch (this) {
      case CustomerStatus.menungguJadwal:
        return 'Menunggu Jadwal';
      case CustomerStatus.dijadwalkan:
        return 'Dijadwalkan';
      case CustomerStatus.progresInstalasi:
        return 'Progres Instalasi';
      case CustomerStatus.menungguVerifikasi:
        return 'Verifikasi Laporan';
      case CustomerStatus.selesai:
        return 'Selesai';
      case CustomerStatus.dibatalkan:
        return 'Dibatalkan';
    }
  }

  Color get color {
    switch (this) {
      case CustomerStatus.menungguJadwal:
        return AppConstants.statusWaitingColor;
      case CustomerStatus.dijadwalkan:
        return AppConstants.statusScheduledColor;
      case CustomerStatus.progresInstalasi:
        return AppConstants.statusProgressColor;
      case CustomerStatus.menungguVerifikasi:
        return AppConstants.statusVerificationColor;
      case CustomerStatus.selesai:
        return AppConstants.statusCompletedColor;
      case CustomerStatus.dibatalkan:
        return AppConstants.statusDanger;
    }
  }

  Color get badgeBackgroundColor {
    switch (this) {
      case CustomerStatus.menungguJadwal:
        return AppConstants.statusWaitingBg;
      case CustomerStatus.dijadwalkan:
        return AppConstants.statusScheduledBg;
      case CustomerStatus.progresInstalasi:
        return AppConstants.statusProgressBg;
      case CustomerStatus.menungguVerifikasi:
        return AppConstants.statusVerificationBg;
      case CustomerStatus.selesai:
        return AppConstants.statusCompletedBg;
      case CustomerStatus.dibatalkan:
        return AppConstants.statusDangerBg;
    }
  }

  IconData get icon {
    switch (this) {
      case CustomerStatus.menungguJadwal:
        return Icons.hourglass_top_rounded;
      case CustomerStatus.dijadwalkan:
        return Icons.event_available_rounded;
      case CustomerStatus.progresInstalasi:
        return Icons.engineering_rounded;
      case CustomerStatus.menungguVerifikasi:
        return Icons.fact_check_rounded;
      case CustomerStatus.selesai:
        return Icons.check_circle_rounded;
      case CustomerStatus.dibatalkan:
        return Icons.cancel_rounded;
    }
  }

  /// Daftar alias string yang dikenali dari backend untuk status ini.
  /// Dipakai oleh [CustomerModel.fromJson] & [CustomerModel.fromMap] untuk
  /// parsing status yang fleksibel terhadap variasi penamaan dari backend.
  static const Map<CustomerStatus, List<String>> aliases = {
    CustomerStatus.menungguJadwal: [
      'menunggujadwal', 'menunggu_jadwal', 'pending', 'waiting',
    ],
    CustomerStatus.dijadwalkan: [
      'dijadwalkan', 'scheduled', 'assigned',
    ],
    CustomerStatus.progresInstalasi: [
      'progresinstalasi', 'progres_instalasi', 'in_progress', 'progress',
    ],
    CustomerStatus.menungguVerifikasi: [
      'menungguverifikasi', 'menunggu_verifikasi', 'verification', 'verifying',
    ],
    CustomerStatus.selesai: [
      'selesai', 'completed', 'done', 'finished',
    ],
    CustomerStatus.dibatalkan: [
      'dibatalkan', 'dibatalkan', 'cancelled', 'canceled', 'rejected', 'ditolak',
    ],
  };

  /// Cari enum dari string status backend (case-insensitive).
  /// Return null jika tidak dikenali agar caller bisa log & fallback dengan sadar.
  static CustomerStatus? fromBackendString(String? raw) {
    if (raw == null) return null;
    final normalized = raw.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
    for (final entry in aliases.entries) {
      if (entry.value.contains(normalized)) return entry.key;
      if (entry.key.name == normalized) return entry.key;
    }
    return null;
  }
}