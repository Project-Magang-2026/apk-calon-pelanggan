import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class FcmService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    await _messaging.requestPermission(alert: true, badge: true, sound: true);

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings iosSettings = DarwinInitializationSettings();
    
    await _localNotifications.initialize(
      const InitializationSettings(android: androidSettings, iOS: iosSettings),
      onDidReceiveNotificationResponse: (details) {
        // TODO: Handle navigasi ke layar detail customer jika payload berisi customerId
      },
    );

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      _showLocalNotification(message);
    });
    
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleNotificationTap(message);
    });
    
    RemoteMessage? initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleNotificationTap(initialMessage);
    }
  }

  static Future<void> _showLocalNotification(RemoteMessage message) async {
    RemoteNotification? notification = message.notification;
    if (notification != null) {
      _localNotifications.show(
        notification.hashCode,
        notification.title,
        notification.body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'mimedia_ops_channel', 'Operasional Mi-Media',
            channelDescription: 'Notifikasi tugas dan pendaftaran',
            importance: Importance.max, priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: message.data['customerId'],
      );
    }
  }

  static void _handleNotificationTap(RemoteMessage message) {
    print('Notifikasi di-tap dengan customerId: ${message.data['customerId']}');
  }

  static Future<void> subscribeToRole(String role, String? teamName) async {
    await _messaging.subscribeToTopic('role-$role');
    if (role == 'technician' && teamName != null) {
      String teamTopic = _getTeamTopic(teamName);
      await _messaging.subscribeToTopic(teamTopic);
    }
  }

  static Future<void> unsubscribeAll() async {
    await _messaging.unsubscribeFromTopic('role-admin');
    await _messaging.unsubscribeFromTopic('role-leader');
    await _messaging.unsubscribeFromTopic('role-technician');
    await _messaging.unsubscribeFromTopic('team-alpha');
    await _messaging.unsubscribeFromTopic('team-beta');
    await _messaging.unsubscribeFromTopic('team-gamma');
  }

  static String _getTeamTopic(String teamName) {
    String lower = teamName.toLowerCase();
    if (lower.contains('alpha')) return 'team-alpha';
    if (lower.contains('beta')) return 'team-beta';
    if (lower.contains('gamma')) return 'team-gamma';
    return 'role-technician';
  }
}