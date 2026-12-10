import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/poster_model.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../utils/constants.dart';

class PosterManagementScreen extends StatefulWidget {
  const PosterManagementScreen({super.key});

  @override
  State<PosterManagementScreen> createState() => _PosterManagementScreenState();
}

class _PosterManagementScreenState extends State<PosterManagementScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _titleController = TextEditingController();

  PosterModel? _currentPoster;
  XFile? _pickedImage;
  bool _isActive = true;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _statusNote;

  @override
  void initState() {
    super.initState();
    _loadCurrentPoster();
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentPoster() async {
    setState(() {
      _isLoading = true;
      _statusNote = null;
    });

    final poster = await ApiService.fetchPromoPoster();
    if (!mounted) return;

    setState(() {
      _currentPoster = poster;
      _isActive = poster?.isActive ?? true;
      _titleController.text = poster?.title ?? '';
      _pickedImage = null;
      _isLoading = false;
    });
  }

  Future<void> _pickPosterImage() async {
    if (_isSaving) return;

    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
        maxHeight: 2000,
      );

      if (image == null) return;

      final fileSize = await File(image.path).length();
      if (fileSize > 5 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppConstants.brandRed,
            content: Text('Ukuran gambar maksimal 5 MB.'),
          ),
        );
        return;
      }

      setState(() => _pickedImage = image);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppConstants.brandRed,
          content: Text('Gagal membuka galeri. Pastikan izin foto aktif.'),
        ),
      );
    }
  }

  Future<void> _savePoster() async {
    if (_isSaving) return;

    final existingUrl = _currentPoster?.imageUrl ?? '';
    if (_pickedImage == null && existingUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppConstants.statusWarning,
          content: Text('Pilih gambar brosur terlebih dahulu.'),
        ),
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _statusNote = _pickedImage != null
          ? 'Mengunggah gambar brosur ke server...'
          : 'Menyimpan pengaturan brosur...';
    });

    try {
      String finalImageUrl = existingUrl;

      if (_pickedImage != null) {
        finalImageUrl = await StorageService.uploadPromoPoster(_pickedImage!);
      }

      if (!mounted) return;
      setState(() => _statusNote = 'Memperbarui tampilan website...');

      final ok = await ApiService.savePromoPoster(
        imageUrl: finalImageUrl,
        title: _titleController.text.trim(),
        isActive: _isActive,
      );

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _statusNote = null;
      });

      if (ok) {
        await _loadCurrentPoster();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppConstants.statusSuccess,
            content: Text(
              _isActive
                  ? 'Brosur berhasil diperbarui & aktif di website.'
                  : 'Brosur disimpan dalam status nonaktif.',
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppConstants.brandRed,
            content: Text('Gagal menyimpan brosur ke server.'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _statusNote = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppConstants.brandRed,
          content: Text('Gagal upload brosur: $e'),
        ),
      );
    }
  }

  void _confirmDeletePoster() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Hapus Brosur Website?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        content: const Text(
          'Pop-up brosur tidak akan muncul lagi saat pengunjung membuka website.',
          style: TextStyle(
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
              setState(() => _isSaving = true);
              final ok = await ApiService.deletePromoPoster();
              if (!mounted) return;
              setState(() => _isSaving = false);

              if (ok) {
                setState(() {
                  _currentPoster = null;
                  _pickedImage = null;
                  _titleController.clear();
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: AppConstants.textPrimary,
                    content: Text('Brosur berhasil dihapus dari website.'),
                  ),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: AppConstants.brandRed,
                    content: Text('Gagal menghapus brosur.'),
                  ),
                );
              }
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  Widget _buildPosterPreview() {
    if (_pickedImage != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppStyle.radiusControl),
        child: Image.file(
          File(_pickedImage!.path),
          width: double.infinity,
          height: 300,
          fit: BoxFit.contain,
        ),
      );
    }

    final url = _currentPoster?.imageUrl ?? '';
    if (url.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppStyle.radiusControl),
        child: Image.network(
          url,
          width: double.infinity,
          height: 300,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return const SizedBox(
              height: 220,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            );
          },
          errorBuilder: (_, _, _) => Container(
            height: 200,
            alignment: Alignment.center,
            child: const Text(
              'Gambar brosur gagal dimuat dari server',
              style: TextStyle(
                fontSize: 12.5,
                color: AppConstants.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppConstants.surfacePrimary,
              shape: BoxShape.circle,
              border: Border.all(color: AppConstants.hairlineBorder),
            ),
            child: const Icon(
              Icons.campaign_outlined,
              size: 26,
              color: AppConstants.textTertiary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Belum Ada Brosur Terpasang',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: AppConstants.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Pilih gambar brosur/poster promo agar muncul sebagai pop-up saat pengunjung pertama kali membuka website.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: AppConstants.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasAnyPoster =
        _pickedImage != null || (_currentPoster?.hasImage ?? false);

    return Scaffold(
      backgroundColor: AppConstants.canvasBackground,
      appBar: AppBar(
        title: const Text('Brosur / Poster Web'),
        actions: [
          IconButton(
            tooltip: 'Muat Ulang',
            icon: const Icon(
              Icons.refresh_rounded,
              size: 20,
              color: AppConstants.textSecondary,
            ),
            onPressed: _isSaving ? null : _loadCurrentPoster,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Pratinjau Brosur
                      Container(
                        decoration: AppStyle.card(),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Pratinjau Brosur Pop-up',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppConstants.textPrimary,
                                  ),
                                ),
                                if (_currentPoster?.hasImage ?? false)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _isActive
                                          ? AppConstants.statusSuccessBg
                                          : AppConstants.statusWaitingBg,
                                      borderRadius: BorderRadius.circular(
                                        AppStyle.radiusPill,
                                      ),
                                    ),
                                    child: Text(
                                      _isActive ? 'Aktif' : 'Nonaktif',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: _isActive
                                            ? AppConstants.statusSuccess
                                            : AppConstants.textSecondary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              decoration: AppStyle.groupedWell(
                                radius: AppStyle.radiusControl,
                              ),
                              padding: const EdgeInsets.all(8),
                              child: _buildPosterPreview(),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              height: 44,
                              child: OutlinedButton.icon(
                                onPressed: _isSaving ? null : _pickPosterImage,
                                icon: const Icon(
                                  Icons.photo_library_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  hasAnyPoster
                                      ? 'Ganti Gambar Brosur'
                                      : 'Pilih Gambar dari Galeri',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Pengaturan Brosur
                      Container(
                        decoration: AppStyle.card(),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Judul / Keterangan Promo (Opsional)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppConstants.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _titleController,
                              enabled: !_isSaving,
                              decoration: const InputDecoration(
                                hintText: 'Contoh: Promo Pasang Baru Akhir Tahun',
                              ),
                            ),
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: AppStyle.groupedWell(),
                              child: Row(
                                children: [
                                  const Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Tampilkan Pop-up di Website',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppConstants.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          'Matikan jika brosur sementara disembunyikan',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: AppConstants.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch.adaptive(
                                    value: _isActive,
                                    activeTrackColor: AppConstants.brandNavy,
                                    onChanged: _isSaving
                                        ? null
                                        : (val) =>
                                            setState(() => _isActive = val),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton.icon(
                                onPressed:
                                    (_isSaving || !hasAnyPoster)
                                        ? null
                                        : _savePoster,
                                icon: _isSaving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.cloud_upload_outlined,
                                        size: 19,
                                      ),
                                label: Text(
                                  _isSaving
                                      ? 'Menyimpan...'
                                      : 'Simpan & Tayangkan',
                                ),
                              ),
                            ),
                            if (_isSaving && _statusNote != null) ...[
                              const SizedBox(height: 8),
                              Center(
                                child: Text(
                                  _statusNote!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppConstants.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                            if (_currentPoster?.hasImage ?? false) ...[
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                height: 44,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppConstants.brandRed,
                                    side: BorderSide(
                                      color: AppConstants.brandRed
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  onPressed:
                                      _isSaving ? null : _confirmDeletePoster,
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Hapus Brosur dari Website'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}