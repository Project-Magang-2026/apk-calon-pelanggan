import 'package:material_ui/material_ui.dart';
import '../../models/customer_model.dart';
import '../../models/user_model.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../../services/customer_repository.dart';
import '../../utils/constants.dart';
import '../../models/package_model.dart';

enum ScheduleDialogMode {
  adminVerify,    // Tahap 2: Admin cek paket & approve -> kirim ke Leader
  leaderSchedule, // Tahap 3: Leader atur jadwal & teknisi
  adminPayment,   // Tahap 6: Admin proses pembayaran setelah instalasi selesai
  adminChangePackage,
}

class ScheduleDialog extends StatefulWidget {
  final CustomerModel customer;
  final ScheduleDialogMode mode;

  const ScheduleDialog({
    super.key,
    required this.customer,
    this.mode = ScheduleDialogMode.leaderSchedule,
  });

  @override
  State<ScheduleDialog> createState() => _ScheduleDialogState();
}

class _ScheduleDialogState extends State<ScheduleDialog> {
 late String _selectedPackageId;
late String _selectedPackageName;
late int _packagePrice;
late bool _isPackageVerified;
late PaymentStatus _paymentStatus;
late String _paymentMethod;

final List<PackageModel> _availablePackages = [];

  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  final TextEditingController _slotController = TextEditingController();
  final List<UserModel> _registeredTechnicians = [];
  final Set<String> _selectedTechnicians = {};
  bool _isLoadingTechnicians = true;
  final TextEditingController _notesController = TextEditingController();

  // Diisi dinamis dari paket pelanggan di web + API server (tanpa hardcode)
  bool _isLoadingPackages = true;
  bool _isSubmitting = false;

  final List<String> _paymentMethods = [
    'Transfer Bank (BCA/Mandiri)',
    'Transfer Mandiri',
    'Transfer BNI',
    'Transfer BCA',
    'QRIS (Gopay/OVO/Dana)',
    'QRIS BCA',
    'Tunai via Teknisi / Kantor',
  ];

  @override
  void initState() {
    super.initState();
    _selectedPackageId = widget.customer.selectedPackageId;
    _selectedPackageName = widget.customer.selectedPackage.trim();
    _packagePrice = widget.customer.packagePrice;

    _isPackageVerified = widget.customer.isPackageVerified;
    _paymentStatus = widget.customer.paymentStatus;

    final initialMethod = widget.customer.paymentMethod;
    if (initialMethod != null && _paymentMethods.contains(initialMethod)) {
      _paymentMethod = initialMethod;
    } else {
      _paymentMethod = 'Transfer Bank (BCA/Mandiri)';
    }

    if (widget.customer.scheduledTimeSlot != null &&
        widget.customer.scheduledTimeSlot!.isNotEmpty) {
      _slotController.text = widget.customer.scheduledTimeSlot!;
    }
    if (widget.customer.assignedTechnician != null &&
        widget.customer.assignedTechnician!.trim().isNotEmpty) {
      for (final part in widget.customer.assignedTechnician!.split(',')) {
        final name = part.trim();
        if (name.isNotEmpty) {
          _selectedTechnicians.add(name);
        }
      }
    }
    if (widget.customer.adminNotes != null) {
      _notesController.text = widget.customer.adminNotes!;
    }

    _loadPackagesFromWebsite();
    if (widget.mode == ScheduleDialogMode.leaderSchedule) {
      _loadRegisteredTechnicians();
    } else {
      _isLoadingTechnicians = false;
    }
  }

  Future<void> _loadRegisteredTechnicians() async {
    final fetched = await AuthService.fetchRegisteredTechnicians();
    if (!mounted) return;
    setState(() {
      _registeredTechnicians
        ..clear()
        ..addAll(fetched);
      _isLoadingTechnicians = false;
    });
  }

 Future<void> _loadPackagesFromWebsite() async {
  final serverPackages = await ApiService.fetchActivePackages();

  if (!mounted) return;

  setState(() {
    _availablePackages
      ..clear()
      ..addAll(serverPackages);

    if (_selectedPackageId.isEmpty && _selectedPackageName.isNotEmpty) {
      for (final pkg in _availablePackages) {
        if (pkg.name == _selectedPackageName) {
          _selectedPackageId = pkg.id;
          break;
        }
      }
    }

    if (_selectedPackageId.isEmpty && _availablePackages.isNotEmpty) {
      _selectedPackageId = _availablePackages.first.id;
    }

    if (_selectedPackageId.isNotEmpty && _availablePackages.isNotEmpty) {
      final selected = _availablePackages.firstWhere(
        (p) => p.id == _selectedPackageId,
        orElse: () => _availablePackages.first,
      );

      _selectedPackageId = selected.id;
      _selectedPackageName = selected.name;
      _packagePrice = selected.price;
    }

    _isLoadingPackages = false;
  });
}

