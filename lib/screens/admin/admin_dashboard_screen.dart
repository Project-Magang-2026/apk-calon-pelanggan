import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/customer_model.dart';
import '../../models/user_model.dart';
import '../../services/app_branding_service.dart';
import '../../services/auth_service.dart';
import '../../services/customer_repository.dart';
import '../../utils/constants.dart';
import '../auth/change_password_dialog.dart';
import '../auth/login_screen.dart';
import '../notification_center_screen.dart';
import '../settings_screen.dart';
import 'package_management_screen.dart';
import 'poster_management_screen.dart';
import 'stab_document_screen.dart';
import 'user_management_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final CustomerRepository _repository = CustomerRepository();
  final AuthService _authService = AuthService();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _chipScrollController = ScrollController();

  late final PageController _pageController;
  final List<CustomerStatus?> _statusTabs = [null, ...CustomerStatus.values];

  int _currentTabIndex = 0;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _repository.fetchCustomers();
    _repository.fetchPackages();
    _repository.startAutoRefresh();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _chipScrollController.dispose();
    _searchController.dispose();
    _repository.stopAutoRefresh();
    super.dispose();
  }

  void _onTabSelected(int index) {
    if (_currentTabIndex == index) return;
    setState(() => _currentTabIndex = index);
    _scrollChipToIndex(index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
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

  List<CustomerModel> _customersForStatus(CustomerStatus? statusFilter) {
    return _repository.customers.where((c) {
      if (statusFilter != null && c.status != statusFilter) {
        return false;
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

  Future<void> _contactCustomer(CustomerModel customer) async {
    String digits = customer.phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _repository,
      builder: (context, _) {
        final all = _repository.customers;
        final waitingCount = all
            .where((c) => c.status == CustomerStatus.menungguJadwal)
            .length;
        final completedCount = all
            .where((c) => c.status == CustomerStatus.selesai)
            .length;

        return Scaffold(
          backgroundColor: AppConstants.canvasBackground,
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                const AppBrandLogo(height: 30),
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
              NotificationBellButton(
                role: UserRole.admin,
                onRefreshRequested: () => _repository.fetchCustomers(),
              ),
              PopupMenuButton<String>(
                tooltip: 'Menu Manajemen & Akun',
                icon: const Icon(
                  Icons.dashboard_customize_outlined,
                  size: 20,
                  color: AppConstants.brandNavy,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppStyle.radiusControl),
                  side: const BorderSide(color: AppConstants.hairlineBorder),
                ),
                onSelected: (value) {
                  if (value == 'paket') {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PackageManagementScreen(),
                      ),
                    );
                  } else if (value == 'poster') {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PosterManagementScreen(),
                      ),
                    );
                  } else if (value == 'users') {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const UserManagementScreen(),
                      ),
                    );
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'paket',
                    child: Row(
                      children: [
                        Icon(
                          Icons.wifi_tethering_rounded,
                          size: 18,
                          color: AppConstants.brandNavy,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Custom Paket Internet',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'poster',
                    child: Row(
                      children: [
                        Icon(
                          Icons.campaign_outlined,
                          size: 18,
                          color: AppConstants.brandNavy,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Tambah / Kelola Poster',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'users',
                    child: Row(
                      children: [
                        Icon(
                          Icons.manage_accounts_outlined,
                          size: 18,
                          color: AppConstants.brandNavy,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Kelola & Daftar Akun User',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              IconButton(
                tooltip: 'Ganti Kata Sandi',
                icon: const Icon(
                  Icons.lock_reset_rounded,
                  size: 20,
                  color: AppConstants.textSecondary,
                ),
                onPressed: () => ChangePasswordDialog.show(context),
              ),
              IconButton(
                tooltip: 'Pengaturan Aplikasi & Server',
                icon: const Icon(
                  Icons.tune_rounded,
                  size: 20,
                  color: AppConstants.textSecondary,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SettingsScreen(isAdmin: true),
                    ),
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
              // Panel Ringkasan KPI + Pencarian + Menu Slide Status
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

                    // Bar Pencarian
                    TextField(
                      controller: _searchController,
                      onChanged: (val) =>
                          setState(() => _searchQuery = val.trim()),
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppConstants.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Cari nama, no. reg, alamat, atau paket...',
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
                    const SizedBox(height: 10),

                    // Chip Filter Status Horizontal (Sinkron dengan Slide Layar)
                    SizedBox(
                      height: 32,
                      child: ListView.separated(
                        controller: _chipScrollController,
                        scrollDirection: Axis.horizontal,
                        itemCount: _statusTabs.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (_, index) {
                          final st = _statusTabs[index];
                          return _buildFilterChip(
                            label: st == null ? 'Semua' : st.label,
                            index: index,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Daftar Pelanggan (Bisa Digeser Kiri/Kanan Smooth)
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  physics: const BouncingScrollPhysics(),
                  itemCount: _statusTabs.length,
                  onPageChanged: (index) {
                    if (_currentTabIndex != index) {
                      setState(() => _currentTabIndex = index);
                      _scrollChipToIndex(index);
                    }
                  },
                  itemBuilder: (_, pageIndex) {
                    final statusFilter = _statusTabs[pageIndex];
                    final pageList = _customersForStatus(statusFilter);
                    final storageKey =
                        'admin_customers_${statusFilter?.name ?? 'all'}';

                    if (pageList.isEmpty) {
                      return Center(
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
                      );
                    }

                    return RefreshIndicator(
                      color: AppConstants.brandNavy,
                      onRefresh: () => _repository.fetchCustomers(),
                      child: ListView.separated(
                        key: PageStorageKey<String>(storageKey),
                        padding: const EdgeInsets.all(16),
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

  Widget _buildFilterChip({required String label, required int index}) {
    final bool isSelected = _currentTabIndex == index;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _onTabSelected(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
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
