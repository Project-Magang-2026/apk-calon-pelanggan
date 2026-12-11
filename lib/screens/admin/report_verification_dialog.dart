import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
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

    final trimmed = photoPath.trim();
    return GestureDetector(
      onTap: () => FullScreenPhotoViewer.show(
        context,
        photoPath: trimmed,
        title: widget.customer.fullName,
        subtitle: widget.customer.opticalAttenuationDbm != null
            ? 'OPM ${widget.customer.opticalAttenuationDbm} dBm • ${widget.customer.odpPortUsed ?? '-'}'
            : widget.customer.registrationCode,
      ),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: InstallationPhotoImage(
              photoPath: trimmed,
              height: 180,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.68),
                borderRadius: BorderRadius.circular(AppStyle.radiusPill),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.zoom_in_rounded, size: 15, color: Colors.white),
                  SizedBox(width: 4),
                  Text(
                    'Lihat Full & Zoom',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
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
                      _infoRow('Teknisi', c.assignedTechnician ?? '-'),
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
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Foto Bukti Pemasangan:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    if (c.installationPhotoUrl != null &&
                        c.installationPhotoUrl!.trim().isNotEmpty)
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => FullScreenPhotoViewer.show(
                          context,
                          photoPath: c.installationPhotoUrl!.trim(),
                          title: c.fullName,
                          subtitle: c.opticalAttenuationDbm != null
                              ? 'OPM ${c.opticalAttenuationDbm} dBm • ${c.odpPortUsed ?? '-'}'
                              : c.registrationCode,
                        ),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.open_in_full_rounded,
                                size: 13,
                                color: AppConstants.brandNavy,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Lihat Full',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppConstants.brandNavy,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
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

/// Widget penampil foto instalasi yang mendukung Base64 Data URI (di-cache agar
/// tidak decode ulang saat rebuild/zoom), URL jaringan (http/https), dan file lokal.
class InstallationPhotoImage extends StatefulWidget {
  final String photoPath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final bool darkMode;

  const InstallationPhotoImage({
    super.key,
    required this.photoPath,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.darkMode = false,
  });

  @override
  State<InstallationPhotoImage> createState() => _InstallationPhotoImageState();
}

class _InstallationPhotoImageState extends State<InstallationPhotoImage> {
  Uint8List? _decodedBytes;
  bool _decodeFailed = false;

  @override
  void initState() {
    super.initState();
    _preparePhotoData();
  }

  @override
  void didUpdateWidget(covariant InstallationPhotoImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoPath != widget.photoPath) {
      _preparePhotoData();
    }
  }

  void _preparePhotoData() {
    _decodedBytes = null;
    _decodeFailed = false;
    final path = widget.photoPath.trim();
    if (path.startsWith('data:image')) {
      try {
        final base64Str = path.split(',').last;
        _decodedBytes = base64Decode(base64Str);
      } catch (_) {
        _decodeFailed = true;
      }
    }
  }

  Widget _buildErrorPlaceholder() {
    if (widget.darkMode) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
            SizedBox(height: 8),
            Text(
              'Foto tidak dapat dimuat',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
      );
    }
    return Container(
      height: widget.height ?? 120,
      width: widget.width ?? double.infinity,
      color: Colors.grey.shade100,
      alignment: Alignment.center,
      child: Text(
        'Foto tidak dapat dimuat pada perangkat ini',
        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.photoPath.trim();
    if (path.startsWith('data:image')) {
      if (_decodeFailed || _decodedBytes == null) {
        return _buildErrorPlaceholder();
      }
      return Image.memory(
        _decodedBytes!,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _buildErrorPlaceholder(),
      );
    }

    final isNetwork =
        path.startsWith('http://') || path.startsWith('https://');
    if (isNetwork) {
      return Image.network(
        path,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          final expected = loadingProgress.expectedTotalBytes;
          final value = expected != null && expected > 0
              ? loadingProgress.cumulativeBytesLoaded / expected
              : null;
          return SizedBox(
            width: widget.width,
            height: widget.height,
            child: Center(
              child: CircularProgressIndicator(
                value: value,
                strokeWidth: 2.2,
                color: widget.darkMode ? Colors.white : AppConstants.brandNavy,
              ),
            ),
          );
        },
        errorBuilder: (_, _, _) => _buildErrorPlaceholder(),
      );
    }

    return Image.file(
      File(path),
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      errorBuilder: (_, _, _) => _buildErrorPlaceholder(),
    );
  }
}

/// Layar penuh (full-screen) dengan fitur pinch-to-zoom, double-tap zoom
/// teranimasi, ketuk layar untuk sembunyikan kontrol, dan tombol zoom (+/- & reset)
/// agar Leader dapat memeriksa foto instalasi secara penuh dan detail.
class FullScreenPhotoViewer extends StatefulWidget {
  final String photoPath;
  final String title;
  final String? subtitle;

  const FullScreenPhotoViewer({
    super.key,
    required this.photoPath,
    required this.title,
    this.subtitle,
  });

  static Future<void> show(
    BuildContext context, {
    required String photoPath,
    required String title,
    String? subtitle,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => FullScreenPhotoViewer(
          photoPath: photoPath,
          title: title,
          subtitle: subtitle,
        ),
      ),
    );
  }

  @override
  State<FullScreenPhotoViewer> createState() => _FullScreenPhotoViewerState();
}

