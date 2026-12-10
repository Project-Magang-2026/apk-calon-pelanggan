import 'package:material_ui/material_ui.dart';
import '../../services/app_branding_service.dart';
import '../../services/auth_service.dart';
import '../../utils/constants.dart';
import '../admin/admin_dashboard_screen.dart';
import '../leader/leader_dashboard_screen.dart';
import '../settings_screen.dart';
import '../technician/technician_dashboard_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final AuthService _authService = AuthService();

  bool _isObscure = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final user = await _authService.login(
      _usernameController.text,
      _passwordController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (user != null) {
      final roleLabel = user.isAdmin
          ? 'Admin Dispatcher'
          : user.isLeader
              ? 'Leader Lapangan'
              : 'Teknisi Lapangan';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppConstants.statusSuccess,
          content: Text(
            'Selamat datang, ${user.fullName} ($roleLabel)',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
      );

      if (user.isAdmin) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
          (route) => false,
        );
      } else if (user.isLeader) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LeaderDashboardScreen()),
          (route) => false,
        );
      } else {
        final technicianIdentity = user.fullName.trim().isNotEmpty
            ? user.fullName.trim()
            : (user.teamName != null && user.teamName!.trim().isNotEmpty
                ? user.teamName!.trim()
                : user.username);
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => TechnicianDashboardScreen(
              technicianName: technicianIdentity,
            ),
          ),
          (route) => false,
        );
      }
    } else {
      setState(() {
        _errorMessage = 'ID Pengguna atau kata sandi tidak sesuai.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.canPop(context);

    return Scaffold(
      backgroundColor: AppConstants.canvasBackground,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header Atas: Logo di Kiri Atas + Tombol Pengaturan di Kanan
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (canPop) ...[
                        _buildTopIconButton(
                          icon: Icons.arrow_back_ios_new_rounded,
                          tooltip: 'Kembali',
                          onTap: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: 12),
                      ],
                      const AppBrandLogo(height: 40),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ListenableBuilder(
                          listenable: AppBrandingService(),
                          builder: (context, _) => Text(
                            AppBrandingService().appName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppConstants.textSecondary,
                            ),
                          ),
                        ),
                      ),
                      _buildTopIconButton(
                        icon: Icons.tune_rounded,
                        tooltip: 'Pengaturan Server',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SettingsScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Kartu Form Login (SwiftUI Grouped Surface)
                  Container(
                    decoration: AppStyle.card(radius: AppStyle.radiusSheet),
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Masuk ke Sistem',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              color: AppConstants.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Gunakan akun resmi Admin, Leader, atau Teknisi.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppConstants.textSecondary,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 20),

                          if (_errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppConstants.brandRedSoft,
                                borderRadius: BorderRadius.circular(
                                  AppStyle.radiusControl,
                                ),
                                border: Border.all(
                                  color: AppConstants.brandRed
                                      .withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    color: AppConstants.brandRed,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _errorMessage!,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppConstants.brandRed,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          const Text(
                            'ID Pengguna',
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
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppConstants.textPrimary,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'admin / leader / teknisi',
                              prefixIcon: Icon(
                                Icons.person_outline_rounded,
                                size: 20,
                                color: AppConstants.textSecondary,
                              ),
                            ),
                            validator: (val) => val == null || val.trim().isEmpty
                                ? 'ID pengguna wajib diisi'
                                : null,
                          ),
                          const SizedBox(height: 16),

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
                            obscureText: _isObscure,
                            textInputAction: TextInputAction.done,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppConstants.textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Masukkan kata sandi',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                                size: 20,
                                color: AppConstants.textSecondary,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _isObscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: AppConstants.textSecondary,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    setState(() => _isObscure = !_isObscure),
                              ),
                            ),
                            validator: (val) => val == null || val.trim().isEmpty
                                ? 'Kata sandi wajib diisi'
                                : null,
                            onFieldSubmitted: (_) => _handleLogin(),
                          ),
                          const SizedBox(height: 24),

                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _handleLogin,
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Masuk'),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            height: 44,
                            child: OutlinedButton.icon(
                              onPressed: _isLoading
                                  ? null
                                  : () async {
                                      final registeredUsername =
                                          await Navigator.push<String>(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const RegisterScreen(),
                                        ),
                                      );
                                      if (registeredUsername != null &&
                                          registeredUsername.isNotEmpty &&
                                          mounted) {
                                        _usernameController.text =
                                            registeredUsername;
                                        _passwordController.clear();
                                      }
                                    },
                              icon: const Icon(
                                Icons.person_add_alt_1_outlined,
                                size: 18,
                              ),
                              label: const Text('Daftar Akun Baru'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Footer Minimalis
                  ListenableBuilder(
                    listenable: AppBrandingService(),
                    builder: (context, _) {
                      final branding = AppBrandingService();
                      return Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.verified_user_outlined,
                                size: 14,
                                color: AppConstants.textTertiary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  '© 2026 ${branding.appName}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppConstants.textTertiary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (branding.officeAddress.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              branding.officeAddress,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppConstants.textTertiary,
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppConstants.surfacePrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppStyle.radiusControl),
          side: const BorderSide(color: AppConstants.hairlineBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppStyle.radiusControl),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              icon,
              size: 18,
              color: AppConstants.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}