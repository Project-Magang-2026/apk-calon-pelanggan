import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/customer_model.dart';
import '../../services/customer_repository.dart';
import '../../services/storage_service.dart';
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
  final TextEditingController _odpPortController = TextEditingController();

  final ImagePicker _picker = ImagePicker();

  XFile? _pickedPhoto;
  double? _attenuationValue;
  bool _isSubmitting = false;
  String? _processMessage;

  @override
  void initState() {
    super.initState();

    if (widget.customer.opticalAttenuationDbm != null) {
      _attenuationValue = widget.customer.opticalAttenuationDbm;
      _attenuationController.text = widget.customer.opticalAttenuationDbm!
          .toString();
    }

    if (widget.customer.modemSerialNumber != null &&
        widget.customer.modemSerialNumber!.trim().isNotEmpty) {
      _snController.text = widget.customer.modemSerialNumber!.trim();
    }

    if (widget.customer.odpPortUsed != null &&
        widget.customer.odpPortUsed!.trim().isNotEmpty &&
        widget.customer.odpPortUsed!.trim() != '-') {
      _odpPortController.text = widget.customer.odpPortUsed!.trim();
    }
  }

  @override
  void dispose() {
    _attenuationController.dispose();
    _snController.dispose();
    _odpPortController.dispose();
    super.dispose();
  }

  bool get _hasAttenuationInput =>
      _attenuationController.text.trim().isNotEmpty;

  bool get _isAcceptable =>
      _attenuationValue != null &&
      _attenuationValue! >= -25.5 &&
      _attenuationValue! <= -14.0;

bool get _hasNewPhoto => _pickedPhoto != null;

  bool get _hasSnModem => _snController.text.trim().isNotEmpty;

  bool get _hasOdpPort {
    final odpPort = _odpPortController.text.trim();
    return odpPort.length >= 3 && odpPort.length <= 80 && odpPort != '-';
  }

  bool get _canSubmit =>
      _isAcceptable &&
      _hasSnModem &&
      _hasOdpPort &&
      _hasNewPhoto &&
      !_isSubmitting;

  void _onAttenuationChanged(String value) {
    final parsed = double.tryParse(value.trim().replaceAll(',', '.'));

    setState(() {
      _attenuationValue = parsed;
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_isSubmitting) return;

    try {
      final photo = await _picker.pickImage(
        source: source,
        imageQuality: 55,
        maxWidth: 1280,
        maxHeight: 1280,
      );

      if (photo != null) {
        setState(() {
          _pickedPhoto = photo;
        });
      }
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppConstants.brandRed,
          content: Text(
            source == ImageSource.camera
                ? 'Gagal membuka kamera. Pastikan izin kamera aktif.'
                : 'Gagal membuka galeri. Pastikan izin penyimpanan/foto aktif.',
          ),
        ),
      );
    }
  }

  Future<bool> _validatePhotoSize() async {
    if (_pickedPhoto == null) return false;

    try {
      final file = File(_pickedPhoto!.path);
      final size = await file.length();

      if (size > 3 * 1024 * 1024) {
        if (!mounted) return false;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppConstants.brandRed,
            content: Text(
              'Ukuran foto terlalu besar. Maksimal 3 MB. Ambil foto ulang atau pilih foto lebih kecil.',
            ),
            duration: Duration(seconds: 5),
          ),
        );

        return false;
      }

      return true;
    } catch (_) {
      return true;
    }
  }

  Future<void> _submitReport() async {
    if (_isSubmitting) return;

    if (_pickedPhoto == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppConstants.brandRed,
          content: Text(
            widget.customer.needsRevision
                ? 'Wajib melampirkan foto bukti perbaikan baru sebelum mengirim!'
                : 'Wajib melampirkan foto bukti pemasangan sebelum mengirim!',
          ),
        ),
      );
      return;
    }

    if (_snController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppConstants.statusWarning,
          content: Text('Serial Number (SN) Modem wajib diisi.'),
        ),
      );
      return;
    }

