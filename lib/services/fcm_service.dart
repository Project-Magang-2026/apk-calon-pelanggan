import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../firebase_options.dart';
import 'notification_center_service.dart';

String _inferRoleFromMessage(RemoteMessage message, {String? fallbackRole}) {
  final rawRole = (message.data['role'] ?? message.data['targetRole'] ?? '')
      .toString()
      .trim()
      .toLowerCase();
  if (rawRole == 'admin' || rawRole == 'leader' || rawRole == 'technician') {
    return rawRole;
  }
  final from = (message.from ?? '').toLowerCase();
  if (from.contains('role-admin')) return 'admin';
  if (from.contains('role-leader')) return 'leader';
  if (from.contains('role-technician') || from.contains('tech-')) {
    return 'technician';
  }
  if ((message.data['assignedTechnician'] ??
          message.data['technicianName'] ??
          '')
      .toString()
      .trim()
      .isNotEmpty) {
    return 'technician';
  }
  return (fallbackRole ?? 'admin').trim().toLowerCase();
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    final prefs = await SharedPreferences.getInstance();
    final savedRole = prefs.getString('fcm_active_role');
    final title = (message.notification?.title ?? message.data['title'] ?? '')
        .toString()
        .trim();
    final body = (message.notification?.body ?? message.data['body'] ?? '')
        .toString()
        .trim();
    final role = _inferRoleFromMessage(message, fallbackRole: savedRole);
    final assigned = (message.data['assignedTechnician'] ??
            message.data['technicianName'] ??
            message.data['technicians'] ??
            '')
        .toString()
        .trim();

    await NotificationCenterService.recordPushNotification(
      title: title,
      body: body,
      role: role,
      targetTechnician: assigned.isNotEmpty ? assigned : null,
      customerId: message.data['customerId']?.toString(),
      messageId: message.messageId,
      category: (message.data['type'] ?? message.data['category'] ?? 'push')
          .toString(),
    );
  } catch (_) {}
  debugPrint(
    '[FcmService] Background message received: ${message.messageId} data=${message.data}',
  );
}

