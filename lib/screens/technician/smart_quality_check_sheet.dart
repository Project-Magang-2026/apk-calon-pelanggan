import 'dart:convert';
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
  final TextEditingController _attenuationController = TextEditingController();
  final TextEditingController _snController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  XFile? _pickedPhoto;
  double? _attenuationValue;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.customer.opticalAttenuationDbm != null) {
      _attenuationValue = widget.customer.opticalAttenuationDbm;
      _attenuationController.text =
          widget.customer.opticalAttenuationDbm!.toString();
    } else {
      _attenuationValue = -21.5;
      _attenuationController.text = '-21.5';
    }

    _snController.text = widget.customer.modemSerialNumber ?? 'ZTEG-F670L-';
  }

  @override
  void dispose() {
    _attenuationController.dispose();
    _snController.dispose();
    super.dispose();
  }

  bool get _isAcceptable =>
      _attenuationValue != null &&
      _attenuationValue! >= -25.5 &&
      _attenuationValue! <= -14.0;

  bool get _hasNewPhoto => _pickedPhoto != null;

  bool get _canSubmit => _isAcceptable && _hasNewPhoto && !_isSubmitting;

  void _onAttenuationChanged(String val) {
    final parsed = double.tryParse(val.trim().replaceAll(',', '.'));
    setState(() => _attenuationValue = parsed);
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final photo = await _picker.pickImage(
        source: source,
        imageQuality: 50,
        maxWidth: 800,
      );
      if (photo != null) {
        setState(() => _pickedPhoto = photo);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            source == ImageSource.camera
                ? 'Gagal membuka kamera. Pastikan izin kamera aktif.'
                : 'Gagal membuka galeri. Pastikan izin penyimpanan aktif.',
          ),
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
                ? 'Wajib melampirkan foto bukti perbaikan baru sebelum mengirim!'
                : 'Wajib melampirkan foto bukti pemasangan sebelum mengirim!',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (_snController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Serial Number (SN) Modem wajib diisi.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (!_isAcceptable || _attenuationValue == null) return;

    setState(() => _isSubmitting = true);

    final bytes = await _pickedPhoto!.readAsBytes();
    final base64Photo = 'data:image/jpeg;base64,${base64Encode(bytes)}';

    final ok = await CustomerRepository().submitTechnicianReport(
      customerId: widget.customer.id,
      modemSerialNumber: _snController.text.trim(),
      odpPortUsed: '-',
      opticalAttenuationDbm: _attenuationValue!,
      installationPhotoUrl: base64Photo,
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
        left: 20,
        right: 20,
        top: 14,
        bottom: bottomInset + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F7FA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.verified_outlined,
                    color: Color(0xFF00838F),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.customer.needsRevision
                            ? 'Perbaikan & Revisi Pemasangan'
                            : 'Quality Control & Selesai Pasang',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        'Pelanggan: ${widget.customer.fullName}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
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
            const Text(
              'Pengukuran Redaman Optik (Optical Power)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Masukkan hasil ukur dari alat OPM di rumah pelanggan',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _isAcceptable
                    ? const Color(0xFFF0FDF4)
                    : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isAcceptable
                      ? const Color(0xFF86EFAC)
                      : const Color(0xFFFCA5A5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _attenuationController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          onChanged: _onAttenuationChanged,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: _isAcceptable
                                ? const Color(0xFF15803D)
                                : const Color(0xFFDC2626),
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      const Text(
                        'dBm',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        _isAcceptable
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded,
                        color: _isAcceptable
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFDC2626),
                        size: 24,
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 15,
                        color: _isAcceptable
                            ? const Color(0xFF15803D)
                            : const Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _isAcceptable
                              ? 'Sinyal Sangat Baik (Memenuhi Standar)'
                              : 'Redaman di luar standar (-14.0 s/d -25.5 dBm)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _isAcceptable
                                ? const Color(0xFF15803D)
                                : const Color(0xFFDC2626),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Serial Number (SN) Modem / ONT',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _snController,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Contoh: ZTEG1234ABCD',
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              widget.customer.needsRevision
                  ? 'Foto Bukti Perbaikan *'
                  : 'Foto Bukti Pemasangan *',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickPhoto(ImageSource.camera),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppConstants.primaryColor,
                      side: const BorderSide(color: AppConstants.primaryColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.camera_alt_outlined, size: 16),
                    label: const Text(
                      'Buka Kamera',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickPhoto(ImageSource.gallery),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0077B6),
                      side: const BorderSide(color: Color(0xFF0077B6)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.photo_library_outlined, size: 16),
                    label: const Text(
                      'Buka Galeri',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _hasNewPhoto
                      ? const Color(0xFF4ADE80)
                      : const Color(0xFFFCA5A5),
                  width: 1.5,
                ),
              ),
              child: _hasNewPhoto
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(_pickedPhoto!.path),
                            height: 165,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(
                              Icons.check_circle,
                              color: Colors.green,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Foto Berhasil Dipilih (${_pickedPhoto!.name})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(vertical: 22),
                      child: Column(
                        children: [
                          Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 32,
                            color: Colors.grey.shade500,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.customer.needsRevision
                                ? 'Pilih foto bukti perbaikan dari kamera atau galeri'
                                : 'Pilih foto bukti pemasangan dari kamera atau galeri',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.red.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _canSubmit
                      ? const Color(0xFF0077B6)
                      : Colors.grey.shade400,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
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
                        size: 18,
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
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onPressed: _canSubmit ? _submitReport : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}