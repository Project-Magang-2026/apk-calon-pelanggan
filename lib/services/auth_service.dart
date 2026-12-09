import 'package:flutter/foundation.dart';
import '../models/user_model.dart';
import 'api_service.dart';
import 'fcm_service.dart';

class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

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
      default:
        return UserRole.technician;
    }
  }

  /// Login resmi ke backend Go Fiber (POST /api/auth/login)
  Future<UserModel?> login(
    String username,
    String password, {
    UserRole? expectedRole,
  }) async {
    _lastError = null;
    final result = await ApiService.login(
      username: username,
      password: password,
    );

    if (!result.success || result.user == null) {
      _lastError = result.error ?? 'ID Pengguna atau kata sandi tidak sesuai.';
      return null;
    }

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
      username: (data['username'] ?? username.trim()).toString(),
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

  Future<void> logout() async {
    // UNSUBSCRIBE DARI SEMUA TOPIC
    await FcmService.unsubscribeAll(); 
    
    _currentUser = null;
    _lastError = null;
    notifyListeners();
    await ApiService.logout();
  }
}