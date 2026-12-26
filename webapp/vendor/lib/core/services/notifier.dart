import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Phone notifications (status bar + sound) for new orders, bookings and
/// ticket sales. A closed app is checked about every 15 minutes
/// (order_alerts.dart); instant alerts then would need Firebase.
class Notifier {
  Notifier._();
  static final Notifier instance = Notifier._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;
  @visibleForTesting
  bool get ready => _ready;
  /// A browser shows alerts too, while the site is open in a tab.
  static bool get _phone => kIsWeb || Platform.isAndroid || Platform.isIOS;
  int _nextId = 1;

  static const _channel = AndroidNotificationDetails(
    'passwala_vendor_alerts',
    'Orders & bookings',
    channelDescription: 'New orders, bookings, ticket sales and payouts',
    importance: Importance.high,
    priority: Priority.high,
    icon: 'ic_stat_alert',
  );

  Future<void> init() async {
    if (_ready || !_phone) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_alert'),
          // Asked by requestPermission() when the app starts.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('notifier: init failed: $e');
    }
  }

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  WebFlutterLocalNotificationsPlugin? get _web => _plugin
      .resolvePlatformSpecificImplementation<
        WebFlutterLocalNotificationsPlugin
      >();

  /// Asks Android 13+ and iPhones for permission. Returns true when allowed.
  Future<bool> requestPermission() async {
    if (!_phone) return false;
    await init();
    try {
      if (kIsWeb) return await _web?.requestNotificationsPermission() ?? false;
      if (Platform.isIOS) {
        return await _ios?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
      }
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? false;
    } catch (e) {
      debugPrint('notifier: permission failed: $e');
      return false;
    }
  }

  Future<bool> get allowed async {
    if (!_phone) return false;
    await init();
    try {
      if (kIsWeb) return _web?.permissionStatus == WebNotificationPermission.granted;
      if (Platform.isIOS) return (await _ios?.checkPermissions())?.isEnabled ?? false;
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> show(String title, String body, {int? id}) async {
    if (!_phone) return;
    await init();
    if (!_ready) return;
    try {
      await _plugin.show(
        id: id ?? _nextId++,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: _channel,
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (e) {
      debugPrint('notifier: show failed: $e');
    }
  }
}
