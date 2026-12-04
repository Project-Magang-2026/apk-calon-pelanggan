import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import 'api_service.dart';
import 'settings_service.dart';

class StorageService {
  /// Upload foto instalasi ke backend Go Fiber.
  ///
  /// Endpoint:
  /// POST /api/uploads/installation-photo
  ///
  /// Backend diharapkan menerima multipart field:
  /// - photo
  ///
  /// Backend diharapkan mengembalikan:
  /// {
  ///   "success": true,
  ///   "url": "http://server/uploads/installation/xxx.jpg"
  /// }
  static Future<String> uploadInstallationPhoto(
    XFile photo,
    String customerId,
  ) async {
    final rawUrl = await SettingsService().getApiBaseUrl();
    final baseUrl = _normalizeBaseUrl(rawUrl);
    final apiKey = await ApiService.getAdminApiKey();

    final file = File(photo.path);

    if (!await file.exists()) {
      throw Exception('File foto tidak ditemukan.');
    }

    final fileSize = await file.length();

    if (fileSize > 3 * 1024 * 1024) {
      throw Exception('Ukuran foto terlalu besar. Maksimal 3 MB.');
    }

    final uri = Uri.parse('$baseUrl/api/uploads/installation-photo');

    final request = http.MultipartRequest('POST', uri);

    request.headers['X-API-Key'] = apiKey;
    request.headers['Accept'] = 'application/json';

    request.files.add(
      await http.MultipartFile.fromPath(
        'photo',
        photo.path,
        contentType: _resolveContentType(photo),
      ),
    );

    final streamedResponse = await request.send().timeout(
      const Duration(seconds: 90),
    );

    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);

      if (decoded is Map) {
        final url = decoded['url'];

        if (url is String && url.trim().isNotEmpty) {
          return url.trim();
        }
      }

      throw Exception('Respons upload dari server tidak valid.');
    }

    String errorMessage = 'Gagal upload foto. HTTP ${response.statusCode}';

    try {
      final decoded = jsonDecode(response.body);

      if (decoded is Map) {
        final serverError = decoded['error'] ?? decoded['message'];

        if (serverError != null && serverError.toString().trim().isNotEmpty) {
          errorMessage = serverError.toString().trim();
        }
      }
    } catch (_) {}

    throw Exception(errorMessage);
  }

  static String _normalizeBaseUrl(String raw) {
    var url = raw.trim().replaceAll(RegExp(r'/+$'), '');

    if (url.toLowerCase().endsWith('/api')) {
      url = url.substring(0, url.length - 4);
    }

    if (url.isEmpty ||
        url.contains('localhost') ||
        url.contains('127.0.0.1') ||
        url.contains('10.0.2.2')) {
      return ApiService.defaultProductionUrl;
    }

    return url;
  }

  static MediaType _resolveContentType(XFile photo) {
    final mime = (photo.mimeType ?? '').toLowerCase();

    if (mime.contains('png')) {
      return MediaType('image', 'png');
    }

    if (mime.contains('webp')) {
      return MediaType('image', 'webp');
    }

    final path = photo.path.toLowerCase();

    if (path.endsWith('.png')) {
      return MediaType('image', 'png');
    }

    if (path.endsWith('.webp')) {
      return MediaType('image', 'webp');
    }

    return MediaType('image', 'jpeg');
  }

  /// Upload gambar brosur/poster promo ke backend Go Fiber.
  /// Endpoint: POST /api/uploads/poster
  static Future<String> uploadPromoPoster(XFile photo) async {
    final rawUrl = await SettingsService().getApiBaseUrl();
    final baseUrl = _normalizeBaseUrl(rawUrl);
    final apiKey = await ApiService.getAdminApiKey();

    final file = File(photo.path);
    if (!await file.exists()) {
      throw Exception('File gambar brosur tidak ditemukan.');
    }

    // Batas ukuran 5 MB (sesuai konfigurasi backend)
    final fileSize = await file.length();
    if (fileSize > 5 * 1024 * 1024) {
      throw Exception('Ukuran gambar brosur terlalu besar. Maksimal 5 MB.');
    }

    final uri = Uri.parse('$baseUrl/api/uploads/poster');
    final request = http.MultipartRequest('POST', uri);
    request.headers['X-API-Key'] = apiKey;
    request.headers['Accept'] = 'application/json';

    request.files.add(
      await http.MultipartFile.fromPath(
        'photo', // field name yang diharapkan backend
        photo.path,
        contentType: _resolveContentType(photo),
      ),
    );

    final streamedResponse = await request.send().timeout(
      const Duration(seconds: 90),
    );
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final url = decoded['url'];
        if (url is String && url.trim().isNotEmpty) {
          return url.trim();
        }
      }
      throw Exception('Respons upload poster dari server tidak valid.');
    }

    String errorMessage = 'Gagal upload poster. HTTP ${response.statusCode}';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final serverError = decoded['error'] ?? decoded['message'];
        if (serverError != null && serverError.toString().trim().isNotEmpty) {
          errorMessage = serverError.toString().trim();
        }
      }
    } catch (_) {}
    throw Exception(errorMessage);
  }
}