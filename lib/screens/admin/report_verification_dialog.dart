import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import '../../models/customer_model.dart';
import '../../services/customer_repository.dart';
import '../../utils/constants.dart';

class ReportVerificationDialog extends StatefulWidget {
  final CustomerModel customer;

  const ReportVerificationDialog({super.key, required this.customer});

  @override
  State<ReportVerificationDialog> createState() =>
      _ReportVerificationDialogState();
}

class _ReportVerificationDialogState extends State<ReportVerificationDialog> {
  final TextEditingController _feedbackController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

Widget _buildPhotoPreview(String? photoPath) {
    if (photoPath == null || photoPath.trim().isEmpty) {
      return Container(
        height: 120,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.image_not_supported_outlined,
              color: Colors.grey.shade400,
              size: 32,
            ),
            const SizedBox(height: 6),
            Text(
              'Tidak ada foto bukti terlampir',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    // 1. Jika foto berformat Base64 Data URI
    if (photoPath.startsWith('data:image')) {
      try {
        final base64Str = photoPath.split(',').last;
        final bytes = base64Decode(base64Str);
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.memory(
            bytes,
            height: 170,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _photoErrorBox(),
          ),
        );
      } catch (_) {
        return _photoErrorBox();
      }
    }

    // 2. Jika foto berupa URL http/https atau path lokal
    final isNetwork =
        photoPath.startsWith('http://') || photoPath.startsWith('https://');

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: isNetwork
          ? Image.network(
              photoPath,
              height: 170,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _photoErrorBox(),
            )
          : Image.file(
              File(photoPath),
              height: 170,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _photoErrorBox(),
            ),
    );
  }

  Widget _photoErrorBox() {
    return Container(
      height: 120,
      width: double.infinity,
      color: Colors.grey.shade100,
      alignment: Alignment.center,
      child: Text(
        'Foto tidak dapat dimuat pada perangkat ini',
        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
      ),
    );
  }

  Future<void> _handleApprove() async {
    setState(() => _isSubmitting = true);
    final feedback = _feedbackController.text.trim().isEmpty
        ? 'Laporan disetujui oleh Leader (sesuai SOP).'
        : _feedbackController.text.trim();

    final ok = await CustomerRepository().approveInstallationReport(
      widget.customer.id,
      adminFeedback: feedback,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (ok) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Instalasi ${widget.customer.fullName} disetujui sesuai SOP! Diteruskan ke Admin untuk proses pembayaran.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal menyetujui laporan. Coba lagi.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _handleRequestRevision() async {
    final reason = _feedbackController.text.trim();
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mohon isi catatan alasan revisi untuk teknisi terlebih dahulu.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final ok = await CustomerRepository().requestRevisionForReport(
      widget.customer.id,
      revisionReason: reason,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (ok) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Permintaan revisi dikirim kembali ke ${widget.customer.assignedTechnician ?? "Teknisi"}.',
          ),
          backgroundColor: Colors.orange.shade800,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal mengirim permintaan revisi. Coba lagi.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;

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
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.fact_check_rounded,
                        color: Color(0xFFB45309),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Verifikasi SOP Instalasi (Leader)',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${c.fullName} • ${c.registrationCode}',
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

                // Detail Teknis dari Teknisi (Tanpa Port ODP)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
children: [
                      _infoRow('Tim Teknisi', c.assignedTechnician ?? '-'),
                      const SizedBox(height: 6),
                      _infoRow('ODP / Port', c.odpPortUsed ?? '-'),
                      const SizedBox(height: 6),
                      _infoRow('SN Modem / ONT', c.modemSerialNumber ?? '-'),
                      const SizedBox(height: 6),
                      _infoRow(
                        'Redaman OPM',
                        c.opticalAttenuationDbm != null
                            ? '${c.opticalAttenuationDbm} dBm'
                            : '-',
                        valueColor: c.isAttenuationAcceptable
                            ? const Color(0xFF15803D)
                            : const Color(0xFFDC2626),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Foto Bukti Instalasi
                const Text(
                  'Foto Bukti Pemasangan:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 6),
                _buildPhotoPreview(c.installationPhotoUrl),
                const SizedBox(height: 14),

                // Catatan Leader
                const Text(
                  'Catatan Leader (Feedback & Arsip)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _feedbackController,
                  maxLines: 3,
                  style: const TextStyle(fontSize: 12),
                  decoration: InputDecoration(
                    hintText:
                        'Wajib diisi jika meminta revisi (misal: rapikan kabel/foto redaman buram)...',
                    hintStyle: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade400,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    contentPadding: const EdgeInsets.all(10),
                  ),
                ),
                const SizedBox(height: 16),

                // Tombol Aksi
                Row(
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
                    const Spacer(),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(color: Color(0xFFFCA5A5)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.replay_rounded, size: 15),
                      label: const Text(
                        'Minta Revisi',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onPressed: _isSubmitting ? null : _handleRequestRevision,
                    ),
                    const SizedBox(width: 8),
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
                          : const Icon(Icons.verified_rounded, size: 15),
                      label: Text(
                        _isSubmitting ? 'Proses...' : 'Setujui SOP',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onPressed: _isSubmitting ? null : _handleApprove,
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

  Widget _infoRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: valueColor ?? const Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }
}