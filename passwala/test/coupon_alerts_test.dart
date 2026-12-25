// Coupons at checkout, phone alerts for new notifications, and the search page.
// Photos: --dart-define=SHOTS_DIR=<folder> [--dart-define=DARK=true]
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/models/event_model.dart';
import 'package:passwala/screens/event_booking_screen.dart';
import 'package:passwala/screens/search_results_screen.dart';
import 'package:passwala/services/api_service.dart';
import 'package:passwala/services/phone_alerts.dart';
import 'package:passwala/theme/app_theme.dart';
import 'package:passwala/theme/pass_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shots = String.fromEnvironment('SHOTS_DIR');
const _dark = bool.fromEnvironment('DARK');

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  await (FontLoader(
    family,
  )..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
}

void main() {
  late HttpServer server;
  final sent = <Map<String, dynamic>>[];

  setUpAll(() async {
    HttpOverrides.global = null;
    for (final w in const {'Regular': 400, 'Medium': 500, 'SemiBold': 600, 'Bold': 700, 'ExtraBold': 800}.entries) {
      for (final fam in ['Poppins', 'Poppins_${w.value}', 'Poppins_regular']) {
        await _font(fam, 'assets/fonts/Poppins-${w.key}.ttf');
      }
    }
    final hosted = Directory('${Platform.environment['LOCALAPPDATA'] ?? ''}/Pub/Cache/hosted/pub.dev');
    if (hosted.existsSync()) {
      for (final d in hosted.listSync().whereType<Directory>()) {
        if (d.path.contains('lucide_icons_flutter-')) {
          await _font('packages/lucide_icons_flutter/Lucide', '${d.path}/assets/lucide.ttf');
        }
      }
    }
  });

  setUp(() async {
    PassTheme.dark = _dark;
    sent.clear();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'authToken': 'token'});
    server = await HttpServer.bind('127.0.0.1', 0);
    server.listen((req) async {
      final raw = await utf8.decoder.bind(req).join();
      final body = raw.isEmpty ? <String, dynamic>{} : jsonDecode(raw) as Map<String, dynamic>;
      final path = req.uri.path.replaceFirst('/api/app', '');
      Object reply = {'success': true};
      if (path == '/coupons') {
        reply = {
          'coupons': [
            {'code': 'SAVE50', 'description': '', 'discount_type': 'flat', 'value': 50, 'min_order': 199},
            {'code': 'FEST10', 'description': '10% off on every festival ticket this week', 'discount_type': 'percent', 'value': 10},
          ],
        };
      } else if (path == '/coupons/check') {
        sent.add(body);
        if (body['code'] == 'FEST10') {
          final off = (body['amount'] as num) * 0.1;
          reply = {'code': 'FEST10', 'discount': off, 'total': (body['amount'] as num) - off};
        } else {
          req.response.statusCode = 400;
          reply = {'success': false, 'error': 'This coupon has expired.'};
        }
      } else if (path == '/wallet') {
        reply = {'balance': 1000, 'topupAvailable': true, 'transactions': []};
      } else if (path == '/bookings') {
        sent.add(body);
        req.response.statusCode = 400;
        reply = {'success': false, 'error': 'stop here'};
      }
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(reply));
      await req.response.close();
    });
    ApiService().setBaseUrl('http://127.0.0.1:${server.port}');
  });
  tearDown(() => server.close(force: true));

  final keyOf = GlobalKey();
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester t, Widget page, Size size) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: keyOf,
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.lightTheme, home: page),
      ),
    );
    await settle(t);
  }

  Future<void> photo(WidgetTester t, String name) async {
    if (_shots.isEmpty) return;
    await t.runAsync(() async {
      final im = await (keyOf.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
      final png = await im.toByteData(format: ui.ImageByteFormat.png);
      File('$_shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  final event = EventModel(
    id: '11111111-1111-1111-1111-111111111111',
    title: 'Garba Night',
    category: 'Festival',
    description: 'Nine nights',
    venue: 'City Ground',
    price: 200,
  );

  testWidgets('a coupon lowers the ticket price and follows the quantity', (t) async {
    await open(t, EventBookingScreen(event: event, location: 'Surat'), const Size(360, 1500));
    expect(t.takeException(), isNull);
    await photo(t, 'coupon_offers');
    expect(find.text('Pay ₹200 with Paytm / UPI'), findsOneWidget);

    await t.enterText(find.byKey(const Key('coupon-code')), 'old1');
    await t.tap(find.byKey(const Key('coupon-apply')));
    await settle(t);
    expect(find.text('This coupon has expired.'), findsOneWidget);
    expect(find.text('Pay ₹200 with Paytm / UPI'), findsOneWidget);

    await t.tap(find.byKey(const Key('coupon-offer-FEST10')));
    await settle(t);
    expect(find.byKey(const Key('coupon-applied')), findsOneWidget);
    expect(find.text('Pay ₹180 with Paytm / UPI'), findsOneWidget);
    await photo(t, 'coupon_applied');

    await t.tap(find.byKey(const Key('ticket-more')));
    await settle(t);
    expect(sent.last['amount'], 400);
    expect(find.text('Pay ₹360 with Paytm / UPI'), findsOneWidget);

    await t.tap(find.byKey(const Key('coupon-remove')));
    await settle(t);
    expect(find.text('Pay ₹400 with Paytm / UPI'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the coupon box fits a small phone with large text', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await open(t, EventBookingScreen(event: event, location: 'Surat'), const Size(320, 640));
    expect(t.takeException(), isNull);
  });

  testWidgets('search without results fits and has no white band', (t) async {
    await open(t, const SearchResultsScreen(query: 'salon'), const Size(360, 740));
    expect(t.takeException(), isNull);
    expect(find.textContaining('Nothing on Passwala'), findsOneWidget);
    await photo(t, 'search_empty');
  });

  group('phone alerts', () {
    final now = DateTime(2026, 12, 24, 12);
    Map<String, dynamic> n(String id, int minutesAgo, {bool read = false}) => {
      'id': id,
      'created_at': now.subtract(Duration(minutes: minutesAgo)).toUtc().toIso8601String(),
      'read_at': read ? 'x' : null,
    };
    List<String> ids(List<Map<String, dynamic>> rows) => [for (final r in rows) '${r['id']}'];

    test('only unread rows after the last check, oldest first', () {
      final rows = [n('c', 1), n('b', 5, read: true), n('a', 8), n('old', 60)];
      expect(ids(PhoneAlerts.freshOnes(rows, now.subtract(const Duration(minutes: 30)), now)), ['a', 'c']);
    });
    test('first check of a login keeps old news quiet', () {
      expect(ids(PhoneAlerts.freshOnes([n('new', 1), n('old', 60)], null, now)), ['new']);
    });
    test('never more than five at once', () {
      final rows = [for (var i = 1; i <= 9; i++) n('$i', i)];
      expect(ids(PhoneAlerts.freshOnes(rows, now.subtract(const Duration(hours: 1)), now)), ['5', '4', '3', '2', '1']);
    });
    test('the customer\'s choices are kept', () {
      String saved(Map<String, Object> m) => jsonEncode(m);
      expect(PhoneAlerts.wanted(null, 'offers', now), isTrue);
      expect(PhoneAlerts.wanted(saved({'master': false}), 'orders', now), isFalse);
      expect(PhoneAlerts.wanted(saved({'push': {'offers': false}}), 'offers', now), isFalse);
      expect(PhoneAlerts.wanted(saved({'push': {'offers': false}}), 'orders', now), isTrue);
      final quiet = saved({'quiet': true, 'quietStart': '22:0', 'quietEnd': '7:0'});
      expect(PhoneAlerts.wanted(quiet, 'orders', DateTime(2026, 1, 1, 23)), isFalse);
      expect(PhoneAlerts.wanted(quiet, 'orders', DateTime(2026, 1, 1, 6, 59)), isFalse);
      expect(PhoneAlerts.wanted(quiet, 'orders', DateTime(2026, 1, 1, 12)), isTrue);
    });
  });
}
