import 'package:material_ui/material_ui.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../utils/constants.dart';
import '../auth/register_screen.dart';

class UserManagementScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onOpenDrawer;

  const UserManagementScreen({
    super.key,
    this.embedded = false,
    this.onOpenDrawer,
  });

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  final AuthService _authService = AuthService();
  final TextEditingController _searchController = TextEditingController();

  List<UserModel> _users = [];
  UserRole? _roleFilter;
  String _searchQuery = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    final list = await _authService.fetchAllUsers();
    if (!mounted) return;
    setState(() {
      _users = list;
      _isLoading = false;
    });
  }

  List<UserModel> get _filteredUsers {
    final q = _searchQuery.trim().toLowerCase();
    return _users.where((u) {
      if (_roleFilter != null && u.role != _roleFilter) return false;
      if (q.isEmpty) return true;
      return u.fullName.toLowerCase().contains(q) ||
          u.username.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q);
    }).toList();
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

  Color _roleColor(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return AppConstants.brandNavy;
      case UserRole.leader:
        return AppConstants.statusWarning;
      case UserRole.technician:
        return AppConstants.statusSuccess;
    }
  }

  Color _roleBgColor(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return AppConstants.brandNavySoft;
      case UserRole.leader:
        return AppConstants.statusWarningBg;
      case UserRole.technician:
        return AppConstants.statusSuccessBg;
    }
  }

  Future<void> _showResetPasswordDialog(UserModel user) async {
    final newPassController = TextEditingController();
    final confirmPassController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool obscureNew = true;
    bool obscureConfirm = true;
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(
                    Icons.lock_reset_rounded,
                    color: AppConstants.brandNavy,
                    size: 22,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Reset Kata Sandi User',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${user.fullName} (@${user.username})',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: newPassController,
                        obscureText: obscureNew,
                        decoration: InputDecoration(
                          labelText: 'Kata Sandi Baru',
                          hintText: 'Minimal 6 karakter',
                          isDense: true,
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureNew
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 18,
                            ),
                            onPressed: () =>
                                setDialogState(() => obscureNew = !obscureNew),
                          ),
                        ),
                        validator: (val) => (val ?? '').trim().length < 6
                            ? 'Minimal 6 karakter'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: confirmPassController,
                        obscureText: obscureConfirm,
                        decoration: InputDecoration(
                          labelText: 'Konfirmasi Kata Sandi Baru',
                          isDense: true,
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureConfirm
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 18,
                            ),
                            onPressed: () => setDialogState(
                              () => obscureConfirm = !obscureConfirm,
                            ),
                          ),
                        ),
                        validator: (val) =>
                            (val ?? '').trim() != newPassController.text.trim()
                            ? 'Konfirmasi kata sandi tidak cocok'
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setDialogState(() => isSaving = true);
                          final res = await _authService.adminResetPassword(
                            username: user.username,
                            newPassword: newPassController.text,
                          );
                          if (!mounted) return;
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content: Text(
                                res.success
                                    ? 'Kata sandi @${user.username} berhasil direset.'
                                    : (res.error ??
                                          'Gagal mereset kata sandi.'),
                              ),
                              backgroundColor: res.success
                                  ? AppConstants.statusSuccess
                                  : AppConstants.brandRed,
                            ),
                          );
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Reset'),
                ),
              ],
            );
          },
        );
      },
    );

    newPassController.dispose();
    confirmPassController.dispose();
  }

  Future<void> _confirmDeleteUser(UserModel user) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Hapus Akun User?',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Akun "${user.fullName}" (@${user.username}) dengan peran ${_roleLabel(user.role)} akan dihapus permanen dan tidak bisa login lagi.',
          style: const TextStyle(fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.brandRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    final res = await _authService.adminDeleteUser(user.username);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res.success
              ? 'Akun @${user.username} berhasil dihapus.'
              : (res.error ?? 'Gagal menghapus akun.'),
        ),
        backgroundColor: res.success
            ? AppConstants.statusSuccess
            : AppConstants.brandRed,
      ),
    );
    if (res.success) {
      _loadUsers();
    }
  }

  Future<void> _openRegisterUser() async {
    final created = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const RegisterScreen()),
    );
    if (created != null && mounted) {
      _loadUsers();
    }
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
                      'Kelola Akun User',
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
                      'Pendaftaran akun khusus Admin',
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
              IconButton(
                tooltip: 'Muat Ulang',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 20,
                  color: AppConstants.brandNavy,
                ),
                onPressed: _loadUsers,
              ),
              const SizedBox(width: 4),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.brandRed,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _openRegisterUser,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 15),
                label: const Text(
                  'Daftar',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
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
    final isAdmin = _authService.currentUser?.isAdmin ?? false;
    if (!isAdmin) {
      const deniedBody = Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Akses ditolak. Menu kelola & pendaftaran user hanya untuk Admin.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: AppConstants.textSecondary,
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
              const Expanded(child: deniedBody),
            ],
          ),
        );
      }
      return Scaffold(
        backgroundColor: AppConstants.canvasBackground,
        appBar: AppBar(title: const Text('Kelola Akun User')),
        body: deniedBody,
      );
    }

    final currentUsername = (_authService.currentUser?.username ?? '')
        .trim()
        .toLowerCase();
    final filtered = _filteredUsers;

    final contentColumn = Column(
      children: [
        if (widget.embedded) _buildEmbeddedHeader(),
        // Search & Filter Role
        Container(
          color: widget.embedded
              ? Colors.transparent
              : AppConstants.surfacePrimary,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'Cari nama, username, atau email...',
                  filled: true,
                  fillColor: AppConstants.surfacePrimary,
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded, size: 19),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterChip('Semua (${_users.length})', null),
                    const SizedBox(width: 8),
                    ...UserRole.values.map((role) {
                      final count = _users
                          .where((u) => u.role == role)
                          .length;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _buildFilterChip(
                          '${_roleLabel(role)} ($count)',
                          role,
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!widget.embedded) const Divider(height: 1),

        // Daftar User
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  color: AppConstants.brandNavy,
                  onRefresh: _loadUsers,
                  child: filtered.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 80),
                            Center(
                              child: Text(
                                'Belum ada akun user terdaftar.',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: AppConstants.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            widget.embedded ? 6 : 16,
                            16,
                            widget.embedded ? 24 : 88,
                          ),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final user = filtered[index];
                            final isSelf =
                                user.username.trim().toLowerCase() ==
                                    currentUsername;
                            return _buildUserCard(user, isSelf: isSelf);
                          },
                        ),
                ),
        ),
      ],
    );

    if (widget.embedded) {
      return ColoredBox(
        color: const Color(0xFFF4F6FB),
        child: contentColumn,
      );
    }

    return Scaffold(
      backgroundColor: AppConstants.canvasBackground,
      appBar: AppBar(
        title: const Text('Kelola Akun User'),
        actions: [
          IconButton(
            tooltip: 'Muat Ulang',
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _loadUsers,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: _openRegisterUser,
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: const Text('Daftar User'),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppConstants.brandNavy,
        foregroundColor: Colors.white,
        onPressed: _openRegisterUser,
        icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
        label: const Text('Daftarkan User'),
      ),
      body: contentColumn,
    );
  }

  Widget _buildFilterChip(String label, UserRole? role) {
    final selected = _roleFilter == role;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppConstants.brandNavy,
      backgroundColor: AppConstants.surfaceSecondary,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : AppConstants.textPrimary,
      ),
      onSelected: (_) => setState(() => _roleFilter = role),
    );
  }

  Widget _buildUserCard(UserModel user, {required bool isSelf}) {
    return Container(
      decoration: AppStyle.card(),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: _roleBgColor(user.role),
                child: Text(
                  user.fullName.isNotEmpty
                      ? user.fullName[0].toUpperCase()
                      : '?',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _roleColor(user.role),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            user.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppConstants.textPrimary,
                            ),
                          ),
                        ),
                        if (isSelf)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppConstants.brandNavySoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Anda',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppConstants.brandNavy,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '@${user.username}${user.email.isNotEmpty ? ' • ${user.email}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _roleBgColor(user.role),
                  borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                ),
                child: Text(
                  _roleLabel(user.role),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _roleColor(user.role),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: OutlinedButton.icon(
                    onPressed: () => _showResetPasswordDialog(user),
                    icon: const Icon(Icons.lock_reset_rounded, size: 16),
                    label: const Text(
                      'Reset Password',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 36,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isSelf
                        ? AppConstants.textTertiary
                        : AppConstants.brandRed,
                    side: BorderSide(
                      color: isSelf
                          ? AppConstants.hairlineBorder
                          : AppConstants.brandRed.withValues(alpha: 0.4),
                    ),
                  ),
                  onPressed: isSelf ? null : () => _confirmDeleteUser(user),
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: const Text('Hapus', style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