  @override
  void dispose() {
    _slotController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String get _dialogTitle {
    switch (widget.mode) {
      case ScheduleDialogMode.adminVerify:
        return 'Verifikasi & Approve Pendaftaran';
      case ScheduleDialogMode.leaderSchedule:
        return 'Penjadwalan Teknisi (Leader)';
      case ScheduleDialogMode.adminPayment:
        return 'Proses Pembayaran Pelanggan';
      case ScheduleDialogMode.adminChangePackage:
        return 'Ganti Paket Layanan Pelanggan';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Dialog
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppConstants.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        widget.mode == ScheduleDialogMode.adminPayment
                            ? Icons.payments_outlined
                            : widget.mode == ScheduleDialogMode.leaderSchedule
                                ? Icons.engineering_rounded
                                : Icons.fact_check_outlined,
                        color: AppConstants.primaryColor,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _dialogTitle,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${widget.customer.fullName} • ${widget.customer.registrationCode}',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),

                // ================= MODE 1: ADMIN VERIFY =================
                // ================= MODE 1 & 4: VERIFY / GANTI PAKET =================
                if (widget.mode == ScheduleDialogMode.adminVerify ||
                    widget.mode == ScheduleDialogMode.adminChangePackage) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildSectionTitle(
                        widget.mode == ScheduleDialogMode.adminChangePackage
                            ? 'Pilih Paket Baru (Sinkron Website)'
                            : 'Verifikasi Data & Paket Internet',
                        Icons.wifi_tethering,
                      ),
                      if (_isLoadingPackages)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      children: [
if (_availablePackages.isNotEmpty)
                          DropdownButtonFormField<String>(
                            key: ValueKey(_selectedPackageId),
  isExpanded: true,
  initialValue: _selectedPackageId.isNotEmpty ? _selectedPackageId : null,
  decoration: const InputDecoration(
    labelText: 'Paket Internet (Sinkron Website)',
    contentPadding: EdgeInsets.symmetric(
      horizontal: 10,
      vertical: 8,
    ),
    border: OutlineInputBorder(),
  ),
  items: _availablePackages.map((pkg) {
    return DropdownMenuItem(
      value: pkg.id,
      child: Text(
        '${pkg.name} - ${pkg.formattedPrice}',
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
    );
  }).toList(),
  onChanged: (val) {
    if (val == null) return;

    final pkg = _availablePackages.firstWhere(
      (p) => p.id == val,
      orElse: () => _availablePackages.first,
    );

    setState(() {
      _selectedPackageId = pkg.id;
      _selectedPackageName = pkg.name;
      _packagePrice = pkg.price;
    });
  },
)
                        else if (_isLoadingPackages)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Memuat daftar paket dari website...',
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          )
                        else
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Daftar paket aktif tidak tersedia.',
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ),
                        if (widget.mode == ScheduleDialogMode.adminVerify) ...[
                          const SizedBox(height: 6),
                          CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Pelanggan sudah dihubungi & data/paket sesuai',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            value: _isPackageVerified,
                            activeColor: AppConstants.primaryColor,
                            onChanged: (val) {
                              setState(() => _isPackageVerified = val ?? false);
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                // ================= MODE 2: LEADER SCHEDULE =================
                if (widget.mode == ScheduleDialogMode.leaderSchedule) ...[
                  _buildSectionTitle(
                    'Atur Jadwal & Teknisi Lapangan',
                    Icons.engineering,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tanggal Pemasangan:',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _selectedDate,
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(
                                const Duration(days: 30),
                              ),
                            );
                            if (picked != null) {
                              setState(() => _selectedDate = picked);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                                const Icon(
                                  Icons.calendar_month,
                                  size: 16,
                                  color: Colors.blue,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),

                        const Text(
                          'Jam Pemasangan (Manual):',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextField(
                          controller: _slotController,
                          style: const TextStyle(fontSize: 12),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Colors.white,
                            hintText: 'Contoh: 09.00 - 12.00 atau 14.30 WIB',
                            hintStyle: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade400,
                            ),
                            prefixIcon: const Icon(
                              Icons.access_time_rounded,
                              size: 16,
                              color: Colors.blue,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),

                        Text(
                          'Pilih Teknisi Terdaftar (${_selectedTechnicians.length} dipilih):',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (_isLoadingTechnicians)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: LinearProgressIndicator(minHeight: 2),
                          )
                        else if (_registeredTechnicians.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: const Text(
                              'Belum ada akun dengan role Teknisi yang terdaftar.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Colors.black54,
                              ),
                            ),
                          )
                        else
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: _registeredTechnicians.map((tech) {
                              final name = tech.fullName.trim().isNotEmpty
                                  ? tech.fullName.trim()
                                  : tech.username.trim();
                              final selected = _selectedTechnicians.any(
                                (s) => s.toLowerCase() == name.toLowerCase(),
                              );
                              return FilterChip(
                                label: Text(
                                  name,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: selected
                                        ? Colors.white
                                        : Colors.black87,
                                  ),
                                ),
                                selected: selected,
                                selectedColor: AppConstants.primaryColor,
                                checkmarkColor: Colors.white,
                                backgroundColor: Colors.white,
                                onSelected: (val) {
                                  setState(() {
                                    if (val) {
                                      _selectedTechnicians.add(name);
                                    } else {
                                      _selectedTechnicians.removeWhere(
                                        (s) =>
                                            s.toLowerCase() ==
                                            name.toLowerCase(),
                                      );
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        const SizedBox(height: 8),

                        TextField(
                          controller: _notesController,
                          maxLines: 2,
                          style: const TextStyle(fontSize: 11),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Colors.white,
                            hintText:
                                'Catatan untuk teknisi (misal: kabel lewat plafon)...',
                            hintStyle: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade400,
                            ),
                            contentPadding: const EdgeInsets.all(8),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // ================= MODE 3: ADMIN PAYMENT =================
                if (widget.mode == ScheduleDialogMode.adminPayment) ...[
                  _buildSectionTitle(
                    'Konfirmasi Status Pembayaran',
                    Icons.payments_outlined,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _paymentStatus == PaymentStatus.sudahBayar
                          ? Colors.green.shade50
                          : Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _paymentStatus == PaymentStatus.sudahBayar
                            ? Colors.green.shade300
                            : Colors.orange.shade300,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tagihan Paket: $_selectedPackageName (Rp $_packagePrice)',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () => setState(
                                  () =>
                                      _paymentStatus = PaymentStatus.belumBayar,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        _paymentStatus ==
                                            PaymentStatus.belumBayar
                                        ? Colors.orange.shade700
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: Colors.orange.shade700,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'Belum Bayar',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color:
                                            _paymentStatus ==
                                                PaymentStatus.belumBayar
                                            ? Colors.white
                                            : Colors.orange.shade700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: InkWell(
                                onTap: () => setState(
                                  () =>
                                      _paymentStatus = PaymentStatus.sudahBayar,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        _paymentStatus ==
                                            PaymentStatus.sudahBayar
                                        ? Colors.green.shade700
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: Colors.green.shade700,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'Sudah Bayar / Lunas',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color:
                                            _paymentStatus ==
                                                PaymentStatus.sudahBayar
                                            ? Colors.white
                                            : Colors.green.shade700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_paymentStatus == PaymentStatus.sudahBayar) ...[
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: _paymentMethod,
                            decoration: const InputDecoration(
                              filled: true,
                              fillColor: Colors.white,
                              labelText: 'Metode Pembayaran',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              border: OutlineInputBorder(),
                            ),
                            items: _paymentMethods.map((m) {
                              return DropdownMenuItem(
                                value: m,
                                child: Text(
                                  m,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _paymentMethod = val);
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                // Tombol Aksi
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.pop(context),
                      child: const Text(
                        'Tutup',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                    if (widget.mode == ScheduleDialogMode.adminChangePackage)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppConstants.primaryColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.swap_horiz_rounded, size: 16),
                        label: Text(
                          _isSubmitting ? 'Menyimpan...' : 'Simpan Paket Baru',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onPressed: _isSubmitting
                            ? null
                            : () async {
                                setState(() => _isSubmitting = true);
                                final ok = await CustomerRepository()
                                    .changeCustomerPackage(
                                  customer: widget.customer,
                                  newPackageId: _selectedPackageId,
                                );
                                if (!mounted) return;
                                setState(() => _isSubmitting = false);
                                if (ok) {
                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Paket ${widget.customer.fullName} diubah ke $_selectedPackageName',
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content:
                                          Text('Gagal mengubah paket pelanggan.'),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              },
                      )
                    else if (widget.mode == ScheduleDialogMode.adminVerify)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isPackageVerified
                              ? AppConstants.primaryColor
                              : Colors.grey,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check_circle_rounded, size: 15),
                        label: Text(
                          _isSubmitting
                              ? 'Menyimpan...'
                              : 'Approve & Kirim ke Leader',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onPressed: _isSubmitting
                            ? null
                            : () async {
                                if (!_isPackageVerified) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Centang verifikasi bahwa pelanggan sudah dihubungi terlebih dahulu.',
                                      ),
                                      backgroundColor: Colors.orange,
                                    ),
                                  );
                                  return;
                                }
if (_selectedPackageId.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Pilih paket terlebih dahulu.'),
                                      backgroundColor: Colors.orange,
                                    ),
                                  );
                                  return;
                                }
                                setState(() => _isSubmitting = true);

final ok = await CustomerRepository()
    .verifyPackageAndPayment(
      customerId: widget.customer.id,
      isPackageVerified: true,
      paymentStatus: widget.customer.paymentStatus,
      updatedPackageId: _selectedPackageId,
    );
                                if (!mounted) return;
                                setState(() => _isSubmitting = false);
                                if (ok) {
                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Approved! Data diteruskan ke Leader untuk penjadwalan.',
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                }
                              },
                      )
                    else if (widget.mode == ScheduleDialogMode.leaderSchedule)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppConstants.primaryColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 15),
                        label: Text(
                          _isSubmitting ? 'Mengirim...' : 'Jadwalkan & Kirim',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onPressed: _isSubmitting
                            ? null
                            : () async {
                                final manualSlot = _slotController.text.trim();
                                if (manualSlot.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Mohon isi jam pemasangan terlebih dahulu.',
                                      ),
                                      backgroundColor: Colors.orange,
                                    ),
                                  );
                                  return;
                                }
                                final assignedTech =
                                    _selectedTechnicians.join(', ');
                                if (assignedTech.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Mohon pilih minimal 1 teknisi terdaftar terlebih dahulu.',
                                      ),
                                      backgroundColor: Colors.orange,
                                    ),
                                  );
                                  return;
                                }
                                setState(() => _isSubmitting = true);
                                final ok = await CustomerRepository()
                                    .scheduleAndAssignTechnician(
                                      customerId: widget.customer.id,
                                      scheduledDate: _selectedDate,
                                      scheduledTimeSlot: manualSlot,
                                      assignedTechnician: assignedTech,
                                      adminNotes:
                                          _notesController.text.trim().isEmpty
                                          ? null
                                          : _notesController.text.trim(),
                                    );
                                if (!mounted) return;
                                setState(() => _isSubmitting = false);
                                if (ok) {
                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Jadwal terkirim ke $assignedTech dan Web Pelanggan.',
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Gagal mengirim jadwal. Coba lagi.',
                                      ),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              },
                      )
                    else
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF15803D),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_rounded, size: 15),
                        label: Text(
                          _isSubmitting ? 'Menyimpan...' : 'Simpan Pembayaran',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onPressed: _isSubmitting
                            ? null
                            : () async {
                                setState(() => _isSubmitting = true);
                               final ok = await CustomerRepository()
    .verifyPackageAndPayment(
      customerId: widget.customer.id,
      isPackageVerified: true,
      paymentStatus: _paymentStatus,
      updatedPackageId: _selectedPackageId.isEmpty
          ? null
          : _selectedPackageId,
      paymentMethod:
          _paymentStatus == PaymentStatus.sudahBayar
              ? _paymentMethod
              : null,
    );
                                if (!mounted) return;
                                setState(() => _isSubmitting = false);
                                if (ok) {
                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        _paymentStatus ==
                                                PaymentStatus.sudahBayar
                                            ? 'Pembayaran ${widget.customer.fullName} ditandai LUNAS.'
                                            : 'Status pembayaran diperbarui.',
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                }
                              },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 15, color: AppConstants.primaryColor),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
}
