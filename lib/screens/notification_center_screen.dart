import 'package:material_ui/material_ui.dart';
import '../models/app_notification_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/notification_center_service.dart';
import '../utils/constants.dart';

/// Tombol ikon lonceng dengan badge jumlah notifikasi belum dibaca untuk AppBar
/// masing-masing role (Admin, Leader, Teknisi).
class NotificationBellButton extends StatelessWidget {
  final UserRole role;
  final String? technicianName;
  final Future<void> Function()? onRefreshRequested;

  const NotificationBellButton({
    super.key,
    required this.role,
    this.technicianName,
    this.onRefreshRequested,
  });

  List<String> _resolveTechIdentities() {
    final list = <String>[];
    final seen = <String>{};
    void add(String? raw) {
      final clean = (raw ?? '').trim();
      if (clean.isNotEmpty && seen.add(clean.toLowerCase())) {
        list.add(clean);
      }
    }

    add(technicianName);
    final user = AuthService().currentUser;
    if (user != null && user.isTechnician) {
      add(user.fullName);
      add(user.username);
    }
    return list;
  }

  String _resolveScopeKey() {
    final user = AuthService().currentUser;
    final identifier = user != null && user.username.trim().isNotEmpty
        ? user.username
        : (technicianName ?? '');
    return NotificationCenterService.buildScopeKey(
      role: role,
      accountIdentifier: identifier,
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = NotificationCenterService();
    return AnimatedBuilder(
      animation: service,
      builder: (context, _) {
        final scopeKey = _resolveScopeKey();
        final techIdentities =
            role == UserRole.technician ? _resolveTechIdentities() : const <String>[];
        final unreadCount = service.getUnreadCountFor(
          role: role,
          scopeKey: scopeKey,
          technicianIdentities: techIdentities,
        );

        return IconButton(
          tooltip: 'Pusat Notifikasi',
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => NotificationCenterScreen(
                  role: role,
                  scopeKey: scopeKey,
                  technicianIdentities: techIdentities,
                  onRefreshRequested: onRefreshRequested,
                ),
              ),
            );
          },
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                unreadCount > 0
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_outlined,
                size: 21,
                color: unreadCount > 0
                    ? AppConstants.brandNavy
                    : AppConstants.textSecondary,
              ),
              if (unreadCount > 0)
                Positioned(
                  right: -5,
                  top: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4.5,
                      vertical: 1,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    decoration: BoxDecoration(
                      color: AppConstants.brandRed,
                      borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                      border: Border.all(
                        color: AppConstants.surfacePrimary,
                        width: 1.4,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      unreadCount > 99 ? '99+' : '$unreadCount',
                      style: AppStyle.tabularNumber.copyWith(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class NotificationCenterScreen extends StatefulWidget {
  final UserRole role;
  final String scopeKey;
  final List<String> technicianIdentities;
  final Future<void> Function()? onRefreshRequested;

  const NotificationCenterScreen({
    super.key,
    required this.role,
    required this.scopeKey,
    this.technicianIdentities = const [],
    this.onRefreshRequested,
  });

  @override
  State<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  final NotificationCenterService _service = NotificationCenterService();
  int _filterIndex = 0; // 0 = Semua, 1 = Belum Dibaca
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _refreshAll();
  }

  Future<void> _refreshAll() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      await _service.reloadFromStorage();
      if (widget.onRefreshRequested != null) {
        await widget.onRefreshRequested!();
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  String get _roleSubtitle {
    switch (widget.role) {
      case UserRole.admin:
        return 'Admin / Dispatcher';
      case UserRole.leader:
        return 'Leader Lapangan';
      case UserRole.technician:
        final name = widget.technicianIdentities.isNotEmpty
            ? widget.technicianIdentities.first
            : 'Teknisi Lapangan';
        return 'Teknisi • $name';
    }
  }

  ({IconData icon, Color color, Color bg, String tag}) _metaForCategory(
    String category,
  ) {
    switch (category) {
      case 'new_registration':
        return (
          icon: Icons.person_add_alt_1_rounded,
          color: AppConstants.brandNavy,
          bg: AppConstants.brandNavySoft,
          tag: 'Pendaftaran',
        );
      case 'ready_payment':
        return (
          icon: Icons.payments_outlined,
          color: AppConstants.statusWarning,
          bg: AppConstants.statusWarningBg,
          tag: 'Penagihan',
        );
      case 'payment_done':
        return (
          icon: Icons.verified_rounded,
          color: AppConstants.statusSuccess,
          bg: AppConstants.statusSuccessBg,
          tag: 'Lunas',
        );
      case 'ready_schedule':
        return (
          icon: Icons.event_available_rounded,
          color: AppConstants.brandNavy,
          bg: AppConstants.brandNavySoft,
          tag: 'Jadwal',
        );
      case 'verify_report':
        return (
          icon: Icons.fact_check_rounded,
          color: AppConstants.statusWarning,
          bg: AppConstants.statusWarningBg,
          tag: 'Verifikasi',
        );
      case 'in_progress':
        return (
          icon: Icons.wifi_tethering_rounded,
          color: AppConstants.statusProgressColor,
          bg: AppConstants.statusProgressBg,
          tag: 'Progres',
        );
      case 'new_job':
        return (
          icon: Icons.engineering_rounded,
          color: AppConstants.brandNavy,
          bg: AppConstants.brandNavySoft,
          tag: 'Tugas Baru',
        );
      case 'revision_needed':
        return (
          icon: Icons.report_problem_rounded,
          color: AppConstants.brandRed,
          bg: AppConstants.brandRedSoft,
          tag: 'Revisi',
        );
      case 'job_approved':
        return (
          icon: Icons.check_circle_rounded,
          color: AppConstants.statusSuccess,
          bg: AppConstants.statusSuccessBg,
          tag: 'Selesai',
        );
      default:
        return (
          icon: Icons.notifications_rounded,
          color: AppConstants.brandNavy,
          bg: AppConstants.brandNavySoft,
          tag: 'Push',
        );
    }
  }

  String _formatRelativeTime(DateTime dateTime) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);
    if (diff.inSeconds < 60 && !diff.isNegative) {
      return 'Baru saja';
    }
    if (diff.inMinutes < 60 && !diff.isNegative) {
      return '${diff.inMinutes} mnt lalu';
    }
    if (diff.inHours < 24 && !diff.isNegative) {
      return '${diff.inHours} jam lalu';
    }

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final hh = dateTime.hour.toString().padLeft(2, '0');
    final mm = dateTime.minute.toString().padLeft(2, '0');
    return '${dateTime.day} ${months[dateTime.month - 1]} • $hh:$mm';
  }

  void _confirmClearAll() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Bersihkan Notifikasi?',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Semua notifikasi yang tampil di Pusat Notifikasi untuk akun ini akan disembunyikan.',
          style: TextStyle(fontSize: 13, color: AppConstants.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.brandRed,
              foregroundColor: Colors.white,
              minimumSize: const Size(96, 40),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await _service.clearAllFor(
                role: widget.role,
                scopeKey: widget.scopeKey,
                technicianIdentities: widget.technicianIdentities,
              );
            },
            child: const Text('Bersihkan'),
          ),
        ],
      ),
    );
  }

  void _showNotificationDetail(AppNotificationModel item) {
    _service.markAsRead(item.id, scopeKey: widget.scopeKey);
    final meta = _metaForCategory(item.category);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: AppConstants.hairlineBorderStrong,
                  borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: meta.bg,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(meta.icon, color: meta.color, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: meta.bg,
                              borderRadius:
                                  BorderRadius.circular(AppStyle.radiusPill),
                            ),
                            child: Text(
                              meta.tag,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: meta.color,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _formatRelativeTime(item.createdAt),
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppConstants.textTertiary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.title,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: AppStyle.groupedWell(),
              child: Text(
                item.body,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: AppConstants.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppConstants.brandRed,
                      side: BorderSide(
                        color: AppConstants.brandRed.withValues(alpha: 0.4),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _service.dismissNotification(
                        item.id,
                        scopeKey: widget.scopeKey,
                      );
                    },
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Hapus'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Tutup'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _service,
      builder: (context, _) {
        final allItems = _service.getNotificationsFor(
          role: widget.role,
          scopeKey: widget.scopeKey,
          technicianIdentities: widget.technicianIdentities,
        );
        final unreadItems = allItems
            .where((n) => !_service.isRead(n.id, scopeKey: widget.scopeKey))
            .toList();
        final visibleItems = _filterIndex == 0 ? allItems : unreadItems;

        return Scaffold(
          backgroundColor: AppConstants.canvasBackground,
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pusat Notifikasi',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                Text(
                  _roleSubtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppConstants.textSecondary,
                  ),
                ),
              ],
            ),
            actions: [
              if (unreadItems.isNotEmpty)
                IconButton(
                  tooltip: 'Tandai semua sudah dibaca',
                  icon: const Icon(
                    Icons.done_all_rounded,
                    size: 20,
                    color: AppConstants.brandNavy,
                  ),
                  onPressed: () {
                    _service.markAllAsRead(
                      role: widget.role,
                      scopeKey: widget.scopeKey,
                      technicianIdentities: widget.technicianIdentities,
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Semua notifikasi ditandai sudah dibaca.'),
                      ),
                    );
                  },
                ),
              if (allItems.isNotEmpty)
                IconButton(
                  tooltip: 'Bersihkan notifikasi',
                  icon: const Icon(
                    Icons.delete_sweep_outlined,
                    size: 20,
                    color: AppConstants.textSecondary,
                  ),
                  onPressed: _confirmClearAll,
                ),
            ],
          ),
          body: Column(
            children: [
              // Filter Semua / Belum Dibaca
              Container(
                color: AppConstants.surfacePrimary,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: AppConstants.canvasBackground,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: AppConstants.hairlineBorder),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildFilterTab(
                              index: 0,
                              label: 'Semua',
                              count: allItems.length,
                              alertBadge: false,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: _buildFilterTab(
                              index: 1,
                              label: 'Belum Dibaca',
                              count: unreadItems.length,
                              alertBadge: unreadItems.isNotEmpty,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isRefreshing) ...[
                      const SizedBox(height: 8),
                      const LinearProgressIndicator(minHeight: 2),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1),

              // Daftar Notifikasi
              Expanded(
                child: RefreshIndicator(
                  color: AppConstants.brandNavy,
                  onRefresh: _refreshAll,
                  child: visibleItems.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(32),
                          children: [
                            const SizedBox(height: 64),
                            Center(
                              child: Column(
                                children: [
                                  Container(
                                    width: 58,
                                    height: 58,
                                    decoration: BoxDecoration(
                                      color: AppConstants.surfacePrimary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppConstants.hairlineBorder,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.notifications_none_rounded,
                                      size: 28,
                                      color: AppConstants.textTertiary,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    _filterIndex == 1
                                        ? 'Tidak Ada Notifikasi Belum Dibaca'
                                        : 'Belum Ada Notifikasi',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: AppConstants.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Notifikasi baru yang masuk — termasuk saat Anda sedang tidak login — akan terkumpul otomatis di sini.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.4,
                                      color: AppConstants.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount: visibleItems.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = visibleItems[index];
                            final read = _service.isRead(
                              item.id,
                              scopeKey: widget.scopeKey,
                            );
                            return _buildNotificationCard(item, isRead: read);
                          },
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilterTab({
    required int index,
    required String label,
    required int count,
    required bool alertBadge,
  }) {
    final selected = _filterIndex == index;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _filterIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? AppConstants.surfacePrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(8.5),
          border: selected
              ? Border.all(color: AppConstants.hairlineBorder, width: 0.8)
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected
                    ? AppConstants.textPrimary
                    : AppConstants.textSecondary,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: alertBadge
                    ? AppConstants.brandRed
                    : selected
                        ? AppConstants.brandNavySoft
                        : AppConstants.hairlineBorder.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppStyle.radiusPill),
              ),
              child: Text(
                '$count',
                style: AppStyle.tabularNumber.copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: alertBadge
                      ? Colors.white
                      : selected
                          ? AppConstants.brandNavy
                          : AppConstants.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationCard(
    AppNotificationModel item, {
    required bool isRead,
  }) {
    final meta = _metaForCategory(item.category);

    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppConstants.brandRed,
          borderRadius: BorderRadius.circular(AppStyle.radiusCard),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) {
        _service.dismissNotification(item.id, scopeKey: widget.scopeKey);
      },
      child: Material(
        color: isRead
            ? AppConstants.surfacePrimary
            : AppConstants.brandNavySoft.withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppStyle.radiusCard),
          side: BorderSide(
            color: isRead
                ? AppConstants.hairlineBorder
                : AppConstants.brandNavy.withValues(alpha: 0.25),
            width: isRead ? 1.0 : 1.2,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppStyle.radiusCard),
          onTap: () => _showNotificationDetail(item),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: meta.bg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(meta.icon, size: 19, color: meta.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6.5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: meta.bg,
                              borderRadius:
                                  BorderRadius.circular(AppStyle.radiusPill),
                            ),
                            child: Text(
                              meta.tag,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: meta.color,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _formatRelativeTime(item.createdAt),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppConstants.textTertiary,
                            ),
                          ),
                          if (!isRead) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppConstants.brandRed,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              isRead ? FontWeight.w600 : FontWeight.w700,
                          letterSpacing: -0.15,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      if (item.body.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          item.body,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: AppConstants.textSecondary,
                          ),
                        ),
                      ],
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
}
