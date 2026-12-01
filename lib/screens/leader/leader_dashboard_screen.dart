import 'package:flutter/material.dart';
import '../../models/customer_model.dart';
import '../../services/auth_service.dart';
import '../../services/customer_repository.dart';
import '../../utils/constants.dart';
import '../admin/report_verification_dialog.dart';
import '../admin/schedule_dialog.dart';
import '../auth/login_screen.dart';

class LeaderDashboardScreen extends StatefulWidget {
  const LeaderDashboardScreen({super.key});

  @override
  State<LeaderDashboardScreen> createState() => _LeaderDashboardScreenState();
}

class _LeaderDashboardScreenState extends State<LeaderDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final CustomerRepository _repository = CustomerRepository();
  final AuthService _authService = AuthService();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _repository.fetchAllCustomers();
    _repository.startAutoRefresh();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _repository.stopAutoRefresh();
    super.dispose();
  }

  String _formatSchedule(CustomerModel customer) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final date = customer.scheduledDate;
    final time = customer.scheduledTimeSlot;
    final dateStr = date != null
        ? '${date.day} ${months[date.month - 1]} ${date.year}'
        : null;

    if (dateStr != null && time != null && time.isNotEmpty) {
      return '$dateStr • $time';
    }
    return dateStr ?? time ?? '-';
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: Colors.redAccent),
            SizedBox(width: 10),
            Text(
              'Konfirmasi Keluar',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: const Text(
          'Keluar dari akun Leader Lapangan?',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _authService.logout();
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
    final currentUser = _authService.currentUser;

    return AnimatedBuilder(
      animation: _repository,
      builder: (context, _) {
        // Data yang sudah di-Approve Admin (isPackageVerified == true) masuk ke Leader
        final listSiapJadwal = _repository
            .getCustomersByStatus(CustomerStatus.menungguJadwal)
            .where((c) => c.isPackageVerified)
            .toList();
        final listDijadwalkan = _repository.getCustomersByStatus(
          CustomerStatus.dijadwalkan,
        );
        final listVerifikasi = _repository.getCustomersByStatus(
          CustomerStatus.menungguVerifikasi,
        );
        final listSelesai = _repository.getCustomersByStatus(
          CustomerStatus.selesai,
        );

        return Scaffold(
          backgroundColor: AppConstants.backgroundColor,
          appBar: AppBar(
            backgroundColor: const Color(0xFFE4EAF4),
            foregroundColor: AppConstants.primaryColor,
            elevation: 0,
            title: Row(
              children: [
                Image.asset(
                  'assets/images/logo_mimedia.png',
                  height: 34,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currentUser?.fullName ?? 'Leader Lapangan',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Text(
                        'Portal Leader • Penjadwalan & Verifikasi SOP',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppConstants.secondaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(
                  Icons.logout_rounded,
                  color: AppConstants.secondaryColor,
                  size: 20,
                ),
                onPressed: _confirmLogout,
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              isScrollable: true,
              labelColor: AppConstants.primaryColor,
              unselectedLabelColor: const Color(0xFF64748B),
              indicatorColor: AppConstants.secondaryColor,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
              tabs: [
                Tab(text: 'Siap Jadwal (${listSiapJadwal.length})'),
                Tab(text: 'Dijadwalkan (${listDijadwalkan.length})'),
                Tab(text: 'Verifikasi SOP (${listVerifikasi.length})'),
                Tab(text: 'Selesai (${listSelesai.length})'),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              _buildList(listSiapJadwal, 'Belum ada data Approve dari Admin'),
              _buildList(listDijadwalkan, 'Belum ada jadwal aktif'),
              _buildList(
                listVerifikasi,
                'Belum ada laporan teknisi yang perlu dicek SOP',
              ),
              _buildList(listSelesai, 'Belum ada instalasi selesai'),
            ],
          ),
        );
      },
    );
  }

  Widget _buildList(List<CustomerModel> list, String emptyMsg) {
    if (list.isEmpty) {
      return Center(
        child: Text(
          emptyMsg,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: list.length,
      itemBuilder: (context, index) => _buildCard(list[index]),
    );
  }

  Widget _buildCard(CustomerModel customer) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  customer.registrationCode,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    color: Color(0xFF1E293B),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: customer.status.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    customer.status.label,
                    style: TextStyle(
                      color: customer.status.color,
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              customer.fullName,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              '${customer.selectedPackage} • ${customer.phoneNumber}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF0077B6)),
            ),
            const SizedBox(height: 4),
            Text(
              customer.address,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
            ),
            const Divider(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${customer.nearestOdpCode} • ${customer.distanceToOdpMeter.toStringAsFixed(0)}m',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF16A34A),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (customer.status == CustomerStatus.menungguJadwal)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.primaryColor,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.send_rounded, size: 14),
                    label: const Text(
                      'Jadwalkan Teknisi',
                      style: TextStyle(fontSize: 11),
                    ),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => ScheduleDialog(
                          customer: customer,
                          mode: ScheduleDialogMode.leaderSchedule,
                        ),
                      );
                    },
                  )
                else if (customer.status == CustomerStatus.dijadwalkan)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        customer.assignedTechnician ?? '-',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0077B6),
                        ),
                      ),
                      Text(
                        _formatSchedule(customer),
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  )
                else if (customer.status == CustomerStatus.menungguVerifikasi)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.fact_check_rounded, size: 14),
                    label: const Text(
                      'Verifikasi SOP',
                      style: TextStyle(fontSize: 11),
                    ),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) =>
                            ReportVerificationDialog(customer: customer),
                      );
                    },
                  )
                else if (customer.status == CustomerStatus.selesai)
                  Text(
                    'Redaman: ${customer.opticalAttenuationDbm ?? 0} dBm',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF16A34A),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}