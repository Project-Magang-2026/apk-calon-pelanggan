import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FcmService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const String _subscribedTopicsPrefKey = 'fcm_subscribed_topics';

  static String? _activeRole;
  static String? _activeTechnicianName;

  static Future<void> initialize() async {
    await _messaging.requestPermission(alert: true, badge: true, sound: true);

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings();

    await _localNotifications.initialize(
      const InitializationSettings(android: androidSettings, iOS: iosSettings),
      onDidReceiveNotificationResponse: (details) {
        debugPrint(
          '[FcmService] Local notification tapped, payload: ${details.payload}',
        );
      },
    );

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      _showLocalNotification(message);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleNotificationTap(message);
    });

    final RemoteMessage? initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleNotificationTap(initialMessage);
    }
  }

/// Filter foreground untuk multi-teknisi: jika payload memuat `assignedTechnician`
/// (misalnya "Budi Santoso, Andi Pratama"), hanya tampilkan notifikasi di HP
/// teknisi yang termasuk dalam daftar tersebut.
/// 
/// Diperbaiki: Lebih toleran terhadap variasi format nama dan selalu tampilkan
/// notifikasi untuk role admin/leader tanpa filter.
static bool _shouldDisplayForActiveUser(RemoteMessage message) {
  // Untuk admin dan leader, selalu tampilkan notifikasi
  if (_activeRole != 'technician') {
    debugPrint('[FCM] Allowing notification for role: $_activeRole');
    return true;
  }

  // Jika teknisi belum login atau nama belum ter-set, tampilkan semua
  if (_activeTechnicianName == null || _activeTechnicianName!.trim().isEmpty) {
    debugPrint('[FCM] Allowing notification: technician name not set');
    return true;
  }

  final rawAssigned = (message.data['assignedTechnician'] ??
          message.data['technicianName'] ??
          message.data['technicians'] ??
          '')
      .toString()
      .trim();

  // Jika payload tidak memuat assignedTechnician, tampilkan (broadcast)
  if (rawAssigned.isEmpty) {
    debugPrint('[FCM] Allowing notification: no assignedTechnician in payload');
    return true;
  }

  final myName = _activeTechnicianName!.trim().toLowerCase();
  final mySlug = _slugifyTechnicianName(_activeTechnicianName!.trim());

  debugPrint('[FCM] Checking notification for tech: "$myName" (slug: $mySlug)');
  debugPrint('[FCM] Payload assignedTechnician: "$rawAssigned"');

  final assignedList = rawAssigned
      .split(',')
      .map((e) => e.trim().toLowerCase())
      .where((e) => e.isNotEmpty)
      .toList();

  for (final item in assignedList) {
    final itemSlug = _slugifyTechnicianName(item);
    
    // Exact match
    if (item == myName) {
      debugPrint('[FCM] Match: exact name match "$item"');
      return true;
    }
    
    // Contains match (untuk kasus nama parsial)
    if (item.contains(myName) || myName.contains(item)) {
      debugPrint('[FCM] Match: contains match "$item" <-> "$myName"');
      return true;
    }
    
    // Slug match (untuk kasus variasi spasi/tanda baca)
    if (itemSlug == mySlug) {
      debugPrint('[FCM] Match: slug match "$itemSlug"');
      return true;
    }
    
    // Partial slug match (untuk kasus nama panjang dipotong)
    if (itemSlug.isNotEmpty && mySlug.isNotEmpty) {
      if (itemSlug.contains(mySlug) || mySlug.contains(itemSlug)) {
        debugPrint('[FCM] Match: partial slug match "$itemSlug" <-> "$mySlug"');
        return true;
      }
    }
  }

  debugPrint('[FCM] BLOCKED: No match found for "$myName" in $assignedList');
  return false;
}

  static Future<void> _showLocalNotification(RemoteMessage message) async {
    if (!_shouldDisplayForActiveUser(message)) return;

    final RemoteNotification? notification = message.notification;
    if (notification != null) {
      await _localNotifications.show(
        notification.hashCode,
        notification.title,
        notification.body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'mimedia_ops_channel',
            'Operasional Mi-Media',
            channelDescription: 'Notifikasi tugas dan pendaftaran',
            importance: Importance.max,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: message.data['customerId']?.toString(),
      );
    }
  }

  static void _handleNotificationTap(RemoteMessage message) {
    debugPrint(
      '[FcmService] Notifikasi di-tap dengan customerId: ${message.data['customerId']}',
    );
  }

  /// Subscribe ke topic role + topic personal teknisi (mendukung penugasan
  /// multi-teknisi sesuai akun terdaftar maupun nama yang ditambahkan manual).
  static Future<void> subscribeToRole(
    String role,
    String? technicianName,
  ) async {
    await unsubscribeAll();

    _activeRole = role.trim().toLowerCase();
    _activeTechnicianName = technicianName?.trim();

    final topicsToSubscribe = <String>{'role-${_activeRole!}'};

    if (_activeRole == 'technician' &&
        _activeTechnicianName != null &&
        _activeTechnicianName!.isNotEmpty) {
      topicsToSubscribe.addAll(
        topicsForAssignedTechnicians(_activeTechnicianName!),
      );
    }

    for (final topic in topicsToSubscribe) {
      try {
        await _messaging.subscribeToTopic(topic);
        debugPrint('[FcmService] Subscribed to topic: $topic');
      } catch (e) {
        debugPrint('[FcmService] Gagal subscribe topic $topic: $e');
      }
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _subscribedTopicsPrefKey,
        topicsToSubscribe.toList(),
      );
    } catch (_) {}
  }

  /// Unsubscribe semua topic statis maupun topic dinamis teknisi (`tech-*`) saat logout.
  static Future<void> unsubscribeAll() async {
    final topics = <String>{
      'role-admin',
      'role-leader',
      'role-technician',
    };

    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_subscribedTopicsPrefKey) ?? [];
      topics.addAll(saved);
      await prefs.remove(_subscribedTopicsPrefKey);
    } catch (_) {}

    for (final topic in topics) {
      try {
        await _messaging.unsubscribeFromTopic(topic);
      } catch (_) {}
    }

    _activeRole = null;
    _activeTechnicianName = null;
  }

  /// Mengubah string penugasan teknisi (termasuk multi-teknisi dipisah koma,
  /// misal `"Budi Santoso, Andi Pratama"`) menjadi daftar topic FCM valid.
  static List<String> topicsForAssignedTechnicians(String assignedTechnician) {
    final topics = <String>{};
    final parts = assignedTechnician
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty);

    for (final name in parts) {
      final slug = _slugifyTechnicianName(name);
      if (slug.isNotEmpty) {
        topics.add('tech-$slug');
      }
    }
    return topics.toList();
  }

  /// Menghasilkan slug aman untuk nama topic FCM (`[a-z0-9-]`).
  static String _slugifyTechnicianName(String raw) {
    final cleaned = raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (cleaned.length > 48) {
      return cleaned.substring(0, 48);
    }
    return cleaned;
  }
}
