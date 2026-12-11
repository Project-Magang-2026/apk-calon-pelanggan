import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/customer_model.dart';
import '../../models/user_model.dart';
import '../../services/app_branding_service.dart';
import '../../services/auth_service.dart';
import '../../services/customer_repository.dart';
import '../../utils/constants.dart';
import '../admin/report_verification_dialog.dart';
import '../auth/change_password_dialog.dart';
import '../auth/login_screen.dart';
import '../notification_center_screen.dart';
import 'assign_technician_dialog.dart';
import 'verify_installation_dialog.dart';

class LeaderDashboardScreen extends StatefulWidget {
  const LeaderDashboardScreen({super.key});

  @override
  State<LeaderDashboardScreen> createState() => _LeaderDashboardScreenState();
}

class _LeaderDashboardScreenState extends State<LeaderDashboardScreen> {
  final CustomerRepository _repository = CustomerRepository();
  final AuthService _authService = AuthService();
  late final PageController _pageController;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _repository.fetchCustomers();
    _repository.startAutoRefresh();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _repository.stopAutoRefresh();
    super.dispose();
  }

  void _onSegmentSelected(int index) {
    if (_currentIndex == index) return;
    setState(() => _currentIndex = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  String _formatSchedule(CustomerModel c) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final date = c.scheduledDate;
    final slot = c.scheduledTimeSlot;
    final dateStr = date != null
        ? '${date.day} ${months[date.month - 1]} ${date.year}'
        : null;

    if (dateStr != null && slot != null && slot.isNotEmpty) {
      return '$dateStr • $slot';
    }
    return dateStr ?? slot ?? 'Belum dijadwalkan';
  }

  Future<void> _openMaps(CustomerModel c) async {
    final url = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${c.latitude},${c.longitude}',
    );
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Koordinat: ${c.latitude}, ${c.longitude}')),
        );
      }
    }
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Keluar dari Akun Leader?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        content: const Text(
          'Sesi Leader Lapangan akan diakhiri dari perangkat ini.',
          style: TextStyle(
            fontSize: 13,
            color: AppConstants.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppConstants.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.brandRed,
              foregroundColor: Colors.white,
              minimumSize: const Size(88, 40),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await _authService.logout();
              if (!mounted) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _repository,
      builder: (context, _) {
        final all = _repository.customers;

        final scheduleQueue = all
            .where(
              (c) =>
                  (c.status == CustomerStatus.menungguJadwal &&
                      c.isPackageVerified) ||
                  c.status == CustomerStatus.dijadwalkan,
            )
            .toList()
          ..sort((a, b) => a.status.index.compareTo(b.status.index));

        final verificationQueue = all
            .where((c) => c.status == CustomerStatus.menungguVerifikasi)
            .toList();

        final progressAndDone = all
            .where(
              (c) =>
                  c.status == CustomerStatus.progresInstalasi ||
                  c.status == CustomerStatus.selesai,
            )
            .toList()
          ..sort((a, b) => a.status.index.compareTo(b.status.index));

        return Scaffold(
          backgroundColor: AppConstants.canvasBackground,
          appBar: AppBar(
            titleSpacing: 12,
            title: Row(
              children: [
                const AppBrandLogo(height: 26),
                const SizedBox(width: 8),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Leader Lapangan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      Text(
                        'Penjadwalan & Quality Control',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppConstants.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              NotificationBellButton(
                role: UserRole.leader,
                onRefreshRequested: () => _repository.fetchCustomers(),
              ),
              IconButton(
                tooltip: 'Ganti Kata Sandi',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                icon: const Icon(
                  Icons.lock_reset_rounded,
                  size: 20,
                  color: AppConstants.textSecondary,
                ),
                onPressed: () => ChangePasswordDialog.show(context),
              ),
              IconButton(
                tooltip: 'Muat Ulang',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 20,
                  color: AppConstants.textSecondary,
                ),
                onPressed: () => _repository.fetchCustomers(),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: IconButton(
                  tooltip: 'Keluar',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                  icon: const Icon(
                    Icons.logout_rounded,
                    size: 20,
                    color: AppConstants.brandRed,
                  ),
                  onPressed: _confirmLogout,
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              // Menu Segmented Control Kustom
              Container(
                color: AppConstants.surfacePrimary,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: AppConstants.canvasBackground,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: AppConstants.hairlineBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildSegment(
                          index: 0,
                          label: 'Penjadwalan',
                          count: scheduleQueue.length,
                          alertBadge: false,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: _buildSegment(
                          index: 1,
                          label: 'Verifikasi',
                          count: verificationQueue.length,
                          alertBadge: verificationQueue.isNotEmpty,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: _buildSegment(
                          index: 2,
                          label: 'Monitoring',
                          count: progressAndDone.length,
                          alertBadge: false,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),

              // Konten Halaman yang Dapat Digeser Kiri/Kanan Smooth
              Expanded(
                child: PageView(
                  controller: _pageController,
                  physics: const BouncingScrollPhysics(),
                  onPageChanged: (index) {
                    if (_currentIndex != index) {
                      setState(() => _currentIndex = index);
                    }
                  },
                  children: [
                    _buildCustomerList(
                      storageKey: 'leader_schedule_list',
                      list: scheduleQueue,
                      emptyIcon: Icons.event_available_outlined,
                      emptyTitle: 'Antrean Jadwal Kosong',
                      emptySubtitle:
                          'Pelanggan baru yang siap dijadwalkan akan muncul di sini.',
                    ),
                    _buildCustomerList(
                      storageKey: 'leader_verification_list',
                      list: verificationQueue,
                      emptyIcon: Icons.fact_check_outlined,
                      emptyTitle: 'Tidak Ada Laporan Menunggu',
                      emptySubtitle:
                          'Laporan pemasangan dari teknisi lapangan yang perlu diperiksa akan tampil di sini.',
                    ),
                    _buildCustomerList(
                      storageKey: 'leader_monitoring_list',
                      list: progressAndDone,
                      emptyIcon: Icons.wifi_tethering_rounded,
                      emptyTitle: 'Belum Ada Aktivitas Lapangan',
                      emptySubtitle:
                          'Instalasi yang sedang dikerjakan maupun selesai terpasang akan tampil di sini.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSegment({
    required int index,
    required String label,
    required int count,
    required bool alertBadge,
  }) {
    final bool selected = _currentIndex == index;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _onSegmentSelected(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? AppConstants.surfacePrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(8.5),
          border: selected
              ? Border.all(color: AppConstants.hairlineBorder, width: 0.8)
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  letterSpacing: -0.15,
                  color: selected
                      ? AppConstants.textPrimary
                      : AppConstants.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
              decoration: BoxDecoration(
                color: alertBadge
                    ? AppConstants.brandRed
                    : selected
                        ? AppConstants.brandNavySoft
                        : AppConstants.hairlineBorder.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppStyle.radiusPill),
              ),
              child: Text(
                '$count',
                style: AppStyle.tabularNumber.copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: alertBadge
                      ? Colors.white
                      : selected
                          ? AppConstants.brandNavy
                          : AppConstants.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerList({
    required String storageKey,
    required List<CustomerModel> list,
    required IconData emptyIcon,
    required String emptyTitle,
    required String emptySubtitle,
  }) {
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppConstants.surfacePrimary,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppConstants.hairlineBorder),
                ),
                child: Icon(
                  emptyIcon,
                  size: 26,
                  color: AppConstants.textTertiary,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                emptyTitle,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppConstants.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                emptySubtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: AppConstants.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppConstants.brandNavy,
      onRefresh: () => _repository.fetchCustomers(),
      child: ListView.separated(
        key: PageStorageKey<String>(storageKey),
        padding: const EdgeInsets.all(16),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, index) => _buildLeaderCard(list[index]),
      ),
    );
  }

  Widget _buildLeaderCard(CustomerModel customer) {
    final bool needsVerify =
        customer.status == CustomerStatus.menungguVerifikasi;
    final bool canSchedule = customer.status == CustomerStatus.menungguJadwal ||
        customer.status == CustomerStatus.dijadwalkan;

    return Container(
      decoration: AppStyle.card(
        borderColor: needsVerify
            ? AppConstants.statusWarning.withValues(alpha: 0.45)
            : AppConstants.hairlineBorder,
        borderWidth: needsVerify ? 1.2 : 1.0,
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Baris 1: Nama Pelanggan + Status Pill
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  customer.fullName,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.25,
                    color: AppConstants.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: customer.status.badgeBackgroundColor,
                  borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: customer.status.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      customer.status.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: customer.status.color,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Baris 2: Paket + Jadwal
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                customer.selectedPackage,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppConstants.brandNavy,
                ),
              ),
              const Text(
                '•',
                style: TextStyle(
                  fontSize: 12,
                  color: AppConstants.textTertiary,
                ),
              ),
              Text(
                _formatSchedule(customer),
                style: AppStyle.tabularNumber.copyWith(
                  fontSize: 12.5,
                  color: AppConstants.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Baris 3: Alamat
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.location_on_outlined,
                  size: 15,
                  color: AppConstants.textTertiary,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  customer.address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: AppConstants.textSecondary,
                  ),
                ),
              ),
            ],
          ),

          // Info Teknisi & Metrik OPM (jika ada)
          if ((customer.assignedTechnician != null &&
                  customer.assignedTechnician!.trim().isNotEmpty) ||
              customer.opticalAttenuationDbm != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: AppStyle.groupedWell(),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      customer.assignedTechnician ?? 'Belum ada teknisi',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                  ),
                  if (customer.opticalAttenuationDbm != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppConstants.statusSuccessBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${customer.opticalAttenuationDbm} dBm',
                        style: AppStyle.tabularNumber.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppConstants.statusSuccess,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],

          // Preview Foto Instalasi (Tap untuk lihat full & zoom)
          if (customer.installationPhotoUrl != null &&
              customer.installationPhotoUrl!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => FullScreenPhotoViewer.show(
                context,
                photoPath: customer.installationPhotoUrl!.trim(),
                title: customer.fullName,
                subtitle: customer.opticalAttenuationDbm != null
                    ? 'OPM ${customer.opticalAttenuationDbm} dBm • ${customer.odpPortUsed ?? '-'}'
                    : customer.registrationCode,
              ),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: InstallationPhotoImage(
                      photoPath: customer.installationPhotoUrl!.trim(),
                      height: 128,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.68),
                        borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.zoom_in_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Lihat Full & Zoom',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),

          // Baris Aksi Leader
          Row(
            children: [
              Material(
                color: AppConstants.surfaceSecondary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppStyle.radiusControl),
                  side: const BorderSide(color: AppConstants.hairlineBorder),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppStyle.radiusControl),
                  onTap: () => _openMaps(customer),
                  child: const SizedBox(
                    width: 42,
                    height: 42,
                    child: Icon(
                      Icons.near_me_outlined,
                      size: 18,
                      color: AppConstants.brandNavy,
                    ),
                  ),
                ),
              ),
              if (customer.installationPhotoUrl != null &&
                  customer.installationPhotoUrl!.trim().isNotEmpty) ...[
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Lihat Foto Instalasi Full & Zoom',
                  child: Material(
                    color: AppConstants.surfaceSecondary,
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(AppStyle.radiusControl),
                      side: const BorderSide(color: AppConstants.hairlineBorder),
                    ),
                    child: InkWell(
                      borderRadius:
                          BorderRadius.circular(AppStyle.radiusControl),
                      onTap: () => FullScreenPhotoViewer.show(
                        context,
                        photoPath: customer.installationPhotoUrl!.trim(),
                        title: customer.fullName,
                        subtitle: customer.opticalAttenuationDbm != null
                            ? 'OPM ${customer.opticalAttenuationDbm} dBm • ${customer.odpPortUsed ?? '-'}'
                            : customer.registrationCode,
                      ),
                      child: const SizedBox(
                        width: 42,
                        height: 42,
                        child: Icon(
                          Icons.photo_library_outlined,
                          size: 18,
                          color: AppConstants.brandNavy,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 10),
              Expanded(
                child: canSchedule
                    ? SizedBox(
                        height: 42,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              builder: (_) =>
                                  AssignTechnicianDialog(customer: customer),
                            );
                          },
                          icon: const Icon(
                            Icons.event_available_rounded,
                            size: 18,
                          ),
                          label: Text(
                            customer.status == CustomerStatus.dijadwalkan
                                ? 'Ubah Jadwal & Teknisi'
                                : 'Jadwalkan Teknisi',
                          ),
                        ),
                      )
                    : needsVerify
                        ? SizedBox(
                            height: 42,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppConstants.statusWarning,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (_) => VerifyInstallationDialog(
                                    customer: customer,
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.fact_check_rounded,
                                size: 18,
                              ),
                              label: const Text('Periksa & Verifikasi'),
                            ),
                          )
                        : Container(
                            height: 42,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: customer.status == CustomerStatus.selesai
                                  ? AppConstants.statusSuccessBg
                                  : AppConstants.statusProgressBg,
                              borderRadius:
                                  BorderRadius.circular(AppStyle.radiusControl),
                            ),
                            child: Text(
                              customer.status == CustomerStatus.selesai
                                  ? 'Terverifikasi & Aktif'
                                  : 'Sedang Dikerjakan Teknisi',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: customer.status == CustomerStatus.selesai
                                    ? AppConstants.statusSuccess
                                    : AppConstants.statusProgressColor,
                              ),
                            ),
                          ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}