import 'dart:convert';
import 'package:bcrypt/bcrypt.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/user_model.dart';
import 'api_service.dart';
import 'customer_repository.dart';
import 'fcm_service.dart';

class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  static const String _usersCollection = 'app_users';
  static const String _backendUsersCollection = 'users';
  static String? lastTechnicianFetchError;

  UserModel? _currentUser;
  String? _lastError;

  UserModel? get currentUser => _currentUser;
  String? get lastError => _lastError;
  bool get isAuthenticated => _currentUser != null;

  UserRole _parseRole(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'admin':
        return UserRole.admin;
      case 'leader':
        return UserRole.leader;
      case 'technician':
      case 'teknisi':
      default:
        return UserRole.technician;
    }
  }

  String _normalizeUsername(String username) => username.trim().toLowerCase();

  /// Hash password menggunakan bcrypt (standar industri, konsisten dengan backend Go Fiber).
  /// Salt otomatis digenerate oleh bcrypt sehingga password yang sama menghasilkan hash berbeda.
  String _hashPassword(String username, String password) {
    // Gunakan bcrypt dengan cost factor 10 (default, cukup aman untuk mobile app)
    // Format: $2a$10$<22 char salt><31 char hash>
    return BCrypt.hashpw(password.trim(), BCrypt.gensalt(logRounds: 10));
  }

  /// Verifikasi password terhadap hash yang tersimpan.
  /// Mendukung backward compatibility dengan hash lama (format v1_...) untuk user legacy.
  bool _verifyPassword(String password, String storedHash) {
    if (storedHash.isEmpty) return false;
    
    // Cek apakah hash lama (format v1_<hex16>)
    if (storedHash.startsWith('v1_') && storedHash.length == 19) {
      // Hash lama: gunakan obfuscation FNV-1a untuk backward compatibility
      final normalized = '${storedHash.substring(3, 11)}::$password::mmd_v1';
      final bytes = utf8.encode(normalized);
      int h1 = 0x811c9dc5;
      int h2 = 0x1000193;
      for (final b in bytes) {
        h1 ^= b;
        h1 = (h1 * 0x01000193) & 0xFFFFFFFF;
        h2 ^= (b + 31);
        h2 = (h2 * 0x85ebca6b) & 0xFFFFFFFF;
      }
      final legacyHash = 'v1_${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}';
      return legacyHash == storedHash;
    }
    
    // Hash baru: gunakan bcrypt verification
    try {
      return BCrypt.checkpw(password.trim(), storedHash);
    } catch (e) {
      debugPrint('[AuthService] Password verification error: $e');
      return false;
    }
  }

  /// Registrasi akun baru (khusus Admin).
  /// Hanya akun dengan peran Admin yang sedang login yang diperbolehkan
  /// mendaftarkan user baru. Mengirim ke backend POST /api/auth/register
  /// dengan header autentikasi Admin agar tersimpan di collection `users`
  /// dengan bcrypt hashing. Fallback ke Firestore `app_users` jika backend
  /// tidak terjangkau.
  Future<({bool success, String? error})> registerUser({
    required String fullName,
    required String username,
    required String password,
    required UserRole role,
    String email = '',
    String? technicianTeam,
  }) async {
    if (_currentUser == null || !_currentUser!.isAdmin) {
      return (
        success: false,
        error: 'Akses ditolak. Pendaftaran akun user hanya boleh dilakukan oleh Admin.',
      );
    }

    final cleanName = fullName.trim();
    final cleanUsername = _normalizeUsername(username);
    final cleanPassword = password.trim();
    final cleanEmail = email.trim();

    if (cleanName.isEmpty) {
      return (success: false, error: 'Nama lengkap wajib diisi.');
    }
    if (cleanUsername.length < 3 || cleanUsername.contains(' ')) {
      return (
        success: false,
        error: 'Username minimal 3 karakter dan tidak boleh mengandung spasi.',
      );
    }
    if (cleanPassword.length < 6) {
      return (success: false, error: 'Kata sandi minimal 6 karakter.');
    }

    // Coba registrasi ke backend Go Fiber (POST /api/auth/register)
    try {
      final baseUrl = await ApiService.getPublicBaseUrl();
      final body = <String, dynamic>{
        'fullName': cleanName,
        'username': cleanUsername,
        'password': cleanPassword,
        'role': role.name,
        'email': cleanEmail,
      };
      if (role == UserRole.technician) {
        final resolvedTeam =
            (technicianTeam != null && technicianTeam.trim().isNotEmpty)
            ? technicianTeam.trim()
            : cleanName;
        body['technicianTeam'] = resolvedTeam;
      }

      final headers = await ApiService.buildAuthHeaders();
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/auth/register'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['success'] == true) {
          return (success: true, error: null);
        }
      }

      // Backend mengembalikan error
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          final serverError = (decoded['error'] ?? decoded['message'] ?? '')
              .toString()
              .trim();
          if (serverError.isNotEmpty) {
            return (success: false, error: serverError);
          }
        }
      } catch (_) {}

      if (response.statusCode == 400) {
        return (
          success: false,
          error: 'Data registrasi tidak valid atau username sudah digunakan.',
        );
      }
    } catch (e) {
      debugPrint('[AuthService] registerUser backend error: $e');
      // Backend tidak terjangkau, lanjutkan fallback ke Firestore
    }

    // Fallback: simpan ke Firestore app_users (backward compatibility)
    try {
      final docRef = FirebaseFirestore.instance
          .collection(_usersCollection)
          .doc(cleanUsername);
      final existing = await docRef.get();
      if (existing.exists) {
        return (
          success: false,
          error: 'Username "$cleanUsername" sudah terdaftar. Pilih yang lain.',
        );
      }

      final nowIso = DateTime.now().toIso8601String();
      await docRef.set({
        'id': 'usr_$cleanUsername',
        'username': cleanUsername,
        'fullName': cleanName,
        'email': cleanEmail,
        'role': role.name,
        'teamName': role == UserRole.technician
            ? (technicianTeam ?? cleanName)
            : null,
        'passwordHash': _hashPassword(cleanUsername, cleanPassword),
        'createdAtIso': nowIso,
        'updatedAtIso': nowIso,
      });

      return (success: true, error: null);
    } catch (e) {
      debugPrint('[AuthService] registerUser firestore fallback error: $e');
      return (
        success: false,
        error: 'Gagal mendaftar ke server. Periksa koneksi internet Anda.',
      );
    }
  }

  /// Login hybrid:
  /// 1. Coba ke backend Go Fiber (POST /api/auth/login) — untuk user baru
  ///    yang terdaftar via backend dengan bcrypt.
  /// 2. Fallback ke Firestore app_users — untuk user lama.
  Future<UserModel?> login(
    String username,
    String password, {
    UserRole? expectedRole,
  }) async {
    _lastError = null;
    final cleanUsername = _normalizeUsername(username);
    final cleanPassword = password.trim();

    // 1. Coba login ke backend Go Fiber terlebih dahulu
    // 1. Coba login ke backend Go Fiber terlebih dahulu
    final result = await ApiService.login(
      username: username,
      password: password,
    );

    if (result.success && result.user != null) {
      final data = result.user!;
      final role = _parseRole((data['role'] ?? '').toString());
      if (expectedRole != null && role != expectedRole) {
        await ApiService.setAuthToken(null);
        _lastError = 'Akun tidak memiliki akses untuk peran ini.';
        return null;
      }

      final team = (data['technicianTeam'] ?? data['teamName'] ?? '')
          .toString()
          .trim();
      final fullName = (data['fullName'] ?? '').toString().trim();
      final usernameFromServer = (data['username'] ?? cleanUsername)
          .toString()
          .trim();

      final user = UserModel(
        id: (data['id'] ?? '').toString(),
        username: usernameFromServer,
        password: '',
        fullName: fullName,
        role: role,
        teamName: team.isNotEmpty ? team : null,
        email: (data['email'] ?? '').toString(),
      );

      _currentUser = user;

      // Untuk teknisi, gunakan fullName sebagai identitas utama untuk FCM topic.
      // Ini harus konsisten dengan nama yang disimpan di field assignedTechnician
      // saat Leader menjadwalkan teknisi (yang menggunakan ResolveTechnicianNames
      // di backend yang mengembalikan fullName sebagai canonical name).
      String? technicianIdentity;
      if (role == UserRole.technician) {
        // Prioritas: fullName > username (jika fullName kosong)
        if (fullName.isNotEmpty) {
          technicianIdentity = fullName;
        } else if (usernameFromServer.isNotEmpty) {
          technicianIdentity = usernameFromServer;
        } else if (team.isNotEmpty) {
          technicianIdentity = team;
        }
        debugPrint(
          '[AuthService] Technician identity for FCM: "$technicianIdentity"',
        );
      }

      // Subscribe ke FCM topic (gunakan fullName & username, abaikan teamName lama)
await FcmService.subscribeToRole(
  user.role.name,
  technicianIdentity,
  extraTechnicianAliases: role == UserRole.technician
      ? [fullName, usernameFromServer]
      : const [],
);

notifyListeners();
return user;
    }

    // 2. Fallback ke Firestore app_users (untuk user lama)
    // 2. Fallback ke Firestore app_users (untuk user lama)
    try {
      final snap = await FirebaseFirestore.instance
          .collection(_usersCollection)
          .doc(cleanUsername)
          .get();
      if (snap.exists && snap.data() != null) {
        final data = snap.data()!;
        final storedHash = (data['passwordHash'] ?? '').toString();
        if (!_verifyPassword(cleanPassword, storedHash)) {
          _lastError = 'ID Pengguna atau kata sandi tidak sesuai.';
          return null;
        }
        final role = _parseRole((data['role'] ?? '').toString());
        if (expectedRole != null && role != expectedRole) {
          _lastError = 'Akun tidak memiliki akses untuk peran ini.';
          return null;
        }
        await ApiService.setAuthToken(null);

        final rawTeam = (data['teamName'] ?? '').toString().trim();
        final fullName = (data['fullName'] ?? cleanUsername).toString().trim();
        final user = UserModel(
          id: (data['id'] ?? 'usr_$cleanUsername').toString(),
          username: cleanUsername,
          password: '',
          fullName: fullName,
          role: role,
          teamName: role == UserRole.technician && rawTeam.isNotEmpty
              ? rawTeam
              : null,
          email: (data['email'] ?? '').toString(),
        );
        _currentUser = user;
        final technicianIdentity = role == UserRole.technician
            ? (fullName.isNotEmpty
                  ? fullName
                  : (rawTeam.isNotEmpty ? rawTeam : cleanUsername))
            : null;
        await FcmService.subscribeToRole(
          user.role.name,
          technicianIdentity,
          extraTechnicianAliases: role == UserRole.technician
              ? [fullName, cleanUsername]
              : const [],
        );
        notifyListeners();
        return user;
      }
    } catch (e) {
      debugPrint('[AuthService] Firestore login check error: $e');
    }

    _lastError = result.error ?? 'ID Pengguna atau kata sandi tidak sesuai.';
    return null;
  }

  /// Ganti kata sandi.
  /// Mengirim ke backend PUT /api/auth/change-password jika user login via
  /// backend (ada Bearer token). Fallback ke Firestore jika tidak ada token.
  Future<({bool success, String? error})> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _currentUser;
    if (user == null) {
      return (success: false, error: 'Sesi login tidak ditemukan.');
    }
    final cleanCurrent = currentPassword.trim();
    final cleanNew = newPassword.trim();
    final cleanUsername = _normalizeUsername(user.username);

    if (cleanCurrent.isEmpty) {
      return (success: false, error: 'Kata sandi lama wajib diisi.');
    }
    if (cleanNew.length < 6) {
      return (success: false, error: 'Kata sandi baru minimal 6 karakter.');
    }
    if (cleanNew == cleanCurrent) {
      return (
        success: false,
        error: 'Kata sandi baru tidak boleh sama dengan kata sandi lama.',
      );
    }

    // Coba kirim ke backend PUT /api/auth/change-password
    final token = await ApiService.getAuthToken();
    if (token != null && token.isNotEmpty) {
      try {
        final baseUrl = await ApiService.getPublicBaseUrl();
        final response = await http
            .put(
              Uri.parse('$baseUrl/api/auth/change-password'),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({
                'oldPassword': cleanCurrent,
                'newPassword': cleanNew,
              }),
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['success'] == true) {
            return (success: true, error: null);
          }
        }

        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map) {
            final serverError = (decoded['error'] ?? decoded['message'] ?? '')
                .toString()
                .trim();
            if (serverError.isNotEmpty) {
              return (success: false, error: serverError);
            }
          }
        } catch (_) {}
      } catch (e) {
        debugPrint('[AuthService] changePassword backend error: $e');
      }
    }

    // Fallback ke Firestore app_users
    try {
      final docRef = FirebaseFirestore.instance
          .collection(_usersCollection)
          .doc(cleanUsername);
      final snap = await docRef.get();
      if (snap.exists && snap.data() != null) {
        final storedHash = (snap.data()!['passwordHash'] ?? '').toString();
        if (!_verifyPassword(cleanCurrent, storedHash)) {
          return (success: false, error: 'Kata sandi lama tidak sesuai.');
        }
        await docRef.set({
          'passwordHash': _hashPassword(cleanUsername, cleanNew),
          'updatedAtIso': DateTime.now().toIso8601String(),
        }, SetOptions(merge: true));
        return (success: true, error: null);
      }

      return (success: false, error: 'Akun tidak ditemukan di server.');
    } catch (e) {
      debugPrint('[AuthService] changePassword error: $e');
      return (
        success: false,
        error: 'Gagal mengganti kata sandi. Periksa koneksi internet Anda.',
      );
    }
  }

  UserModel _parseUserFromMap(Map<String, dynamic> m, {String? fallbackId}) {
    String pickStr(List<String> keys) {
      for (final k in keys) {
        final v = m[k];
        if (v != null) {
          final s = v.toString().trim();
          if (s.isNotEmpty) return s;
        }
      }
      return '';
    }

    final rawUsername = pickStr(['username', 'Username', 'user_name']);
    final username = rawUsername.isNotEmpty
        ? rawUsername
        : (fallbackId ?? '').trim();
    final fullName = pickStr([
      'fullName',
      'full_name',
      'FullName',
      'name',
      'Name',
    ]);
    final rawRole = pickStr(['role', 'Role']);
    final rawTeam = pickStr([
      'technicianTeam',
      'technician_team',
      'TechnicianTeam',
      'teamName',
      'team_name',
      'TeamName',
    ]);
    final email = pickStr(['email', 'Email']);
    final id = pickStr(['id', 'ID', 'Id', '_id']);

    return UserModel(
      id: id.isNotEmpty ? id : (fallbackId ?? 'usr_$username'),
      username: username,
      password: '',
      fullName: fullName.isNotEmpty ? fullName : username,
      role: _parseRole(rawRole),
      teamName: rawTeam.isNotEmpty ? rawTeam : null,
      email: email,
    );
  }

  /// Ambil daftar akun user dengan role Teknisi dari database
  /// (backend GET /api/admin/users, fallback ke Firestore `users` / `app_users`).
  static Future<List<UserModel>> fetchRegisteredTechnicians() async {
    lastTechnicianFetchError = null;
    final result = <UserModel>[];
    final seenKeys = <String>{};

    void addUnique(UserModel user) {
      if (user.role != UserRole.technician) return;
      final displayName = user.fullName.trim().isNotEmpty
          ? user.fullName.trim()
          : user.username.trim();
      if (displayName.isEmpty) return;
      final key = user.username.trim().isNotEmpty
          ? user.username.trim().toLowerCase()
          : displayName.toLowerCase();
      if (seenKeys.add(key)) {
        result.add(user);
      }
    }

    try {
      final authService = AuthService();
      final users = await authService.fetchAllUsers();
      for (final u in users) {
        addUnique(u);
      }
      result.sort(
        (a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()),
      );
    } catch (e) {
      lastTechnicianFetchError = e.toString();
      debugPrint('[AuthService] fetchRegisteredTechnicians error: $e');
    }

    return result;
  }

  /// Ambil daftar nama teknisi terdaftar dari database (berdasarkan role Teknisi).
  static Future<List<String>> fetchAvailableTechnicians() async {
    final users = await fetchRegisteredTechnicians();
    final result = <String>[];
    final seenLower = <String>{};
    for (final u in users) {
      final displayName = u.fullName.trim().isNotEmpty
          ? u.fullName.trim()
          : u.username.trim();
      if (displayName.isNotEmpty && seenLower.add(displayName.toLowerCase())) {
        result.add(displayName);
      }
    }
    return result;
  }

  /// Ambil semua user dari backend GET /api/admin/users.
  /// Jika endpoint backend tidak mengembalikan 200 (misal role Leader dibatasi
  /// atau server tidak terjangkau), fallback ke Firestore collection `users`
  /// lalu `app_users`.
  Future<List<UserModel>> fetchAllUsers() async {
    String? backendError;

    // 1. Coba ambil dari backend Go Fiber
    try {
      final baseUrl = await ApiService.getPublicBaseUrl();
      final headers = await ApiService.buildAuthHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/api/admin/users'), headers: headers)
          .timeout(const Duration(seconds: 35));

      debugPrint(
        '[AuthService] GET /api/admin/users -> ${response.statusCode}',
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        dynamic rawList;
        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map) {
          final dataField = decoded['data'];
          if (dataField is List) {
            rawList = dataField;
          } else if (dataField is Map) {
            rawList =
                dataField['users'] ?? dataField['items'] ?? dataField['data'];
          } else {
            rawList = decoded['users'] ?? decoded['items'];
          }
        }

        if (rawList is List) {
          final users = <UserModel>[];
          for (final item in rawList) {
            if (item is Map) {
              final map = Map<String, dynamic>.from(item);
              final rawRole = (map['role'] ?? map['Role'] ?? '').toString();
              if (rawRole.trim().isEmpty) continue;
              users.add(_parseUserFromMap(map));
            }
          }
          users.sort((a, b) {
            final roleCmp = a.role.index.compareTo(b.role.index);
            if (roleCmp != 0) return roleCmp;
            return a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
          });
          lastTechnicianFetchError = null;
          return users;
        }
      } else {
        backendError = 'HTTP ${response.statusCode}';
      }
    } catch (e) {
      backendError = e.toString();
      debugPrint('[AuthService] fetchAllUsers backend error: $e');
    }

    // 2. Fallback ke Firestore collection `users` (collection utama backend),
    // lalu `app_users` (legacy) jika `users` kosong atau gagal diakses.
    String? firestoreError;
    for (final collectionName in const [_backendUsersCollection]) {
      try {
        final snap = await FirebaseFirestore.instance
            .collection(collectionName)
            .get();
        if (snap.docs.isEmpty) continue;

        final users = <UserModel>[];
        for (final doc in snap.docs) {
          final data = doc.data();
          final rawRole = (data['role'] ?? data['Role'] ?? '').toString();
          if (rawRole.trim().isEmpty) continue;
          final parsed = _parseUserFromMap(data, fallbackId: doc.id);
          if (parsed.username.isNotEmpty || parsed.fullName.isNotEmpty) {
            users.add(parsed);
          }
        }
        if (users.isNotEmpty) {
          users.sort((a, b) {
            final roleCmp = a.role.index.compareTo(b.role.index);
            if (roleCmp != 0) return roleCmp;
            return a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
          });
          lastTechnicianFetchError = null;
          return users;
        }
      } catch (e) {
        firestoreError = e.toString();
        debugPrint(
          '[AuthService] fetchAllUsers firestore ($collectionName) error: $e',
        );
      }
    }

    if (backendError != null || firestoreError != null) {
      lastTechnicianFetchError = backendError ?? firestoreError;
    }
    return [];
  }

  /// Admin: Reset kata sandi user.
  /// Mengirim ke backend PUT /api/admin/users/:id.
  /// Fallback ke Firestore jika backend tidak terjangkau.
  Future<({bool success, String? error})> adminResetPassword({
    required String username,
    required String newPassword,
  }) async {
    final cleanUsername = _normalizeUsername(username);
    final cleanNew = newPassword.trim();

    if (cleanUsername.isEmpty) {
      return (success: false, error: 'Username tidak valid.');
    }
    if (cleanNew.length < 6) {
      return (success: false, error: 'Kata sandi baru minimal 6 karakter.');
    }

    // Cari user ID dari daftar user
    final users = await fetchAllUsers();
    final target = users.where(
      (u) => u.username.toLowerCase() == cleanUsername,
    );
    final targetId = target.isNotEmpty ? target.first.id : '';

    // Coba kirim ke backend PUT /api/admin/users/:id
    if (targetId.isNotEmpty) {
      try {
        final baseUrl = await ApiService.getPublicBaseUrl();
        final headers = await ApiService.buildAuthHeaders();
        final response = await http
            .put(
              Uri.parse('$baseUrl/api/admin/users/$targetId'),
              headers: headers,
              body: jsonEncode({'password': cleanNew}),
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['success'] == true) {
            return (success: true, error: null);
          }
        }

        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map) {
            final serverError = (decoded['error'] ?? decoded['message'] ?? '')
                .toString()
                .trim();
            if (serverError.isNotEmpty) {
              return (success: false, error: serverError);
            }
          }
        } catch (_) {}
      } catch (e) {
        debugPrint('[AuthService] adminResetPassword backend error: $e');
      }
    }

    // Fallback ke Firestore app_users
    try {
      final docRef = FirebaseFirestore.instance
          .collection(_usersCollection)
          .doc(cleanUsername);
      final snap = await docRef.get();
      if (!snap.exists) {
        return (
          success: false,
          error: 'Akun "$cleanUsername" tidak ditemukan.',
        );
      }
      await docRef.set({
        'passwordHash': _hashPassword(cleanUsername, cleanNew),
        'updatedAtIso': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
      return (success: true, error: null);
    } catch (e) {
      debugPrint('[AuthService] adminResetPassword error: $e');
      return (
        success: false,
        error: 'Gagal mereset kata sandi. Periksa koneksi internet Anda.',
      );
    }
  }

  /// Admin: Hapus akun user.
  /// Mengirim ke backend DELETE /api/admin/users/:id.
  /// Fallback ke Firestore jika backend tidak terjangkau.
  Future<({bool success, String? error})> adminDeleteUser(
    String username,
  ) async {
    final cleanUsername = _normalizeUsername(username);
    final currentUsername = _currentUser != null
        ? _normalizeUsername(_currentUser!.username)
        : '';

    if (cleanUsername.isEmpty) {
      return (success: false, error: 'Username tidak valid.');
    }
    if (cleanUsername == currentUsername) {
      return (
        success: false,
        error: 'Anda tidak dapat menghapus akun yang sedang digunakan login.',
      );
    }

    // Cari user ID dari daftar user
    final users = await fetchAllUsers();
    final target = users.where(
      (u) => u.username.toLowerCase() == cleanUsername,
    );
    final targetId = target.isNotEmpty ? target.first.id : '';

    // Coba kirim ke backend DELETE /api/admin/users/:id
    if (targetId.isNotEmpty) {
      try {
        final baseUrl = await ApiService.getPublicBaseUrl();
        final headers = await ApiService.buildAuthHeaders();
        final response = await http
            .delete(
              Uri.parse('$baseUrl/api/admin/users/$targetId'),
              headers: headers,
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['success'] == true) {
            return (success: true, error: null);
          }
        }

        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map) {
            final serverError = (decoded['error'] ?? decoded['message'] ?? '')
                .toString()
                .trim();
            if (serverError.isNotEmpty) {
              return (success: false, error: serverError);
            }
          }
        } catch (_) {}
      } catch (e) {
        debugPrint('[AuthService] adminDeleteUser backend error: $e');
      }
    }

    // Fallback ke Firestore app_users
    try {
      await FirebaseFirestore.instance
          .collection(_usersCollection)
          .doc(cleanUsername)
          .delete();
      return (success: true, error: null);
    } catch (e) {
      debugPrint('[AuthService] adminDeleteUser error: $e');
      return (
        success: false,
        error: 'Gagal menghapus akun. Periksa koneksi internet Anda.',
      );
    }
  }

  Future<void> logout() async {
    _currentUser = null;
    _lastError = null;
    CustomerRepository().clearSessionData();
    notifyListeners();
    await Future.wait([FcmService.unsubscribeAll(), ApiService.logout()]);
  }
}