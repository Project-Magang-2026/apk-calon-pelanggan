import 'package:material_ui/material_ui.dart';
import '../../models/customer_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/customer_repository.dart';
import '../../utils/constants.dart';

class AssignTechnicianDialog extends StatefulWidget {
  final CustomerModel customer;

  const AssignTechnicianDialog({super.key, required this.customer});

  @override
  State<AssignTechnicianDialog> createState() => _AssignTechnicianDialogState();
}

class _AssignTechnicianDialogState extends State<AssignTechnicianDialog> {
  List<UserModel> _registeredTechnicians = [];
  bool _isLoadingTechnicians = true;
  String? _loadTechError;

  final Set<String> _selectedTechnicians = {};
  late DateTime _selectedDate;
  late TextEditingController _timeController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  late TextEditingController _notesController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existingRaw = (widget.customer.assignedTechnician ?? '').trim();
    if (existingRaw.isNotEmpty) {
      for (final part in existingRaw.split(',')) {
        final name = part.trim();
        if (name.isNotEmpty) {
          _selectedTechnicians.add(name);
        }
      }
    }
    _selectedDate = widget.customer.scheduledDate ?? DateTime.now();
    _timeController = TextEditingController(
      text: (widget.customer.scheduledTimeSlot ?? '').trim(),
    );
    _notesController = TextEditingController(
      text: widget.customer.adminNotes ?? '',
    );
    _loadRegisteredTechnicians();
  }

  String _displayNameOf(UserModel tech) {
    return tech.fullName.trim().isNotEmpty
        ? tech.fullName.trim()
        : tech.username.trim();
  }

  bool _isTechSelected(UserModel tech) {
    final displayLower = _displayNameOf(tech).toLowerCase();
    final usernameLower = tech.username.trim().toLowerCase();
    return _selectedTechnicians.any((selected) {
      final s = selected.trim().toLowerCase();
      return s == displayLower ||
          (usernameLower.isNotEmpty && s == usernameLower);
    });
  }

  void _toggleTechnician(UserModel tech) {
    final displayName = _displayNameOf(tech);
    final displayLower = displayName.toLowerCase();
    final usernameLower = tech.username.trim().toLowerCase();

    setState(() {
      if (_isTechSelected(tech)) {
        _selectedTechnicians.removeWhere((selected) {
          final s = selected.trim().toLowerCase();
          return s == displayLower ||
              (usernameLower.isNotEmpty && s == usernameLower);
        });
      } else {
        _selectedTechnicians.add(displayName);
      }
    });
  }

  Future<void> _loadRegisteredTechnicians() async {
    if (mounted && !_isLoadingTechnicians) {
      setState(() {
        _isLoadingTechnicians = true;
        _loadTechError = null;
      });
    }
    final fetched = await AuthService.fetchRegisteredTechnicians();
    if (!mounted) return;
    setState(() {
      _registeredTechnicians = fetched;
      _loadTechError =
          fetched.isEmpty ? AuthService.lastTechnicianFetchError : null;
      _isLoadingTechnicians = false;
    });
  }

  List<UserModel> get _filteredTechnicians {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _registeredTechnicians;
    return _registeredTechnicians.where((u) {
      return u.fullName.toLowerCase().contains(q) ||
          u.username.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q);
    }).toList();
  }

  @override
  void dispose() {
    _timeController.dispose();
    _searchController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime d) {
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 60)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppConstants.brandNavy,
              onPrimary: Colors.white,
              onSurface: AppConstants.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  TimeOfDay _parseInitialTime() {
    final match = RegExp(r'(\d{1,2})[:.](\d{2})').firstMatch(_timeController.text);
    if (match != null) {
      final h = int.tryParse(match.group(1)!);
      final m = int.tryParse(match.group(2)!);
      if (h != null && m != null && h >= 0 && h <= 23 && m >= 0 && m <= 59) {
        return TimeOfDay(hour: h, minute: m);
      }
    }
    return TimeOfDay.now();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _parseInitialTime(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: AppConstants.brandNavy,
                onPrimary: Colors.white,
                onSurface: AppConstants.textPrimary,
              ),
            ),
            child: child!,
          ),
        );
      },
    );
    if (picked != null) {
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      setState(() {
        _timeController.text = '$hh:$mm WIB';
      });
    }
  }

  Future<void> _submitSchedule() async {
    if (_selectedTechnicians.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppConstants.brandRed,
          content: Text(
            'Tambahkan minimal 1 teknisi terdaftar untuk meluncur ke lokasi.',
          ),
        ),
      );
      return;
    }

    final customTime = _timeController.text.trim();
    if (customTime.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppConstants.brandRed,
          content: Text('Isi atau pilih jam pemasangan terlebih dahulu.'),
        ),
      );
      return;
    }

    final combinedTechnicians = _selectedTechnicians.join(', ');
    setState(() => _isSaving = true);

    final ok = await CustomerRepository().assignTechnician(
      customerId: widget.customer.id,
      technicianName: combinedTechnicians,
      scheduledDate: _selectedDate,
      timeSlot: customTime,
      adminNotes: _notesController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (ok) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppConstants.statusSuccess,
          content: Text(
            'Jadwal ${widget.customer.fullName} ditugaskan ke $combinedTechnicians.',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppConstants.brandRed,
          content: Text('Gagal menyimpan jadwal instalasi. Coba lagi.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final filteredTechs = _filteredTechnicians;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: bottomInset + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag Handle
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

            // Header
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppConstants.brandNavySoft,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.event_available_rounded,
                    color: AppConstants.brandNavy,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Penjadwalan Teknisi',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      Text(
                        '${widget.customer.fullName} • ${widget.customer.selectedPackage}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppConstants.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _isSaving ? null : () => Navigator.pop(context),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: AppConstants.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // 1. Pilih Teknisi Terdaftar (berdasarkan role Teknisi)
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pilih Teknisi ke Lokasi',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Otomatis terdeteksi dari akun terdaftar ber-role Teknisi',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppConstants.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _selectedTechnicians.isNotEmpty
                        ? AppConstants.brandNavySoft
                        : AppConstants.surfaceSecondary,
                    borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                  ),
                  child: Text(
                    '${_selectedTechnicians.length} orang',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _selectedTechnicians.isNotEmpty
                          ? AppConstants.brandNavy
                          : AppConstants.textSecondary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Muat ulang daftar teknisi',
                  visualDensity: VisualDensity.compact,
                  onPressed: (_isSaving || _isLoadingTechnicians)
                      ? null
                      : _loadRegisteredTechnicians,
                  icon: const Icon(
                    Icons.refresh_rounded,
                    size: 18,
                    color: AppConstants.textSecondary,
                  ),
                ),
              ],
            ),

            // Chip Teknisi yang Sudah Ditambahkan untuk Meluncur
            if (_selectedTechnicians.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _selectedTechnicians.map((name) {
                  return Container(
                    padding: const EdgeInsets.only(
                      left: 10,
                      right: 4,
                      top: 5,
                      bottom: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppConstants.brandNavySoft,
                      borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                      border: Border.all(
                        color: AppConstants.brandNavy.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.person_rounded,
                          size: 14,
                          color: AppConstants.brandNavy,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppConstants.brandNavy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: _isSaving
                              ? null
                              : () {
                                  setState(() {
                                    _selectedTechnicians.remove(name);
                                  });
                                },
                          child: const Padding(
                            padding: EdgeInsets.all(2),
                            child: Icon(
                              Icons.close_rounded,
                              size: 15,
                              color: AppConstants.brandNavy,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 10),

            // Pencarian Teknisi Terdaftar
            if (_registeredTechnicians.isNotEmpty) ...[
              TextField(
                controller: _searchController,
                enabled: !_isSaving,
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'Cari nama atau username teknisi...',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 17),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 10),
            ],

            if (_isLoadingTechnicians)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  children: [
                    LinearProgressIndicator(minHeight: 2.5),
                    SizedBox(height: 8),
                    Text(
                      'Mendeteksi akun teknisi terdaftar...',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                  ],
                ),
              )
            else if (_registeredTechnicians.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                decoration: AppStyle.groupedWell(),
                child: Row(
                  children: [
                    Icon(
                      _loadTechError != null
                          ? Icons.error_outline_rounded
                          : Icons.engineering_outlined,
                      size: 18,
                      color: _loadTechError != null
                          ? AppConstants.brandRed
                          : AppConstants.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _loadTechError != null
                            ? 'Gagal memuat daftar teknisi ($_loadTechError). Pastikan endpoint daftar user dapat diakses oleh Leader.'
                            : 'Belum ada akun dengan role Teknisi yang terdaftar.',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppConstants.textSecondary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _isSaving ? null : _loadRegisteredTechnicians,
                      child: const Text(
                        'Muat Ulang',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              )
            else if (filteredTechs.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                decoration: AppStyle.groupedWell(),
                child: Text(
                  'Tidak ada teknisi yang cocok dengan "$_searchQuery".',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppConstants.textSecondary,
                  ),
                ),
              )
            else
              ...filteredTechs.map((tech) {
                final bool selected = _isTechSelected(tech);
                final displayName = _displayNameOf(tech);
                final initial = displayName.isNotEmpty
                    ? displayName[0].toUpperCase()
                    : '?';

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius:
                        BorderRadius.circular(AppStyle.radiusControl),
                    onTap: _isSaving ? null : () => _toggleTechnician(tech),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppConstants.brandNavySoft
                            : AppConstants.surfaceSecondary,
                        borderRadius:
                            BorderRadius.circular(AppStyle.radiusControl),
                        border: Border.all(
                          color: selected
                              ? AppConstants.brandNavy
                              : AppConstants.hairlineBorder,
                          width: selected ? 1.4 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 17,
                            backgroundColor: selected
                                ? AppConstants.brandNavy
                                : AppConstants.surfacePrimary,
                            child: Text(
                              initial,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? Colors.white
                                    : AppConstants.brandNavy,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: selected
                                        ? AppConstants.brandNavy
                                        : AppConstants.textPrimary,
                                  ),
                                ),
                                if (tech.username.trim().isNotEmpty) ...[
                                  const SizedBox(height: 1),
                                  Text(
                                    '@${tech.username} • Teknisi',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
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
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppConstants.brandNavy
                                  : AppConstants.surfacePrimary,
                              borderRadius:
                                  BorderRadius.circular(AppStyle.radiusPill),
                              border: Border.all(
                                color: selected
                                    ? AppConstants.brandNavy
                                    : AppConstants.hairlineBorderStrong,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  selected
                                      ? Icons.check_rounded
                                      : Icons.add_rounded,
                                  size: 14,
                                  color: selected
                                      ? Colors.white
                                      : AppConstants.brandNavy,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  selected ? 'Dipilih' : 'Tambah',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: selected
                                        ? Colors.white
                                        : AppConstants.brandNavy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            const SizedBox(height: 10),

            // 2. Tanggal Instalasi
            const Text(
              'Tanggal Pemasangan',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(AppStyle.radiusControl),
              onTap: _isSaving ? null : _pickDate,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                decoration: AppStyle.groupedWell(),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                      color: AppConstants.brandNavy,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _formatDate(_selectedDate),
                        style: AppStyle.tabularNumber.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                    ),
                    const Text(
                      'Ubah',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.brandNavy,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // 3. Jam Pemasangan (Custom)
            const Text(
              'Jam Pemasangan (Custom)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _timeController,
                    enabled: !_isSaving,
                    textInputAction: TextInputAction.next,
                    style: AppStyle.tabularNumber.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppConstants.textPrimary,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Contoh: 09:30 WIB atau 10:00 - 11:30',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      prefixIcon: Icon(
                        Icons.schedule_rounded,
                        size: 18,
                        color: AppConstants.brandNavy,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: _isSaving ? null : _pickTime,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      minimumSize: const Size(0, 44),
                    ),
                    icon: const Icon(Icons.access_time_rounded, size: 17),
                    label: const Text('Pilih Jam'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 4. Catatan Leader untuk Teknisi
            const Text(
              'Catatan Teknis / ODP (Opsional)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText:
                    'Contoh: Tarik dari ODP-CKD-04 Port 3, rumah pagar hitam',
              ),
            ),
            const SizedBox(height: 20),

            // Tombol Simpan Jadwal
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _submitSchedule,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 19),
                label: Text(
                  _isSaving
                      ? 'Menyimpan Jadwal...'
                      : 'Tetapkan Jadwal Teknisi',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
