// A new booking request is answered on its card, and the starting page.
// Photos: --dart-define=SHOTS_DIR=<folder> [--dart-define=DARK=true]
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:passwala_vendor/core/api/vendor_api.dart';
import 'package:passwala_vendor/core/state/vendor_account.dart';
import 'package:passwala_vendor/core/state/vendor_sync.dart';
import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:passwala_vendor/core/theme/vendor_theme.dart';
import 'package:passwala_vendor/core/widgets/app_text_scale.dart';
import 'package:passwala_vendor/core/widgets/page_canvas.dart';
import 'package:passwala_vendor/features/account/data/vendor_account_store.dart';
import 'package:passwala_vendor/features/appointments/presentation/screens/vendor_appointment_details_screen.dart';
import 'package:passwala_vendor/features/appointments/presentation/screens/vendor_appointments_screen.dart';
import 'package:passwala_vendor/features/onboarding/presentation/screens/vendor_splash_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shots = String.fromEnvironment('SHOTS_DIR');
const _dark = bool.fromEnvironment('DARK');

final _orders = <String, Map<String, dynamic>>{};
Map<String, dynamic>? _sent;

Map<String, dynamic> _order(String id, String status, int days, {String? note}) {
  final now = DateTime.now();
  return {
    'id': id, 'reference': 'PW-4AWEY$id', 'kind': 'service', 'status': status,
    'service': {'id': 's', 'name': id == '1' ? 'Bathroom deep cleaning' : 'AC service'},
    'customer': {'full_name': 'Test Customer', 'phone': '+919000000002'},
    'address': {'full_address': 'A-204, Shanti Residency, Punagam Road, Surat, Gujarat 395010'},
    'scheduled_at': DateTime(now.year, now.month, now.day + days, 9 + int.parse(id)).toUtc().toIso8601String(),
    'created_at': now.toUtc().toIso8601String(),
    'total': 500, 'payment_status': 'pending', 'notes': note,
  };
}

final _key = GlobalKey();
Widget _app(Widget home, {double scale = 1}) => RepaintBoundary(
  key: _key,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: VendorTheme.lightTheme,
    builder: (c, child) => clampTextScale(
      c,
      MediaQuery(
        data: MediaQuery.of(c).copyWith(
          textScaler: TextScaler.linear(scale),
          padding: const EdgeInsets.only(top: 28, bottom: 16),
        ),
        child: child!,
      ),
    ),
    home: home is VendorSplashScreen ? PageCanvas(child: home) : home,
  ),
);

Future<void> _shot(WidgetTester t, String name) async {
  if (_shots.isEmpty) return;
  await t.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final b = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$_shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUp(() => PassTheme.dark = _dark);

  Future<void> login(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    _sent = null;
    _orders
      ..clear()
      ..['1'] = _order('1', 'pending', 1, note: 'Please bring a ladder')
      ..['2'] = _order('2', 'confirmed', 0)
      ..['3'] = _order('3', 'completed', -3);
    VendorApi.instance.client = MockClient((req) async {
      http.Response json(Object o) => http.Response(
        jsonEncode(o), 200, headers: {'content-type': 'application/json'});
      final path = req.url.path;
      if (path.endsWith('/auth/verify-otp')) {
        return json({'success': true, 'token': 't', 'vendor': {
          'id': 'a', 'phone': '9000000001', 'name': 'Test Owner',
          'businessName': 'Sunrise', 'vendorType': 'service', 'status': 'active',
          'profile': {'percent': 100, 'missing': []},
          'approval': {'state': 'approved'},
        }});
      }
      if (path.endsWith('/orders/3/cash-received')) {
        _orders['3'] = {..._orders['3']!, 'payment_status': 'paid'};
        return json({'success': true, 'order': _orders['3']});
      }
      final m = RegExp(r'/orders/(\d)').firstMatch(path);
      if (m != null && req.method != 'GET') {
        _sent = jsonDecode(req.body) as Map<String, dynamic>;
        _orders[m[1]!] = {..._orders[m[1]!]!, 'status': _sent!['status']};
        return json({'success': true, 'order': _orders[m[1]!]});
      }
      if (path.endsWith('/orders')) {
        return json({'success': true, 'orders': _orders.values.toList()});
      }
      return json({'success': true});
    });
    await t.runAsync(() => VendorApi.instance.verifyOtp('9000000001', '424242'));
    VendorAccountStore.instance.updateDraft(draftFromProfile(VendorApi.instance.profile!));
    await t.runAsync(VendorSync.instance.loadAll);
  }

  Future<void> end(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
    await t.runAsync(VendorApi.instance.clearSession);
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('a new request comes first and is accepted on its card', (t) async {
    await login(t);
    await t.pumpWidget(_app(const VendorAppointmentsScreen()));
    await _settle(t);
    await _shot(t, 'requests');
    expect(find.text('New requests'), findsOneWidget);
    expect(
      t.getTopLeft(find.text('New requests')).dy,
      lessThan(t.getTopLeft(find.text('Upcoming').last).dy),
    );
    expect(find.text('Please bring a ladder'), findsOneWidget);
    await t.tap(find.byKey(const Key('accept-1')));
    await _settle(t);
    expect(_sent?['status'], 'confirmed');
    expect(find.text('New requests'), findsNothing);
    expect(find.byKey(const Key('accept-1')), findsNothing);
    await end(t);
  });

  testWidgets('rejecting asks for the reason and sends it', (t) async {
    await login(t);
    await t.pumpWidget(_app(const VendorAppointmentDetailsScreen(appointmentId: '1')));
    await _settle(t);
    await _shot(t, 'request_details');
    final reject = find.byKey(const Key('reject-1'));
    await t.ensureVisible(reject);
    await _settle(t);
    await t.tap(reject);
    await _settle(t);
    await _shot(t, 'request_reject');
    await t.tap(find.text('Time Slot Not Available'));
    await _settle(t);
    expect(_sent?['status'], 'cancelled');
    expect(_sent?['reason'], 'Time Slot Not Available');
    expect(find.text('Cancelled'), findsOneWidget);
    await end(t);
  });

  testWidgets('requests and the starting page fit a small phone with big text', (t) async {
    await login(t);
    t.view.physicalSize = const Size(320, 640);
    await t.pumpWidget(_app(const VendorAppointmentsScreen(), scale: 1.6));
    await _settle(t);
    expect(t.takeException(), isNull);
    await end(t);
    await t.pumpWidget(_app(const VendorSplashScreen(), scale: 1.6));
    await t.pump(const Duration(milliseconds: 600));
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 2));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('starting page', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await t.pumpWidget(_app(const VendorSplashScreen()));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Your shop, now online'), findsOneWidget);
    await _shot(t, 'start');
    await t.pump(const Duration(seconds: 2));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('completed service: cash received marks it paid', (t) async {
    await login(t);
    await t.pumpWidget(_app(const VendorAppointmentDetailsScreen(appointmentId: '3')));
    await _settle(t);
    final cash = find.byKey(const Key('cash-received'));
    expect(cash, findsOneWidget);
    await t.ensureVisible(cash);
    await _settle(t);
    await _shot(t, 'v_cash_received');
    await t.tap(cash);
    await _settle(t);
    expect(cash, findsNothing);
    expect(find.text('Paid'), findsWidgets);
    await t.pump(const Duration(seconds: 6));
  });
}
