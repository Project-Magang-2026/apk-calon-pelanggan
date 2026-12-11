import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/customer_model.dart';
import '../../models/user_model.dart';
import '../../services/app_branding_service.dart';
import '../../services/auth_service.dart';
import '../../services/customer_repository.dart';
import '../../utils/constants.dart';
import '../admin/stab_document_screen.dart';
import '../auth/change_password_dialog.dart';
import '../auth/login_screen.dart';
import '../notification_center_screen.dart';
import 'smart_quality_check_sheet.dart';

class TechnicianDashboardScreen extends StatefulWidget {
  final String technicianName;

  const TechnicianDashboardScreen({
    super.key,
    required this.technicianName,
  });

  @override
  State<TechnicianDashboardScreen> createState() =>
      _TechnicianDashboardScreenState();
}

class _TechnicianDashboardScreenState extends State<TechnicianDashboardScreen> {
  final CustomerRepository _repository = CustomerRepository();
  final AuthService _authService = AuthService();
  late final PageController _pageController;
  int _currentIndex = 0;
  String? _startingJobId;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _repository.fetchJobsForTechnician(widget.technicianName);
    _repository.startAutoRefresh(technicianName: widget.technicianName);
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

  String _formatSchedule(CustomerModel job) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];

    final date = job.scheduledDate;
    final time = job.scheduledTimeSlot;

    final dateStr = date != null
        ? '${date.day} ${months[date.month - 1]} ${date.year}'
        : null;

    if (dateStr != null && time != null && time.isNotEmpty) {
      return '$dateStr • $time';
    }
    if (dateStr != null) return dateStr;
    if (time != null && time.isNotEmpty) return time;
    return 'Belum dijadwalkan';
  }

  Future<void> _openMaps(CustomerModel job) async {
    final googleMapsWebUrl = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${job.latitude},${job.longitude}',
    );
    final geoUri = Uri.parse(
      'geo:${job.latitude},${job.longitude}?q=${job.latitude},${job.longitude}(${Uri.encodeComponent(job.fullName)})',
    );

    try {
      if (await canLaunchUrl(geoUri)) {
        final launched = await launchUrl(
          geoUri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) return;
      }
      if (await launchUrl(
        googleMapsWebUrl,
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {}

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Koordinat lokasi: ${job.latitude}, ${job.longitude}',
          ),
        ),
      );
    }
  }

