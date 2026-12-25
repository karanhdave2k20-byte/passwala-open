import 'package:flutter_test/flutter_test.dart';
import 'package:passwala_vendor/core/api/vendor_api.dart';
import 'package:passwala_vendor/core/services/order_alerts.dart';
import 'package:passwala_vendor/features/communications/data/models/vendor_notification_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Map<String, dynamic> row(String id, String kind, String status) => {
    'id': id,
    'kind': kind,
    'status': status,
    'reference': 'PW-$id',
    'total': 250,
    'customer': {'full_name': 'Asha'},
  };

  test('old orders stay quiet, new ones ring once', () async {
    final old = row('1', 'shop_order', 'pending');
    expect(await OrderAlerts.takeNew('v1', [old]), isEmpty);
    final rows = [
      row('4', 'service', 'cancelled'),
      row('3', 'event', 'confirmed'),
      row('2', 'shop_order', 'pending'),
      old,
    ];
    final fresh = await OrderAlerts.takeNew('v1', rows);
    // A sold ticket is confirmed at once and must ring too.
    expect([for (final a in fresh) a.row['id']], ['3', '2']);
    expect(fresh.first.title, 'New ticket sale');
    expect(fresh.first.body, 'Asha · ₹250 · PW-3');
    expect(await OrderAlerts.takeNew('v1', rows), isEmpty);
  });

  test('the first order ever rings', () async {
    expect(await OrderAlerts.takeNew('v1', []), isEmpty);
    expect(await OrderAlerts.takeNew('v1', [row('1', 'service', 'pending')]), hasLength(1));
  });

  test('each business has its own list', () async {
    await OrderAlerts.takeNew('v1', []);
    expect(await OrderAlerts.takeNew('v2', [row('1', 'service', 'pending')]), isEmpty);
  });

  test('choices are saved on the phone', () async {
    await OrderAlerts.saveSettings(const VendorNotificationSettings(ticketSales: false));
    final s = await OrderAlerts.loadSettings();
    expect(OrderAlerts.allowed(s, row('1', 'event', 'confirmed')), isFalse);
    expect(OrderAlerts.allowed(s, row('1', 'service', 'pending')), isTrue);
  });

  test('an approval rings once, also after the app was closed', () async {
    const waiting = VendorProfile(
      id: 'v9', phone: '9876501234', name: 'Asha', businessName: 'Asha Store',
      vendorType: 'shop', approvalState: 'pending',
    );
    const approved = VendorProfile(
      id: 'v9', phone: '9876501234', name: 'Asha', businessName: 'Asha Store',
      vendorType: 'shop', approvalState: 'approved',
    );
    // Approved long ago: nothing was waiting, so nothing rings.
    expect(await OrderAlerts.noteApproval(approved), isFalse);
    expect(await OrderAlerts.noteApproval(waiting), isFalse);
    expect(await OrderAlerts.noteApproval(waiting), isFalse);
    expect(await OrderAlerts.noteApproval(approved), isTrue);
    expect(await OrderAlerts.noteApproval(approved), isFalse);
  });
}
