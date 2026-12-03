import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/customer_model.dart';
import '../../services/auth_service.dart';
import '../../services/customer_repository.dart';
import '../../utils/constants.dart';
import '../auth/login_screen.dart';
import '../settings_screen.dart';
import 'package_management_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final CustomerRepository _repository = CustomerRepository();
  final AuthService _authService = AuthService();
  final TextEditingController _searchController = TextEditingController();

  CustomerStatus? _selectedStatusFilter;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _repository.fetchCustomers();
    _repository.fetchPackages();
    _repository.startAutoRefresh();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _repository.stopAutoRefresh();
    super.dispose();
  }

  List<CustomerModel> get _filteredCustomers {
    return _repository.customers.where((c) {
      if (_selectedStatusFilter != null && c.status != _selectedStatusFilter) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchName = c.fullName.toLowerCase().contains(q);
        final matchPhone = c.phoneNumber.toLowerCase().contains(q);
        final matchAddress = c.address.toLowerCase().contains(q);
        final matchPkg = c.selectedPackage.toLowerCase().contains(q);
        return matchName || matchPhone || matchAddress || matchPkg;
      }
      return true;
    }).toList();
  }

  Future<void> _contactCustomer(CustomerModel customer) async {
    String digits = customer.phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0')) {
      digits = '62${digits.substring(1)}';
    }
    final message = Uri.encodeComponent(
      'Halo ${customer.fullName}, kami dari Admin PT. Mitra Media Data ingin mengonfirmasi pendaftaran paket ${customer.selectedPackage} Anda.',
    );
    final waUri = Uri.parse('https://wa.me/$digits?text=$message');
    final telUri = Uri.parse('tel:${customer.phoneNumber}');

    try {
      if (await launchUrl(waUri, mode: LaunchMode.externalApplication)) return;
      if (await launchUrl(telUri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Nomor telepon: ${customer.phoneNumber}')),
      );
    }
  }

  void _showChangePackageSheet(CustomerModel customer) {
    final activePackages =
        _repository.packages.where((p) => p.isActive).toList();
    String selectedPkgName = customer.selectedPackage;
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 12,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: AppConstants.hairlineBorderStrong,
                        borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                      ),
                    ),
                  ),
                  const Text(
                    'Ubah Paket Layanan',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pelanggan: ${customer.fullName}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppConstants.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (activePackages.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: AppStyle.groupedWell(),
                      child: const Text(
                        'Belum ada daftar paket aktif. Tambahkan paket di menu Kelola Paket terlebih dahulu.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppConstants.textSecondary,
                        ),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: activePackages.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, index) {
                          final pkg = activePackages[index];
                          final isSelected = selectedPkgName == pkg.name;
                          return InkWell(
                            borderRadius:
                                BorderRadius.circular(AppStyle.radiusControl),
                            onTap: isSaving
                                ? null
                                : () => setSheetState(
                                      () => selectedPkgName = pkg.name,
                                    ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppConstants.brandNavySoft
                                    : AppConstants.surfaceSecondary,
                                borderRadius: BorderRadius.circular(
                                  AppStyle.radiusControl,
                                ),
                                border: Border.all(
                                  color: isSelected
                                      ? AppConstants.brandNavy
                                      : AppConstants.hairlineBorder,
                                  width: isSelected ? 1.4 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          pkg.name,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: isSelected
                                                ? AppConstants.brandNavy
                                                : AppConstants.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${pkg.formattedSpeed} • ${pkg.formattedPrice}/bln',
                                          style:
                                              AppStyle.tabularNumber.copyWith(
                                            fontSize: 12,
                                            color: AppConstants.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    isSelected
                                        ? Icons.radio_button_checked_rounded
                                        : Icons.radio_button_off_rounded,
                                    color: isSelected
                                        ? AppConstants.brandNavy
                                        : AppConstants.textTertiary,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: isSaving ||
                              activePackages.isEmpty ||
                              selectedPkgName == customer.selectedPackage
                          ? null
                          : () async {
                              setSheetState(() => isSaving = true);
                              final ok =
                                  await _repository.updateCustomerPackage(
                                customer.id,
                                selectedPkgName,
                              );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: ok
                                      ? AppConstants.statusSuccess
                                      : AppConstants.brandRed,
                                  content: Text(
                                    ok
                                        ? 'Paket ${customer.fullName} diperbarui ke $selectedPkgName.'
                                        : 'Gagal memperbarui paket pelanggan.',
                                  ),
                                ),
                              );
                            },
                      child: isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Simpan Perubahan Paket'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _confirmDeleteCustomer(CustomerModel customer) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Hapus Data Pelanggan?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        content: Text(
          'Data pendaftaran atas nama ${customer.fullName} akan dihapus permanen dari sistem.',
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
              final ok = await _repository.deleteCustomer(customer.id);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor:
                      ok ? AppConstants.textPrimary : AppConstants.brandRed,
                  content: Text(
                    ok
                        ? 'Data ${customer.fullName} telah dihapus.'
                        : 'Gagal menghapus data pelanggan.',
                  ),
                ),
              );
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Keluar dari Akun Admin?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        content: const Text(
          'Sesi Admin Dispatcher akan diakhiri dari perangkat ini.',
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
    return AnimatedBuilder(
      animation: _repository,
      builder: (context, _) {
        final all = _repository.customers;
        final waitingCount = all
            .where((c) => c.status == CustomerStatus.menungguJadwal)
            .length;
        final completedCount =
            all.where((c) => c.status == CustomerStatus.selesai).length;
        final filtered = _filteredCustomers;

        return Scaffold(
          backgroundColor: AppConstants.canvasBackground,
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                Image.asset(
                  'assets/images/logo_mimedia.png',
                  height: 30,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Admin Dispatcher',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      Text(
                        'Registrasi & Manajemen Paket',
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
              IconButton(
                tooltip: 'Kelola Paket Internet',
                icon: const Icon(
                  Icons.inventory_2_outlined,
                  size: 20,
                  color: AppConstants.brandNavy,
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
                tooltip: 'Pengaturan Server',
                icon: const Icon(
                  Icons.tune_rounded,
                  size: 20,
                  color: AppConstants.textSecondary,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: IconButton(
                  tooltip: 'Keluar',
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
              // Panel Ringkasan KPI + Pencarian + Filter Status
              Container(
                color: AppConstants.surfacePrimary,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Column(
                  children: [
                    // 3 Kartu Ringkasan KPI
                    Row(
                      children: [
                        Expanded(
                          child: _buildKpiTile(
                            label: 'Total Pendaftar',
                            value: '${all.length}',
                            accentColor: AppConstants.brandNavy,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildKpiTile(
                            label: 'Antrean Jadwal',
                            value: '$waitingCount',
                            accentColor: AppConstants.statusWarning,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildKpiTile(
                            label: 'Aktif / Selesai',
                            value: '$completedCount',
                            accentColor: AppConstants.statusSuccess,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Bar Pencarian + Tombol Kelola Paket Cepat
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (val) =>
                                setState(() => _searchQuery = val.trim()),
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppConstants.textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Cari nama, alamat, atau paket...',
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 19,
                                color: AppConstants.textSecondary,
                              ),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 17,
                                        color: AppConstants.textSecondary,
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 42,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const PackageManagementScreen(),
                                ),
                              );
                            },
                            icon: const Icon(Icons.wifi_tethering_rounded,
                                size: 17),
                            label: const Text('Paket'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Chip Filter Status Horizontal
                    SizedBox(
                      height: 32,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _buildFilterChip(label: 'Semua', status: null),
                          const SizedBox(width: 6),
                          ...CustomerStatus.values.map(
                            (st) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _buildFilterChip(
                                label: st.label,
                                status: st,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Daftar Pelanggan
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                  color: AppConstants.surfacePrimary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppConstants.hairlineBorder,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.people_outline_rounded,
                                  size: 25,
                                  color: AppConstants.textTertiary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Belum Ada Data Pelanggan',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppConstants.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Data pendaftar baru dari formulir web akan tampil secara otomatis di sini.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppConstants.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        color: AppConstants.brandNavy,
                        onRefresh: () => _repository.fetchCustomers(),
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, index) =>
                              _buildCustomerCard(filtered[index]),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildKpiTile({
    required String label,
    required String value,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: AppStyle.groupedWell(radius: AppStyle.radiusControl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: AppStyle.tabularNumber.copyWith(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: accentColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppConstants.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required CustomerStatus? status,
  }) {
    final bool isSelected = _selectedStatusFilter == status;
    return GestureDetector(
      onTap: () => setState(() => _selectedStatusFilter = status),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppConstants.brandNavy
              : AppConstants.surfaceSecondary,
          borderRadius: BorderRadius.circular(AppStyle.radiusPill),
          border: Border.all(
            color: isSelected
                ? AppConstants.brandNavy
                : AppConstants.hairlineBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? Colors.white : AppConstants.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildCustomerCard(CustomerModel customer) {
    return Container(
      decoration: AppStyle.card(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Baris 1: Nama + Status Pill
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
          const SizedBox(height: 8),

          // Baris 2: Badge Paket + Nomor HP
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppConstants.brandNavySoft,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  customer.selectedPackage,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppConstants.brandNavy,
                  ),
                ),
              ),
              Text(
                customer.phoneNumber,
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

          // Baris 4: Tim Teknisi (jika sudah dijadwalkan)
          if (customer.assignedTechnician != null &&
              customer.assignedTechnician!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.engineering_outlined,
                  size: 15,
                  color: AppConstants.textTertiary,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'Tim: ${customer.assignedTechnician}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppConstants.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),

          // Baris 5: Aksi Cepat Admin
          Row(
            children: [
              _buildSmallIconAction(
                icon: Icons.chat_bubble_outline_rounded,
                tooltip: 'Hubungi via WhatsApp / Telepon',
                color: AppConstants.statusSuccess,
                onTap: () => _contactCustomer(customer),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: OutlinedButton.icon(
                    onPressed: () => _showChangePackageSheet(customer),
                    icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                    label: const Text('Ubah Paket'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _buildSmallIconAction(
                icon: Icons.delete_outline_rounded,
                tooltip: 'Hapus Pelanggan',
                color: AppConstants.brandRed,
                onTap: () => _confirmDeleteCustomer(customer),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSmallIconAction({
    required IconData icon,
    required String tooltip,
    required Color color,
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
            width: 38,
            height: 38,
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }
}