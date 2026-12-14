import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/customer_model.dart';
import '../../models/user_model.dart';
import '../../services/app_branding_service.dart';
import '../../services/auth_service.dart';
import '../../services/customer_repository.dart';
import '../../services/update_service.dart';
import '../../utils/constants.dart';
import '../auth/change_password_dialog.dart';
import '../auth/login_screen.dart';
import '../notification_center_screen.dart';
import '../settings_screen.dart';
import 'package_management_screen.dart';
import 'poster_management_screen.dart';
import 'stab_document_screen.dart';
import 'user_management_screen.dart';

enum _AdminCustomerFilter {
  semua('Semua'),
  menungguAcc('Menunggu ACC'),
  menungguJadwal('Menunggu Jadwal'),
  dijadwalkan('Dijadwalkan'),
  progresInstalasi('Progres Instalasi'),
  menungguVerifikasi('Verifikasi Laporan'),
  belumBayar('Belum Bayar'),
  selesai('Selesai');

  final String label;
  const _AdminCustomerFilter(this.label);
}

class _NoScrollbarScrollBehavior extends MaterialScrollBehavior {
  const _NoScrollbarScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final CustomerRepository _repository = CustomerRepository();
  final AuthService _authService = AuthService();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _homeSearchController = TextEditingController();
  final ScrollController _chipScrollController = ScrollController();

late final PageController _pageController;
  late final Future<String> _versionFuture;
  final List<_AdminCustomerFilter> _filterTabs = _AdminCustomerFilter.values;

  int _bottomNavIndex = 0;
  int _currentTabIndex = 0;
  String _searchQuery = '';
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _versionFuture = UpdateService.getCurrentVersion();
    _repository.fetchCustomers();
    _repository.fetchPackages();
    _repository.startAutoRefresh();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _chipScrollController.dispose();
    _searchController.dispose();
    _homeSearchController.dispose();
    _repository.stopAutoRefresh();
    super.dispose();
  }

  void _onTabSelected(int index) {
    if (_currentTabIndex == index) return;
    setState(() => _currentTabIndex = index);
    _scrollChipToIndex(index);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _openCustomersWithFilter(
    _AdminCustomerFilter filter, {
    String? initialSearch,
  }) {
    final targetIndex = _filterTabs.indexOf(filter);
    final resolvedIndex = targetIndex < 0 ? 0 : targetIndex;
    setState(() {
      _bottomNavIndex = 1;
      _currentTabIndex = resolvedIndex;
      if (initialSearch != null) {
        _searchQuery = initialSearch.trim();
        _searchController.text = initialSearch.trim();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollChipToIndex(resolvedIndex);
      if (_pageController.hasClients) {
        _pageController.jumpToPage(resolvedIndex);
      }
    });
  }

  void _scrollChipToIndex(int index) {
    if (!_chipScrollController.hasClients) return;
    final targetOffset = (index * 110.0 - 60.0).clamp(
      0.0,
      _chipScrollController.position.maxScrollExtent,
    );
    _chipScrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  }

  List<CustomerModel> _customersForFilter(_AdminCustomerFilter filter) {
    return _repository.customers.where((c) {
      switch (filter) {
        case _AdminCustomerFilter.semua:
          break;
        case _AdminCustomerFilter.menungguAcc:
          if (c.status != CustomerStatus.menungguJadwal ||
              c.isPackageVerified) {
            return false;
          }
          break;
        case _AdminCustomerFilter.menungguJadwal:
          if (c.status != CustomerStatus.menungguJadwal) return false;
          break;
        case _AdminCustomerFilter.dijadwalkan:
          if (c.status != CustomerStatus.dijadwalkan) return false;
          break;
        case _AdminCustomerFilter.progresInstalasi:
          if (c.status != CustomerStatus.progresInstalasi) return false;
          break;
        case _AdminCustomerFilter.menungguVerifikasi:
          if (c.status != CustomerStatus.menungguVerifikasi) return false;
          break;
        case _AdminCustomerFilter.belumBayar:
          if (c.status != CustomerStatus.selesai ||
              c.paymentStatus == PaymentStatus.sudahBayar) {
            return false;
          }
          break;
        case _AdminCustomerFilter.selesai:
          if (c.status != CustomerStatus.selesai) return false;
          break;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchName = c.fullName.toLowerCase().contains(q);
        final matchReg = c.registrationCode.toLowerCase().contains(q);
        final matchPhone = c.phoneNumber.toLowerCase().contains(q);
        final matchAddress = c.address.toLowerCase().contains(q);
        final matchPkg = c.selectedPackage.toLowerCase().contains(q);
        return matchName || matchReg || matchPhone || matchAddress || matchPkg;
      }
      return true;
    }).toList();
  }

  Future<void> _syncServerData() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    await Future.wait([
      _repository.fetchCustomers(),
      _repository.fetchPackages(),
    ]);
    if (!mounted) return;
    setState(() => _isSyncing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppConstants.statusSuccess,
        content: Text('Data pelanggan & paket berhasil disinkronkan.'),
      ),
    );
  }

