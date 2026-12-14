import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../../models/customer_model.dart';
import '../../services/app_branding_service.dart';
import '../../services/stab_pdf_service.dart';
import '../../services/stab_storage_service.dart';
import '../../utils/constants.dart';

class StabDocumentScreen extends StatefulWidget {
  final CustomerModel customer;

  /// Jika `true`, layar dibuka dari menu Teknisi:
  /// menampilkan data STAB yang sudah diisi Admin + area TTD digital Pelanggan
  /// + akses pratinjau/cetak/unduh PDF.
  final bool isTechnicianMode;

  const StabDocumentScreen({
    super.key,
    required this.customer,
    this.isTechnicianMode = false,
  });

  @override
  State<StabDocumentScreen> createState() => _StabDocumentScreenState();
}

class _StabDocumentScreenState extends State<StabDocumentScreen> {
  // I. DATA PELANGGAN
  late final TextEditingController _namaController;
  late final TextEditingController _nikController;
  late final TextEditingController _alamatController;
  late final TextEditingController _hpController;
  late final TextEditingController _emailController;
  late final TextEditingController _picController;
  late final TextEditingController _odcController;
  late final TextEditingController _odpController;

  // II. LAYANAN
  late String _selectedService;
  late final TextEditingController _otherServiceController;
  late final TextEditingController _tanggalAktifasiController;
  late final TextEditingController _idPelangganController;
  late final TextEditingController _lokasiController;

  // III. BERITA PEMASANGAN ALAT
  final List<_EquipmentRowControllers> _equipmentRows = [];

  // PENGESAHAN
  late final TextEditingController _companySignerController;
  Uint8List? _companySignatureBytes;
  Uint8List? _customerSignatureBytes;

  bool _isLoadingSaved = true;
  bool _isSaving = false;
  bool _savedByAdmin = false;

  @override
  void initState() {
    super.initState();
    final initial = StabFormData.fromCustomer(widget.customer);

    _namaController = TextEditingController();
    _nikController = TextEditingController();
    _alamatController = TextEditingController();
    _hpController = TextEditingController();
    _emailController = TextEditingController();
    _picController = TextEditingController();
    _odcController = TextEditingController();
    _odpController = TextEditingController();
    _otherServiceController = TextEditingController();
    _tanggalAktifasiController = TextEditingController();
    _idPelangganController = TextEditingController();
    _lokasiController = TextEditingController();
    _companySignerController = TextEditingController();
    _selectedService = '';

    _applyFormData(initial);
    _loadSavedStab();
  }

  void _applyFormData(StabFormData data) {
    _namaController.text = data.namaPelanggan;
    _nikController.text = data.nik;
    _alamatController.text = data.alamatPelanggan;
    _hpController.text = data.handphone;
    _emailController.text = data.email;
    _picController.text = data.pic;
    _odcController.text = data.odc;
    _odpController.text = data.odp;

    _selectedService = data.jenisLayanan;
    _otherServiceController.text = data.layananLainnya;
    _tanggalAktifasiController.text = data.tanggalAktifasi;
    _idPelangganController.text = data.idPelanggan;
    _lokasiController.text = data.lokasiPenyambungan;

    for (final row in _equipmentRows) {
      row.dispose();
    }
    _equipmentRows.clear();

    for (final item in data.equipmentList) {
      if (item.name.isNotEmpty ||
          item.qty.isNotEmpty ||
          item.unit.isNotEmpty ||
          item.note.isNotEmpty) {
        _equipmentRows.add(_EquipmentRowControllers.fromItem(item));
      }
    }
    if (_equipmentRows.isEmpty) {
      _equipmentRows.add(_EquipmentRowControllers());
    }

    _companySignerController.text = data.namaPerusahaanTtd;
    _companySignatureBytes = data.companySignatureBytes;
    _customerSignatureBytes = data.customerSignatureBytes;
    _savedByAdmin = data.savedByAdmin;
  }