class _FullScreenPhotoViewerState extends State<FullScreenPhotoViewer>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformController =
      TransformationController();
  late final AnimationController _zoomAnimController;
  Animation<Matrix4>? _zoomAnimation;

  TapDownDetails? _doubleTapDetails;
  double _currentScale = 1.0;
  bool _showControls = true;

  static const double _minScale = 1.0;
  static const double _maxScale = 6.0;

  @override
  void initState() {
    super.initState();
    _transformController.addListener(_onTransformChanged);
    _zoomAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        if (_zoomAnimation != null) {
          _transformController.value = _zoomAnimation!.value;
        }
      });
  }

  @override
  void dispose() {
    _zoomAnimController.dispose();
    _transformController.removeListener(_onTransformChanged);
    _transformController.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final scale = _transformController.value.getMaxScaleOnAxis();
    if ((scale - _currentScale).abs() > 0.02 && mounted) {
      setState(() => _currentScale = scale);
    }
  }

  void _stopZoomAnimation() {
    if (_zoomAnimController.isAnimating) {
      _zoomAnimController.stop();
    }
  }

  void _animateToMatrix(Matrix4 target) {
    _stopZoomAnimation();
    _zoomAnimation = Matrix4Tween(
      begin: _transformController.value,
      end: target,
    ).animate(
      CurvedAnimation(
        parent: _zoomAnimController,
        curve: Curves.easeOutCubic,
      ),
    );
    _zoomAnimController.forward(from: 0);
  }

  Matrix4 _buildClampedZoomMatrix({
    required double scale,
    required Offset focalPoint,
    required Size viewportSize,
  }) {
    if (scale <= 1.01) {
      return Matrix4.identity();
    }
    final minTx = viewportSize.width * (1.0 - scale);
    final minTy = viewportSize.height * (1.0 - scale);
    final tx = (focalPoint.dx * (1.0 - scale)).clamp(minTx, 0.0);
    final ty = (focalPoint.dy * (1.0 - scale)).clamp(minTy, 0.0);

    return Matrix4.identity()
      ..translateByDouble(tx, ty, 0.0, 1.0)
      ..scaleByDouble(scale, scale, 1.0, 1.0);
  }

  void _setScale(double targetScale, {Offset? focalPoint}) {
    final clamped = targetScale.clamp(_minScale, _maxScale);
    final size = MediaQuery.of(context).size;
    final focus = focalPoint ?? Offset(size.width / 2, size.height / 2);
    final targetMatrix = _buildClampedZoomMatrix(
      scale: clamped,
      focalPoint: focus,
      viewportSize: size,
    );
    _animateToMatrix(targetMatrix);
    setState(() => _currentScale = clamped);
  }

  void _handleDoubleTap() {
    if (_currentScale > 1.2) {
      _setScale(1.0);
    } else {
      final size = MediaQuery.of(context).size;
      final tap =
          _doubleTapDetails?.localPosition ??
          Offset(size.width / 2, size.height / 2);
      _setScale(2.8, focalPoint: tap);
    }
  }

  @override
  Widget build(BuildContext context) {
    final zoomPercent = (_currentScale * 100).round();
    final isZoomed = _currentScale > _minScale + 0.05;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _showControls = !_showControls),
              onDoubleTapDown: (details) => _doubleTapDetails = details,
              onDoubleTap: _handleDoubleTap,
              child: InteractiveViewer(
                transformationController: _transformController,
                minScale: _minScale,
                maxScale: _maxScale,
                panEnabled: true,
                scaleEnabled: true,
                boundaryMargin: EdgeInsets.zero,
                onInteractionStart: (_) => _stopZoomAnimation(),
                child: SizedBox.expand(
                  child: InstallationPhotoImage(
                    photoPath: widget.photoPath,
                    width: double.infinity,
                    height: double.infinity,
                    fit: BoxFit.contain,
                    darkMode: true,
                  ),
                ),
              ),
            ),
          ),

          // Top Bar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !_showControls,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: _showControls ? 1.0 : 0.0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.78),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 12, 16),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Tutup',
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                                if (widget.subtitle != null &&
                                    widget.subtitle!.trim().isNotEmpty)
                                  Text(
                                    widget.subtitle!.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.white70,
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
              ),
            ),
          ),

          // Bottom Zoom Controls
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              ignoring: !_showControls,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: _showControls ? 1.0 : 0.0,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!isZoomed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius:
                                    BorderRadius.circular(AppStyle.radiusPill),
                              ),
                              child: const Text(
                                'Cubit atau ketuk 2x untuk zoom',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                          ),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              borderRadius:
                                  BorderRadius.circular(AppStyle.radiusPill),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Perkecil',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: isZoomed
                                      ? () => _setScale(_currentScale - 0.75)
                                      : null,
                                  icon: Icon(
                                    Icons.zoom_out_rounded,
                                    size: 20,
                                    color: isZoomed
                                        ? Colors.white
                                        : Colors.white38,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => _setScale(1.0),
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(54, 34),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  child: Text(
                                    '$zoomPercent%',
                                    style: AppStyle.tabularNumber.copyWith(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Perbesar',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: _currentScale < _maxScale - 0.05
                                      ? () => _setScale(_currentScale + 0.75)
                                      : null,
                                  icon: Icon(
                                    Icons.zoom_in_rounded,
                                    size: 20,
                                    color: _currentScale < _maxScale - 0.05
                                        ? Colors.white
                                        : Colors.white38,
                                  ),
                                ),
                                if (isZoomed)
                                  IconButton(
                                    tooltip: 'Reset 100%',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _setScale(1.0),
                                    icon: const Icon(
                                      Icons.fit_screen_rounded,
                                      size: 19,
                                      color: Colors.white,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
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
}