void _showAboutAppDialog() {
    final branding = AppBrandingService();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const AppBrandLogo(height: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                branding.appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              AppConstants.companyName,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppConstants.brandNavy,
              ),
            ),
            const SizedBox(height: 4),
            FutureBuilder<String>(
              future: _versionFuture,
              builder: (context, snapshot) {
                final version = snapshot.data ?? '...';
                return Text(
                  'Sistem Operasional & Monitoring Instalasi FTTH\nVersi $version',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppConstants.textSecondary,
                    height: 1.4,
                  ),
                );
              },
            ),
            if (branding.officeAddress.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                branding.officeAddress,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppConstants.textSecondary,
                ),
              ),
            ],
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _showStabCustomerPickerSheet({required bool openPdf}) {
    final searchCtrl = TextEditingController();
    String query = '';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = _repository.customers.where((c) {
              final q = query.trim().toLowerCase();
              if (q.isEmpty) return true;
              return c.fullName.toLowerCase().contains(q) ||
                  c.registrationCode.toLowerCase().contains(q) ||
                  c.address.toLowerCase().contains(q);
            }).toList();

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 12,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.72,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: AppConstants.hairlineBorderStrong,
                          borderRadius:
                              BorderRadius.circular(AppStyle.radiusPill),
                        ),
                      ),
                    ),
                    Text(
                      openPdf
                          ? 'Pilih Pelanggan — PDF STAB'
                          : 'Pilih Pelanggan — Form STAB',
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      openPdf
                          ? 'Pilih pelanggan untuk membuka pratinjau & cetak dokumen PDF STAB.'
                          : 'Pilih pelanggan untuk mengisi atau mengubah Berita Acara Serah Terima (STAB).',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: searchCtrl,
                      onChanged: (v) => setSheetState(() => query = v),
                      decoration: InputDecoration(
                        hintText: 'Cari nama, no. reg, atau alamat...',
                        isDense: true,
                        prefixIcon: const Icon(Icons.search_rounded, size: 19),
                        suffixIcon: query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 17),
                                onPressed: () {
                                  searchCtrl.clear();
                                  setSheetState(() => query = '');
                                },
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (filtered.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            'Belum ada data pelanggan yang cocok.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppConstants.textSecondary,
                            ),
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, index) {
                            final c = filtered[index];
                            return InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                Navigator.pop(ctx);
                                if (openPdf) {
                                  StabPdfPreviewScreen.openForCustomer(
                                    context,
                                    c,
                                  );
                                } else {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          StabDocumentScreen(customer: c),
                                    ),
                                  );
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: AppStyle.groupedWell(),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: openPdf
                                            ? AppConstants.brandRedSoft
                                            : AppConstants.brandNavySoft,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        openPdf
                                            ? Icons.picture_as_pdf_outlined
                                            : Icons.description_outlined,
                                        size: 18,
                                        color: openPdf
                                            ? AppConstants.brandRed
                                            : AppConstants.brandNavy,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            c.fullName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppConstants.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            '${c.selectedPackage}${c.registrationCode.isNotEmpty ? ' • ${c.registrationCode}' : ''}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppConstants.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: AppConstants.textTertiary,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(searchCtrl.dispose);
  }

