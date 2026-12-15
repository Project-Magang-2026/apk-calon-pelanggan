import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../services/app_branding_service.dart';
import '../services/customer_repository.dart';
import '../services/update_service.dart';
import '../utils/constants.dart';

class SettingsScreen extends StatefulWidget {
  /// Hanya `true` saat dibuka oleh role Admin agar pengaturan nama aplikasi,
  /// logo, dan alamat kantor hanya bisa diubah oleh Admin.
  final bool isAdmin;
  final bool embedded;
  final VoidCallback? onOpenDrawer;

  const SettingsScreen({
    super.key,
    this.isAdmin = false,
    this.embedded = false,
    this.onOpenDrawer,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final CustomerRepository _repository = CustomerRepository();
  final AppBrandingService _branding = AppBrandingService();
  final ImagePicker _imagePicker = ImagePicker();

  late TextEditingController _urlController;
  late TextEditingController _appNameController;
  late TextEditingController _officeAddressController;

Uint8List? _pendingLogoBytes;
  bool _pendingResetLogo = false;
  String _selectedLauncherPreset = 'default';
  bool _isSavingBranding = false;
  bool _isTesting = false;
  bool? _isConnected;
  String _statusMessage = 'Belum diuji';
  
// State untuk Update
  late final Future<String> _versionFuture;
  bool _isCheckingUpdate = false;
  bool _isDownloadingUpdate = false;
  double _downloadProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _versionFuture = UpdateService.getCurrentVersion();
    _urlController = TextEditingController(text: _repository.baseUrl);
    _appNameController = TextEditingController(text: _branding.appName);
    _officeAddressController =
        TextEditingController(text: _branding.officeAddress);
    _selectedLauncherPreset = _branding.launcherPreset;
  }

  @override
  void dispose() {
    _urlController.dispose();
    _appNameController.dispose();
    _officeAddressController.dispose();
    super.dispose();
  }

  Future<void> _pickLogoImage() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 90,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pendingLogoBytes = bytes;
        _pendingResetLogo = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memilih gambar logo: $e'),
          backgroundColor: AppConstants.brandRed,
        ),
      );
    }
  }

Future<void> _saveBranding() async {
    if (_isSavingBranding) return;
    setState(() => _isSavingBranding = true);
    try {
      final synced = await _branding.saveBranding(
        appName: _appNameController.text,
        officeAddress: _officeAddressController.text,
        newLogoBytes: _pendingLogoBytes,
        resetLogoToDefault: _pendingResetLogo,
        launcherPreset: _selectedLauncherPreset,
      );
      if (!mounted) return;
      setState(() {
        _pendingLogoBytes = null;
        _pendingResetLogo = false;
        _selectedLauncherPreset = _branding.launcherPreset;
        _appNameController.text = _branding.appName;
        _officeAddressController.text = _branding.officeAddress;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            synced
                ? 'Identitas aplikasi disimpan & disinkronkan ke semua perangkat.'
                : 'Identitas tersimpan lokal (gagal sinkron cloud, cek koneksi).',
          ),
          backgroundColor: synced
              ? AppConstants.statusSuccess
              : AppConstants.statusWarning,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSavingBranding = false);
      }
    }
  }

Future<void> _resetBrandingToDefault() async {
    if (_isSavingBranding) return;
    setState(() => _isSavingBranding = true);
    try {
      await _branding.resetToDefault();
      if (!mounted) return;
      setState(() {
        _pendingLogoBytes = null;
        _pendingResetLogo = false;
        _selectedLauncherPreset = _branding.launcherPreset;
        _appNameController.text = _branding.appName;
        _officeAddressController.text = _branding.officeAddress;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Identitas aplikasi dikembalikan ke default Mi-Media.'),
          backgroundColor: AppConstants.brandNavy,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSavingBranding = false);
      }
    }
  }

  String _normalizeUrl(String raw) {
    String cleaned = raw.trim();
    while (cleaned.endsWith('/')) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    return cleaned;
  }

  Future<void> _testConnection() async {
    final target = _normalizeUrl(_urlController.text);
    if (target.isEmpty) {
      setState(() {
        _isConnected = false;
        _statusMessage = 'Alamat server tidak boleh kosong';
      });
      return;
    }

    setState(() {
      _isTesting = true;
      _statusMessage = 'Menghubungi server...';
    });

    final stopwatch = Stopwatch()..start();
    try {
final response = await http
          .get(Uri.parse('$target/health'))
          .timeout(const Duration(seconds: 8));
      stopwatch.stop();

      if (!mounted) return;
      if (response.statusCode == 200) {
        setState(() {
          _isTesting = false;
          _isConnected = true;
          _statusMessage =
              'Terhubung (${stopwatch.elapsedMilliseconds} ms • HTTP ${response.statusCode})';
        });
      } else {
        setState(() {
          _isTesting = false;
          _isConnected = false;
          _statusMessage = 'Server merespons HTTP ${response.statusCode}';
        });
      }
    } catch (_) {
      stopwatch.stop();
      if (!mounted) return;
      setState(() {
        _isTesting = false;
        _isConnected = false;
        _statusMessage = 'Tidak dapat terhubung ke server';
      });
    }
  }

  Future<void> _saveConfiguration() async {
    final target = _normalizeUrl(_urlController.text);
    if (target.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppConstants.brandRed,
          content: Text('URL Backend wajib diisi.'),
        ),
      );
      return;
    }

    await _repository.setBaseUrl(target);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppConstants.statusSuccess,
        content: Text('Konfigurasi alamat server berhasil disimpan.'),
      ),
    );
  }

