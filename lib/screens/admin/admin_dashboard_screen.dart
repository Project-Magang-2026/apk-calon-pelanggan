import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/customer_model.dart';
import 'package_management_screen.dart';
import '../../services/auth_service.dart';
import '../../services/customer_repository.dart';
import '../../utils/constants.dart';
import '../auth/login_screen.dart';
import 'schedule_dialog.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final CustomerRepository _repository = CustomerRepository();
  final AuthService _authService = AuthService();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _repository.fetchAllCustomers();
    _repository.startAutoRefresh();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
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

  Future<void> _contactCustomer(CustomerModel customer) async {
    String digits = customer.phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0')) {
      digits = '62${digits.substring(1)}';
    }
    final message = Uri.encodeComponent(
      'Halo ${customer.fullName}, kami dari Admin PT Mitra Media Data ingin mengonfirmasi pendaftaran internet paket ${customer.selectedPackage} (${customer.registrationCode}).',
    );
    final waUri = Uri.parse('https://wa.me/$digits?text=$message');
    final telUri = Uri.parse('tel:${customer.phoneNumber}');

    try {
      if (await launchUrl(waUri, mode: LaunchMode.externalApplication)) return;
      if (await launchUrl(telUri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Hubungi manual ke nomor: ${customer.phoneNumber}'),
        ),
      );
    }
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
          'Apakah Anda yakin ingin keluar dari akun Admin Dispatcher?',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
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
        final all = _repository.allCustomers;
        final listMenunggu = _filterList(
          _repository.getCustomersByStatus(CustomerStatus.menungguJadwal),
        );
        final listDijadwalkan = _filterList(
          _repository.getCustomersByStatus(CustomerStatus.dijadwalkan),
        );
        final listProgres = _filterList(
          _repository.getCustomersByStatus(CustomerStatus.progresInstalasi),
        );
        final listVerifikasi = _filterList(
          _repository.getCustomersByStatus(CustomerStatus.menungguVerifikasi),
        );
        final listSelesai = _filterList(
          _repository.getCustomersByStatus(CustomerStatus.selesai),
        );

        return Scaffold(
          backgroundColor: AppConstants.backgroundColor,
          appBar: AppBar(
            backgroundColor: const Color(0xFFE4EAF4),
            foregroundColor: AppConstants.primaryColor,
            elevation: 0,
            titleSpacing: 14,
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
                        currentUser?.fullName ?? 'Admin Dispatcher',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppConstants.primaryColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                        Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: Colors.green,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Expanded(
                            child: Text(
                              'Portal Admin • Verifikasi & Pembayaran',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                color: AppConstants.secondaryColor,
                                fontWeight: FontWeight.w600,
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
              IconButton(
                tooltip: 'Kelola Paket Website',
                icon: const Icon(
                  Icons.wifi_tethering_rounded,
                  color: AppConstants.primaryColor,
                  size: 21,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PackageManagementScreen(),
                    ),
                  );
                },
              ),
              IconButton(
                tooltip: 'Keluar / Logout',
                icon: const Icon(
                  Icons.logout_rounded,
                  color: AppConstants.secondaryColor,
                  size: 20,
                ),
                onPressed: _confirmLogout,
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(102),
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFFE4EAF4),
                  border: Border(
                    bottom: BorderSide(color: Color(0xFFD0DAEC), width: 1),
                  ),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Container(
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (val) =>
                              setState(() => _searchQuery = val),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF1E293B),
                          ),
                          decoration: InputDecoration(
                            hintText:
                                'Cari nama, no HP, alamat, atau tiket...',
                            hintStyle: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 16,
                              color: AppConstants.primaryColor,
                            ),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.clear_rounded,
                                      size: 14,
                                      color: Color(0xFF64748B),
                                    ),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 8,
                            ),
                          ),
                        ),
                      ),
                    ),
                    TabBar(
                      controller: _tabController,
                      isScrollable: true,
                      labelColor: AppConstants.primaryColor,
                      unselectedLabelColor: const Color(0xFF64748B),
                      indicatorColor: AppConstants.secondaryColor,
                      indicatorWeight: 3,
                      labelStyle: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                      unselectedLabelStyle: const TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                      tabs: [
                        _buildTab(
                          'Menunggu',
                          listMenunggu.length,
                          Icons.hourglass_top_rounded,
                          const Color(0xFFD97706),
                        ),
                        _buildTab(
                          'Dijadwalkan',
                          listDijadwalkan.length,
                          Icons.event_available_rounded,
                          const Color(0xFF0284C7),
                        ),
                        _buildTab(
                          'Progres',
                          listProgres.length,
                          Icons.engineering_rounded,
                          const Color(0xFF7C3AED),
                        ),
                        _buildTab(
                          'Verifikasi SOP',
                          listVerifikasi.length,
                          Icons.fact_check_rounded,
                          const Color(0xFFB45309),
                        ),
                        _buildTab(
                          'Selesai & Bayar',
                          listSelesai.length,
                          Icons.payments_rounded,
                          const Color(0xFF15803D),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          body: Column(
            children: [
              _buildModernMetricCards(all),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildCustomerList(
                      listMenunggu,
                      CustomerStatus.menungguJadwal,
                    ),
                    _buildCustomerList(
                      listDijadwalkan,
                      CustomerStatus.dijadwalkan,
                    ),
                    _buildCustomerList(
                      listProgres,
                      CustomerStatus.progresInstalasi,
                    ),
                    _buildCustomerList(
                      listVerifikasi,
                      CustomerStatus.menungguVerifikasi,
                    ),
                    _buildCustomerList(listSelesai, CustomerStatus.selesai),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildModernMetricCards(List<CustomerModel> all) {
    final waiting = _repository
        .getCustomersByStatus(CustomerStatus.menungguJadwal)
        .length;
    final scheduled = _repository
        .getCustomersByStatus(CustomerStatus.dijadwalkan)
        .length;
    final completed = _repository
        .getCustomersByStatus(CustomerStatus.selesai)
        .length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildMetricTile(
              'Total',
              all.length.toString(),
              const Color(0xFF0F1E36),
              Icons.group_outlined,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildMetricTile(
              'Menunggu',
              waiting.toString(),
              const Color(0xFFE67E22),
              Icons.hourglass_empty_rounded,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildMetricTile(
              'Jadwal',
              scheduled.toString(),
              const Color(0xFF0077B6),
              Icons.event_note_rounded,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildMetricTile(
              'Selesai',
              completed.toString(),
              const Color(0xFF2EA043),
              Icons.check_circle_outline_rounded,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile(
    String label,
    String value,
    Color color,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.15)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  List<CustomerModel> _filterList(List<CustomerModel> list) {
    if (_searchQuery.trim().isEmpty) return list;
    final q = _searchQuery.toLowerCase().trim();
    return list.where((c) {
      return c.fullName.toLowerCase().contains(q) ||
          c.phoneNumber.contains(q) ||
          c.registrationCode.toLowerCase().contains(q) ||
          c.address.toLowerCase().contains(q);
    }).toList();
  }

  Widget _buildTab(String title, int count, IconData icon, Color badgeColor) {
    return Tab(
      child: Row(
        children: [
          Icon(icon, size: 14),
          const SizedBox(width: 6),
          Text(title),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: badgeColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerList(List<CustomerModel> list, CustomerStatus status) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(status.icon, size: 48, color: Colors.grey.shade400),
            ),
            const SizedBox(height: 12),
            Text(
              _searchQuery.isNotEmpty
                  ? 'Tidak ditemukan hasil untuk "$_searchQuery"'
                  : 'Belum ada data pada status "${status.label}"',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      itemCount: list.length,
      itemBuilder: (context, index) => _buildCustomerCard(list[index]),
    );
  }

  Widget _buildCustomerCard(CustomerModel customer) {
    final bool isPaid = customer.paymentStatus == PaymentStatus.sudahBayar;
    final bool isApproved = customer.isPackageVerified;

    return Card(
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Baris 1: Kode Tiket + Badge Pembayaran (khusus status Selesai) + Status
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Text(
                          customer.registrationCode,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ),
                      if (customer.status == CustomerStatus.selesai)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isPaid
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFFFEDD5),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: isPaid
                                  ? const Color(0xFF86EFAC)
                                  : const Color(0xFFFDBA74),
                            ),
                          ),
                          child: Text(
                            isPaid ? 'LUNAS' : 'BELUM BAYAR',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: isPaid
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFFC2410C),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: customer.status.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        customer.status.icon,
                        size: 12,
                        color: customer.status.color,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        customer.status.label,
                        style: TextStyle(
                          color: customer.status.color,
                          fontWeight: FontWeight.bold,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            Text(
              customer.fullName,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 4),

          Row(
              children: [
                const Icon(
                  Icons.wifi_rounded,
                  size: 14,
                  color: Color(0xFF0077B6),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${customer.selectedPackage} • Rp ${customer.packagePrice}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF0077B6),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (!(customer.status == CustomerStatus.selesai && isPaid))
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (_) => ScheduleDialog(
                          customer: customer,
                          mode: ScheduleDialogMode.adminChangePackage,
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2FE),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.swap_horiz_rounded,
                            size: 12,
                            color: Color(0xFF0284C7),
                          ),
                          SizedBox(width: 3),
                          Text(
                            'Ganti',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0284C7),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),

            Row(
              children: [
                const Icon(
                  Icons.phone_iphone_rounded,
                  size: 13,
                  color: Colors.grey,
                ),
                const SizedBox(width: 4),
                Text(
                  customer.phoneNumber,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
              ],
            ),
            const SizedBox(height: 4),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 13,
                  color: Colors.redAccent,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    customer.address,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                  ),
                ),
              ],
            ),
            const Divider(height: 18),

            // Footer Card (Tanpa ODP)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (customer.status == CustomerStatus.menungguJadwal &&
                    !isApproved) ...[
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF15803D),
                      side: const BorderSide(color: Color(0xFF86EFAC)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () => _contactCustomer(customer),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.phone_in_talk_rounded, size: 14),
                        SizedBox(width: 4),
                        Text(
                          'Hubungi',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 1,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.check_circle_outline, size: 14),
                    label: const Text(
                      'Approve',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => ScheduleDialog(
                          customer: customer,
                          mode: ScheduleDialogMode.adminVerify,
                        ),
                      );
                    },
                  ),
                ] else if (customer.status == CustomerStatus.menungguJadwal &&
                    isApproved)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F2FE),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Menunggu Jadwal Leader',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF0284C7),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )
                else if (customer.status == CustomerStatus.dijadwalkan)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        customer.assignedTechnician ?? '-',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0077B6),
                        ),
                      ),
                      Text(
                        _formatSchedule(customer),
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  )
                else if (customer.status == CustomerStatus.progresInstalasi)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF9D4EDD).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Dipasang: ${customer.assignedTechnician ?? "Teknisi"}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF9D4EDD),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                else if (customer.status == CustomerStatus.menungguVerifikasi)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Dicek SOP oleh Leader',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFFB45309),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )
                else if (customer.status == CustomerStatus.selesai && !isPaid)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                      elevation: 1,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.payments_rounded, size: 14),
                    label: const Text(
                      'Proses Bayar',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => ScheduleDialog(
                          customer: customer,
                          mode: ScheduleDialogMode.adminPayment,
                        ),
                      );
                    },
                  )
                else if (customer.status == CustomerStatus.selesai && isPaid)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        size: 15,
                        color: Color(0xFF16A34A),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Lunas • ${customer.opticalAttenuationDbm ?? 0} dBm',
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
          ],
        ),
      ),
    );
  }
}