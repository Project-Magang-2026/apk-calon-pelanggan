import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_notification_model.dart';
import '../models/customer_model.dart';
import '../models/user_model.dart';
import '../utils/constants.dart';

/// Pusat notifikasi lintas role (Admin, Leader, Teknisi).
///
/// Menggabungkan dua sumber agar notifikasi tetap terkumpul meskipun user
/// sedang tidak login saat kejadian berlangsung:
/// 1. Push notification FCM yang masuk (foreground maupun background).
/// 2. Sinkronisasi otomatis dari data server/database saat dashboard dibuka
///    atau dimuat ulang (pendaftaran baru, siap dijadwalkan, tugas baru,
///    laporan verifikasi, revisi Leader, siap penagihan, dll.).
class NotificationCenterService extends ChangeNotifier {
  static final NotificationCenterService _instance =
      NotificationCenterService._internal();
  factory NotificationCenterService() => _instance;
  NotificationCenterService._internal();

  static const String _itemsPrefKey = 'notif_center_items_v1';
  static const String _readMapPrefKey = 'notif_center_read_v1';
  static const String _dismissedMapPrefKey = 'notif_center_dismissed_v1';
  static const int _maxStoredItems = 200;

  final Map<String, AppNotificationModel> _itemsById = {};
  final Map<String, Set<String>> _readIdsByScope = {};
  final Map<String, Set<String>> _dismissedIdsByScope = {};
  bool _initialized = false;

  Future<void> init() async {
    await reloadFromStorage();
    _initialized = true;
  }

  Future<void> reloadFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();

