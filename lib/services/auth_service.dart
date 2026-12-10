import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/user_model.dart';
import 'api_service.dart';
import 'fcm_service.dart';

class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  static const String _usersCollection = 'app_users';

  static const List<String> defaultTechnicianTeams = [
    'Tim Alpha (Budi & Doni)',
    'Tim Beta (Agus & Rian)',
    'Tim Gamma (Eko & Fajar)',
  ];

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

  String _hashPassword(String username, String password) {
    final normalized = '${_normalizeUsername(username)}::$password::mmd_v1';
    final bytes = utf8.encode(normalized);
    int h1 = 0x811c9dc5;
    int h2 = 0x1000193;
    for (final b in bytes) {
      h1 ^= b;
      h1 = (h1 * 0x01000193) & 0xFFFFFFFF;
      h2 ^= (b + 31);
      h2 = (h2 * 0x85ebca6b) & 0xFFFFFFFF;
    }
    return 'v1_${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}';
  }

  /// Registrasi akun baru.
  /// Mengirim ke backend POST /api/auth/register agar tersimpan di collection
  /// `users` dengan bcrypt hashing. Fallback ke Firestore `app_users` jika
  /// backend tidak terjangkau.
  Future<({bool success, String? error})> registerUser({
    required String fullName,
    required String username,
    required String password,
    required UserRole role,
    String email = '',
    String? technicianTeam,
  }) async {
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
      if (role == UserRole.technician &&
          technicianTeam != null &&
          technicianTeam.isNotEmpty) {
        body['technicianTeam'] = technicianTeam;
      }

      final response = await http
          .post(
            Uri.parse('$baseUrl/api/auth/register'),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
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
          final serverError =
              (decoded['error'] ?? decoded['message'] ?? '').toString().trim();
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
      final user = UserModel(
        id: (data['id'] ?? '').toString(),
        username: (data['username'] ?? cleanUsername).toString(),
        password: '',
        fullName: (data['fullName'] ?? '').toString(),
        role: role,
        teamName: team.isNotEmpty ? team : null,
        email: (data['email'] ?? '').toString(),
      );
      _currentUser = user;
      await FcmService.subscribeToRole(user.role.name, user.teamName);
      notifyListeners();
      return user;
    }

    // 2. Fallback ke Firestore app_users (untuk user lama)
    try {
      final snap = await FirebaseFirestore.instance
          .collection(_usersCollection)
          .doc(cleanUsername)
          .get();

      if (snap.exists && snap.data() != null) {
        final data = snap.data()!;
        final storedHash = (data['passwordHash'] ?? '').toString();
        final inputHash = _hashPassword(cleanUsername, cleanPassword);
        if (storedHash != inputHash) {
          _lastError = 'ID Pengguna atau kata sandi tidak sesuai.';
          return null;
        }
        final role = _parseRole((data['role'] ?? '').toString());
        if (expectedRole != null && role != expectedRole) {
          _lastError = 'Akun tidak memiliki akses untuk peran ini.';
          return null;
        }
        await ApiService.setAuthToken(null);

        final rawTeam = (data['teamName'] ?? data['fullName'] ?? '')
            .toString()
            .trim();
        final user = UserModel(
          id: (data['id'] ?? 'usr_$cleanUsername').toString(),
          username: cleanUsername,
          password: '',
          fullName: (data['fullName'] ?? cleanUsername).toString(),
          role: role,
          teamName: role == UserRole.technician && rawTeam.isNotEmpty
              ? rawTeam
              : null,
          email: (data['email'] ?? '').toString(),
        );
        _currentUser = user;
        await FcmService.subscribeToRole(user.role.name, user.teamName);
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
            final serverError =
                (decoded['error'] ?? decoded['message'] ?? '').toString().trim();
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
        if (storedHash != _hashPassword(cleanUsername, cleanCurrent)) {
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

  /// Ambil daftar teknisi dari backend (via fetchAllUsers) + daftar bawaan.
  static Future<List<String>> fetchAvailableTechnicians() async {
    final result = <String>[];
    final seenLower = <String>{};
    void addUnique(String raw) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return;
      final lower = trimmed.toLowerCase();
      if (seenLower.add(lower)) {
        result.add(trimmed);
      }
    }

    // Coba ambil dari backend via AuthService instance
    try {
      final authService = AuthService();
      final users = await authService.fetchAllUsers();
      for (final u in users) {
        if (u.role == UserRole.technician) {
          addUnique(u.teamName ?? u.fullName);
        }
      }
    } catch (e) {
      debugPrint('[AuthService] fetchAvailableTechnicians backend error: $e');
    }

    // Fallback: ambil dari Firestore app_users
    try {
      final snap = await FirebaseFirestore.instance
          .collection(_usersCollection)
          .where('role', isEqualTo: UserRole.technician.name)
          .get();
      for (final doc in snap.docs) {
        final data = doc.data();
        final name =
            (data['teamName'] ?? data['fullName'] ?? data['username'] ?? '')
                .toString()
                .trim();
        addUnique(name);
      }
    } catch (e) {
      debugPrint('[AuthService] fetchAvailableTechnicians firestore error: $e');
    }

    for (final team in defaultTechnicianTeams) {
      addUnique(team);
    }
    return result;
  }

  /// Ambil semua user dari backend GET /api/admin/users.
  /// Fallback ke Firestore app_users jika backend tidak terjangkau.
  Future<List<UserModel>> fetchAllUsers() async {
    // Coba ambil dari backend
    try {
      final baseUrl = await ApiService.getPublicBaseUrl();
      final headers = await ApiService.buildAuthHeaders();
      final response = await http
          .get(
            Uri.parse('$baseUrl/api/admin/users'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['success'] == true) {
          final rawList = decoded['data'];
          if (rawList is List) {
            final users = <UserModel>[];
            for (final item in rawList) {
              if (item is Map) {
                final m = Map<String, dynamic>.from(item);
                users.add(UserModel(
                  id: (m['id'] ?? '').toString(),
                  username: (m['username'] ?? '').toString(),
                  password: '',
                  fullName: (m['fullName'] ?? '').toString().trim(),
                  role: _parseRole((m['role'] ?? '').toString()),
                  teamName: (m['technicianTeam'] ?? '').toString().isNotEmpty
                      ? (m['technicianTeam'] ?? '').toString()
                      : null,
                  email: (m['email'] ?? '').toString().trim(),
                ));
              }
            }
            users.sort((a, b) {
              final roleCmp = a.role.index.compareTo(b.role.index);
              if (roleCmp != 0) return roleCmp;
              return a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
            });
            return users;
          }
        }
      }
    } catch (e) {
      debugPrint('[AuthService] fetchAllUsers backend error: $e');
    }

    // Fallback ke Firestore app_users
    try {
      final snap = await FirebaseFirestore.instance
          .collection(_usersCollection)
          .get();
      final users = <UserModel>[];
      for (final doc in snap.docs) {
        final data = doc.data();
        final username = (data['username'] ?? doc.id).toString().trim();
        final role = _parseRole((data['role'] ?? '').toString());
        final rawTeam = (data['teamName'] ?? '').toString().trim();
        users.add(
          UserModel(
            id: (data['id'] ?? 'usr_$username').toString(),
            username: username,
            password: '',
            fullName: (data['fullName'] ?? username).toString().trim(),
            role: role,
            teamName: rawTeam.isNotEmpty ? rawTeam : null,
            email: (data['email'] ?? '').toString().trim(),
          ),
        );
      }
      users.sort((a, b) {
        final roleCmp = a.role.index.compareTo(b.role.index);
        if (roleCmp != 0) return roleCmp;
        return a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
      });
      return users;
    } catch (e) {
      debugPrint('[AuthService] fetchAllUsers firestore error: $e');
      return [];
    }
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
            final serverError =
                (decoded['error'] ?? decoded['message'] ?? '').toString().trim();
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
        return (success: false, error: 'Akun "$cleanUsername" tidak ditemukan.');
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
            final serverError =
                (decoded['error'] ?? decoded['message'] ?? '').toString().trim();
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
    await FcmService.unsubscribeAll();
    _currentUser = null;
    _lastError = null;
    notifyListeners();
    await ApiService.logout();
  }
}