import 'package:material_ui/material_ui.dart';
import '../../models/user_model.dart';
import '../../services/app_branding_service.dart';
import '../../services/auth_service.dart';
import '../../utils/constants.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _authService = AuthService();

  UserRole _selectedRole = UserRole.technician;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  bool get _isAdminAuthorized => _authService.currentUser?.isAdmin ?? false;

  Future<void> _handleRegister() async {
    if (!_isAdminAuthorized) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Akses ditolak. Pendaftaran user hanya dapat dilakukan oleh Admin.',
          ),
          backgroundColor: AppConstants.brandRed,
        ),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final createdUsername = _usernameController.text.trim().toLowerCase();
    final result = await _authService.registerUser(
      fullName: _fullNameController.text,
      username: _usernameController.text,
      password: _passwordController.text,
      role: _selectedRole,
      email: _emailController.text,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Akun @$createdUsername berhasil didaftarkan.'),
          backgroundColor: AppConstants.statusSuccess,
        ),
      );
      Navigator.pop(context, createdUsername);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.error ?? 'Gagal mendaftarkan akun.'),
          backgroundColor: AppConstants.brandRed,
        ),
      );
    }
  }

  String _roleLabel(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return 'Admin';
      case UserRole.leader:
        return 'Leader';
      case UserRole.technician:
        return 'Teknisi';
    }
  }

  IconData _roleIcon(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return Icons.admin_panel_settings_outlined;
      case UserRole.leader:
        return Icons.supervisor_account_outlined;
      case UserRole.technician:
        return Icons.engineering_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAdminAuthorized) {
      return Scaffold(
        backgroundColor: AppConstants.canvasBackground,
        appBar: AppBar(
          title: const Text('Daftarkan Akun User'),
          backgroundColor: AppConstants.surfacePrimary,
          foregroundColor: AppConstants.textPrimary,
          elevation: 0,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Container(
                decoration: AppStyle.card(),
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.lock_person_outlined,
                      size: 42,
                      color: AppConstants.brandRed,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Akses Ditolak',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Pendaftaran akun user hanya boleh dilakukan oleh Admin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Kembali'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppConstants.canvasBackground,
      appBar: AppBar(
        title: const Text('Daftarkan Akun User'),
        backgroundColor: AppConstants.surfacePrimary,
        foregroundColor: AppConstants.textPrimary,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                decoration: AppStyle.card(),
                padding: const EdgeInsets.all(22),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          AppBrandLogo(height: 32),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Tambah Akun Operasional',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppConstants.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Pendaftaran user hanya dilakukan oleh Admin. Pilih peran dan lengkapi data pengguna.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppConstants.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Pilih Peran (Admin / Leader / Teknisi)
                      const Text(
                        'Peran Pengguna',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: UserRole.values.map((role) {
                          final selected = _selectedRole == role;
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: role == UserRole.technician ? 0 : 8,
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () =>
                                    setState(() => _selectedRole = role),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                    horizontal: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppConstants.brandNavy
                                        : AppConstants.surfaceSecondary,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: selected
                                          ? AppConstants.brandNavy
                                          : AppConstants.hairlineBorder,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(
                                        _roleIcon(role),
                                        size: 20,
                                        color: selected
                                            ? Colors.white
                                            : AppConstants.textSecondary,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _roleLabel(role),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: selected
                                              ? Colors.white
                                              : AppConstants.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),

                      // Nama Lengkap
                      const Text(
                        'Nama Lengkap',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _fullNameController,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          hintText: _selectedRole == UserRole.technician
                              ? 'Contoh: Budi Santoso'
                              : 'Masukkan nama lengkap',
                          prefixIcon: const Icon(
                            Icons.badge_outlined,
                            size: 20,
                            color: AppConstants.textSecondary,
                          ),
                        ),
                        validator: (val) => val == null || val.trim().isEmpty
                            ? 'Nama lengkap wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 14),

                      // Username / ID Pengguna
                      const Text(
                        'ID Pengguna (Username)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _usernameController,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          hintText: 'Tanpa spasi, contoh: budi_tek',
                          prefixIcon: Icon(
                            Icons.person_outline_rounded,
                            size: 20,
                            color: AppConstants.textSecondary,
                          ),
                        ),
                        validator: (val) {
                          final v = (val ?? '').trim();
                          if (v.length < 3) {
                            return 'Username minimal 3 karakter';
                          }
                          if (v.contains(' ')) {
                            return 'Username tidak boleh mengandung spasi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // Email (Opsional)
                      const Text(
                        'Email (Opsional)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          hintText: 'contoh@mmd.net.id',
                          prefixIcon: Icon(
                            Icons.email_outlined,
                            size: 20,
                            color: AppConstants.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Kata Sandi
                      const Text(
                        'Kata Sandi',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          hintText: 'Minimal 6 karakter',
                          prefixIcon: const Icon(
                            Icons.lock_outline_rounded,
                            size: 20,
                            color: AppConstants.textSecondary,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                              color: AppConstants.textSecondary,
                            ),
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                          ),
                        ),
                        validator: (val) => (val ?? '').trim().length < 6
                            ? 'Kata sandi minimal 6 karakter'
                            : null,
                      ),
                      const SizedBox(height: 14),

                      // Konfirmasi Kata Sandi
                      const Text(
                        'Konfirmasi Kata Sandi',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _confirmPasswordController,
                        obscureText: _obscureConfirm,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          hintText: 'Ulangi kata sandi',
                          prefixIcon: const Icon(
                            Icons.lock_reset_rounded,
                            size: 20,
                            color: AppConstants.textSecondary,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureConfirm
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                              color: AppConstants.textSecondary,
                            ),
                            onPressed: () => setState(
                              () => _obscureConfirm = !_obscureConfirm,
                            ),
                          ),
                        ),
                        validator: (val) {
                          if ((val ?? '').trim() !=
                              _passwordController.text.trim()) {
                            return 'Konfirmasi kata sandi tidak cocok';
                          }
                          return null;
                        },
                        onFieldSubmitted: (_) => _handleRegister(),
                      ),
                      const SizedBox(height: 22),

                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: _isSubmitting ? null : _handleRegister,
                          icon: _isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  size: 19,
                                ),
                          label: Text(
                            _isSubmitting
                                ? 'Mendaftarkan...'
                                : 'Daftarkan User',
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
      ),
    );
  }
}