      _itemsById.clear();
      final rawItems = prefs.getString(_itemsPrefKey);
      if (rawItems != null && rawItems.isNotEmpty) {
        final decoded = jsonDecode(rawItems);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              final model = AppNotificationModel.fromJson(
                Map<String, dynamic>.from(item),
              );
              if (model.id.isNotEmpty) {
                _itemsById[model.id] = model;
              }
            }
          }
        }
      }

      _readIdsByScope.clear();
      final rawRead = prefs.getString(_readMapPrefKey);
      if (rawRead != null && rawRead.isNotEmpty) {
        final decoded = jsonDecode(rawRead);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (value is List) {
              _readIdsByScope[key.toString()] =
                  value.map((e) => e.toString()).toSet();
            }
          });
        }
      }

      _dismissedIdsByScope.clear();
      final rawDismissed = prefs.getString(_dismissedMapPrefKey);
      if (rawDismissed != null && rawDismissed.isNotEmpty) {
        final decoded = jsonDecode(rawDismissed);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (value is List) {
              _dismissedIdsByScope[key.toString()] =
                  value.map((e) => e.toString()).toSet();
            }
          });
        }
      }

      notifyListeners();
    } catch (e) {
      debugPrint('[NotificationCenter] reloadFromStorage error: $e');
    }
  }

  Future<void> _persistItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final sorted = _itemsById.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final trimmed = sorted.length > _maxStoredItems
          ? sorted.sublist(0, _maxStoredItems)
          : sorted;
      await prefs.setString(
        _itemsPrefKey,
        jsonEncode(trimmed.map((e) => e.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('[NotificationCenter] _persistItems error: $e');
    }
  }

  Future<void> _persistUserStates() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final readEncoded = _readIdsByScope.map(
        (k, v) => MapEntry(k, v.toList()),
      );
      final dismissedEncoded = _dismissedIdsByScope.map(
        (k, v) => MapEntry(k, v.toList()),
      );
      await prefs.setString(_readMapPrefKey, jsonEncode(readEncoded));
      await prefs.setString(_dismissedMapPrefKey, jsonEncode(dismissedEncoded));
    } catch (e) {
      debugPrint('[NotificationCenter] _persistUserStates error: $e');
    }
  }

  /// Key unik per role + akun agar status dibaca / dihapus tidak saling
  /// menimpa saat berganti akun di perangkat yang sama.
  static String buildScopeKey({
    required UserRole role,
    String? accountIdentifier,
  }) {
    final cleanId = (accountIdentifier ?? '').trim().toLowerCase();
    if (cleanId.isEmpty) return role.name;
    return '${role.name}:$cleanId';
  }

  /// Simpan notifikasi push FCM langsung ke storage (aman dipanggil dari
  /// background isolate maupun foreground).
  static Future<void> recordPushNotification({
    required String title,
    required String body,
    required String role,
    String? targetTechnician,
    String? customerId,
    String? messageId,
    String category = 'push',
  }) async {
    final cleanTitle = title.trim();
    final cleanBody = body.trim();
    if (cleanTitle.isEmpty && cleanBody.isEmpty) return;

    final now = DateTime.now();
    final id = (messageId != null && messageId.trim().isNotEmpty)
        ? 'push_${messageId.trim()}'
        : 'push_${now.millisecondsSinceEpoch}_${cleanTitle.hashCode}';

    final model = AppNotificationModel(
      id: id,
      title: cleanTitle.isNotEmpty ? cleanTitle : 'Notifikasi Baru',
      body: cleanBody,
      role: role.trim().toLowerCase(),
      targetTechnician: targetTechnician?.trim().isNotEmpty == true
          ? targetTechnician!.trim()
          : null,
      category: category,
      customerId: customerId?.trim().isNotEmpty == true
          ? customerId!.trim()
          : null,
      createdAt: now,
      fromPush: true,
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final map = <String, AppNotificationModel>{};
      final rawItems = prefs.getString(_itemsPrefKey);
      if (rawItems != null && rawItems.isNotEmpty) {
        final decoded = jsonDecode(rawItems);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              final parsed = AppNotificationModel.fromJson(
                Map<String, dynamic>.from(item),
              );
              if (parsed.id.isNotEmpty) {
                map[parsed.id] = parsed;
              }
            }
          }
        }
      }

      map[model.id] = model;
      final sorted = map.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final trimmed = sorted.length > _maxStoredItems
          ? sorted.sublist(0, _maxStoredItems)
          : sorted;
      await prefs.setString(
        _itemsPrefKey,
        jsonEncode(trimmed.map((e) => e.toJson()).toList()),
      );

      // Update cache in-memory jika dipanggil dari main isolate
      final instance = NotificationCenterService();
      if (instance._initialized) {
        instance._itemsById[model.id] = model;
        instance.notifyListeners();
      }
    } catch (e) {
      debugPrint('[NotificationCenter] recordPushNotification error: $e');
    }
  }

  String _formatScheduleBrief(CustomerModel c) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final d = c.scheduledDate;
    final datePart = d != null ? '${d.day} ${months[d.month - 1]} ${d.year}' : null;
    final slotPart = (c.scheduledTimeSlot ?? '').trim();
    if (datePart != null && slotPart.isNotEmpty) {
      return '$datePart • $slotPart';
    }
    return datePart ?? (slotPart.isNotEmpty ? slotPart : 'Jadwal belum diisi');
  }

  /// Sinkronisasi notifikasi dari data pelanggan server agar kejadian yang
  /// masuk saat user tidak login tetap terkumpul di Notifikasi Center.
  Future<void> syncFromCustomers({
    required UserRole role,
    required List<CustomerModel> customers,
    String? technicianName,
  }) async {
    if (!_initialized) {
      await init();
    }

    bool changed = false;

    void upsert(AppNotificationModel item) {
      final existing = _itemsById[item.id];
      if (existing == null ||
          existing.title != item.title ||
          existing.body != item.body ||
          existing.targetTechnician != item.targetTechnician) {
        _itemsById[item.id] = item;
        changed = true;
      }
    }

    for (final c in customers) {
      if (role == UserRole.admin) {
        // 1. Pendaftaran pelanggan baru menunggu verifikasi paket Admin
        if (c.status == CustomerStatus.menungguJadwal && !c.isPackageVerified) {
          upsert(
            AppNotificationModel(
              id: 'evt_admin_newreg_${c.id}',
              title: 'Pendaftaran Baru: ${c.fullName}',
              body:
                  'Paket ${c.selectedPackage} • ${c.address}. Menunggu verifikasi Admin.',
              role: UserRole.admin.name,
              category: 'new_registration',
              customerId: c.id,
              createdAt: c.createdAt,
            ),
          );
        }

        // 2. Instalasi selesai & siap proses penagihan / pembayaran
        if (c.status == CustomerStatus.selesai &&
            c.paymentStatus == PaymentStatus.belumBayar) {
          upsert(
            AppNotificationModel(
              id: 'evt_admin_billing_${c.id}',
              title: 'Siap Penagihan: ${c.fullName}',
              body:
                  'Instalasi ${c.selectedPackage} telah selesai diverifikasi Leader. Menunggu konfirmasi pembayaran.',
              role: UserRole.admin.name,
              category: 'ready_payment',
              customerId: c.id,
              createdAt: c.completedAt ?? c.reportSubmittedAt ?? c.createdAt,
            ),
          );
        }

        // 3. Pembayaran sudah lunas
        if (c.paymentStatus == PaymentStatus.sudahBayar) {
          final method = (c.paymentMethod ?? '').trim();
          upsert(
            AppNotificationModel(
              id: 'evt_admin_paid_${c.id}',
              title: 'Pembayaran Lunas: ${c.fullName}',
              body:
                  '${c.selectedPackage}${method.isNotEmpty ? ' • $method' : ''}.',
              role: UserRole.admin.name,
              category: 'payment_done',
              customerId: c.id,
              createdAt: c.paymentDate ?? c.completedAt ?? c.createdAt,
            ),
          );
        }
      } else if (role == UserRole.leader) {
        // 1. Pelanggan sudah di-approve Admin & siap dijadwalkan Leader
        if (c.status == CustomerStatus.menungguJadwal && c.isPackageVerified) {
          upsert(
            AppNotificationModel(
              id: 'evt_leader_schedule_${c.id}',
              title: 'Siap Dijadwalkan: ${c.fullName}',
              body:
                  '${c.selectedPackage} telah disetujui Admin • ${c.address}. Silakan pilih jadwal & teknisi.',
              role: UserRole.leader.name,
              category: 'ready_schedule',
              customerId: c.id,
              createdAt: c.createdAt,
            ),
          );
        }

        // 2. Laporan instalasi dari teknisi menunggu verifikasi Leader
        if (c.status == CustomerStatus.menungguVerifikasi) {
          final tech = (c.assignedTechnician ?? 'Teknisi').trim();
          final dbm = c.opticalAttenuationDbm != null
              ? ' • OPM ${c.opticalAttenuationDbm} dBm'
              : '';
          upsert(
            AppNotificationModel(
              id: 'evt_leader_verify_${c.id}',
              title: 'Laporan Instalasi Masuk: ${c.fullName}',
              body:
                  'Dikirim oleh $tech$dbm. Periksa foto & data instalasi untuk verifikasi.',
              role: UserRole.leader.name,
              category: 'verify_report',
              customerId: c.id,
              createdAt: c.reportSubmittedAt ?? c.scheduledDate ?? c.createdAt,
            ),
          );
        }

        // 3. Teknisi sedang mengerjakan instalasi
        if (c.status == CustomerStatus.progresInstalasi && !c.needsRevision) {
          final tech = (c.assignedTechnician ?? 'Teknisi').trim();
          upsert(
            AppNotificationModel(
              id: 'evt_leader_progress_${c.id}',
              title: 'Instalasi Berjalan: ${c.fullName}',
              body: '$tech sedang melakukan pemasangan di ${c.address}.',
              role: UserRole.leader.name,
              category: 'in_progress',
              customerId: c.id,
              createdAt: c.scheduledDate ?? c.createdAt,
            ),
          );
        }
      } else if (role == UserRole.technician) {
        final assigned = (c.assignedTechnician ?? technicianName ?? '').trim();

        // 1. Tugas pemasangan baru dijadwalkan
        if (c.status == CustomerStatus.dijadwalkan) {
          final scheduleKey =
              '${c.scheduledDate?.toIso8601String() ?? ''}_${c.scheduledTimeSlot ?? ''}';
          upsert(
            AppNotificationModel(
              id: 'evt_tech_job_${c.id}_${scheduleKey.hashCode}',
              title: 'Jadwal Pemasangan Baru: ${c.fullName}',
              body:
                  '${c.selectedPackage} • ${_formatScheduleBrief(c)} • ${c.address}',
              role: UserRole.technician.name,
              targetTechnician: assigned,
              category: 'new_job',
              customerId: c.id,
              createdAt: c.scheduledDate ?? c.createdAt,
            ),
          );
        }

        // 2. Permintaan revisi dari Leader
        if (c.needsRevision && c.status == CustomerStatus.progresInstalasi) {
          final reason = (c.adminFeedback ?? '').trim();
          upsert(
            AppNotificationModel(
              id: 'evt_tech_rev_${c.id}_${reason.hashCode}',
              title: 'Revisi Leader: ${c.fullName}',
              body: reason.isNotEmpty
                  ? reason
                  : 'Mohon periksa ulang hasil instalasi & kirim laporan kembali.',
              role: UserRole.technician.name,
              targetTechnician: assigned,
              category: 'revision_needed',
              customerId: c.id,
              createdAt: c.reportSubmittedAt ?? c.scheduledDate ?? c.createdAt,
            ),
          );
        }

        // 3. Laporan disetujui Leader (Selesai)
        if (c.status == CustomerStatus.selesai) {
          final feedback = (c.adminFeedback ?? '').trim();
          upsert(
            AppNotificationModel(
              id: 'evt_tech_done_${c.id}',
              title: 'Instalasi Disetujui: ${c.fullName}',
              body: feedback.isNotEmpty
                  ? 'Diverifikasi Leader • $feedback'
                  : 'Pemasangan ${c.selectedPackage} telah diverifikasi & aktif.',
              role: UserRole.technician.name,
              targetTechnician: assigned,
              category: 'job_approved',
              customerId: c.id,
              createdAt: c.completedAt ?? c.reportSubmittedAt ?? c.createdAt,
            ),
          );
        }
      }
    }

    if (changed) {
      await _persistItems();
      notifyListeners();
    }
  }

  bool _matchesTechnician(
    String? targetTechnician,
    List<String> technicianIdentities,
  ) {
    final targetRaw = (targetTechnician ?? '').trim().toLowerCase();
    if (targetRaw.isEmpty) return true;
    if (technicianIdentities.isEmpty) return true;

    final parts = targetRaw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    for (final identity in technicianIdentities) {
      final me = identity.trim().toLowerCase();
      if (me.isEmpty) continue;
      for (final part in parts) {
        if (part == me || part.contains(me) || me.contains(part)) {
          return true;
        }
      }
      if (targetRaw.contains(me)) return true;
    }
    return false;
  }

  List<AppNotificationModel> getNotificationsFor({
    required UserRole role,
    required String scopeKey,
    List<String> technicianIdentities = const [],
  }) {
    final dismissed = _dismissedIdsByScope[scopeKey] ?? const <String>{};
    final list = _itemsById.values.where((n) {
      if (dismissed.contains(n.id)) return false;
      if (n.role != role.name) return false;
      if (role == UserRole.technician) {
        return _matchesTechnician(n.targetTechnician, technicianIdentities);
      }
      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return list;
  }

  bool isRead(String notificationId, {required String scopeKey}) {
    return _readIdsByScope[scopeKey]?.contains(notificationId) ?? false;
  }

  int getUnreadCountFor({
    required UserRole role,
    required String scopeKey,
    List<String> technicianIdentities = const [],
  }) {
    final readSet = _readIdsByScope[scopeKey] ?? const <String>{};
    return getNotificationsFor(
      role: role,
      scopeKey: scopeKey,
      technicianIdentities: technicianIdentities,
    ).where((n) => !readSet.contains(n.id)).length;
  }

  Future<void> markAsRead(
    String notificationId, {
    required String scopeKey,
  }) async {
    final set = _readIdsByScope.putIfAbsent(scopeKey, () => <String>{});
    if (set.add(notificationId)) {
      notifyListeners();
      await _persistUserStates();
    }
  }

  Future<void> markAllAsRead({
    required UserRole role,
    required String scopeKey,
    List<String> technicianIdentities = const [],
  }) async {
    final items = getNotificationsFor(
      role: role,
      scopeKey: scopeKey,
      technicianIdentities: technicianIdentities,
    );
    final set = _readIdsByScope.putIfAbsent(scopeKey, () => <String>{});
    bool changed = false;
    for (final item in items) {
      if (set.add(item.id)) changed = true;
    }
    if (changed) {
      notifyListeners();
      await _persistUserStates();
    }
  }

  Future<void> dismissNotification(
    String notificationId, {
    required String scopeKey,
  }) async {
    final set = _dismissedIdsByScope.putIfAbsent(scopeKey, () => <String>{});
    if (set.add(notificationId)) {
      notifyListeners();
      await _persistUserStates();
    }
  }

  Future<void> clearAllFor({
    required UserRole role,
    required String scopeKey,
    List<String> technicianIdentities = const [],
  }) async {
    final items = getNotificationsFor(
      role: role,
      scopeKey: scopeKey,
      technicianIdentities: technicianIdentities,
    );
    final set = _dismissedIdsByScope.putIfAbsent(scopeKey, () => <String>{});
    bool changed = false;
    for (final item in items) {
      if (set.add(item.id)) changed = true;
    }
    if (changed) {
      notifyListeners();
      await _persistUserStates();
    }
  }
}
