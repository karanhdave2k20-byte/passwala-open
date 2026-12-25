import 'dart:convert';
import 'dart:ui' show DartPluginRegistrant;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../features/communications/data/models/vendor_notification_settings.dart';
import '../../features/settings/data/vendor_settings_store.dart';
import '../api/vendor_api.dart';
import '../i18n/app_i18n.dart';
import 'notifier.dart';

/// Runs in the background about every 15 minutes, also when the app is closed
/// (an iPhone chooses the moment itself and can wait longer).
@pragma('vm:entry-point')
void orderAlertsTask() {
  Workmanager().executeTask((_, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    await OrderAlerts.checkInBackground();
    return true;
  });
}

/// One new order, booking or ticket sale to tell the vendor about.
class OrderAlert {
  final Map<String, dynamic> row;
  final String title;
  final String body;
  const OrderAlert(this.row, this.title, this.body);

  /// Same order, same id: the open app and the background check never show
  /// it twice.
  int get id => '${row['id']}'.hashCode & 0x7fffffff;
}

/// Finds new orders and remembers on the phone which ones were already told,
/// so an order that came while the app was closed still rings.
class OrderAlerts {
  OrderAlerts._();

  static const _settingsKey = 'vendorAlertSettings';
  static String _seenKey(String vendorId) => 'seenOrders_$vendorId';

  /// True when the phone accepted the check for a closed app.
  @visibleForTesting
  static bool backgroundOn = false;

  /// Called once when the app starts.
  static Future<void> startBackground() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
    try {
      await Workmanager().initialize(orderAlertsTask);
      await Workmanager().registerPeriodicTask(
        'vendor-orders',
        'vendor-orders',
        frequency: const Duration(minutes: 15),
        initialDelay: Platform.isIOS ? const Duration(minutes: 15) : null,
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
      backgroundOn = true;
    } catch (e) {
      debugPrint('order alerts: background check not set: $e');
    }
  }

  /// The 15 minute check is too slow for someone who waits to be approved:
  /// extra single checks while waiting, the last ones just after the account
  /// opens by itself.
  static Future<void> watchApproval() async {
    if (kIsWeb || !Platform.isAndroid) return; // an iPhone picks its own time
    for (final minutes in approvalChecks) {
      try {
        await Workmanager().registerOneOffTask(
          'vendor-approval-$minutes',
          'vendor-orders',
          initialDelay: Duration(minutes: minutes),
          constraints: Constraints(networkType: NetworkType.connected),
          existingWorkPolicy: ExistingWorkPolicy.replace,
        );
      } catch (e) {
        debugPrint('order alerts: approval check not set: $e');
        return;
      }
    }
  }

  @visibleForTesting
  static const approvalChecks = [2, 4, 7, 10, 15, 20, 25, 31, 34, 45];

  static Future<void> checkInBackground() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      await VendorSettingsStore.instance.load(); // alerts in the chosen language
      final api = VendorApi.instance;
      await api.restore();
      final before = api.profile;
      if (!api.isLoggedIn || before == null) return;
      if (!before.canOpenHome) {
        await noteApproval(before);
        await noteApproval(await api.refreshProfile());
        return;
      }
      if (before.isRider) return;
      final settings = await loadSettings();
      for (final a in await takeNew(before.id, await api.orders())) {
        if (allowed(settings, a.row)) {
          await Notifier.instance.show(a.title, a.body, id: a.id);
        }
      }
    } catch (e) {
      debugPrint('order alerts: check failed: $e');
    }
  }

  /// Rings once when an account that was waiting is approved, whoever sees it
  /// first: the open app or the background check. Returns true when it rang.
  static Future<bool> noteApproval(VendorProfile p) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final key = 'waitingApproval_${p.id}';
    if (!p.isApproved) {
      if (prefs.getBool(key) != true) await prefs.setBool(key, true);
      return false;
    }
    if (prefs.getBool(key) != true) return false;
    await prefs.remove(key);
    await Notifier.instance.show(
      tr(approvedTitle),
      tr(p.isRider ? approvedRiderBody : approvedBody),
      id: p.id.hashCode & 0x7fffffff,
    );
    return true;
  }

  static const approvedTitle = 'Your account is approved';
  static const approvedBody = 'Open Passwala Business and start selling.';
  static const approvedRiderBody = 'Open Passwala and start taking rides.';

  /// The rows not told before. The very first check of an account only
  /// remembers what is there, so old orders never ring.
  static Future<List<OrderAlert>> takeNew(
    String vendorId,
    List<Map<String, dynamic>> rows,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final seen = prefs.getStringList(_seenKey(vendorId));
    final known = {...?seen};
    final fresh = [
      for (final r in rows)
        if (!known.contains('${r['id']}')) r,
    ];
    if (fresh.isEmpty && seen != null) return const [];
    final ids = [for (final r in fresh) '${r['id']}', ...?seen];
    await prefs.setStringList(_seenKey(vendorId), ids.take(400).toList());
    if (seen == null) return const [];
    return [
      for (final r in fresh)
        // A ticket is confirmed at once; orders and bookings wait for the vendor.
        if (r['status'] == 'pending' ||
            (r['kind'] == 'event' && r['status'] == 'confirmed'))
          OrderAlert(r, _title(r), _body(r)),
    ];
  }

  static bool allowed(VendorNotificationSettings s, Map<String, dynamic> r) =>
      s.pushAlerts &&
      switch (r['kind']) {
        'service' => s.appointmentReminders,
        'event' => s.ticketSales,
        _ => s.orderUpdates,
      };

  static String _title(Map<String, dynamic> r) => switch (r['kind']) {
    'service' => tr('New booking'),
    'event' => tr('New ticket sale'),
    _ => tr('New order'),
  };

  static String _body(Map<String, dynamic> r) {
    final customer = r['customer'];
    final name = customer is Map ? '${customer['full_name'] ?? ''}'.trim() : '';
    final total = num.tryParse('${r['total']}') ?? 0;
    return [
      if (name.isNotEmpty) name,
      if (total > 0) '₹${total.toStringAsFixed(0)}',
      if ('${r['reference'] ?? ''}'.isNotEmpty) '${r['reference']}',
    ].join(' · ');
  }

  // ---------------------------------------------------------------- settings
  static Future<void> saveSettings(VendorNotificationSettings s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(s.toJson()));
  }

  static Future<VendorNotificationSettings> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_settingsKey);
      if (raw != null) return VendorNotificationSettings.fromJson(jsonDecode(raw));
    } catch (_) {}
    return const VendorNotificationSettings();
  }
}