  Future<void> _loadSavedStab() async {
    try {
      final saved = await StabStorageService.loadStabData(widget.customer.id);
      if (saved != null && mounted) {
        setState(() {
          _applyFormData(saved);
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingSaved = false);
      }
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _nikController.dispose();
    _alamatController.dispose();
    _hpController.dispose();
    _emailController.dispose();
    _picController.dispose();
    _odcController.dispose();
    _odpController.dispose();
    _otherServiceController.dispose();
    _tanggalAktifasiController.dispose();
    _idPelangganController.dispose();
    _lokasiController.dispose();
    _companySignerController.dispose();
    for (final row in _equipmentRows) {
      row.dispose();
    }
    super.dispose();
  }

  StabFormData _collectFormData() {
    return StabFormData(
      namaPelanggan: _namaController.text.trim(),
      nik: _nikController.text.trim(),
      alamatPelanggan: _alamatController.text.trim(),
      handphone: _hpController.text.trim(),
      email: _emailController.text.trim(),
      pic: _picController.text.trim(),
      odc: _odcController.text.trim(),
      odp: _odpController.text.trim(),
      jenisLayanan: _selectedService,
      layananLainnya: _otherServiceController.text.trim(),
      tanggalAktifasi: _tanggalAktifasiController.text.trim(),
      idPelanggan: _idPelangganController.text.trim(),
      lokasiPenyambungan: _lokasiController.text.trim(),
      equipmentList: _equipmentRows
          .map(
            (r) => StabEquipmentItem(
              name: r.name.text.trim(),
              qty: r.qty.text.trim(),
              unit: r.unit.text.trim(),
              note: r.note.text.trim(),
            ),
          )
          .toList(),
      namaPerusahaanTtd: _companySignerController.text.trim(),
      companySignatureBytes: _companySignatureBytes,
      customerSignatureBytes: _customerSignatureBytes,
      savedByAdmin: widget.isTechnicianMode ? _savedByAdmin : true,
    );
  }

  Future<bool> _saveToCloud({bool showFeedback = true}) async {
    if (_isSaving) return false;
    setState(() => _isSaving = true);
    try {
      final data = _collectFormData();
      final synced = await StabStorageService.saveStabData(
        customerId: widget.customer.id,
        data: data,
        updatedBy: widget.isTechnicianMode ? 'teknisi' : 'admin',
      );
      if (mounted) {
        if (!widget.isTechnicianMode) {
          setState(() => _savedByAdmin = true);
        }
        if (showFeedback) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                synced
                    ? (widget.isTechnicianMode
                          ? 'Tanda tangan pelanggan tersimpan & tersinkron ke Admin.'
                          : 'STAB tersimpan & siap diakses dari HP Teknisi.')
                    : 'Tersimpan lokal (gagal sinkron ke cloud, periksa koneksi internet).',
              ),
              backgroundColor: synced
                  ? AppConstants.statusSuccess
                  : AppConstants.statusWarning,
            ),
          );
        }
      }
      return synced;
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

Future<void> _openSignaturePad({required bool isCompany}) async {
    final result = await showDialog<Uint8List>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SignaturePadDialog(
        title: isCompany
            ? 'TTD Digital ${AppBrandingService().appName}'
            : 'TTD Digital Pelanggan',
      ),
    );
    if (result != null && mounted) {
      setState(() {
        if (isCompany) {
          _companySignatureBytes = result;
        } else {
          _customerSignatureBytes = result;
        }
      });
    }
  }

  Future<void> _pickActivationDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: widget.customer.completedAt ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      const months = [
        'Januari',
        'Februari',
        'Maret',
        'April',
        'Mei',
        'Juni',
        'Juli',
        'Agustus',
        'September',
        'Oktober',
        'November',
        'Desember',
      ];
      setState(() {
        _tanggalAktifasiController.text =
            '${picked.day} ${months[picked.month - 1]} ${picked.year}';
      });
    }
  }

  Future<void> _openPdfPreview({bool saveFirst = false}) async {
    if (saveFirst) {
      await _saveToCloud(showFeedback: false);
    }
    if (!mounted) return;
    final data = _collectFormData();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StabPdfPreviewScreen(data: data)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasCustomerSig =
        _customerSignatureBytes != null && _customerSignatureBytes!.isNotEmpty;

    return Scaffold(
      backgroundColor: AppConstants.surfaceSecondary,
      appBar: AppBar(
        title: Text(
          widget.isTechnicianMode ? 'STAB & TTD Pelanggan' : 'Buat Surat STAB',
        ),
        backgroundColor: AppConstants.surfacePrimary,
        foregroundColor: AppConstants.textPrimary,
        elevation: 0,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
        actions: [
          TextButton.icon(
            onPressed: _isLoadingSaved
                ? null
                : () => _openPdfPreview(saveFirst: !widget.isTechnicianMode),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('Akses PDF'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _isLoadingSaved
          ? const Center(child: CircularProgressIndicator())
          : widget.isTechnicianMode
          ? _buildTechnicianBody(hasCustomerSig)
          : _buildAdminBody(hasCustomerSig),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: AppConstants.surfacePrimary,
            border: Border(top: BorderSide(color: AppConstants.hairlineBorder)),
          ),
          child: widget.isTechnicianMode
              ? Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton.icon(
                          onPressed: _isSaving
                              ? null
                              : () => _openPdfPreview(saveFirst: false),
                          icon: const Icon(
                            Icons.picture_as_pdf_outlined,
                            size: 18,
                          ),
                          label: const Text('Lihat PDF'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 46,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppConstants.brandNavy,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppStyle.radiusControl,
                              ),
                            ),
                          ),
                          onPressed: _isSaving
                              ? null
                              : () => _saveToCloud(showFeedback: true),
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.save_outlined, size: 18),
                          label: Text(
                            _isSaving ? 'Menyimpan...' : 'Simpan TTD Pelanggan',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton.icon(
                          onPressed: _isSaving
                              ? null
                              : () => _saveToCloud(showFeedback: true),
                          icon: const Icon(
                            Icons.cloud_upload_outlined,
                            size: 18,
                          ),
                          label: const Text('Simpan ke Teknisi'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppConstants.brandNavy,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppStyle.radiusControl,
                              ),
                            ),
                          ),
                          onPressed: _isSaving
                              ? null
                              : () => _openPdfPreview(saveFirst: true),
                          icon: const Icon(Icons.print_outlined, size: 18),
                          label: const Text(
                            'Simpan & PDF',
                            style: TextStyle(fontWeight: FontWeight.w600),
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

  Widget _buildTechnicianBody(bool hasCustomerSig) {
    final data = _collectFormData();
    final activeService = data.jenisLayanan.isNotEmpty
        ? data.jenisLayanan
        : (data.layananLainnya.isNotEmpty ? data.layananLainnya : '-');
    final filledEquip = data.equipmentList
        .where((e) => e.name.trim().isNotEmpty)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        // Status banner untuk Teknisi
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _savedByAdmin
                ? AppConstants.statusSuccessBg
                : AppConstants.statusWarningBg,
            borderRadius: BorderRadius.circular(AppStyle.radiusCard),
            border: Border.all(
              color:
                  (_savedByAdmin
                          ? AppConstants.statusSuccess
                          : AppConstants.statusWarning)
                      .withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                _savedByAdmin
                    ? Icons.verified_outlined
                    : Icons.info_outline_rounded,
                size: 18,
                color: _savedByAdmin
                    ? AppConstants.statusSuccess
                    : AppConstants.statusWarning,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _savedByAdmin
                      ? 'Data STAB sudah diisi oleh Admin. Pelanggan dapat meninjau ringkasan atau PDF, lalu tanda tangan digital langsung di bawah.'
                      : 'Admin belum menyimpan STAB khusus. Data otomatis diambil dari pendaftaran; pelanggan tetap bisa tanda tangan digital di sini.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppConstants.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Ringkasan STAB dari Admin
        _buildSectionCard(
          title: 'RINGKASAN DATA STAB',
          trailing: TextButton.icon(
            onPressed: () => _openPdfPreview(saveFirst: false),
            icon: const Icon(Icons.visibility_outlined, size: 16),
            label: const Text('Buka PDF'),
          ),
          children: [
            _buildSummaryRow('Nama Pelanggan', data.namaPelanggan),
            if (data.nik.isNotEmpty) _buildSummaryRow('NIK', data.nik),
            _buildSummaryRow('Alamat', data.alamatPelanggan),
            _buildSummaryRow('Handphone', data.handphone),
            if (data.email.isNotEmpty) _buildSummaryRow('Email', data.email),
            if (data.pic.isNotEmpty) _buildSummaryRow('PIC', data.pic),
            if (data.odc.isNotEmpty) _buildSummaryRow('ODC', data.odc),
            if (data.odp.isNotEmpty) _buildSummaryRow('ODP', data.odp),
            const Divider(height: 18),
            _buildSummaryRow('Jenis Layanan', activeService),
            _buildSummaryRow('Tanggal Aktifasi', data.tanggalAktifasi),
            _buildSummaryRow('ID Pelanggan', data.idPelanggan),
            if (filledEquip.isNotEmpty) ...[
              const Divider(height: 18),
              const Text(
                'Alat Terpasang:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppConstants.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              ...filledEquip.map(
                (e) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    '• ${e.name} (${e.qty} ${e.unit}) — ${e.note}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),

        // TTD Digital (2 Kolom) — Pelanggan bisa TTD langsung di HP Teknisi
        _buildSectionCard(
          title: 'TANDA TANGAN DIGITAL PELANGGAN',
          children: [
            Text(
              hasCustomerSig
                  ? 'Tanda tangan pelanggan sudah terisi. Ketuk kotak Pelanggan jika ingin mengulang, lalu tekan "Simpan TTD Pelanggan".'
                  : 'Minta pelanggan mengetuk kotak "Pelanggan" di bawah untuk membubuhkan tanda tangan digital.',
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: AppConstants.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildSignatureSlotCard(
                    label: AppBrandingService().appName,
                    signatureBytes: _companySignatureBytes,
                    readOnly: true,
                    emptyLabel: 'Menunggu TTD Admin',
                    onTap: () {},
                    onClear: () {},
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildSignatureSlotCard(
                    label: 'Pelanggan',
                    signatureBytes: _customerSignatureBytes,
                    emptyLabel: 'Ketuk untuk TTD',
                    onTap: () => _openSignaturePad(isCompany: false),
                    onClear: () =>
                        setState(() => _customerSignatureBytes = null),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppConstants.textSecondary,
              ),
            ),
          ),
          const Text(': ', style: TextStyle(fontSize: 12.5)),
          Expanded(
            child: Text(
              value.trim().isEmpty ? '-' : value.trim(),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminBody(bool hasCustomerSig) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        // Info banner + status sinkronisasi
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppConstants.brandNavySoft,
            borderRadius: BorderRadius.circular(AppStyle.radiusCard),
            border: Border.all(
              color: AppConstants.brandNavy.withValues(alpha: 0.2),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: AppConstants.brandNavy,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Isi kolom STAB lalu tekan "Simpan ke Teknisi" agar teknisi bisa membuka STAB ini dan meminta TTD digital pelanggan di lokasi.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              if (_savedByAdmin || hasCustomerSig) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (_savedByAdmin)
                      _buildStatusBadge(
                        'Tersimpan untuk Teknisi',
                        AppConstants.brandNavy,
                        Colors.white,
                      ),
                    if (hasCustomerSig)
                      _buildStatusBadge(
                        'Sudah TTD Pelanggan',
                        AppConstants.statusSuccess,
                        Colors.white,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // I. DATA PELANGGAN
        _buildSectionCard(
          title: 'I. DATA PELANGGAN',
          children: [
            _buildTextField(_namaController, 'Nama Pelanggan'),
            _buildTextField(
              _nikController,
              'NIK',
              hint: 'Kosongkan jika belum ada',
              keyboardType: TextInputType.number,
            ),
            _buildTextField(_alamatController, 'Alamat Pelanggan', maxLines: 2),
            _buildTextField(
              _hpController,
              'Handphone',
              keyboardType: TextInputType.phone,
            ),
            _buildTextField(
              _emailController,
              'Email',
              hint: 'Kosongkan jika belum ada',
              keyboardType: TextInputType.emailAddress,
            ),
            _buildTextField(
              _picController,
              'PIC',
              hint: 'Nama PIC / Teknisi (opsional)',
            ),
            Row(
              children: [
                Expanded(
                  child: _buildTextField(
                    _odcController,
                    'ODC',
                    hint: 'Opsional',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTextField(
                    _odpController,
                    'ODP',
                    hint: 'Kode ODP / Port',
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),

        // II. LAYANAN
        _buildSectionCard(
          title: 'II. LAYANAN',
          children: [
            const Text(
              'Jenis Layanan (Checkbox Template)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppConstants.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: StabFormData.standardServices.map((svc) {
                final selected = _selectedService == svc;
                return FilterChip(
                  label: Text(svc),
                  selected: selected,
                  selectedColor: AppConstants.brandNavySoft,
                  checkmarkColor: AppConstants.brandNavy,
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? AppConstants.brandNavy
                        : AppConstants.textPrimary,
                  ),
                  onSelected: (val) {
                    setState(() {
                      _selectedService = val ? svc : '';
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            _buildTextField(
              _otherServiceController,
              'Paket / Layanan Lainnya (Opsional)',
              hint:
                  'Otomatis terisi jika paket tidak termasuk 4 pilihan di atas',
            ),
            _buildTextField(
              _tanggalAktifasiController,
              'Tanggal Aktifasi',
              suffixIcon: IconButton(
                tooltip: 'Pilih Tanggal',
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                onPressed: _pickActivationDate,
              ),
            ),
            _buildTextField(
              _idPelangganController,
              'ID Pelanggan',
              hint: 'Nomor registrasi / ID pelanggan',
            ),
            _buildTextField(
              _lokasiController,
              'Lokasi Penyambungan',
              maxLines: 2,
            ),
          ],
        ),
        const SizedBox(height: 14),

        // III. BERITA PEMASANGAN ALAT
        _buildSectionCard(
          title: 'III. BERITA PEMASANGAN ALAT',
          trailing: TextButton.icon(
            onPressed: _equipmentRows.length >= 6
                ? null
                : () {
                    setState(() {
                      _equipmentRows.add(_EquipmentRowControllers());
                    });
                  },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Tambah Baris'),
          ),
          children: [
            ...List.generate(_equipmentRows.length, (index) {
              final row = _equipmentRows[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppConstants.surfaceSecondary,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppConstants.hairlineBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Alat #${index + 1}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppConstants.brandNavy,
                          ),
                        ),
                        const Spacer(),
                        if (_equipmentRows.length > 1)
                          InkWell(
                            onTap: () {
                              setState(() {
                                final removed = _equipmentRows.removeAt(index);
                                removed.dispose();
                              });
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: AppConstants.brandRed,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildTextField(
                      row.name,
                      'Nama Barang / Alat',
                      hint: 'Contoh: Access Point / Drop Core',
                    ),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: _buildTextField(
                            row.qty,
                            'Qty',
                            hint: '1',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 3,
                          child: _buildTextField(
                            row.unit,
                            'Satuan',
                            hint: 'Unit / Lot',
                          ),
                        ),
                      ],
                    ),
                    _buildTextField(
                      row.note,
                      'Keterangan',
                      hint: 'Contoh: Status dipinjamkan',
                      bottomPadding: 0,
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
        const SizedBox(height: 14),

        // PENGESAHAN & TTD DIGITAL (2 KOLOM)
// PENGESAHAN & TTD DIGITAL (2 KOLOM)
        _buildSectionCard(
          title: 'PENGESAHAN & TANDA TANGAN DIGITAL',
          children: [
            _buildTextField(
              _companySignerController,
              'Nama Perwakilan ${AppBrandingService().appName} (Opsional)',
              hint: 'Kosongkan jika ingin ditulis tangan saat tanda tangan',
            ),
            const Text(
              'Ketuk kotak di bawah untuk tanda tangan digital (TTD Pelanggan juga bisa diisi melalui HP Teknisi):',
              style: TextStyle(fontSize: 12, color: AppConstants.textSecondary),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildSignatureSlotCard(
                    label: AppBrandingService().appName,
                    signatureBytes: _companySignatureBytes,
                    readOnly: _companySignatureBytes != null &&
                        _companySignatureBytes!.isNotEmpty,
                    onTap: () => _openSignaturePad(isCompany: true),
                    onClear: () {},
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildSignatureSlotCard(
                    label: 'Pelanggan',
                    signatureBytes: _customerSignatureBytes,
                    onTap: () => _openSignaturePad(isCompany: false),
                    onClear: () =>
                        setState(() => _customerSignatureBytes = null),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatusBadge(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }

  Widget _buildSignatureSlotCard({
    required String label,
    required Uint8List? signatureBytes,
    required VoidCallback onTap,
    required VoidCallback onClear,
    bool readOnly = false,
    String emptyLabel = 'Ketuk untuk TTD',
  }) {
    final hasSignature = signatureBytes != null && signatureBytes.isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: AppConstants.surfaceSecondary,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: hasSignature
              ? AppConstants.brandNavy.withValues(alpha: 0.45)
              : AppConstants.hairlineBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 6, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                ),
                if (hasSignature && !readOnly)
                  InkWell(
                    onTap: onClear,
                    borderRadius: BorderRadius.circular(6),
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: AppConstants.brandRed,
                      ),
                    ),
                  )
                else if (hasSignature && readOnly)
                  const Tooltip(
                    message: 'TTD sudah dikunci',
                    child: Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(
                        Icons.lock_outline_rounded,
                        size: 15,
                        color: AppConstants.statusSuccess,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          InkWell(
            onTap: readOnly ? null : onTap,
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(10),
            ),
            child: Container(
              height: 92,
              margin: const EdgeInsets.fromLTRB(8, 2, 8, 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppConstants.hairlineBorder),
              ),
              alignment: Alignment.center,
              child: hasSignature
                  ? Padding(
                      padding: const EdgeInsets.all(6),
                      child: Image.memory(signatureBytes, fit: BoxFit.contain),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          readOnly
                              ? Icons.hourglass_empty_rounded
                              : Icons.draw_outlined,
                          size: 22,
                          color: AppConstants.textTertiary,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          emptyLabel,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11,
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

  Widget _buildSectionCard({
    required String title,
    required List<Widget> children,
    Widget? trailing,
  }) {
    return Container(
      decoration: AppStyle.card(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    color: AppConstants.brandNavy,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label, {
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    Widget? suffixIcon,
    double bottomPadding = 12,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        style: const TextStyle(fontSize: 13.5, color: AppConstants.textPrimary),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          suffixIcon: suffixIcon,
          isDense: true,
          filled: true,
          fillColor: AppConstants.surfacePrimary,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppConstants.hairlineBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppConstants.hairlineBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(
              color: AppConstants.brandNavy,
              width: 1.4,
            ),
          ),
        ),
      ),
    );
  }
}

class _EquipmentRowControllers {
  final TextEditingController name;
  final TextEditingController qty;
  final TextEditingController unit;
  final TextEditingController note;

  _EquipmentRowControllers({
    String name = '',
    String qty = '',
    String unit = '',
    String note = '',
  }) : name = TextEditingController(text: name),
       qty = TextEditingController(text: qty),
       unit = TextEditingController(text: unit),
       note = TextEditingController(text: note);

  factory _EquipmentRowControllers.fromItem(StabEquipmentItem item) {
    return _EquipmentRowControllers(
      name: item.name,
      qty: item.qty,
      unit: item.unit,
      note: item.note,
    );
  }

  void dispose() {
    name.dispose();
    qty.dispose();
    unit.dispose();
    note.dispose();
  }
}

/// Layar Pratinjau, Cetak & Unduh PDF STAB (dapat diakses langsung dari Admin maupun Teknisi).
class StabPdfPreviewScreen extends StatelessWidget {
  final StabFormData data;

  const StabPdfPreviewScreen({super.key, required this.data});

  /// Helper 1-ketuk untuk membuka PDF STAB terbaru milik [customer] (memuat data tersimpan dari Firestore jika ada).
  static Future<void> openForCustomer(
    BuildContext context,
    CustomerModel customer,
  ) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    StabFormData? saved;
    try {
      saved = await StabStorageService.loadStabData(customer.id);
    } finally {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }
    if (!context.mounted) return;
    final stabData = saved ?? StabFormData.fromCustomer(customer);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StabPdfPreviewScreen(data: stabData)),
    );
  }

  String get _fileName {
    final safeName = data.namaPelanggan
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return 'STAB_${safeName.isEmpty ? 'Pelanggan' : safeName}.pdf';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pratinjau STAB (PDF)'),
        backgroundColor: AppConstants.surfacePrimary,
        foregroundColor: AppConstants.textPrimary,
        elevation: 0,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: PdfPreview(
        build: (_) => StabPdfService.generatePdf(data),
        pdfFileName: _fileName,
        initialPageFormat: PdfPageFormat.a4,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        allowPrinting: true,
        allowSharing: true,
      ),
    );
  }
}

class _SignaturePadDialog extends StatefulWidget {
  final String title;

  const _SignaturePadDialog({required this.title});

  @override
  State<_SignaturePadDialog> createState() => _SignaturePadDialogState();
}

class _SignaturePadDialogState extends State<_SignaturePadDialog> {
  final List<List<Offset>> _strokes = [];
  List<Offset>? _currentStroke;
  Size _canvasSize = Size.zero;
  bool _isSaving = false;

  bool get _hasStrokes => _strokes.any((s) => s.isNotEmpty);

  void _onPanStart(DragStartDetails details) {
    setState(() {
      _currentStroke = [details.localPosition];
      _strokes.add(_currentStroke!);
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final pos = details.localPosition;
    if (pos.dx < 0 ||
        pos.dy < 0 ||
        pos.dx > _canvasSize.width ||
        pos.dy > _canvasSize.height) {
      return;
    }
    setState(() {
      _currentStroke?.add(pos);
    });
  }

  void _onPanEnd(DragEndDetails details) {
    _currentStroke = null;
  }

  Future<void> _saveSignature() async {
    if (!_hasStrokes || _canvasSize.isEmpty || _isSaving) return;
    setState(() => _isSaving = true);

    try {
      const double scale = 2.0;
      final width = (_canvasSize.width * scale).ceil();
      final height = (_canvasSize.height * scale).ceil();
      final bounds = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, bounds);

      // Isi background putih solid agar buffer GPU Android (Impeller)
      // tidak memunculkan sisa memori layar/artefak hijau.
      canvas.drawRect(bounds, Paint()..color = Colors.white);

      canvas.scale(scale, scale);

      final paint = Paint()
        ..color = const Color(0xFF111827)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2.6
        ..style = PaintingStyle.stroke;

      for (final stroke in _strokes) {
        if (stroke.length == 1) {
          canvas.drawCircle(
            stroke.first,
            1.4,
            paint..style = PaintingStyle.fill,
          );
          paint.style = PaintingStyle.stroke;
        } else if (stroke.length > 1) {
          final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
          for (int i = 1; i < stroke.length; i++) {
            final prev = stroke[i - 1];
            final curr = stroke[i];
            final mid = Offset(
              (prev.dx + curr.dx) / 2,
              (prev.dy + curr.dy) / 2,
            );
            path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
          }
          path.lineTo(stroke.last.dx, stroke.last.dy);
          canvas.drawPath(path, paint);
        }
      }

      final picture = recorder.endRecording();
      final image = await picture.toImage(width, height);
      picture.dispose();
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();

      if (byteData != null && mounted) {
        Navigator.pop(context, byteData.buffer.asUint8List());
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Goreskan tanda tangan di area kotak putih di bawah ini.',
              style: TextStyle(fontSize: 12, color: AppConstants.textSecondary),
            ),
            const SizedBox(height: 12),
            Container(
              height: 210,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppConstants.brandNavy.withValues(alpha: 0.35),
                  width: 1.2,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _canvasSize = Size(
                      constraints.maxWidth,
                      constraints.maxHeight,
                    );
                    return GestureDetector(
                      onPanStart: _onPanStart,
                      onPanUpdate: _onPanUpdate,
                      onPanEnd: _onPanEnd,
                      child: CustomPaint(
                        size: _canvasSize,
                        painter: _SignaturePainter(strokes: _strokes),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _hasStrokes
                      ? () => setState(() => _strokes.clear())
                      : null,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Hapus'),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: 6),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.brandNavy,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _hasStrokes && !_isSaving ? _saveSignature : null,
                  icon: const Icon(Icons.check_rounded, size: 17),
                  label: Text(_isSaving ? 'Menyimpan...' : 'Simpan TTD'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SignaturePainter extends CustomPainter {
  final List<List<Offset>> strokes;
  _SignaturePainter({required this.strokes});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF111827)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke;

    for (final stroke in strokes) {
      if (stroke.length == 1) {
        canvas.drawCircle(stroke.first, 1.4, paint..style = PaintingStyle.fill);
        paint.style = PaintingStyle.stroke;
      } else if (stroke.length > 1) {
        final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
        for (int i = 1; i < stroke.length; i++) {
          final prev = stroke[i - 1];
          final curr = stroke[i];
          final mid = Offset((prev.dx + curr.dx) / 2, (prev.dy + curr.dy) / 2);
          path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
        }
        path.lineTo(stroke.last.dx, stroke.last.dy);
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) {
    // Hanya repaint jika data stroke berubah
    // Bandingkan jumlah stroke terlebih dahulu (optimasi cepat)
    if (oldDelegate.strokes.length != strokes.length) {
      return true;
    }
    // Bandingkan setiap stroke secara mendalam
    for (int i = 0; i < strokes.length; i++) {
      final oldStroke = oldDelegate.strokes[i];
      final newStroke = strokes[i];
      if (oldStroke.length != newStroke.length) {
        return true;
      }
      for (int j = 0; j < newStroke.length; j++) {
        if (oldStroke[j] != newStroke[j]) {
          return true;
        }
      }
    }
    return false;
  }
}