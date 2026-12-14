import 'dart:io';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class UpdateService {
  // ⚠️ GANTI 'Project-Magang-2026' dan 'apk-calon-pelanggan' dengan path repository GitHub Anda yang sebenarnya
// ⚠️ GANTI 'Project-Magang-2026' dan 'apk-calon-pelanggan' dengan path repository GitHub Anda yang sebenarnya
  static const String _githubRepoUrl = 
      'https://api.github.com/repos/Project-Magang-2026/apk-calon-pelanggan/releases/latest';

  static String? _cachedVersion;

 static Dio _createDio({
    Duration receiveTimeout = const Duration(seconds: 20),
  }) {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: receiveTimeout,
        sendTimeout: const Duration(seconds: 20),
        validateStatus: (status) => status != null && status < 500,
        headers: {
          'Accept': 'application/vnd.github.v3+json',
          'User-Agent': 'Flutter-App-Update-Checker',
        },
      ),
    );

    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient();
        client.connectionFactory =
            (Uri uri, String? proxyHost, int? proxyPort) async {
          if (proxyHost != null && proxyHost.isNotEmpty) {
            return Socket.startConnect(proxyHost, proxyPort ?? uri.port);
          }

          final bool isHttps = uri.scheme.toLowerCase() == 'https';
          final int port = uri.port == 0 ? (isHttps ? 443 : 80) : uri.port;

          final addresses = await InternetAddress.lookup(
            uri.host,
            type: InternetAddressType.IPv4,
          );
          final Object target =
              addresses.isNotEmpty ? addresses.first : uri.host;

          if (!isHttps) {
            return Socket.startConnect(target, port);
          }

          final rawTask = await Socket.startConnect(target, port);
          final secureFuture = rawTask.socket.then(
            (rawSocket) => SecureSocket.secure(rawSocket, host: uri.host),
          );
          return ConnectionTask.fromSocket(secureFuture, rawTask.cancel);
        };
        return client;
      },
    );

    return dio;
  }

  /// Mendapatkan versi aplikasi saat ini dari package_info_plus
  static Future<String> getCurrentVersion() async {
    if (_cachedVersion != null) return _cachedVersion!;
    final packageInfo = await PackageInfo.fromPlatform();
    _cachedVersion = packageInfo.version;
    return _cachedVersion!;
  }

  /// Memeriksa apakah ada pembaruan versi di GitHub Releases dan mencari asset .apk
