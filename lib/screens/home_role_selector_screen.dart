import 'package:material_ui/material_ui.dart';
import '../services/auth_service.dart';
import '../utils/constants.dart';
import 'admin/admin_dashboard_screen.dart';
import 'auth/login_screen.dart';
import 'leader/leader_dashboard_screen.dart';
import 'settings_screen.dart';
import 'technician/technician_dashboard_screen.dart';

class HomeRoleSelectorScreen extends StatefulWidget {
  const HomeRoleSelectorScreen({super.key});

  @override
  State<HomeRoleSelectorScreen> createState() => _HomeRoleSelectorScreenState();
}

class _HomeRoleSelectorScreenState extends State<HomeRoleSelectorScreen> {
  String? _selectedTechnician;
  List<String> _technicians = [];
  bool _isLoadingTechnicians = true;

  @override
  void initState() {
    super.initState();
    _loadTechnicians();
  }

  Future<void> _loadTechnicians() async {
    final fetched = await AuthService.fetchAvailableTechnicians();
    if (!mounted) return;
    setState(() {
      _technicians = fetched;
      _selectedTechnician = fetched.isNotEmpty ? fetched.first : null;
      _isLoadingTechnicians = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.canvasBackground,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Baris Atas: Label Perusahaan & Tombol Pengaturan Server
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppConstants.surfacePrimary,
                          borderRadius:
                              BorderRadius.circular(AppStyle.radiusPill),
                          border: Border.all(
                            color: AppConstants.hairlineBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: AppConstants.brandRed,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'FTTH FIELD OPERATIONS',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: AppConstants.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Material(
                        color: AppConstants.surfacePrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppStyle.radiusControl),
                          side: const BorderSide(
                            color: AppConstants.hairlineBorder,
                          ),
                        ),
                        child: InkWell(
                          borderRadius:
                              BorderRadius.circular(AppStyle.radiusControl),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SettingsScreen(),
                              ),
                            );
                          },
                          child: const SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.tune_rounded,
                              size: 19,
                              color: AppConstants.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  // Header Logo Mi-Media
                  Center(
                    child: Column(
                      children: [
                        Image.asset(
                          'assets/images/logo_mimedia.png',
                          height: 66,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Sistem Monitoring & Instalasi Pelanggan',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppConstants.textSecondary,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Tombol Utama Login Akun Karyawan
                  SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.lock_outline_rounded, size: 18),
                      label: const Text('Masuk dengan Akun Karyawan'),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Section Label Ala iOS Grouped List
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'AKSES CEPAT PORTAL INTERNAL',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                  ),

                  // Kartu Grouped List untuk 3 Role
                  Container(
                    decoration: AppStyle.card(radius: AppStyle.radiusCard),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        _buildGroupedRoleRow(
                          title: 'Admin / Dispatcher',
                          subtitle: 'Verifikasi pendaftaran, paket & pembayaran',
                          icon: Icons.admin_panel_settings_outlined,
                          iconBg: AppConstants.brandNavySoft,
                          iconColor: AppConstants.brandNavy,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AdminDashboardScreen(),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1, indent: 60),
                        _buildGroupedRoleRow(
                          title: 'Leader Lapangan',
                          subtitle: 'Penjadwalan teknisi & verifikasi SOP',
                          icon: Icons.fact_check_outlined,
                          iconBg: AppConstants.brandNavySoft,
                          iconColor: AppConstants.brandNavy,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const LeaderDashboardScreen(),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1, indent: 60),
                        _buildGroupedRoleRow(
                          title: 'Teknisi Lapangan',
                          subtitle: 'Navigasi lokasi, input redaman OPM & foto',
                          icon: Icons.engineering_outlined,
                          iconBg: AppConstants.brandRedSoft,
                          iconColor: AppConstants.brandRed,
                          onTap: () {
                            final techName = (_selectedTechnician ?? '').trim();
                            if (techName.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Belum ada akun teknisi terdaftar. Silakan masuk dengan akun karyawan.',
                                  ),
                                ),
                              );
                              return;
                            }
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TechnicianDashboardScreen(
                                  technicianName: techName,
                                ),
                              ),
                            );
                          },
                        ),

                        // Pemilih Teknisi di dalam grup yang sama
                        Container(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                          decoration: const BoxDecoration(
                            color: AppConstants.surfaceSecondary,
                            border: Border(
                              top: BorderSide(
                                color: AppConstants.hairlineBorder,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.engineering_outlined,
                                size: 17,
                                color: AppConstants.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Teknisi Aktif:',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppConstants.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppConstants.surfacePrimary,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: AppConstants.hairlineBorder,
                                    ),
                                  ),
                                  child: _isLoadingTechnicians
                                      ? const Padding(
                                          padding: EdgeInsets.symmetric(
                                            vertical: 4,
                                          ),
                                          child: Text(
                                            'Memuat daftar teknisi...',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppConstants.textSecondary,
                                            ),
                                          ),
                                        )
                                      : _technicians.isEmpty
                                          ? const Padding(
                                              padding: EdgeInsets.symmetric(
                                                vertical: 4,
                                              ),
                                              child: Text(
                                                'Belum ada teknisi terdaftar',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      AppConstants.textSecondary,
                                                ),
                                              ),
                                            )
                                          : DropdownButtonHideUnderline(
                                              child: DropdownButton<String>(
                                                value: _selectedTechnician,
                                                isDense: true,
                                                isExpanded: true,
                                                icon: const Icon(
                                                  Icons.unfold_more_rounded,
                                                  size: 16,
                                                  color: AppConstants
                                                      .textSecondary,
                                                ),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color:
                                                      AppConstants.textPrimary,
                                                ),
                                                items: _technicians.map((tech) {
                                                  return DropdownMenuItem(
                                                    value: tech,
                                                    child: Text(
                                                      tech,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  );
                                                }).toList(),
                                                onChanged: (val) {
                                                  if (val != null) {
                                                    setState(() =>
                                                        _selectedTechnician =
                                                            val);
                                                  }
                                                },
                                              ),
                                            ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Footer Sinkronisasi
                  const Text(
                    'Terhubung otomatis dengan formulir pendaftaran resmi\nPT. Mitra Media Data',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.45,
                      color: AppConstants.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGroupedRoleRow({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppConstants.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppConstants.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}