Future<void> _contactCustomer(CustomerModel job) async {
    String digits = job.phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0')) {
      digits = '62${digits.substring(1)}';
    }
    final message = Uri.encodeComponent(
      'Halo ${job.fullName}, kami dari teknisi ${AppBrandingService().appName} sedang menuju lokasi pemasangan internet Anda.',
    );
    final waUri = Uri.parse('https://wa.me/$digits?text=$message');
    final telUri = Uri.parse('tel:${job.phoneNumber}');

    try {
      if (await launchUrl(waUri, mode: LaunchMode.externalApplication)) return;
      if (await launchUrl(telUri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Nomor pelanggan: ${job.phoneNumber}')),
      );
    }
  }

  Future<void> _handleStartInstallation(CustomerModel job) async {
    setState(() => _startingJobId = job.id);
    final ok = await _repository.startInstallation(job.id);
    if (!mounted) return;
    setState(() => _startingJobId = null);

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppConstants.brandNavy,
          content: Text('Instalasi ${job.fullName} dimulai.'),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppConstants.brandRed,
          content: Text('Gagal memulai instalasi. Periksa koneksi server.'),
        ),
      );
    }
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Keluar dari Akun?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        content: Text(
          'Sesi ${widget.technicianName} akan diakhiri dari perangkat ini.',
          style: const TextStyle(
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
        final jobs = _repository.getJobsForTechnician(widget.technicianName);
        bool isRevisionJob(CustomerModel j) =>
            j.needsRevision && j.status == CustomerStatus.progresInstalasi;

        final revisionJobs = jobs.where(isRevisionJob).toList();
        final newScheduledJobs = jobs.where((j) => !isRevisionJob(j)).toList()
          ..sort((a, b) {
            int order(CustomerStatus s) {
              switch (s) {
                case CustomerStatus.dijadwalkan:
                  return 0;
                case CustomerStatus.progresInstalasi:
                  return 1;
                case CustomerStatus.menungguVerifikasi:
                  return 2;
                case CustomerStatus.selesai:
                  return 3;
                default:
                  return 4;
              }
            }

            return order(a.status).compareTo(order(b.status));
          });

        final activeJobs = jobs
            .where((j) => j.status != CustomerStatus.selesai)
            .length;

        return Scaffold(
          backgroundColor: AppConstants.canvasBackground,
          appBar: AppBar(
            titleSpacing: 12,
            title: Row(
              children: [
                const AppBrandLogo(height: 26),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.technicianName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppConstants.statusSuccess,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Expanded(
                            child: Text(
                              'Field Operations',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: AppConstants.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              NotificationBellButton(
                role: UserRole.technician,
                technicianName: widget.technicianName,
                onRefreshRequested: () =>
                    _repository.fetchJobsForTechnician(widget.technicianName),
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
                onPressed: () =>
                    _repository.fetchJobsForTechnician(widget.technicianName),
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
              // Header Ringkas + Segmented Control Kustom
              Container(
                color: AppConstants.surfacePrimary,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Penugasan Instalasi',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.35,
                                  color: AppConstants.textPrimary,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Penarikan kabel drop core & ukur redaman OPM',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppConstants.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: activeJobs > 0
                                ? AppConstants.brandNavySoft
                                : AppConstants.surfaceSecondary,
                            borderRadius:
                                BorderRadius.circular(AppStyle.radiusPill),
                            border: Border.all(
                              color: activeJobs > 0
                                  ? AppConstants.brandNavy
                                      .withValues(alpha: 0.2)
                                  : AppConstants.hairlineBorder,
                            ),
                          ),
                          child: Text(
                            '$activeJobs Aktif',
                            style: AppStyle.tabularNumber.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: activeJobs > 0
                                  ? AppConstants.brandNavy
                                  : AppConstants.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Segmented Control Kustom
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: AppConstants.canvasBackground,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: AppConstants.hairlineBorder),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildSegmentItem(
                              index: 0,
                              label: 'Baru Dijadwalkan',
                              count: newScheduledJobs.length,
                              badgeAlert: false,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: _buildSegmentItem(
                              index: 1,
                              label: 'Revisi Leader',
                              count: revisionJobs.length,
                              badgeAlert: revisionJobs.isNotEmpty,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Daftar Tugas yang Dapat Digeser Kiri/Kanan Smooth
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
                    _buildJobList(
                      storageKey: 'tech_scheduled_jobs',
                      jobList: newScheduledJobs,
                      emptyIcon: Icons.assignment_turned_in_outlined,
                      emptyTitle: 'Belum Ada Jadwal Baru',
                      emptySubtitle:
                          'Penugasan akan tampil otomatis setelah Leader menjadwalkan instalasi.',
                    ),
                    _buildJobList(
                      storageKey: 'tech_revision_jobs',
                      jobList: revisionJobs,
                      emptyIcon: Icons.verified_outlined,
                      emptyTitle: 'Tidak Ada Revisi',
                      emptySubtitle:
                          'Laporan pemasangan yang dikembalikan Leader untuk perbaikan akan tampil di sini.',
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

  Widget _buildSegmentItem({
    required int index,
    required String label,
    required int count,
    required bool badgeAlert,
  }) {
    final bool isSelected = _currentIndex == index;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _onSegmentSelected(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppConstants.surfacePrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(8.5),
          border: isSelected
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
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  letterSpacing: -0.15,
                  color: isSelected
                      ? AppConstants.textPrimary
                      : AppConstants.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: badgeAlert
                    ? AppConstants.brandRed
                    : isSelected
                        ? AppConstants.brandNavySoft
                        : AppConstants.hairlineBorder.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppStyle.radiusPill),
              ),
              child: Text(
                '$count',
                style: AppStyle.tabularNumber.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: badgeAlert
                      ? Colors.white
                      : isSelected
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

  Widget _buildJobList({
    required String storageKey,
    required List<CustomerModel> jobList,
    required IconData emptyIcon,
    required String emptyTitle,
    required String emptySubtitle,
  }) {
    if (_repository.isLoading && _repository.allCustomers.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (jobList.isEmpty) {
      final loadError = _repository.lastError;
      return RefreshIndicator(
        color: AppConstants.brandNavy,
        onRefresh: () =>
            _repository.fetchJobsForTechnician(widget.technicianName),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
          children: [
            const SizedBox(height: 60),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppConstants.surfacePrimary,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: loadError != null
                            ? AppConstants.brandRed.withValues(alpha: 0.4)
                            : AppConstants.hairlineBorder,
                      ),
                    ),
                    child: Icon(
                      loadError != null
                          ? Icons.error_outline_rounded
                          : emptyIcon,
                      size: 26,
                      color: loadError != null
                          ? AppConstants.brandRed
                          : AppConstants.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    loadError != null ? 'Gagal Memuat Jadwal' : emptyTitle,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    loadError ?? emptySubtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: AppConstants.textSecondary,
                    ),
                  ),
                  if (loadError != null) ...[
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: () => _repository.fetchJobsForTechnician(
                        widget.technicianName,
                      ),
                      icon: const Icon(Icons.refresh_rounded, size: 17),
                      label: const Text('Coba Lagi'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppConstants.brandNavy,
      onRefresh: () =>
          _repository.fetchJobsForTechnician(widget.technicianName),
      child: ListView.separated(
        key: PageStorageKey<String>(storageKey),
        padding: const EdgeInsets.all(16),
        itemCount: jobList.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _buildJobCard(jobList[index]),
      ),
    );
  }

  Widget _buildJobCard(CustomerModel job) {
    final bool isRevision =
        job.needsRevision && job.status == CustomerStatus.progresInstalasi;
    final bool isStartingThis = _startingJobId == job.id;
    final Color statusColor =
        isRevision ? AppConstants.brandRed : job.status.color;
    final String statusLabel =
        isRevision ? 'Perlu Revisi' : job.status.label;

    return Container(
      decoration: AppStyle.card(
        borderColor: isRevision
            ? AppConstants.brandRed.withValues(alpha: 0.45)
            : AppConstants.hairlineBorder,
        borderWidth: isRevision ? 1.2 : 1.0,
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Baris 1: Nama Pelanggan + Indikator Status Minimalis
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  job.fullName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.25,
                    color: AppConstants.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isRevision
                      ? AppConstants.brandRedSoft
                      : job.status.badgeBackgroundColor,
                  borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Baris 2: Paket Layanan & Jadwal dalam satu baris bersih
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 2,
            children: [
              Text(
                job.selectedPackage,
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
                _formatSchedule(job),
                style: AppStyle.tabularNumber.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppConstants.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Baris 3: Alamat Pemasangan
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
                  job.address,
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

          // Catatan Leader (Opsional)
          if (job.adminNotes != null && job.adminNotes!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: AppStyle.groupedWell(),
              child: Text(
                'Catatan Leader: ${job.adminNotes!.trim()}',
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: AppConstants.textSecondary,
                ),
              ),
            ),
          ],

          // Catatan Revisi Leader (Jika Dikembalikan)
          if (isRevision) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppConstants.brandRedSoft,
                borderRadius: BorderRadius.circular(AppStyle.radiusControl),
                border: Border.all(
                  color: AppConstants.brandRed.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Alasan Revisi Leader',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppConstants.brandRed,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    (job.adminFeedback != null &&
                            job.adminFeedback!.trim().isNotEmpty)
                        ? job.adminFeedback!.trim()
                        : 'Mohon periksa ulang hasil instalasi & kirim laporan kembali.',
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 12),

          // Baris 4: Tombol Ikon Maps & Telepon + 1 Aksi Utama Lebar
          Row(
            children: [
              _buildQuickActionIcon(
                icon: Icons.near_me_outlined,
                tooltip: 'Buka Google Maps',
                onTap: () => _openMaps(job),
              ),
              const SizedBox(width: 8),
              _buildQuickActionIcon(
                icon: Icons.call_outlined,
                tooltip: 'Hubungi Pelanggan (${job.phoneNumber})',
                onTap: () => _contactCustomer(job),
              ),
              const SizedBox(width: 10),
              Expanded(child: _buildPrimaryAction(job, isRevision, isStartingThis)),
            ],
          ),
          const SizedBox(height: 8),

          // Baris 5: Akses STAB dari Admin & TTD Digital Pelanggan
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StabDocumentScreen(
                          customer: job,
                          isTechnicianMode: true,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.draw_outlined, size: 16),
                    label: const Text(
                      'STAB & TTD Pelanggan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 38,
                child: OutlinedButton.icon(
                  onPressed: () =>
                      StabPdfPreviewScreen.openForCustomer(context, job),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                  label: const Text(
                    'PDF',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionIcon({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppConstants.surfaceSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppStyle.radiusControl),
          side: const BorderSide(color: AppConstants.hairlineBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppStyle.radiusControl),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              icon,
              size: 19,
              color: AppConstants.brandNavy,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrimaryAction(
    CustomerModel job,
    bool isRevision,
    bool isStartingThis,
  ) {
    if (job.status == CustomerStatus.dijadwalkan) {
      return SizedBox(
        height: 44,
        child: ElevatedButton.icon(
          onPressed: isStartingThis ? null : () => _handleStartInstallation(job),
          icon: isStartingThis
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.play_arrow_rounded, size: 18),
          label: Text(isStartingThis ? 'Memulai...' : 'Mulai Instalasi'),
        ),
      );
    }

    if (job.status == CustomerStatus.progresInstalasi) {
      return SizedBox(
        height: 44,
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor:
                isRevision ? AppConstants.brandRed : AppConstants.brandNavy,
            foregroundColor: Colors.white,
          ),
          icon: Icon(
            isRevision ? Icons.edit_note_rounded : Icons.tune_rounded,
            size: 18,
          ),
          label: Text(
            isRevision ? 'Perbaiki Laporan' : 'Input Redaman',
          ),
          onPressed: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (_) => SmartQualityCheckSheet(customer: job),
            );
          },
        ),
      );
    }

    if (job.status == CustomerStatus.menungguVerifikasi) {
      return Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppConstants.statusWarningBg,
          borderRadius: BorderRadius.circular(AppStyle.radiusControl),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.schedule_rounded,
              size: 16,
              color: AppConstants.statusWarning,
            ),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                'Menunggu Verifikasi Leader',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppConstants.statusWarning,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppConstants.statusSuccessBg,
        borderRadius: BorderRadius.circular(AppStyle.radiusControl),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 16,
            color: AppConstants.statusSuccess,
          ),
          const SizedBox(width: 6),
          Flexible(
child: Text(
              job.opticalAttenuationDbm != null
                  ? 'Selesai • ${job.opticalAttenuationDbm} dBm'
                  : 'Selesai',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppStyle.tabularNumber.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppConstants.statusSuccess,
              ),
            ),
          ),
        ],
      ),
    );
  }
}