Future<void> _checkAndUpdate() async {
    setState(() {
      _isCheckingUpdate = true;
    });

    try {
      final updateData = await UpdateService.checkForUpdate();

      if (!mounted) return;

      if (updateData.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(updateData.error!),
            backgroundColor: AppConstants.brandRed,
          ),
        );
        return;
      }

      if (!updateData.hasUpdate) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Aplikasi Anda sudah menggunakan versi terbaru (v${updateData.currentVersion}).',
            ),
            backgroundColor: AppConstants.statusSuccess,
          ),
        );
        return;
      }

      _showDownloadDialog(
        updateData.latestVersion,
        updateData.downloadUrl,
        updateData.currentVersion,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memeriksa pembaruan: $e'),
          backgroundColor: AppConstants.brandRed,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isCheckingUpdate = false);
      }
    }
  }

  void _showDownloadDialog(
    String latestVersion,
    String downloadUrl,
    String currentVersion,
  ) {
    _isDownloadingUpdate = false;
    _downloadProgress = 0.0;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Pembaruan Tersedia'),
              content: _isDownloadingUpdate
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Mengunduh pembaruan...'),
                        const SizedBox(height: 16),
                        LinearProgressIndicator(value: _downloadProgress),
                        const SizedBox(height: 8),
                        Text('${(_downloadProgress * 100).toStringAsFixed(0)}%'),
                      ],
                    )
                  : Text(
                      'Versi baru ($latestVersion) tersedia. Versi Anda saat ini: $currentVersion.\n\nApakah Anda ingin mengunduh dan menginstal sekarang?',
                    ),
              actions: [
                if (!_isDownloadingUpdate)
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Nanti Saja'),
                  ),
                ElevatedButton(
                  onPressed: _isDownloadingUpdate
                      ? null
                      : () async {
                          setDialogState(() {
                            _isDownloadingUpdate = true;
                            _downloadProgress = 0.0;
                          });

                          final result = await UpdateService.downloadAndInstallApk(
                            downloadUrl,
                            'update_v$latestVersion.apk',
                            (progress) {
                              if (mounted && dialogContext.mounted) {
                                _downloadProgress = progress;
                                setDialogState(() {});
                              }
                            },
                          );

                          if (!mounted) return;

                          setState(() {
                            _isDownloadingUpdate = false;
                            _downloadProgress = 0.0;
                          });

                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                          }

                          if (!result.success) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  result.error ?? 'Gagal mengunduh pembaruan.',
                                ),
                                backgroundColor: AppConstants.brandRed,
                              ),
                            );
                          }
                        },
                  child: _isDownloadingUpdate
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Download & Instal'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildEmbeddedHeader() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFFFFF),
            Color(0xFFF4F6FE),
            Color(0xFFE3E8FA),
          ],
        ),
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(24),
        ),
        border: Border(
          bottom: BorderSide(
            color: AppConstants.brandNavy.withValues(alpha: 0.12),
          ),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Row(
            children: [
              if (widget.onOpenDrawer != null) ...[
                Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: AppConstants.brandNavy.withValues(alpha: 0.12),
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: widget.onOpenDrawer,
                    child: const SizedBox(
                      width: 38,
                      height: 38,
                      child: Icon(
                        Icons.menu_rounded,
                        size: 20,
                        color: AppConstants.brandNavy,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pengaturan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.25,
                        color: AppConstants.brandNavy,
                      ),
                    ),
                    SizedBox(height: 1),
                    Text(
                      'Server API & Branding Perusahaan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppConstants.textSecondary,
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
  }

  @override
  Widget build(BuildContext context) {
    final scrollBody = SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header Section
                const Padding(
                  padding: EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    'ENDPOINT API BACKEND',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                      color: AppConstants.textSecondary,
                    ),
                  ),
                ),

                // Kartu Pengaturan Endpoint
                Container(
                  decoration: AppStyle.card(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Status Bar Koneksi
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _isConnected == null
                              ? AppConstants.surfaceSecondary
                              : _isConnected!
                                  ? AppConstants.statusSuccessBg
                                  : AppConstants.brandRedSoft,
                          borderRadius:
                              BorderRadius.circular(AppStyle.radiusControl),
                          border: Border.all(
                            color: _isConnected == null
                                ? AppConstants.hairlineBorder
                                : _isConnected!
                                    ? AppConstants.statusSuccess
                                        .withValues(alpha: 0.3)
                                    : AppConstants.brandRed
                                        .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _isConnected == null
                                    ? AppConstants.textTertiary
                                    : _isConnected!
                                        ? AppConstants.statusSuccess
                                        : AppConstants.brandRed,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _statusMessage,
                                style: AppStyle.tabularNumber.copyWith(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: _isConnected == null
                                      ? AppConstants.textSecondary
                                      : _isConnected!
                                          ? AppConstants.statusSuccess
                                          : AppConstants.brandRed,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      const Text(
                        'Base URL Server Go Fiber',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _urlController,
                        keyboardType: TextInputType.url,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: AppConstants.textPrimary,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'https://backend-mitra-media.onrender.com',
                          prefixIcon: Icon(
                            Icons.dns_outlined,
                            size: 19,
                            color: AppConstants.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Preset Cepat
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildPresetChip(
                            label: 'Render Cloud',
                            url: 'https://backend-mitra-media.onrender.com',
                          ),
                          _buildPresetChip(
                            label: 'Lokal LAN',
                            url: 'http://192.168.1.10:8080',
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Tombol Uji & Simpan
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 46,
                              child: OutlinedButton.icon(
                                onPressed: _isTesting ? null : _testConnection,
                                icon: _isTesting
                                    ? const SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.network_check_rounded,
                                        size: 18,
                                      ),
                                label: const Text('Uji Koneksi'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SizedBox(
                              height: 46,
                              child: ElevatedButton.icon(
                                onPressed: _saveConfiguration,
                                icon: const Icon(Icons.save_outlined, size: 18),
                                label: const Text('Simpan'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // Section Identitas & Branding Aplikasi (Khusus Role Admin)
                if (widget.isAdmin) ...[
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'IDENTITAS & BRANDING APLIKASI (ADMIN)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                  ),
                  Container(
                    decoration: AppStyle.card(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Preview & Pilihan Logo
                        Row(
                          children: [
                            Container(
                              width: 116,
                              height: 54,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppConstants.surfaceSecondary,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppConstants.hairlineBorder,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: _pendingResetLogo
                                  ? Image.asset(
                                      'assets/images/logo_mimedia.png',
                                      fit: BoxFit.contain,
                                    )
                                  : _pendingLogoBytes != null
                                      ? Image.memory(
                                          _pendingLogoBytes!,
                                          fit: BoxFit.contain,
                                        )
                                      : const AppBrandLogo(height: 38),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Logo Aplikasi & STAB',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppConstants.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(0, 34),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                        ),
                                        onPressed: _isSavingBranding
                                            ? null
                                            : _pickLogoImage,
                                        icon: const Icon(
                                          Icons.photo_library_outlined,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Pilih Logo',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      if (_branding.hasCustomLogo ||
                                          _pendingLogoBytes != null)
                                        TextButton(
                                          style: TextButton.styleFrom(
                                            minimumSize: const Size(0, 34),
                                            foregroundColor:
                                                AppConstants.brandRed,
                                          ),
                                          onPressed: _isSavingBranding
                                              ? null
                                              : () {
                                                  setState(() {
                                                    _pendingLogoBytes = null;
                                                    _pendingResetLogo = true;
                                                  });
                                                },
                                          child: const Text(
                                            'Reset Logo',
                                            style: TextStyle(fontSize: 12),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Nama Aplikasi
                        TextField(
                          controller: _appNameController,
                          decoration: const InputDecoration(
                            labelText: 'Nama Aplikasi / Perusahaan',
                            hintText: 'Contoh: Mi-Media Ops',
                            prefixIcon: Icon(
                              Icons.badge_outlined,
                              size: 18,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Alamat Kantor
// Alamat Kantor
                        TextField(
                          controller: _officeAddressController,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Alamat Kantor',
                            hintText: 'Masukkan alamat kantor perusahaan',
                            prefixIcon: Icon(
                              Icons.location_city_outlined,
                              size: 18,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Preset Ikon & Nama Home Screen Android
                        const Text(
                          'Ikon & Nama Home Screen (Android)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppConstants.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Perubahan ikon Home Screen akan memperbarui tampilan launcher Android secara otomatis.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppConstants.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...AppBrandingService.launcherPresets.map((preset) {
                          final bool selected =
                              _selectedLauncherPreset == preset.id;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(
                                AppStyle.radiusControl,
                              ),
                              onTap: _isSavingBranding
                                  ? null
                                  : () => setState(
                                        () =>
                                            _selectedLauncherPreset = preset.id,
                                      ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppConstants.brandNavySoft
                                      : AppConstants.surfaceSecondary,
                                  borderRadius: BorderRadius.circular(
                                    AppStyle.radiusControl,
                                  ),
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
                                      Icons.apps_rounded,
                                      size: 18,
                                      color: selected
                                          ? AppConstants.brandNavy
                                          : AppConstants.textSecondary,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            preset.label,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: selected
                                                  ? AppConstants.brandNavy
                                                  : AppConstants.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            preset.subtitle,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppConstants.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      selected
                                          ? Icons.radio_button_checked_rounded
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
                        const SizedBox(height: 8),

                        // Tombol Reset & Simpan Identitas

                        // Tombol Reset & Simpan Identitas
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 44,
                                child: OutlinedButton.icon(
                                  onPressed: _isSavingBranding
                                      ? null
                                      : _resetBrandingToDefault,
                                  icon: const Icon(
                                    Icons.restart_alt_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Reset Default'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SizedBox(
                                height: 44,
                                child: ElevatedButton.icon(
                                  onPressed: _isSavingBranding
                                      ? null
                                      : _saveBranding,
                                  icon: _isSavingBranding
                                      ? const SizedBox(
                                          width: 15,
                                          height: 15,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.save_outlined,
                                          size: 18,
                                        ),
                                  label: Text(
                                    _isSavingBranding
                                        ? 'Menyimpan...'
                                        : 'Simpan Identitas',
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                ],

                // Section Informasi Aplikasi
               // Section Informasi Aplikasi
const Padding(
  padding: EdgeInsets.only(left: 4, bottom: 8),
  child: Text(
    'INFORMASI APLIKASI',
    style: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.4,
      color: AppConstants.textSecondary,
    ),
  ),
),
ListenableBuilder(
  listenable: _branding,
  builder: (context, _) {
    return Container(
      decoration: AppStyle.card(),
      child: Column(
        children: [
          _buildInfoRow('Aplikasi / Perusahaan', _branding.appName),
          const Divider(height: 1, indent: 16),
          if (_branding.officeAddress.isNotEmpty) ...[
            _buildInfoRow('Alamat Kantor', _branding.officeAddress),
            const Divider(height: 1, indent: 16),
          ],
FutureBuilder<String>(
            future: _versionFuture,
            builder: (context, snapshot) {
              return _buildInfoRow('Versi Aplikasi', snapshot.data ?? '...');
            },
          ),
          const Divider(height: 1, indent: 16),
          _buildInfoRow('Sinkronisasi', 'Auto-Refresh Aktif'),
          const Divider(height: 1, indent: 16),
          
          // <-- DITAMBAHKAN: Tombol Cek Pembaruan Aplikasi
          InkWell(
            onTap: _isCheckingUpdate ? null : _checkAndUpdate,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  const Icon(
                    Icons.system_update_alt_rounded,
                    size: 18,
                    color: AppConstants.brandNavy,
                  ),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Text(
                      'Cek Pembaruan Aplikasi',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                  ),
                  if (_isCheckingUpdate)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppConstants.textTertiary,
                    ),
                ],
              ),
            ),
          ),
          ],
        ),
      );
    },
  ),
              ],
            ),
          ),
        ),
      );

    if (widget.embedded) {
      return ColoredBox(
        color: const Color(0xFFF4F6FB),
        child: Column(
          children: [
            _buildEmbeddedHeader(),
            Expanded(child: scrollBody),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppConstants.canvasBackground,
      appBar: AppBar(
        title: const Text('Pengaturan Server'),
      ),
      body: scrollBody,
    );
  }

  Widget _buildPresetChip({required String label, required String url}) {
    return GestureDetector(
      onTap: () => setState(() => _urlController.text = url),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppConstants.brandNavySoft,
          borderRadius: BorderRadius.circular(AppStyle.radiusPill),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppConstants.brandNavy,
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppConstants.textSecondary,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppConstants.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}