final odpPort = _odpPortController.text.trim();

    if (odpPort.length < 3 || odpPort.length > 80 || odpPort == '-') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppConstants.statusWarning,
          content: Text(
            'ODP / Port tidak valid (3–80 karakter). Contoh: ODP-MMD-PST-01 / Port 3',
          ),
        ),
      );
      return;
    }

    if (!_isAcceptable || _attenuationValue == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppConstants.statusWarning,
          content: Text(
            'Redaman optik harus berada di rentang -25.5 sampai -14.0 dBm.',
          ),
        ),
      );
      return;
    }

    final isPhotoSizeValid = await _validatePhotoSize();
    if (!isPhotoSizeValid) return;

    setState(() {
      _isSubmitting = true;
      _processMessage = 'Mengupload foto bukti ke server...';
    });

    try {
      final photoUrl = await StorageService.uploadInstallationPhoto(
        _pickedPhoto!,
        widget.customer.id,
      );

      if (!mounted) return;

      setState(() {
        _processMessage = 'Mengirim laporan teknisi...';
      });

      final result = await CustomerRepository().submitTechnicianReport(
        customerId: widget.customer.id,
        modemSerialNumber: _snController.text.trim(),
        odpPortUsed: odpPort,
        opticalAttenuationDbm: _attenuationValue!,
        installationPhotoUrl: photoUrl,
      );

      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
        _processMessage = null;
      });

      if (result.success) {
        final messenger = ScaffoldMessenger.of(context);

        Navigator.pop(context);

        messenger.showSnackBar(
          const SnackBar(
            backgroundColor: AppConstants.statusSuccess,
            content: Text('Laporan terkirim! Menunggu verifikasi Leader.'),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppConstants.brandRed,
            content: Text(
              result.error ?? 'Gagal mengirim laporan ke server. Coba lagi.',
            ),
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
        _processMessage = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppConstants.brandRed,
          content: Text('Gagal upload foto: $e'),
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final Color opmBorderColor = !_hasAttenuationInput
        ? AppConstants.hairlineBorder
        : _isAcceptable
        ? AppConstants.statusSuccess.withValues(alpha: 0.45)
        : AppConstants.brandRed.withValues(alpha: 0.5);

    final Color opmBgColor = !_hasAttenuationInput
        ? AppConstants.surfaceSecondary
        : _isAcceptable
        ? AppConstants.statusSuccessBg.withValues(alpha: 0.45)
        : AppConstants.brandRedSoft;

    final Color opmValueColor = !_hasAttenuationInput
        ? AppConstants.textPrimary
        : _isAcceptable
        ? AppConstants.statusSuccess
        : AppConstants.brandRed;

return PopScope(
      canPop: !_isSubmitting,
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: bottomInset + 20,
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
                  borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                ),
              ),
            ),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: widget.customer.needsRevision
                        ? AppConstants.brandRedSoft
                        : AppConstants.brandNavySoft,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    widget.customer.needsRevision
                        ? Icons.edit_note_rounded
                        : Icons.fact_check_outlined,
                    color: widget.customer.needsRevision
                        ? AppConstants.brandRed
                        : AppConstants.brandNavy,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.customer.needsRevision
                            ? 'Perbaikan & Revisi Instalasi'
                            : 'Laporan Quality Control',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.customer.fullName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppConstants.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _isSubmitting
                      ? null
                      : () => Navigator.pop(context),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: AppConstants.textSecondary,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            if (widget.customer.needsRevision) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: AppConstants.brandRedSoft,
                  borderRadius: BorderRadius.circular(AppStyle.radiusControl),
                  border: Border.all(
                    color: AppConstants.brandRed.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Catatan Revisi Leader',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppConstants.brandRed,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      (widget.customer.adminFeedback != null &&
                              widget.customer.adminFeedback!.trim().isNotEmpty)
                          ? widget.customer.adminFeedback!.trim()
                          : 'Perbaiki hasil pemasangan dan lampirkan foto bukti baru.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const Text(
              'Redaman Optik (OPM)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: opmBgColor,
                borderRadius: BorderRadius.circular(AppStyle.radiusCard),
                border: Border.all(color: opmBorderColor, width: 1.2),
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
                          style: AppStyle.tabularNumber.copyWith(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                            color: opmValueColor,
                          ),
                          decoration: const InputDecoration(
                            hintText: '-21.5',
                            hintStyle: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w600,
                              color: AppConstants.textTertiary,
                            ),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppConstants.surfacePrimary,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppConstants.hairlineBorder,
                          ),
                        ),
                        child: const Text(
                          'dBm',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppConstants.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        !_hasAttenuationInput
                            ? Icons.info_outline_rounded
                            : _isAcceptable
                            ? Icons.check_circle_rounded
                            : Icons.error_outline_rounded,
                        size: 14,
                        color: !_hasAttenuationInput
                            ? AppConstants.textSecondary
                            : opmValueColor,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          !_hasAttenuationInput
                              ? 'Standar toleransi: -14.0 s/d -25.5 dBm'
                              : _isAcceptable
                              ? 'Memenuhi standar kualitas sinyal optik'
                              : 'Di luar standar (-14.0 s/d -25.5 dBm)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: !_hasAttenuationInput
                                ? AppConstants.textSecondary
                                : opmValueColor,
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
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
TextField(
              controller: _snController,
              enabled: !_isSubmitting,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
              decoration: const InputDecoration(
                hintText: 'Contoh: ZTEG-F670L-XXXX',
                prefixIcon: Icon(
                  Icons.router_outlined,
                  size: 20,
                  color: AppConstants.textSecondary,
                ),
              ),
            ),

            const SizedBox(height: 16),

            const Text(
              'ODP / Port yang Digunakan',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
TextField(
              controller: _odpPortController,
              enabled: !_isSubmitting,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
              decoration: const InputDecoration(
                hintText: 'Contoh: ODP-MMD-PST-01 / Port 3',
                prefixIcon: Icon(
                  Icons.settings_ethernet_outlined,
                  size: 20,
                  color: AppConstants.textSecondary,
                ),
              ),
            ),

            const SizedBox(height: 16),

            Text(
              widget.customer.needsRevision
                  ? 'Foto Bukti Perbaikan *'
                  : 'Foto Bukti Pemasangan *',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              decoration: AppStyle.groupedWell(radius: AppStyle.radiusCard),
              clipBehavior: Clip.antiAlias,
              child: _hasNewPhoto
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          children: [
                            Image.file(
                              File(_pickedPhoto!.path),
                              height: 175,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                            Positioned(
                              top: 10,
                              right: 10,
                              child: Material(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(
                                  AppStyle.radiusPill,
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(
                                    AppStyle.radiusPill,
                                  ),
                                  onTap: _isSubmitting
                                      ? null
                                      : () => _pickPhoto(ImageSource.camera),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.camera_alt_outlined,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                        SizedBox(width: 5),
                                        Text(
                                          'Foto Ulang',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 16,
                                color: AppConstants.statusSuccess,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _pickedPhoto!.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: AppConstants.textSecondary,
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  minimumSize: const Size(0, 28),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: _isSubmitting
                                    ? null
                                    : () => _pickPhoto(ImageSource.gallery),
                                child: const Text(
                                  'Galeri',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 20,
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.add_a_photo_outlined,
                            size: 28,
                            color: AppConstants.textTertiary,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.customer.needsRevision
                                ? 'Lampirkan foto hasil perbaikan terbaru'
                                : 'Ambil foto perangkat & redaman OPM terpasang',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppConstants.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => _pickPhoto(ImageSource.camera),
                                  icon: const Icon(
                                    Icons.camera_alt_outlined,
                                    size: 17,
                                  ),
                                  label: const Text('Kamera'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => _pickPhoto(ImageSource.gallery),
                                  icon: const Icon(
                                    Icons.photo_library_outlined,
                                    size: 17,
                                  ),
                                  label: const Text('Galeri'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.customer.needsRevision
                      ? AppConstants.brandRed
                      : AppConstants.brandNavy,
                ),
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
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
                      ? 'Memproses...'
                      : !_isAcceptable
                      ? 'Isi Redaman Sesuai Standar'
                      : !_hasSnModem
                      ? 'Isi SN Modem Dahulu'
                      : !_hasOdpPort
                      ? 'Isi ODP / Port (Min. 3 Karakter)'
                      : !_hasNewPhoto
                      ? 'Lampirkan Foto Bukti Dahulu'
                      : (widget.customer.needsRevision
                            ? 'Kirim Ulang Laporan'
                            : 'Kirim Laporan ke Leader'),
                ),
                onPressed: _canSubmit ? _submitReport : null,
              ),
            ),

            if (_isSubmitting && _processMessage != null) ...[
              const SizedBox(height: 10),
              Center(
                child: Text(
                  _processMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppConstants.textSecondary,
                ),
                ),
              ),
            ],
          ],
        ),
      ),
      ),
    ); // <-- kurang satu penutup untuk PopScope
  }
}