class FcmService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const String _channelId = 'mimedia_ops_channel';
  static const String _channelName = 'Operasional Mi-Media';
  static const String _channelDescription = 'Notifikasi tugas dan pendaftaran';
  static const String _subscribedTopicsPrefKey = 'fcm_subscribed_topics';

  static String? _activeRole;
  static List<String> _activeTechnicianIdentities = const [];
  static int _subscriptionSeq = 0;

  static const AndroidNotificationChannel _androidChannel =
      AndroidNotificationChannel(
    _channelId,
    _channelName,
    description: _channelDescription,
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static Future<void> initialize() async {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    debugPrint(
      '[FcmService] Permission status: ${settings.authorizationStatus}',
    );

    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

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

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(_androidChannel);
      await androidPlugin.requestNotificationsPermission();
    }

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint(
        '[FcmService] Foreground message: title=${message.notification?.title} data=${message.data}',
      );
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
  /// Perbandingan dilakukan per-token (setelah split koma) untuk menghindari
  /// false positive akibat substring match. Contoh:
  /// - Teknisi aktif: "Budi"
  /// - Notifikasi untuk: "Agus Budi" → TIDAK match (orang berbeda)
  /// - Notifikasi untuk: "Budi Santoso" → match (orang yang sama)
  static bool _shouldDisplayForActiveUser(RemoteMessage message) {
    if (_activeRole != 'technician' || _activeTechnicianIdentities.isEmpty) {
      return true;
    }
    final rawAssigned = (message.data['assignedTechnician'] ??
            message.data['technicianName'] ??
            message.data['technicians'] ??
            '')
        .toString()
        .trim();
    if (rawAssigned.isEmpty) return true;
    final assignedList = rawAssigned
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toList();
    for (final identity in _activeTechnicianIdentities) {
      final myName = identity.trim().toLowerCase();
      if (myName.isEmpty) continue;
      final mySlug = _slugifyTechnicianName(myName);
      for (final item in assignedList) {
        // Perbandingan eksak (full match)
        if (item == myName) {
          return true;
        }
        // Slug match (untuk menangani variasi spasi/tanda baca)
        if (mySlug.isNotEmpty && _slugifyTechnicianName(item) == mySlug) {
          return true;
        }
        // Token-based match: pecah nama menjadi kata-kata, lalu bandingkan
        // Contoh: "Budi Santoso" vs "Budi" → match karena "budi" ada di kedua sisi
        final myTokens = myName.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toSet();
        final itemTokens = item.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toSet();
        // Match jika minimal 1 token sama DAN salah satu nama adalah subset dari yang lain
        if (myTokens.intersection(itemTokens).isNotEmpty) {
          // Pastikan bukan false positive: nama lengkap harus mengandung semua token nama pendek
          if (myTokens.length <= itemTokens.length && myTokens.every(itemTokens.contains)) {
            return true;
          }
          if (itemTokens.length <= myTokens.length && itemTokens.every(myTokens.contains)) {
            return true;
          }
        }
      }
    }
    return false;
  }

  static Future<void> _showLocalNotification(RemoteMessage message) async {
    if (!_shouldDisplayForActiveUser(message)) return;

    final RemoteNotification? notification = message.notification;
    final title = (notification?.title ?? message.data['title'] ?? '')
        .toString()
        .trim();
    final body = (notification?.body ?? message.data['body'] ?? '')
        .toString()
        .trim();

    if (title.isEmpty && body.isEmpty) return;

    final resolvedRole = _inferRoleFromMessage(
      message,
      fallbackRole: _activeRole,
    );
    final assigned = (message.data['assignedTechnician'] ??
            message.data['technicianName'] ??
            message.data['technicians'] ??
            '')
        .toString()
        .trim();

    await NotificationCenterService.recordPushNotification(
      title: title,
      body: body,
      role: resolvedRole,
      targetTechnician: assigned.isNotEmpty
          ? assigned
          : (_activeTechnicianIdentities.isNotEmpty
              ? _activeTechnicianIdentities.first
              : null),
      customerId: message.data['customerId']?.toString(),
      messageId: message.messageId,
      category: (message.data['type'] ?? message.data['category'] ?? 'push')
          .toString(),
    );

    await _localNotifications.show(
      notification?.hashCode ?? message.hashCode,
      title.isNotEmpty ? title : 'Mi-Media Ops',
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: message.data['customerId']?.toString(),
    );
  }

  static void _handleNotificationTap(RemoteMessage message) {
    final title = (message.notification?.title ?? message.data['title'] ?? '')
        .toString()
        .trim();
    final body = (message.notification?.body ?? message.data['body'] ?? '')
        .toString()
        .trim();
    if (title.isNotEmpty || body.isNotEmpty) {
      final assigned = (message.data['assignedTechnician'] ??
              message.data['technicianName'] ??
              message.data['technicians'] ??
              '')
          .toString()
          .trim();
      NotificationCenterService.recordPushNotification(
        title: title,
        body: body,
        role: _inferRoleFromMessage(message, fallbackRole: _activeRole),
        targetTechnician: assigned.isNotEmpty ? assigned : null,
        customerId: message.data['customerId']?.toString(),
        messageId: message.messageId,
        category: (message.data['type'] ?? message.data['category'] ?? 'push')
            .toString(),
      );
    }
    debugPrint(
      '[FcmService] Notifikasi di-tap dengan customerId: ${message.data['customerId']}',
    );
  }

  /// Subscribe ke topic role + topic personal teknisi (mendukung penugasan
  /// multi-teknisi sesuai akun terdaftar: fullName, username, teamName).
  static Future<void> subscribeToRole(
    String role,
    String? technicianName, {
    List<String> extraTechnicianAliases = const [],
  }) async {
    final seq = ++_subscriptionSeq;
    final cleanRole = role.trim().toLowerCase();

    final identities = <String>[];
    final seenIdentities = <String>{};
    void addIdentity(String? raw) {
      final clean = (raw ?? '').trim();
      if (clean.isNotEmpty && seenIdentities.add(clean.toLowerCase())) {
        identities.add(clean);
      }
    }

    addIdentity(technicianName);
    for (final alias in extraTechnicianAliases) {
      addIdentity(alias);
    }

    final topicsToSubscribe = <String>{'role-$cleanRole'};
    if (cleanRole == 'technician') {
      for (final identity in identities) {
        topicsToSubscribe.addAll(topicsForAssignedTechnicians(identity));
      }
    }

    // Unsubscribe topic lama yang tidak lagi dibutuhkan
    final oldTopics = <String>{
      'role-admin',
      'role-leader',
      'role-technician',
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_subscribedTopicsPrefKey) ?? [];
      oldTopics.addAll(saved);
    } catch (_) {}

    final topicsToRemove = oldTopics.difference(topicsToSubscribe);
    await Future.wait(
      topicsToRemove.map((topic) async {
        try {
          await _messaging.unsubscribeFromTopic(topic);
        } catch (_) {}
      }),
    );

    if (seq != _subscriptionSeq) return;

    _activeRole = cleanRole;
    _activeTechnicianIdentities = identities;

    await Future.wait(
      topicsToSubscribe.map((topic) async {
        try {
          await _messaging.subscribeToTopic(topic);
          debugPrint('[FcmService] Subscribed to topic: $topic');
        } catch (e) {
          debugPrint('[FcmService] Gagal subscribe topic $topic: $e');
        }
      }),
    );

    if (seq != _subscriptionSeq) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _subscribedTopicsPrefKey,
        topicsToSubscribe.toList(),
      );
      await prefs.setString('fcm_active_role', cleanRole);
    } catch (_) {}
  }

  /// Unsubscribe semua topic statis maupun topic dinamis teknisi (`tech-*`) saat logout.
  static Future<void> unsubscribeAll() async {
    final seq = ++_subscriptionSeq;
    _activeRole = null;
    _activeTechnicianIdentities = const [];

    final topics = <String>{
      'role-admin',
      'role-leader',
      'role-technician',
    };

    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_subscribedTopicsPrefKey) ?? [];
      topics.addAll(saved);
      if (seq == _subscriptionSeq) {
        await prefs.remove(_subscribedTopicsPrefKey);
        await prefs.remove('fcm_active_role');
      }
    } catch (_) {}

    if (seq != _subscriptionSeq) return;

    await Future.wait(
      topics.map((topic) async {
        try {
          await _messaging.unsubscribeFromTopic(topic);
        } catch (_) {}
      }),
    );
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