/// Memeriksa apakah ada pembaruan versi di GitHub Releases dan mencari asset .apk
  static Future<({
    bool hasUpdate,
    String latestVersion,
    String currentVersion,
    String downloadUrl,
    String? error,
  })> checkForUpdate() async {
    String currentVersion = '';
    try {
      currentVersion = await getCurrentVersion();

      final dio = _createDio();
      final response = await dio.get(_githubRepoUrl);

      if (response.statusCode == 200) {
        final data = response.data;
        final tagName = (data['tag_name'] ?? '').toString().replaceAll(RegExp(r'^v|V'), '').trim();

        if (tagName.isEmpty) {
          return (
            hasUpdate: false,
            latestVersion: currentVersion,
            currentVersion: currentVersion,
            downloadUrl: '',
            error: 'Tag versi tidak ditemukan di repository.',
          );
        }

        final assets = data['assets'] as List? ?? [];
        final apkAsset = assets.firstWhere(
          (a) => a['name'].toString().toLowerCase().endsWith('.apk'),
          orElse: () => null,
        );

        if (apkAsset == null) {
          return (
            hasUpdate: false,
            latestVersion: tagName,
            currentVersion: currentVersion,
            downloadUrl: '',
            error: 'File .apk tidak ditemukan di GitHub Release.',
          );
        }

        final downloadUrl = apkAsset['browser_download_url'].toString();
        final hasUpdate = _compareVersions(currentVersion, tagName) < 0;

        return (
          hasUpdate: hasUpdate,
          latestVersion: tagName,
          currentVersion: currentVersion,
          downloadUrl: downloadUrl,
          error: null,
        );
      } else if (response.statusCode == 403) {
        return (
          hasUpdate: false,
          latestVersion: currentVersion,
          currentVersion: currentVersion,
          downloadUrl: '',
          error: 'Batas permintaan GitHub tercapai (Rate Limit). Coba lagi dalam 1 jam.',
        );
      } else if (response.statusCode == 404) {
        return (
          hasUpdate: false,
          latestVersion: currentVersion,
          currentVersion: currentVersion,
          downloadUrl: '',
          error: 'Release tidak ditemukan. Periksa nama User/Repository di URL.',
        );
      } else {
        return (
          hasUpdate: false,
          latestVersion: currentVersion,
          currentVersion: currentVersion,
          downloadUrl: '',
          error: 'Gagal menghubungi GitHub (HTTP ${response.statusCode}).',
        );
      }
    } on DioException catch (e) {
      debugPrint('[UpdateService] DioException cek update: ${e.type} - ${e.message}');
      String errorMsg = 'Koneksi gagal ke GitHub. Periksa jaringan internet Anda.';
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        errorMsg = 'Permintaan ke GitHub terlalu lama (Timeout). Coba lagi.';
      } else if (e.type == DioExceptionType.connectionError) {
        errorMsg = 'Tidak dapat menjangkau server GitHub. Periksa koneksi internet/DNS Anda.';
      }

      return (
        hasUpdate: false,
        latestVersion: currentVersion,
        currentVersion: currentVersion,
        downloadUrl: '',
        error: errorMsg,
      );
    } catch (e) {
      debugPrint('[UpdateService] Error detail cek update: $e');
      return (
        hasUpdate: false,
        latestVersion: currentVersion,
        currentVersion: currentVersion,
        downloadUrl: '',
        error: 'Koneksi gagal atau timeout. Periksa jaringan internet Anda.',
      );
    }
  }

  /// Mengunduh file APK dan memicu instalasi
/// Mengunduh file APK dan memicu instalasi
  static Future<({bool success, String? error})> downloadAndInstallApk(
    String downloadUrl,
    String fileName,
    void Function(double) onProgress,
  ) async {
    try {
      // 1. Minta izin instalasi paket (khusus Android 8.0+)
      if (Platform.isAndroid) {
        final installStatus = await Permission.requestInstallPackages.request();
        if (!installStatus.isGranted) {
          return (
            success: false,
            error: 'Izin instalasi aplikasi tidak dikenal ditolak. Mohon izinkan di pengaturan.',
          );
        }
      }

      // 2. Tentukan lokasi penyimpanan (folder temporary/cache agar kompatibel dengan FileProvider)
      final directory = await getTemporaryDirectory();
      final savePath = '${directory.path}/$fileName';

      // 3. Download file menggunakan Dio (IPv4 & timeout unduhan 5 menit)
      final dio = _createDio(receiveTimeout: const Duration(minutes: 5));
      await dio.download(
        downloadUrl,
        savePath,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            onProgress(received / total);
          }
        },
      );

      // 4. Buka file untuk memicu installer Android
      final result = await OpenFilex.open(
        savePath,
        type: 'application/vnd.android.package-archive',
      );
      
      if (result.type == ResultType.done) {
        return (success: true, error: null);
      } else {
        return (success: false, error: 'Gagal membuka installer: ${result.message}');
      }
    } catch (e) {
      debugPrint('[UpdateService] Error download/install: $e');
      return (success: false, error: 'Gagal mengunduh atau menginstal: $e');
    }
  }

  /// Membandingkan dua string versi (contoh: "1.0.0" vs "1.0.1").
  /// Return: -1 jika v1 < v2, 0 jika sama, 1 jika v1 > v2
  static int _compareVersions(String v1, String v2) {
    final v1Parts = v1.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final v2Parts = v2.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final maxLength = v1Parts.length > v2Parts.length ? v1Parts.length : v2Parts.length;

    for (int i = 0; i < maxLength; i++) {
      final p1 = i < v1Parts.length ? v1Parts[i] : 0;
      final p2 = i < v2Parts.length ? v2Parts[i] : 0;
      
      if (p2 > p1) return -1; // v2 lebih baru
      if (p2 < p1) return 1;  // v1 lebih baru
    }
    return 0; // Versi sama
  }
}