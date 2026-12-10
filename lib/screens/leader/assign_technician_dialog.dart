import 'package:material_ui/material_ui.dart';
import '../../models/customer_model.dart';
import '../../services/customer_repository.dart';
import '../../utils/constants.dart';

class AssignTechnicianDialog extends StatefulWidget {
  final CustomerModel customer;

  const AssignTechnicianDialog({super.key, required this.customer});

  @override
  State<AssignTechnicianDialog> createState() => _AssignTechnicianDialogState();
}

class _AssignTechnicianDialogState extends State<AssignTechnicianDialog> {
  final List<String> _teams = const [
    'Tim Alpha (Budi & Doni)',
    'Tim Beta (Agus & Rian)',
    'Tim Gamma (Eko & Fajar)',
  ];

  final List<String> _timeSlots = const [
    '08:00 - 10:00',
    '10:00 - 12:00',
    '13:00 - 15:00',
    '15:00 - 17:00',
  ];

  late String _selectedTeam;
  late DateTime _selectedDate;
  late String _selectedSlot;
  late TextEditingController _notesController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedTeam = (widget.customer.assignedTechnician != null &&
            _teams.contains(widget.customer.assignedTechnician))
        ? widget.customer.assignedTechnician!
        : _teams.first;
    _selectedDate = widget.customer.scheduledDate ?? DateTime.now();
    _selectedSlot = (widget.customer.scheduledTimeSlot != null &&
            _timeSlots.contains(widget.customer.scheduledTimeSlot))
        ? widget.customer.scheduledTimeSlot!
        : _timeSlots.first;
    _notesController = TextEditingController(
      text: widget.customer.adminNotes ?? '',
    );
  }

  @override
  void dispose() {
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

  Future<void> _submitSchedule() async {
    setState(() => _isSaving = true);

    final ok = await CustomerRepository().assignTechnician(
      customerId: widget.customer.id,
      technicianName: _selectedTeam,
      scheduledDate: _selectedDate,
      timeSlot: _selectedSlot,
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
            'Jadwal ${widget.customer.fullName} ditugaskan ke $_selectedTeam.',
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

            // 1. Pilih Tim Teknisi
            const Text(
              'Tim Teknisi Lapangan',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            ..._teams.map((team) {
              final bool selected = _selectedTeam == team;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppStyle.radiusControl),
                  onTap: _isSaving
                      ? null
                      : () => setState(() => _selectedTeam = team),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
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
                        Icon(
                          Icons.engineering_outlined,
                          size: 18,
                          color: selected
                              ? AppConstants.brandNavy
                              : AppConstants.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            team,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight:
                                  selected ? FontWeight.w600 : FontWeight.w500,
                              color: selected
                                  ? AppConstants.brandNavy
                                  : AppConstants.textPrimary,
                            ),
                          ),
                        ),
                        Icon(
                          selected
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_off_rounded,
                          size: 19,
                          color: selected
                              ? AppConstants.brandNavy
                              : AppConstants.textTertiary,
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

            // 3. Slot Waktu
            const Text(
              'Sesi Waktu Kunjungan',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _timeSlots.map((slot) {
                final bool selected = _selectedSlot == slot;
                return GestureDetector(
                  onTap: _isSaving
                      ? null
                      : () => setState(() => _selectedSlot = slot),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppConstants.brandNavy
                          : AppConstants.surfaceSecondary,
                      borderRadius:
                          BorderRadius.circular(AppStyle.radiusControl),
                      border: Border.all(
                        color: selected
                            ? AppConstants.brandNavy
                            : AppConstants.hairlineBorder,
                      ),
                    ),
                    child: Text(
                      slot,
                      style: AppStyle.tabularNumber.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color:
                            selected ? Colors.white : AppConstants.textPrimary,
                      ),
                    ),
                  ),
                );
              }).toList(),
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
                hintText: 'Contoh: Tarik dari ODP-CKD-04 Port 3, rumah pagar hitam',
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
                  _isSaving ? 'Menyimpan Jadwal...' : 'Tetapkan Jadwal Teknisi',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}