Future<void> _contactCustomer(CustomerModel customer) async {
    String digits = customer.phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nomor telepon pelanggan tidak valid.')),
        );
      }
      return;
    }
    if (digits.startsWith('0')) {
      digits = '62${digits.substring(1)}';
    }
    final message = Uri.encodeComponent(
      'Halo ${customer.fullName}, kami dari Admin ${AppBrandingService().appName} ingin mengonfirmasi pendaftaran paket ${customer.selectedPackage} Anda.',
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

  void _showApprovalSheet(CustomerModel customer) {
    final activePackages = _repository.packages
        .where((p) => p.isActive)
        .toList();
    String selectedPkgId = customer.selectedPackageId;
    String selectedPkgName = customer.selectedPackage;
    int selectedPkgPrice = customer.packagePrice;
    for (final p in activePackages) {
      if (p.id == selectedPkgId || p.name == selectedPkgName) {
        selectedPkgId = p.id;
        selectedPkgName = p.name;
        selectedPkgPrice = p.price;
        break;
      }
    }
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
              child: SingleChildScrollView(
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
                          borderRadius: BorderRadius.circular(
                            AppStyle.radiusPill,
                          ),
                        ),
                      ),
                    ),
                    const Text(
                      'ACC Request Pendaftaran Web',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${customer.fullName} • ${customer.registrationCode.isNotEmpty ? customer.registrationCode : customer.phoneNumber}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: AppStyle.groupedWell(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Alamat Pemasangan',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppConstants.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            customer.address,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.35,
                              color: AppConstants.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Pilih / Ganti Paket Sebelum ACC',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (activePackages.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: AppStyle.groupedWell(),
                        child: Text(
                          'Paket dipilih: $selectedPkgName (Rp $selectedPkgPrice)',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppConstants.textPrimary,
                          ),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 240),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: activePackages.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, index) {
                            final pkg = activePackages[index];
                            final isSelected =
                                selectedPkgId == pkg.id ||
                                selectedPkgName == pkg.name;
                            return InkWell(
                              borderRadius: BorderRadius.circular(
                                AppStyle.radiusControl,
                              ),
                              onTap: isSaving
                                  ? null
                                  : () => setSheetState(() {
                                      selectedPkgId = pkg.id;
                                      selectedPkgName = pkg.name;
                                      selectedPkgPrice = pkg.price;
                                    }),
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
                                            style: AppStyle.tabularNumber
                                                .copyWith(
                                                  fontSize: 12,
                                                  color: AppConstants
                                                      .textSecondary,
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
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppConstants.brandRed,
                                side: BorderSide(
                                  color: AppConstants.brandRed.withValues(
                                    alpha: 0.5,
                                  ),
                                ),
                              ),
                              onPressed: isSaving
                                  ? null
                                  : () {
                                      Navigator.pop(ctx);
                                      _confirmRejectCustomer(customer);
                                    },
                              icon: const Icon(Icons.close_rounded, size: 18),
                              label: const Text('Tolak'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppConstants.statusSuccess,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: isSaving
                                  ? null
                                  : () async {
                                      setSheetState(() => isSaving = true);
                                      final ok = await _repository
                                          .verifyPackageAndPayment(
                                            customerId: customer.id,
                                            isPackageVerified: true,
                                            paymentStatus:
                                                customer.paymentStatus,
                                            updatedPackageId:
                                                selectedPkgId.isNotEmpty
                                                ? selectedPkgId
                                                : null,
                                          );
                                      if (!ctx.mounted) return;
                                      Navigator.pop(ctx);
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          backgroundColor: ok
                                              ? AppConstants.statusSuccess
                                              : AppConstants.brandRed,
                                          content: Text(
                                            ok
                                                ? '${customer.fullName} ($selectedPkgName) di-ACC & diteruskan ke Leader.'
                                                : 'Gagal memproses ACC pendaftaran.',
                                          ),
                                        ),
                                      );
                                    },
                              icon: isSaving
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.check_circle_outline_rounded,
                                      size: 18,
                                    ),
                              label: Text(
                                isSaving
                                    ? 'Memproses...'
                                    : 'ACC & Kirim Leader',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showPaymentAndPackageSheet(CustomerModel customer) {
    final activePackages = _repository.packages
        .where((p) => p.isActive)
        .toList();

    String selectedPkgId = customer.selectedPackageId;
    String selectedPkgName = customer.selectedPackage;
    int selectedPkgPrice = customer.packagePrice;

    for (final p in activePackages) {
      if (p.id == selectedPkgId || p.name == selectedPkgName) {
        selectedPkgId = p.id;
        selectedPkgName = p.name;
        selectedPkgPrice = p.price;
        break;
      }
    }

    PaymentStatus paymentStatus = customer.paymentStatus;

    const String otherOption = 'Lainnya (Isi Sendiri)';
    const paymentMethods = [
      'Transfer Bank BCA',
      'Transfer Bank Mandiri',
      'Transfer Bank BRI',
      'Transfer Bank BNI',
      'Transfer Bank BSI',
      'Transfer Bank CIMB Niaga',
      'QRIS (Semua E-Wallet & M-Banking)',
      'E-Wallet (GoPay / OVO / DANA / ShopeePay)',
      'Tunai via Teknisi / Kantor',
      otherOption,
    ];

    final existingMethod = customer.paymentMethod?.trim() ?? '';
    String selectedMethod;
    final TextEditingController customMethodController =
        TextEditingController();

    if (existingMethod.isNotEmpty && paymentMethods.contains(existingMethod)) {
      selectedMethod = existingMethod;
    } else if (existingMethod.isNotEmpty) {
      selectedMethod = otherOption;
      customMethodController.text = existingMethod;
    } else {
      selectedMethod = paymentMethods.first;
    }

    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final isPaid = paymentStatus == PaymentStatus.sudahBayar;
            final isOtherSelected = selectedMethod == otherOption;

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 12,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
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
                          borderRadius: BorderRadius.circular(
                            AppStyle.radiusPill,
                          ),
                        ),
                      ),
                    ),
                    const Text(
                      'Pembayaran & Paket Akhir',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${customer.fullName} • ${customer.registrationCode.isNotEmpty ? customer.registrationCode : customer.phoneNumber}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 1. Status Pembayaran
                    const Text(
                      'Status Pembayaran',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(
                              AppStyle.radiusControl,
                            ),
                            onTap: isSaving
                                ? null
                                : () => setSheetState(
                                    () => paymentStatus =
                                        PaymentStatus.belumBayar,
                                  ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: !isPaid
                                    ? AppConstants.statusWarningBg
                                    : AppConstants.surfaceSecondary,
                                borderRadius: BorderRadius.circular(
                                  AppStyle.radiusControl,
                                ),
                                border: Border.all(
                                  color: !isPaid
                                      ? AppConstants.statusWarning
                                      : AppConstants.hairlineBorder,
                                  width: !isPaid ? 1.4 : 1.0,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'Belum Bayar',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: !isPaid
                                        ? AppConstants.statusWarning
                                        : AppConstants.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(
                              AppStyle.radiusControl,
                            ),
                            onTap: isSaving
                                ? null
                                : () => setSheetState(
                                    () => paymentStatus =
                                        PaymentStatus.sudahBayar,
                                  ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: isPaid
                                    ? AppConstants.statusSuccessBg
                                    : AppConstants.surfaceSecondary,
                                borderRadius: BorderRadius.circular(
                                  AppStyle.radiusControl,
                                ),
                                border: Border.all(
                                  color: isPaid
                                      ? AppConstants.statusSuccess
                                      : AppConstants.hairlineBorder,
                                  width: isPaid ? 1.4 : 1.0,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'Sudah Bayar / Lunas',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: isPaid
                                        ? AppConstants.statusSuccess
                                        : AppConstants.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // 2. Metode Pembayaran (Muncul jika Lunas)
                    if (isPaid) ...[
                      const SizedBox(height: 14),
                      const Text(
                        'Metode Pembayaran',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: selectedMethod,
                        isExpanded: true,
                        items: paymentMethods
                            .map(
                              (m) => DropdownMenuItem(
                                value: m,
                                child: Text(
                                  m,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: isSaving
                            ? null
                            : (val) {
                                if (val != null) {
                                  setSheetState(() => selectedMethod = val);
                                }
                              },
                      ),
                      if (isOtherSelected) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: customMethodController,
                          enabled: !isSaving,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppConstants.textPrimary,
                          ),
                          decoration: const InputDecoration(
                            hintText:
                                'Tulis metode pembayaran (cth: Bank Danamon / SeaBank)',
                            prefixIcon: Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: AppConstants.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],

                    const SizedBox(height: 16),

                    // 3. Ubah Paket di dalam Sheet (sama seperti ACC awal)
                    const Text(
                      'Ubah Paket Layanan (Opsional)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (activePackages.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: AppStyle.groupedWell(),
                        child: Text(
                          'Paket saat ini: $selectedPkgName (Rp $selectedPkgPrice)',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppConstants.textPrimary,
                          ),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 200),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: activePackages.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, index) {
                            final pkg = activePackages[index];
                            final isSelected =
                                selectedPkgId == pkg.id ||
                                selectedPkgName == pkg.name;
                            return InkWell(
                              borderRadius: BorderRadius.circular(
                                AppStyle.radiusControl,
                              ),
                              onTap: isSaving
                                  ? null
                                  : () => setSheetState(() {
                                      selectedPkgId = pkg.id;
                                      selectedPkgName = pkg.name;
                                      selectedPkgPrice = pkg.price;
                                    }),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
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
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: isSelected
                                                  ? AppConstants.brandNavy
                                                  : AppConstants.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${pkg.formattedSpeed} • ${pkg.formattedPrice}/bln',
                                            style: AppStyle.tabularNumber
                                                .copyWith(
                                                  fontSize: 12,
                                                  color: AppConstants
                                                      .textSecondary,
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

                    // Tombol Simpan
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isPaid
                              ? AppConstants.statusSuccess
                              : AppConstants.brandNavy,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: isSaving
                            ? null
                            : () async {
                                String? finalPaymentMethod;
                                if (isPaid) {
                                  if (isOtherSelected) {
                                    final customText = customMethodController
                                        .text
                                        .trim();
                                    if (customText.isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          backgroundColor:
                                              AppConstants.statusWarning,
                                          content: Text(
                                            'Mohon isi metode pembayaran terlebih dahulu.',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    finalPaymentMethod = customText;
                                  } else {
                                    finalPaymentMethod = selectedMethod;
                                  }
                                }

                                setSheetState(() => isSaving = true);
                                final ok = await _repository
                                    .verifyPackageAndPayment(
                                      customerId: customer.id,
                                      isPackageVerified: true,
                                      paymentStatus: paymentStatus,
                                      paymentMethod: finalPaymentMethod,
                                      updatedPackageId: selectedPkgId.isNotEmpty
                                          ? selectedPkgId
                                          : null,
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
                                          ? (isPaid
                                                ? '${customer.fullName} ditandai LUNAS ($finalPaymentMethod) & tersinkron ke website.'
                                                : 'Status pembayaran & paket ${customer.fullName} diperbarui.')
                                          : 'Gagal menyimpan status pembayaran.',
                                    ),
                                  ),
                                );
                              },
                        icon: isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_rounded, size: 18),
                        label: Text(
                          isSaving
                              ? 'Menyimpan...'
                              : isPaid
                              ? 'Simpan & Tandai Lunas'
                              : 'Simpan Perubahan',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() => customMethodController.dispose());
  }

  void _confirmRejectCustomer(CustomerModel customer) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Tolak Request Pendaftaran?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        content: Text(
          'Request pendaftaran atas nama ${customer.fullName} akan ditolak dan dihapus dari antrean.',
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
                  backgroundColor: ok
                      ? AppConstants.textPrimary
                      : AppConstants.brandRed,
                  content: Text(
                    ok
                        ? 'Request ${customer.fullName} ditolak dan dihapus.'
                        : 'Gagal menolak request pelanggan.',
                  ),
                ),
              );
            },
            child: const Text('Tolak'),
          ),
        ],
      ),
    );
  }

  void _showChangePackageSheet(CustomerModel customer) {
    final activePackages = _repository.packages
        .where((p) => p.isActive)
        .toList();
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
                        borderRadius: BorderRadius.circular(
                          AppStyle.radiusPill,
                        ),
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
                        'Belum ada daftar paket aktif. Tambahkan paket di menu Custom Paket Internet terlebih dahulu.',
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
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, index) {
                          final pkg = activePackages[index];
                          final isSelected = selectedPkgName == pkg.name;
                          return InkWell(
                            borderRadius: BorderRadius.circular(
                              AppStyle.radiusControl,
                            ),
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
                                          style: AppStyle.tabularNumber
                                              .copyWith(
                                                fontSize: 12,
                                                color:
                                                    AppConstants.textSecondary,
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
                      onPressed:
                          isSaving ||
                              activePackages.isEmpty ||
                              selectedPkgName == customer.selectedPackage
                          ? null
                          : () async {
                              setSheetState(() => isSaving = true);
                              final selectedPkg = activePackages
                                  .where((p) => p.name == selectedPkgName)
                                  .firstOrNull;
                              final ok = selectedPkg != null
                                  ? await _repository.updateCustomerPackage(
                                      customer.id,
                                      selectedPkg.id,
                                    )
                                  : false;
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
          'Data pendaftaran atas nama ${customer.fullName} akan ditolak/diarsipkan dari antrean.',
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
                  backgroundColor: ok
                      ? AppConstants.textPrimary
                      : AppConstants.brandRed,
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
          style: TextStyle(fontSize: 13, color: AppConstants.textSecondary),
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

  String _adminInitials() {
    final name = (_authService.currentUser?.fullName ?? 'Admin').trim();
    if (name.isEmpty) return 'AD';
    final parts = name.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
  }

  String _shortMonth(int month) {
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MEI',
      'JUN',
      'JUL',
      'AGU',
      'SEP',
      'OKT',
      'NOV',
      'DES',
    ];
    return months[(month - 1).clamp(0, 11)];
  }

  String _shortWeekday(int weekday) {
    const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    return days[(weekday - 1).clamp(0, 6)];
  }

 Widget _buildAdminDrawer() {
    final user = _authService.currentUser;
    final displayName =
        (user?.fullName.trim().isNotEmpty ?? false) ? user!.fullName : 'Admin';
    final username =
        (user?.username.trim().isNotEmpty ?? false) ? user!.username : 'admin';

    return Drawer(
      backgroundColor: AppConstants.surfacePrimary,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      child: Column(
        children: [
          // Header Drawer: Tombol Kembali + Logo Transparan Utuh + Kartu Profil Admin
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFFFFFF),
                  Color(0xFFF5F7FE),
                  Color(0xFFE8ECFA),
                ],
              ),
              border: Border(
                bottom: BorderSide(color: AppConstants.hairlineBorder),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Material(
                          color: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(
                              color: AppConstants.hairlineBorder,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => Navigator.pop(context),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.chevron_left_rounded,
                                    size: 18,
                                    color: AppConstants.brandNavy,
                                  ),
                                  SizedBox(width: 2),
                                  Text(
                                    'Kembali',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppConstants.brandNavy,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Flexible(
                          child: AppBrandLogo(height: 30),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Kartu Profil Admin (Brand Navy + Aksen Merah Halus)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppConstants.brandNavyDark,
                            AppConstants.brandNavy,
                            Color(0xFF2A30A3),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.55),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _adminInitials(),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '@$username • Admin Dispatcher',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white.withValues(alpha: 0.82),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Row(
                                  children: [
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF4ADE80),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    const Text(
                                      'Server Terhubung',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFFBBF7D0),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Menu Sidebar (Khusus Sinkronisasi, Keamanan Akun & Info — Nol Duplikasi dari Home & Navbar)
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(6, 4, 6, 6),
                  child: Text(
                    'SINKRONISASI',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: AppConstants.textTertiary,
                    ),
                  ),
                ),
                _buildDrawerItem(
                  icon: Icons.sync_rounded,
                  iconBg: AppConstants.brandNavySoft,
                  iconColor: AppConstants.brandNavy,
                  title: _isSyncing ? 'Menyinkronkan...' : 'Sinkronkan Data',
                  subtitle: 'Auto-refresh aktif • Muat ulang server',
                  onTap: () {
                    Navigator.pop(context);
                    _syncServerData();
                  },
                ),
                const SizedBox(height: 14),
                const Padding(
                  padding: EdgeInsets.fromLTRB(6, 4, 6, 6),
                  child: Text(
                    'KEAMANAN AKUN',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: AppConstants.textTertiary,
                    ),
                  ),
                ),
                _buildDrawerItem(
                  icon: Icons.lock_reset_rounded,
                  iconBg: AppConstants.brandNavySoft,
                  iconColor: AppConstants.brandNavy,
                  title: 'Ganti Kata Sandi',
                  subtitle: 'Perbarui password akun Admin',
                  showChevron: true,
                  onTap: () {
                    Navigator.pop(context);
                    ChangePasswordDialog.show(context);
                  },
                ),
                const SizedBox(height: 14),
                const Padding(
                  padding: EdgeInsets.fromLTRB(6, 4, 6, 6),
                  child: Text(
                    'INFORMASI',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: AppConstants.textTertiary,
                    ),
                  ),
                ),
                ListenableBuilder(
                  listenable: AppBrandingService(),
                  builder: (context, _) => FutureBuilder<String>(
                    future: _versionFuture,
                    builder: (context, snapshot) {
                      final version = snapshot.data ?? '...';
                      return _buildDrawerItem(
                        icon: Icons.info_outline_rounded,
                        iconBg: const Color(0xFFF3F4F6),
                        iconColor: const Color(0xFF374151),
                        title: 'Tentang ${AppBrandingService().appName}',
                        subtitle: '${AppConstants.companyName} • v$version',
                        showChevron: true,
                        onTap: () {
                          Navigator.pop(context);
                          _showAboutAppDialog();
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // Footer: Keluar dari Akun
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppConstants.hairlineBorder),
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppConstants.brandRedSoft,
                    foregroundColor: AppConstants.brandRed,
                    side: BorderSide(
                      color: AppConstants.brandRed.withValues(alpha: 0.25),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _confirmLogout();
                    });
                  },
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text(
                    'Keluar dari Akun',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool showChevron = false,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 19, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppConstants.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (showChevron)
              const Icon(
                Icons.chevron_right_rounded,
                size: 19,
                color: AppConstants.textTertiary,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeTab(
    List<CustomerModel> all, {
    required VoidCallback onOpenDrawer,
  }) {
    final needsAccList = all
        .where(
          (c) =>
              c.status == CustomerStatus.menungguJadwal && !c.isPackageVerified,
        )
        .toList();
    final unpaidList = all
        .where(
          (c) =>
              c.status == CustomerStatus.selesai &&
              c.paymentStatus != PaymentStatus.sudahBayar,
        )
        .toList();
    final paidActiveCount = all
        .where(
          (c) =>
              c.status == CustomerStatus.selesai &&
              c.paymentStatus == PaymentStatus.sudahBayar,
        )
        .length;
    final urgentList = <CustomerModel>[
      ...needsAccList,
      ...unpaidList,
    ].take(3).toList();

    final adminName = (_authService.currentUser?.fullName.trim().isNotEmpty ??
            false)
        ? _authService.currentUser!.fullName.trim()
        : 'Admin';

    return RefreshIndicator(
      color: AppConstants.brandNavy,
      onRefresh: () => Future.wait([
        _repository.fetchCustomers(),
        _repository.fetchPackages(),
      ]),
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          // Header Terang Nuansa Logo Mi-Media + Floating Search Bar
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFFFFFFF),
                      Color(0xFFF4F6FE),
                      Color(0xFFE3E8FA),
                    ],
                  ),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(28),
                  ),
                  border: Border(
                    bottom: BorderSide(
                      color: AppConstants.brandNavy.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 44),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Baris Atas: Tombol Sidebar + Logo Transparan Utuh + Lonceng Notif + Avatar
                        Row(
                          children: [
                            Material(
                              color: Colors.white.withValues(alpha: 0.92),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: AppConstants.brandNavy
                                      .withValues(alpha: 0.12),
                                ),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: onOpenDrawer,
                                child: const SizedBox(
                                  width: 38,
                                  height: 38,
                                  child: Icon(
                                    Icons.menu_rounded,
                                    size: 20,
                                    color: AppConstants.brandNavy,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: AppBrandLogo(height: 34),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.92),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppConstants.brandNavy
                                      .withValues(alpha: 0.12),
                                ),
                              ),
                              child: NotificationBellButton(
                                role: UserRole.admin,
                                onRefreshRequested: () =>
                                    _repository.fetchCustomers(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: onOpenDrawer,
                              child: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AppConstants.brandNavy,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppConstants.brandNavy
                                          .withValues(alpha: 0.2),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  _adminInitials(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Sapaan Admin
                        Row(
                          children: [
                            const Text(
                              'Admin Dispatcher',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: AppConstants.brandNavy,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppConstants.brandRed,
                                borderRadius: BorderRadius.circular(
                                  AppStyle.radiusPill,
                                ),
                              ),
                              child: const Text(
                                'FTTH OPS',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Halo, $adminName 👋 • Kelola operasional hari ini',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppConstants.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Floating Search Bar
              Positioned(
                left: 16,
                right: 16,
                bottom: -22,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppConstants.brandNavy.withValues(alpha: 0.14),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppConstants.brandNavy.withValues(alpha: 0.08),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _homeSearchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (val) {
                      final q = val.trim();
                      _homeSearchController.clear();
                      _openCustomersWithFilter(
                        _AdminCustomerFilter.semua,
                        initialSearch: q,
                      );
                    },
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppConstants.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Cari pelanggan, no. reg, alamat, paket...',
                      hintStyle: const TextStyle(
                        fontSize: 12.5,
                        color: AppConstants.textTertiary,
                      ),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: AppConstants.brandNavy,
                      ),
                      suffixIcon: IconButton(
                        tooltip: 'Cari',
                        icon: const Icon(
                          Icons.arrow_forward_rounded,
                          size: 18,
                          color: AppConstants.brandNavy,
                        ),
                        onPressed: () {
                          final q = _homeSearchController.text.trim();
                          _homeSearchController.clear();
                          _openCustomersWithFilter(
                            _AdminCustomerFilter.semua,
                            initialSearch: q,
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 36),

          // 3 Kartu KPI Ringkas
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _buildKpiTile(
                    label: 'Total Pendaftar',
                    value: '${all.length}',
                    accentColor: AppConstants.brandNavy,
                    onTap: () =>
                        _openCustomersWithFilter(_AdminCustomerFilter.semua),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildKpiTile(
                    label: 'Menunggu ACC',
                    value: '${needsAccList.length}',
                    accentColor: AppConstants.brandRed,
                    onTap: () => _openCustomersWithFilter(
                      _AdminCustomerFilter.menungguAcc,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildKpiTile(
                    label: 'Aktif / Lunas',
                    value: '$paidActiveCount',
                    accentColor: AppConstants.statusSuccess,
                    onTap: () =>
                        _openCustomersWithFilter(_AdminCustomerFilter.selesai),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Section Akses Cepat (6 Kartu 3x2 — Nol Duplikasi dengan Navbar & Notif)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 16,
                      decoration: BoxDecoration(
                        color: AppConstants.brandRed,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Akses Cepat',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                    ),
                    const Text(
                      'Konten & Aksi',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.96,
                  children: [
                    _buildQuickTile(
                      title: 'Antrean ACC',
                      subtitle: 'Verifikasi web',
                      icon: Icons.verified_outlined,
                      bgColor: const Color(0xFFFEF2F2),
                      iconBg: AppConstants.brandRed,
                      badgeText: needsAccList.isNotEmpty
                          ? '${needsAccList.length} BARU'
                          : null,
                      badgeBg: AppConstants.brandRed,
                      onTap: () => _openCustomersWithFilter(
                        _AdminCustomerFilter.menungguAcc,
                      ),
                    ),
                    _buildQuickTile(
                      title: 'Pembayaran',
                      subtitle: 'Tagihan & lunas',
                      icon: Icons.payments_outlined,
                      bgColor: const Color(0xFFECFDF5),
                      iconBg: AppConstants.statusSuccess,
                      badgeText: unpaidList.isNotEmpty
                          ? '${unpaidList.length}'
                          : null,
                      badgeBg: AppConstants.statusSuccess,
                      onTap: () => _openCustomersWithFilter(
                        _AdminCustomerFilter.belumBayar,
                      ),
                    ),
                    _buildQuickTile(
                      title: 'Paket WiFi',
                      subtitle: 'Harga & speed',
                      icon: Icons.wifi_tethering_rounded,
                      bgColor: AppConstants.brandNavySoft,
                      iconBg: AppConstants.brandNavy,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const PackageManagementScreen(),
                        ),
                      ),
                    ),
                    _buildQuickTile(
                      title: 'Poster Promo',
                      subtitle: 'Brosur website',
                      icon: Icons.campaign_outlined,
                      bgColor: const Color(0xFFFFF1F2),
                      iconBg: const Color(0xFFBE123C),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const PosterManagementScreen(),
                        ),
                      ),
                    ),
                    _buildQuickTile(
                      title: 'Form STAB',
                      subtitle: 'Isi berita acara',
                      icon: Icons.edit_document,
                      bgColor: const Color(0xFFEFF6FF),
                      iconBg: const Color(0xFF1D4ED8),
                      onTap: () => _showStabCustomerPickerSheet(openPdf: false),
                    ),
                    _buildQuickTile(
                      title: 'PDF STAB',
                      subtitle: 'Preview & cetak',
                      icon: Icons.picture_as_pdf_outlined,
                      bgColor: const Color(0xFFFEF2F2),
                      iconBg: AppConstants.brandRed,
                      onTap: () => _showStabCustomerPickerSheet(openPdf: true),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Section Antrean Perlu Tindakan
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 16,
                      decoration: BoxDecoration(
                        color: AppConstants.brandNavy,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Antrean Perlu Tindakan',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () =>
                          _openCustomersWithFilter(_AdminCustomerFilter.semua),
                      child: const Text(
                        'Lihat Semua',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: AppStyle.card(),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      if (urgentList.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 24,
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.check_circle_outline_rounded,
                                size: 30,
                                color: AppConstants.statusSuccess,
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Semua Antrean Sudah Ditangani',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppConstants.textPrimary,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Tidak ada pendaftaran menunggu ACC atau tagihan belum lunas saat ini.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppConstants.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ...List.generate(urgentList.length, (i) {
                          final c = urgentList[i];
                          final isAcc =
                              c.status == CustomerStatus.menungguJadwal &&
                              !c.isPackageVerified;
                          final badgeBg = isAcc
                              ? AppConstants.statusWarningBg
                              : AppConstants.brandNavySoft;
                          final badgeColor = isAcc
                              ? AppConstants.statusWarning
                              : AppConstants.brandNavy;
                          final dt = c.createdAt.toLocal();

                          return Column(
                            children: [
                              InkWell(
                                onTap: () {
                                  if (isAcc) {
                                    _showApprovalSheet(c);
                                  } else {
                                    _showPaymentAndPackageSheet(c);
                                  }
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 48,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: badgeBg,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Column(
                                          children: [
                                            Text(
                                              _shortMonth(dt.month),
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                                color: badgeColor,
                                              ),
                                            ),
                                            Text(
                                              dt.day
                                                  .toString()
                                                  .padLeft(2, '0'),
                                              style: AppStyle.tabularNumber
                                                  .copyWith(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w800,
                                                    height: 1.15,
                                                    color: badgeColor,
                                                  ),
                                            ),
                                            Text(
                                              _shortWeekday(dt.weekday),
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w600,
                                                color: badgeColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    c.fullName,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: AppConstants
                                                          .textPrimary,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 8,
                                                    vertical: 2.5,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: badgeBg,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      AppStyle.radiusPill,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    isAcc
                                                        ? 'Menunggu ACC'
                                                        : 'Belum Bayar',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: badgeColor,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${c.selectedPackage}${c.registrationCode.isNotEmpty ? ' • ${c.registrationCode}' : ''}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppConstants.brandNavy,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                const Icon(
                                                  Icons.location_on_outlined,
                                                  size: 13,
                                                  color:
                                                      AppConstants.textTertiary,
                                                ),
                                                const SizedBox(width: 3),
                                                Expanded(
                                                  child: Text(
                                                    c.address,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      color: AppConstants
                                                          .textSecondary,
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
                                ),
                              ),
                              if (i < urgentList.length - 1)
                                const Divider(height: 1),
                            ],
                          );
                        }),
                      const Divider(height: 1),
                      InkWell(
                        onTap: () => _openCustomersWithFilter(
                          _AdminCustomerFilter.semua,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          child: Center(
                            child: Text(
                              'Lihat Semua Pelanggan (${all.length})',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppConstants.brandNavy,
                              ),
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
        ],
      ),
    );
  }

  Widget _buildQuickTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color bgColor,
    required Color iconBg,
    required VoidCallback onTap,
    String? badgeText,
    Color? badgeBg,
  }) {
    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: AppConstants.brandNavy.withValues(alpha: 0.08),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: iconBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 18, color: Colors.white),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.15,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppConstants.textSecondary,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 14,
                            color: AppConstants.textTertiary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              if (badgeText != null)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg ?? AppConstants.brandRed,
                      borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                    ),
                    child: Text(
                      badgeText,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCustomersTab({required VoidCallback onOpenDrawer}) {
    final activeFilter = _filterTabs[_currentTabIndex];
    final activeCount = _customersForFilter(activeFilter).length;

    return Column(
      children: [
        // Sub-page Curved Header (Nuansa Logo Mi-Media, Tanpa Garis Atas)
        Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFFFFFFF),
                Color(0xFFF4F6FE),
                Color(0xFFE3E8FA),
              ],
            ),
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(24),
            ),
            border: Border(
              bottom: BorderSide(
                color: AppConstants.brandNavy.withValues(alpha: 0.12),
              ),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Row(
                children: [
                  Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: AppConstants.brandNavy.withValues(alpha: 0.12),
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: onOpenDrawer,
                      child: const SizedBox(
                        width: 38,
                        height: 38,
                        child: Icon(
                          Icons.menu_rounded,
                          size: 20,
                          color: AppConstants.brandNavy,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Daftar Pelanggan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.25,
                            color: AppConstants.brandNavy,
                          ),
                        ),
                        SizedBox(height: 1),
                        Text(
                          'ACC, Ubah Paket, STAB & Pembayaran',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppConstants.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppConstants.brandRed,
                      borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                    ),
                    child: Text(
                      '$activeCount Data',
                      style: AppStyle.tabularNumber.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Pencarian & Chip Filter Status
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            controller: _searchController,
            onChanged: (val) => setState(() => _searchQuery = val.trim()),
            style: const TextStyle(
              fontSize: 13.5,
              color: AppConstants.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: 'Cari nama, no. reg, alamat, atau paket...',
              filled: true,
              fillColor: AppConstants.surfacePrimary,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 11,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 19,
                color: AppConstants.brandNavy,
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
        const SizedBox(height: 10),
        SizedBox(
          height: 34,
          child: ScrollConfiguration(
            behavior: const _NoScrollbarScrollBehavior(),
            child: ListView.separated(
              controller: _chipScrollController,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _filterTabs.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, index) {
                return _buildFilterChip(
                  label: _filterTabs[index].label,
                  index: index,
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Daftar Pelanggan (Swipeable PageView — Semua Aksi Lama Tetap Utuh)
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            physics: const BouncingScrollPhysics(),
            itemCount: _filterTabs.length,
            onPageChanged: (index) {
              if (_currentTabIndex != index) {
                setState(() => _currentTabIndex = index);
                _scrollChipToIndex(index);
              }
            },
            itemBuilder: (_, pageIndex) {
              final filter = _filterTabs[pageIndex];
              final pageList = _customersForFilter(filter);
              final storageKey = 'admin_customers_${filter.name}';

              if (pageList.isEmpty) {
                return RefreshIndicator(
                  color: AppConstants.brandNavy,
                  onRefresh: () => _repository.fetchCustomers(),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 90),
                      Center(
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
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                color: AppConstants.brandNavy,
                onRefresh: () => _repository.fetchCustomers(),
                child: ListView.separated(
                  key: PageStorageKey<String>(storageKey),
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                  itemCount: pageList.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, index) =>
                      _buildCustomerCard(pageList[index]),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildBottomNavBar() {
    const items = [
      (
        label: 'Beranda',
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
      ),
      (
        label: 'Pelanggan',
        icon: Icons.people_outline_rounded,
        activeIcon: Icons.people_alt_rounded,
      ),
      (
        label: 'User',
        icon: Icons.manage_accounts_outlined,
        activeIcon: Icons.manage_accounts_rounded,
      ),
      (
        label: 'Pengaturan',
        icon: Icons.settings_outlined,
        activeIcon: Icons.settings_rounded,
      ),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: AppConstants.surfacePrimary,
        border: Border(
          top: BorderSide(color: AppConstants.hairlineBorder),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final selected = _bottomNavIndex == index;
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    if (_bottomNavIndex != index) {
                      setState(() => _bottomNavIndex = index);
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppConstants.brandNavySoft
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: selected ? 20 : 0,
                          height: 2.5,
                          margin: const EdgeInsets.only(bottom: 4),
                          decoration: BoxDecoration(
                            color: AppConstants.brandRed,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        Icon(
                          selected ? item.activeIcon : item.icon,
                          size: 21,
                          color: selected
                              ? AppConstants.brandNavy
                              : AppConstants.textSecondary,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selected
                                ? AppConstants.brandNavy
                                : AppConstants.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      drawer: _buildAdminDrawer(),
      body: Builder(
        builder: (scaffoldContext) {
          void openDrawer() {
            Scaffold.of(scaffoldContext).openDrawer();
          }

          return IndexedStack(
            index: _bottomNavIndex,
            children: [
              AnimatedBuilder(
                animation: _repository,
                builder: (context, _) => _buildHomeTab(
                  _repository.customers,
                  onOpenDrawer: openDrawer,
                ),
              ),
              AnimatedBuilder(
                animation: _repository,
                builder: (context, _) =>
                    _buildCustomersTab(onOpenDrawer: openDrawer),
              ),
              UserManagementScreen(
                embedded: true,
                onOpenDrawer: openDrawer,
              ),
              SettingsScreen(
                isAdmin: true,
                embedded: true,
                onOpenDrawer: openDrawer,
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: _buildBottomNavBar(),
    );
  }

  Widget _buildKpiTile({
    required String label,
    required String value,
    required Color accentColor,
    VoidCallback? onTap,
  }) {
    return Material(
      color: AppConstants.surfacePrimary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppConstants.hairlineBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: AppStyle.tabularNumber.copyWith(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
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
                  fontWeight: FontWeight.w600,
                  color: AppConstants.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip({required String label, required int index}) {
    final bool isSelected = _currentTabIndex == index;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _onTabSelected(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppConstants.brandNavy
              : AppConstants.surfacePrimary,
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
    final bool needsAcc =
        customer.status == CustomerStatus.menungguJadwal &&
        !customer.isPackageVerified;
    final bool isCompleted = customer.status == CustomerStatus.selesai;
    final bool isPaid = customer.paymentStatus == PaymentStatus.sudahBayar;

    return _SwipeLeftDeleteWrapper(
      key: ValueKey(customer.id),
      onDelete: () => _confirmDeleteCustomer(customer),
      child: Container(
        decoration: AppStyle.card(
          borderColor: needsAcc
              ? AppConstants.statusWarning.withValues(alpha: 0.45)
              : AppConstants.hairlineBorder,
          borderWidth: needsAcc ? 1.2 : 1.0,
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Baris 1: Nama + Nomor Registrasi + Status Pill
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        customer.fullName,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.25,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      if (customer.registrationCode.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'No. Reg: ${customer.registrationCode}',
                          style: AppStyle.tabularNumber.copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppConstants.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: needsAcc
                        ? AppConstants.statusWarningBg
                        : customer.status.badgeBackgroundColor,
                    borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: needsAcc
                              ? AppConstants.statusWarning
                              : customer.status.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        needsAcc ? 'Menunggu ACC' : customer.status.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: needsAcc
                              ? AppConstants.statusWarning
                              : customer.status.color,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Baris 2: Badge Paket + Badge ACC + Badge Pembayaran + Nomor HP
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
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
                if (customer.isPackageVerified)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppConstants.statusSuccessBg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_rounded,
                          size: 12,
                          color: AppConstants.statusSuccess,
                        ),
                        SizedBox(width: 3),
                        Text(
                          'ACC',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppConstants.statusSuccess,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (isCompleted)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isPaid
                          ? AppConstants.statusSuccessBg
                          : AppConstants.statusWarningBg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      isPaid ? 'Lunas' : 'Belum Bayar',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isPaid
                            ? AppConstants.statusSuccess
                            : AppConstants.statusWarning,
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

            // Baris 4: Teknisi (jika sudah dijadwalkan)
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
                      'Teknisi: ${customer.assignedTechnician}',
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
                _buildSmallIconAction(
                  icon: Icons.description_outlined,
                  tooltip: 'Isi / Edit STAB',
                  color: AppConstants.brandNavy,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StabDocumentScreen(customer: customer),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _buildSmallIconAction(
                  icon: Icons.picture_as_pdf_outlined,
                  tooltip: 'Akses PDF STAB',
                  color: AppConstants.brandRed,
                  onTap: () =>
                      StabPdfPreviewScreen.openForCustomer(context, customer),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: needsAcc
                        ? ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppConstants.brandNavy,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 38),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            onPressed: () => _showApprovalSheet(customer),
                            icon: const Icon(
                              Icons.fact_check_outlined,
                              size: 16,
                            ),
                            label: const Text('ACC / Verifikasi'),
                          )
                        : isCompleted
                        ? ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isPaid
                                  ? AppConstants.statusSuccess
                                  : AppConstants.brandNavy,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 38),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            onPressed: () =>
                                _showPaymentAndPackageSheet(customer),
                            icon: Icon(
                              isPaid
                                  ? Icons.verified_rounded
                                  : Icons.payments_outlined,
                              size: 16,
                            ),
                            label: Text(
                              isPaid ? 'Lunas • Ubah' : 'Konfirmasi Bayar',
                            ),
                          )
                        : OutlinedButton.icon(
                            onPressed: () => _showChangePackageSheet(customer),
                            icon: const Icon(
                              Icons.swap_horiz_rounded,
                              size: 17,
                            ),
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

class _SwipeLeftDeleteWrapper extends StatefulWidget {
  final Widget child;
  final VoidCallback onDelete;

  const _SwipeLeftDeleteWrapper({
    super.key,
    required this.child,
    required this.onDelete,
  });

  @override
  State<_SwipeLeftDeleteWrapper> createState() =>
      _SwipeLeftDeleteWrapperState();
}

class _SwipeLeftDeleteWrapperState extends State<_SwipeLeftDeleteWrapper> {
  static const double _revealWidth = 84.0;
  static const double _triggerThreshold = 122.0;

  double _dragX = 0.0;
  bool _isDragging = false;

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    setState(() {
      _isDragging = true;
      _dragX = (_dragX + details.delta.dx).clamp(-136.0, 0.0);
    });
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    setState(() {
      _isDragging = false;
      if (_dragX <= -_triggerThreshold || velocity < -950) {
        _dragX = 0.0;
        widget.onDelete();
      } else if (_dragX <= -(_revealWidth * 0.5) || velocity < -300) {
        _dragX = -_revealWidth;
      } else {
        _dragX = 0.0;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isRevealed = _dragX < -4.0;
    final double progress = (-_dragX / _revealWidth).clamp(0.0, 1.0);

    return Stack(
      alignment: Alignment.centerRight,
      children: [
        if (isRevealed)
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerRight,
              child: Opacity(
                opacity: progress,
                child: Transform.scale(
                  scale: 0.9 + (0.1 * progress),
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _dragX = 0.0);
                      widget.onDelete();
                    },
                    child: Container(
                      width: 74,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: AppConstants.brandRedSoft,
                        borderRadius: BorderRadius.circular(
                          AppStyle.radiusCard,
                        ),
                        border: Border.all(
                          color: AppConstants.brandRed.withValues(alpha: 0.35),
                        ),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            color: AppConstants.brandRed,
                            size: 21,
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Hapus',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppConstants.brandRed,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate: _onHorizontalDragUpdate,
          onHorizontalDragEnd: _onHorizontalDragEnd,
          onTap: isRevealed ? () => setState(() => _dragX = 0.0) : null,
          child: AnimatedContainer(
            duration: _isDragging
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(_dragX, 0.0, 0.0),
            child: widget.child,
          ),
        ),
      ],
    );
  }
}
