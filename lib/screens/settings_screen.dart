import 'package:flutter/material.dart';
import '../services/settings_service.dart';
import '../services/api_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final SettingsService _settings = SettingsService();
  final TextEditingController _urlController = TextEditingController();
  
  bool _isLoading = false;
  bool _isTesting = false;
  String? _testResult;
  bool? _testSuccess;
  String _currentUrl = '';

  @override
  void initState() {
    super.initState();
    _loadCurrentUrl();
  }

  Future<void> _loadCurrentUrl() async {
    final url = await _settings.getApiBaseUrl();
    setState(() {
      _urlController.text = url;
      _currentUrl = url;
    });
  }

  Future<void> _saveUrl() async {
    final newUrl = _urlController.text.trim();
    if (newUrl.isEmpty) {
      _showError('URL tidak boleh kosong!');
      return;
    }

    // Validasi format URL
    if (!newUrl.startsWith('http://') && !newUrl.startsWith('https://')) {
      _showError('URL harus diawali http:// atau https://');
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _settings.setApiBaseUrl(newUrl);
      setState(() => _currentUrl = newUrl);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Text('URL backend berhasil disimpan!'),
              ],
            ),
            backgroundColor: const Color(0xFF2EA043),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      _showError('Gagal menyimpan URL: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _testConnection() async {
    final targetUrl = _urlController.text.trim();
    if (targetUrl.isEmpty ||
        (!targetUrl.startsWith('http://') &&
            !targetUrl.startsWith('https://'))) {
      _showError('URL harus diawali http:// atau https://');
      return;
    }

    setState(() {
      _isTesting = true;
      _testResult = null;
      _testSuccess = null;
    });

    await _saveUrl();
    final success = await ApiService.testConnection(targetUrl);

    if (!mounted) return;
    setState(() {
      _isTesting = false;
      _testSuccess = success;
      _testResult = success
          ? '✅ Terhubung ke backend!'
          : '❌ Tidak bisa terhubung. Cek URL atau pastikan server jalan.';
    });
  }

  Future<void> _resetToDefault() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset ke Default?'),
        content: const Text('URL akan dikembalikan ke default (10.0.2.2:8080 untuk emulator).'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _settings.resetToDefault();
      await _loadCurrentUrl();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('URL direset ke default')),
        );
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
      ),
    );
  }

  void _usePreset(String url, String label) {
    _urlController.text = url;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Preset "$label" diterapkan. Jangan lupa klik Simpan!'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE4EAF4),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F1E36),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Pengaturan Backend',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Info Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: Color(0xFF0077B6), size: 20),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Atur URL backend Go Anda di sini. Perubahan disimpan permanen di perangkat.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF1E3A5F)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // URL Sekarang
            const Text(
              'URL Backend Saat Ini',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Text(
                _currentUrl.isEmpty ? 'Belum diset' : _currentUrl,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  color: Color(0xFF0F1E36),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Form Input URL
            const Text(
              'URL Backend Baru',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _urlController,
              decoration: InputDecoration(
                hintText: 'http://192.168.1.100:8080',
                prefixIcon: const Icon(Icons.link, color: Color(0xFF0077B6)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              ),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
            const SizedBox(height: 12),

            // Tombol Aksi
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _saveUrl,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.save, size: 18),
                    label: Text(_isLoading ? 'Menyimpan...' : 'Simpan URL'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0077B6),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isTesting ? null : _testConnection,
                    icon: _isTesting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.wifi_tethering, size: 18),
                    label: Text(_isTesting ? 'Tes...' : 'Tes Koneksi'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0077B6),
                      side: const BorderSide(color: Color(0xFF0077B6)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Hasil Test
            if (_testResult != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _testSuccess == true
                      ? Colors.green.shade50
                      : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _testSuccess == true
                        ? Colors.green.shade300
                        : Colors.red.shade300,
                  ),
                ),
                child: Text(
                  _testResult!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _testSuccess == true
                        ? Colors.green.shade900
                        : Colors.red.shade900,
                  ),
                ),
              ),

            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),

            // Preset Cepat
            const Text(
              '🚀 Preset Cepat',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Pilih preset sesuai kondisi Anda:',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 12),

            _buildPresetCard(
              icon: Icons.phone_android,
              title: 'Android Emulator',
              subtitle: 'http://10.0.2.2:8080',
              description: 'Test di emulator Android Studio',
              onTap: () => _usePreset('http://10.0.2.2:8080', 'Android Emulator'),
            ),
            _buildPresetCard(
              icon: Icons.laptop,
              title: 'Localhost (Chrome/iOS)',
              subtitle: 'http://localhost:8080',
              description: 'Test di browser atau iOS Simulator',
              onTap: () => _usePreset('http://localhost:8080', 'Localhost'),
            ),
            _buildPresetCard(
              icon: Icons.wifi,
              title: 'HP Fisik (WiFi Lokal)',
              subtitle: 'http://192.168.x.x:8080',
              description: 'Test di HP asli, satu WiFi dengan komputer',
              onTap: () => _usePreset('http://192.168.1.100:8080', 'WiFi Lokal'),
            ),
            _buildPresetCard(
              icon: Icons.cloud,
              title: 'Cloudflare Tunnel',
              subtitle: 'https://xxx.trycloudflare.com',
              description: 'Share ke teman beda jaringan',
              onTap: () => _usePreset('https://your-tunnel.trycloudflare.com', 'Tunnel'),
            ),

            const SizedBox(height: 24),

            // Tombol Reset
            Center(
              child: TextButton.icon(
                onPressed: _resetToDefault,
                icon: const Icon(Icons.restore, size: 16),
                label: const Text('Reset ke Default'),
                style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
              ),
            ),
            const SizedBox(height: 20),

            // Tips
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.lightbulb, color: Colors.orange, size: 16),
                      SizedBox(width: 6),
                      Text(
                        'Tips',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ],
                  ),
                  SizedBox(height: 6),
                  Text(
                    '• Emulator: pakai preset "Android Emulator"\n'
                    '• HP asli via WiFi: cek IP komputer Anda dengan perintah `ip addr` di terminal, lalu masukkan manual\n'
                    '• Demo ke teman: jalankan cloudflared, copy URL tunnel ke sini',
                    style: TextStyle(fontSize: 11, color: Color(0xFF7A5200), height: 1.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPresetCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String description,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0077B6).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: const Color(0xFF0077B6), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        color: Color(0xFF0077B6),
                      ),
                    ),
                    Text(
                      description,
                      style: const TextStyle(fontSize: 10, color: Colors.black54),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}