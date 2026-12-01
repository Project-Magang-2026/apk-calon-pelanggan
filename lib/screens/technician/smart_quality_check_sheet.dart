import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/customer_model.dart';
import '../../services/customer_repository.dart';
import '../../utils/constants.dart';

class SmartQualityCheckSheet extends StatefulWidget {
  final CustomerModel customer;

  const SmartQualityCheckSheet({super.key, required this.customer});

  @override
  State<SmartQualityCheckSheet> createState() => _SmartQualityCheckSheetState();
}

class _SmartQualityCheckSheetState extends State<SmartQualityCheckSheet> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _snController = TextEditingController();
  final TextEditingController _odpPortController = TextEditingController();
  final TextEditingController _attenuationController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  XFile? _pickedPhoto;
  double? _parsedAttenuation;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.customer.modemSerialNumber != null) {
      _snController.text = widget.customer.modemSerialNumber!;
    }
    if (widget.customer.odpPortUsed != null) {
      _odpPortController.text = widget.customer.odpPortUsed!;
    }
    if (widget.customer.opticalAttenuationDbm != null) {
      _attenuationController.text =
          widget.customer.opticalAttenuationDbm!.toString();
      _parsedAttenuation = widget.customer.opticalAttenuationDbm;
    }
  }

  @override
  void dispose() {
    _snController.dispose();
    _odpPortController.dispose();
    _attenuationController.dispose();
    super.dispose();
  }

  bool get _isAcceptable =>
      _parsedAttenuation != null &&
      _parsedAttenuation! >= -25.5 &&
      _parsedAttenuation! <= -14.0;

  bool get _hasNewPhoto => _pickedPhoto != null;

  bool get _canSubmit => _isAcceptable && _hasNewPhoto && !_isSubmitting;

  void _onAttenuationChanged(String value) {
    final normalized = value.trim().replaceAll(',', '.');
    setState(() {
      _parsedAttenuation = double.tryParse(normalized);
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1280,
      );
      if (file != null) {
        setState(() => _pickedPhoto = file);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal mengambil foto. Pastikan izin kamera/galeri aktif.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _submitReport() async {
    if (_pickedPhoto == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.customer.needsRevision
                ? 'Wajib melampirkan foto bukti perbaikan/revisi baru sebelum mengirim!'
                : 'Wajib melampirkan foto bukti instalasi sebelum mengirim!',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;
    if (!_isAcceptable || _parsedAttenuation == null) return;

    setState(() => _isSubmitting = true);

    final ok = await CustomerRepository().submitTechnicianReport(
      customerId: widget.customer.id,
      modemSerialNumber: _snController.text.trim(),
      odpPortUsed: _odpPortController.text.trim(),
      opticalAttenuationDbm: _parsedAttenuation!,
      installationPhotoUrl: _pickedPhoto!.path,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (ok) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Laporan terkirim! Menunggu verifikasi Leader.'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal mengirim laporan ke server. Coba lagi.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 16,
        bottom: bottomInset + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),

              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppConstants.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.speed_rounded,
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
                          widget.customer.needsRevision
                              ? 'Perbaikan Laporan Instalasi'
                              : 'Smart Quality Check & Laporan',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          '${widget.customer.fullName} • ${widget.customer.registrationCode}',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Catatan Revisi dari Leader (jika ada)
              if (widget.customer.needsRevision) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.report_problem_rounded,
                            size: 14,
                            color: Color(0xFFDC2626),
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Catatan Revisi dari Leader:',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        (widget.customer.adminFeedback != null &&
                                widget.customer.adminFeedback!.isNotEmpty)
                            ? widget.customer.adminFeedback!
                            : 'Mohon perbaiki hasil instalasi dan lampirkan foto bukti baru.',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF7F1D1D),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Input SN Modem / ONT
              TextFormField(
                controller: _snController,
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  labelText: 'Serial Number (SN) Modem / ONT *',
                  hintText: 'Contoh: ZTEG1234ABCD',
                  prefixIcon: const Icon(Icons.router_outlined, size: 18),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                validator: (val) =>
                    val == null || val.trim().isEmpty ? 'SN Modem wajib diisi' : null,
              ),
              const SizedBox(height: 12),

              // Input Port ODP
              TextFormField(
                controller: _odpPortController,
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  labelText: 'Port ODP yang Digunakan *',
                  hintText: 'Contoh: ODP-SRG-01 / Port 4',
                  prefixIcon: const Icon(
                    Icons.settings_input_component_outlined,
                    size: 18,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                validator: (val) =>
                    val == null || val.trim().isEmpty ? 'Port ODP wajib diisi' : null,
              ),
              const SizedBox(height: 12),

              // Input Redaman Optik (dBm)
              TextFormField(
                controller: _attenuationController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                onChanged: _onAttenuationChanged,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  labelText: 'Hasil Redaman OPM (dBm) *',
                  hintText: 'Contoh: -19.5 (Standar: -14.0 s/d -25.5)',
                  prefixIcon: const Icon(Icons.bolt_rounded, size: 18),
                  suffixText: 'dBm',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Nilai redaman wajib diisi';
                  }
                  if (!_isAcceptable) {
                    return 'Redaman harus di antara -14.0 s/d -25.5 dBm';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),

              // Indikator Kualitas Redaman
              _buildAttenuationIndicator(),
              const SizedBox(height: 16),

              // Header Upload Foto Bukti (Wajib)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.customer.needsRevision
                        ? 'Foto Bukti Perbaikan / Revisi *'
                        : 'Foto Bukti Instalasi (OPM / Modem) *',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _hasNewPhoto
                          ? const Color(0xFFDCFCE7)
                          : const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      _hasNewPhoto ? 'Foto Siap' : 'Wajib Diisi',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: _hasNewPhoto
                            ? const Color(0xFF15803D)
                            : const Color(0xFFDC2626),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Preview Foto
              if (_pickedPhoto != null)
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(
                        File(_pickedPhoto!.path),
                        height: 160,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: InkWell(
                        onTap: () => setState(() => _pickedPhoto = null),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              else
                Container(
                  height: 110,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFFCA5A5),
                      style: BorderStyle.solid,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_a_photo_outlined,
                        size: 30,
                        color: Colors.grey.shade500,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.customer.needsRevision
                            ? 'Ambil foto bukti perbaikan baru untuk membuka tombol kirim'
                            : 'Ambil foto bukti pemasangan untuk membuka tombol kirim',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),

              // Tombol Kamera & Galeri
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppConstants.primaryColor,
                        side: const BorderSide(color: AppConstants.primaryColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.camera_alt_rounded, size: 16),
                      label: const Text(
                        'Kamera',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () => _pickImage(ImageSource.camera),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppConstants.primaryColor,
                        side: const BorderSide(color: AppConstants.primaryColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.photo_library_rounded, size: 16),
                      label: const Text(
                        'Galeri',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () => _pickImage(ImageSource.gallery),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Tombol Kirim Laporan (Terkunci jika redaman tidak valid atau foto belum dilampirkan)
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _canSubmit
                        ? AppConstants.primaryColor
                        : Colors.grey.shade400,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          _canSubmit
                              ? Icons.send_rounded
                              : Icons.lock_outline_rounded,
                          size: 16,
                        ),
                  label: Text(
                    _isSubmitting
                        ? 'Mengirim Laporan...'
                        : !_isAcceptable
                            ? 'Terkunci (Perbaiki Redaman Dahulu)'
                            : !_hasNewPhoto
                                ? 'Terkunci (Wajib Lampirkan Foto Bukti)'
                                : (widget.customer.needsRevision
                                    ? 'Kirim Ulang Laporan ke Leader'
                                    : 'Kirim Laporan ke Leader'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: _canSubmit ? _submitReport : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAttenuationIndicator() {
    if (_parsedAttenuation == null) {
      return Text(
        'Standar SOP redaman optik: -14.0 dBm sampai -25.5 dBm.',
        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
      );
    }

    final bool ok = _isAcceptable;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: ok ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: ok ? const Color(0xFF86EFAC) : const Color(0xFFFCA5A5),
        ),
      ),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
            size: 15,
            color: ok ? const Color(0xFF15803D) : const Color(0xFFDC2626),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              ok
                  ? 'Redaman $_parsedAttenuation dBm sesuai standar SOP.'
                  : 'Redaman $_parsedAttenuation dBm di luar batas SOP (-14.0 s/d -25.5 dBm).',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: ok ? const Color(0xFF15803D) : const Color(0xFFDC2626),
              ),
            ),
          ),
        ],
      ),
    );
  }
}