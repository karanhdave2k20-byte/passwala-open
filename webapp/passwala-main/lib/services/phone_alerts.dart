import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../i18n/app_i18n.dart';
import '../i18n/language_store.dart';
import '../screens/notifications_screen.dart';
import '../utils/format.dart';
import 'api_service.dart';
import 'deep_links.dart';

/// Runs in the background about every 15 minutes, also when the app is closed.
@pragma('vm:entry-point')
void phoneAlertsTask() {
  Workmanager().executeTask((_, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    await LanguageStore.instance.load();
    await PhoneAlerts.check();
    return true;
  });
}

/// Puts new Passwala notifications (order accepted, booking done, offers...)
/// in the phone's status bar.
///
/// App open: checked every 30 seconds. App closed: Android wakes the check
/// about every 15 minutes; an iPhone decides itself, at the earliest after 15
/// minutes. Instant alerts for a closed app need Firebase.
class PhoneAlerts {
  PhoneAlerts._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _seenKey = 'alertsSeenAt';
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'passwala_updates',
      'Orders, bookings and offers',
      channelDescription: 'Order, booking and ticket updates, and offers',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_alert',
      styleInformation: BigTextStyleInformation(''),
    ),
    iOS: DarwinNotificationDetails(),
  );

  static bool _ready = false;
  static bool _busy = false;

  @visibleForTesting
  static bool get ready => _ready;

  /// True when the phone accepted the check for a closed app.
  @visibleForTesting
  static bool backgroundOn = false;
  static Timer? _timer;
  static AppLifecycleListener? _life;

  /// A browser shows alerts too, while the site is open in a tab.
  static bool get _phone => kIsWeb || Platform.isAndroid || Platform.isIOS;

  static Future<bool> _init() async {
    if (_ready) return true;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_alert'),
          // Home asks for the permission, not the start of the app.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (_) => _open(),
      );
      return _ready = true;
    } catch (e) {
      debugPrint('phone alerts: init failed: $e');
      return false;
    }
  }

  static void _open() => DeepLinks.navigatorKey.currentState?.push(
    MaterialPageRoute(builder: (_) => const NotificationsScreen()),
  );

  /// Called once when the app starts.
  static Future<void> start() async {
    if (!_phone) return;
    await _init();
    ApiService.onBookingChanged = check;
    _life = AppLifecycleListener(onResume: check);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => check());
    unawaited(check());
    if (kIsWeb) return; // a closed site cannot check
    try {
      await Workmanager().initialize(phoneAlertsTask);
      await Workmanager().registerPeriodicTask(
        'passwala-alerts',
        'passwala-alerts',
        frequency: const Duration(minutes: 15),
        initialDelay: Platform.isIOS ? const Duration(minutes: 15) : null,
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
      backgroundOn = true;
    } catch (e) {
      debugPrint('phone alerts: background check not set: $e');
    }
  }

  /// Stops the open-app check (tests).
  static void stop() {
    _timer?.cancel();
    _life?.dispose();
  }

  /// Opened by tapping an alert while the app was closed.
  static Future<bool> openedFromAlert() async {
    if (!_phone) return false;
    try {
      final d = await _plugin.getNotificationAppLaunchDetails();
      return d?.didNotificationLaunchApp ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Asks the server for new notifications and shows them.
  static Future<void> check() async {
    if (!_phone || _busy) return;
    _busy = true;
    try {
      final api = ApiService();
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload(); // the background check writes here too
      if (!await api.hasServerSession()) {
        await prefs.remove(_seenKey);
        return;
      }
      final r = await api.getNotifications();
      if (!r.ok) return;
      final rows = [
        for (final n in r.data['notifications'] as List? ?? const [])
          if (n is Map) Map<String, dynamic>.from(n),
      ];
      final fresh = freshOnes(
        rows,
        DateTime.tryParse(prefs.getString(_seenKey) ?? ''),
        DateTime.now(),
      );
      final newest = _newest(rows);
      await prefs.setString(
        _seenKey,
        (newest ?? DateTime.fromMillisecondsSinceEpoch(0)).toUtc().toIso8601String(),
      );
      final choice = prefs.getString('notificationPreferences');
      if (!await _init()) return;
      for (final n in fresh) {
        if (!wanted(choice, '${n['category']}', DateTime.now())) continue;
        await _plugin.show(
          // Same id for the same notification: never shown twice.
          id: '${n['id']}'.hashCode & 0x7fffffff,
          title: tr('${n['title'] ?? 'Passwala'}'),
          body: tr('${n['body'] ?? ''}'),
          notificationDetails: _details,
        );
      }
    } catch (e) {
      debugPrint('phone alerts: check failed: $e');
    } finally {
      _busy = false;
    }
  }

  static DateTime? _newest(List<Map<String, dynamic>> rows) {
    DateTime? best;
    for (final n in rows) {
      final t = Fmt.parse(n['created_at']);
      if (t != null && (best == null || t.isAfter(best))) best = t;
    }
    return best;
  }

  /// Unread rows newer than [seen], oldest first, at most 5. On the first
  /// check of a login only the last few minutes count, so old news stays quiet.
  @visibleForTesting
  static List<Map<String, dynamic>> freshOnes(
    List<Map<String, dynamic>> rows,
    DateTime? seen,
    DateTime now,
  ) {
    final from = seen ?? now.subtract(const Duration(minutes: 5));
    final out = [
      for (final n in rows)
        if (n['read_at'] == null &&
            (Fmt.parse(n['created_at'])?.isAfter(from) ?? false))
          n,
    ];
    out.sort(
      (a, b) => Fmt.parse(a['created_at'])!.compareTo(Fmt.parse(b['created_at'])!),
    );
    return out.length > 5 ? out.sublist(out.length - 5) : out;
  }

  /// What the customer chose in Notification Preferences ([saved] is that
  /// page's saved text). Nothing saved: everything is on.
  @visibleForTesting
  static bool wanted(String? saved, String category, DateTime now) {
    if (saved == null) return true;
    try {
      final m = jsonDecode(saved) as Map<String, dynamic>;
      if (m['master'] == false) return false;
      if ((m['push'] as Map?)?[category] == false) return false;
      if (m['quiet'] != true) return true;
      int minutes(Object? v) {
        final p = '$v'.split(':');
        return int.parse(p[0]) * 60 + int.parse(p[1]);
      }

      final a = minutes(m['quietStart']), b = minutes(m['quietEnd']);
      final t = now.hour * 60 + now.minute;
      final quiet = a <= b ? (t >= a && t < b) : (t >= a || t < b);
      return !quiet;
    } catch (_) {
      return true;
    }
  }
}
