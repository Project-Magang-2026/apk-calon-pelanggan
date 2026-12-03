import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/customer_repository.dart';
import '../utils/constants.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final CustomerRepository _repository = CustomerRepository();
  late TextEditingController _urlController;

  bool _isTesting = false;
  bool? _isConnected;
  String _statusMessage = 'Belum diuji';

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: _repository.baseUrl);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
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
          .get(Uri.parse('$target/api/packages'))
          .timeout(const Duration(seconds: 8));
      stopwatch.stop();

      if (!mounted) return;
      if (response.statusCode >= 200 && response.statusCode < 500) {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.canvasBackground,
      appBar: AppBar(
        title: const Text('Pengaturan Server'),
      ),
      body: SingleChildScrollView(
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
                Container(
                  decoration: AppStyle.card(),
                  child: Column(
                    children: [
                      _buildInfoRow('Aplikasi', AppConstants.appName),
                      const Divider(height: 1, indent: 16),
                      _buildInfoRow('Perusahaan', AppConstants.companyName),
                      const Divider(height: 1, indent: 16),
                      _buildInfoRow('Versi Aplikasi', '1.0.0'),
                      const Divider(height: 1, indent: 16),
                      _buildInfoRow('Sinkronisasi', 'Auto-Refresh Aktif'),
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
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppConstants.textSecondary,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppConstants.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}