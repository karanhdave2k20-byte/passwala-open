// An account made with Google adds and verifies its first mobile number in
// Profile, and the big event card keeps the poster and the details apart.
// Photos: --dart-define=SHOTS_DIR=<folder> [--dart-define=DARK=true]
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/models/event_model.dart';
import 'package:passwala/screens/profile_screen.dart';
import 'package:passwala/services/api_service.dart';
import 'package:passwala/theme/app_theme.dart';
import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/widgets/app_bottom_nav.dart';
import 'package:passwala/widgets/event_cards.dart';
import 'package:passwala/widgets/page_canvas.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shots = String.fromEnvironment('SHOTS_DIR');
const _dark = bool.fromEnvironment('DARK');

final _key = GlobalKey();
Widget _app(Widget home, {double scale = 1}) => RepaintBoundary(
  key: _key,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    builder: (c, child) => MediaQuery(
      data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: PageCanvas(child: home),
  ),
);

Future<void> _shot(WidgetTester t, String name) async {
  if (_shots.isEmpty) return;
  await t.runAsync(() async {
    final b = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$_shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _until(WidgetTester t, bool Function() done) async {
  for (var i = 0; i < 60 && !done(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump(const Duration(milliseconds: 100));
  }
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  late HttpServer server;
  String? phone;
  String? asked;

  setUpAll(() async {
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final path = req.uri.path;
      if (path == '/poster.png') {
        req.response.headers.contentType = ContentType('image', 'png');
        req.response.add(File('$_shots/../poster.png').readAsBytesSync());
        return req.response.close();
      }
      final body = await utf8.decoder.bind(req).join();
      Map<String, dynamic> user() => {
        'id': 'u1', 'displayName': 'Google User', 'email': 'google.user@example.com',
        'emailVerified': true, 'phoneNumber': phone,
      };
      Map<String, dynamic> out = {'success': true, 'user': user()};
      if (path.endsWith('/me/phone/send-otp')) {
        asked = (jsonDecode(body) as Map)['phone'] as String;
        out = asked == '9000000009'
            ? {'success': false, 'error': 'This mobile number is already used by another account.'}
            : {'success': true, 'phone': asked, 'otp': '123456'};
        if (out['success'] == false) req.response.statusCode = 409;
      } else if (path.endsWith('/me/phone/verify')) {
        phone = '+91${(jsonDecode(body) as Map)['phone']}';
        out = {'success': true, 'user': user()};
      }
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(out));
      await req.response.close();
    });
    ApiService().setBaseUrl('http://127.0.0.1:${server.port}');
  });
  tearDownAll(() => server.close(force: true));
  setUp(() {
    PassTheme.dark = _dark;
    phone = null;
    asked = null;
    final user = jsonEncode({'id': 'u1', 'displayName': 'Google User', 'email': 'google.user@example.com', 'emailVerified': true});
    SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true, 'currentUser': user});
    FlutterSecureStorage.setMockInitialValues({'authToken': 't'});
  });

  testWidgets('Google account: add a mobile number and verify it', (t) async {
    t.view.physicalSize = const Size(390, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(const ProfileScreen()));
    final add = find.byKey(const Key('add_mobile'));
    await _until(t, () => find.text('google.user@example.com').evaluate().isNotEmpty);
    expect(add, findsOneWidget);
    await t.ensureVisible(add);
    await t.pump(const Duration(milliseconds: 300));
    await _shot(t, 'profile_add_mobile');

    Future<void> enter(String number) async {
      await t.tap(add);
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('add_mobile_field')), number);
      await t.tap(find.byKey(const Key('add_mobile_send')));
      await t.pump(const Duration(milliseconds: 400));
    }

    // Not a mobile number: nothing is sent.
    await enter('12345');
    expect(find.text('Enter a valid 10-digit mobile number.'), findsOneWidget);
    expect(asked, isNull);
    await _shot(t, 'add_mobile_sheet');
    Navigator.of(t.element(find.byKey(const Key('add_mobile_field')))).pop();
    await t.pumpAndSettle();

    // A number of someone else: the page says why, and not that it was sent.
    await enter('9000000009');
    await _until(t, () => find.textContaining('already used').evaluate().isNotEmpty);
    expect(find.text('Code not sent'), findsOneWidget);
    await _shot(t, 'number_taken');
    await t.tap(find.text('Later'));
    await t.pumpAndSettle();
    expect(add, findsOneWidget);

    await enter('9876500001');
    await _until(t, () => find.textContaining('OTP sent').evaluate().isNotEmpty);
    expect(asked, '9876500001');
    await _shot(t, 'number_otp');
    await t.tap(find.byKey(const Key('email_verify_button')));
    await _until(t, () => find.byKey(const Key('phone_verified')).evaluate().isNotEmpty);
    expect(phone, '+919876500001');
    expect(find.text('+919876500001'), findsWidgets);
    expect(add, findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 61));
  });

  testWidgets('event card: nothing is written over the poster', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final event = EventModel.fromServer({
      'id': '00000000-0000-0000-0000-000000000001', 'title': 'City Cabs launch night',
      'event_type': 'single', 'venue': 'Vesu', 'city': 'Surat', 'price': 500,
      'starts_at': DateTime.now().add(const Duration(days: 7)).toUtc().toIso8601String(),
      'ends_at': DateTime.now().add(const Duration(days: 7, hours: 4)).toUtc().toIso8601String(),
      'available_seats': 100, 'total_seats': 100, 'category': {'name': 'Workshops'},
      if (_shots.isNotEmpty) 'cover_image_url': 'http://127.0.0.1:${server.port}/poster.png',
    });
    for (final (size, scale) in const [(Size(390, 844), 1.0), (Size(320, 640), 1.5)]) {
      t.view.physicalSize = size;
      await t.pumpWidget(
        _app(
          scale: scale,
          Scaffold(
            backgroundColor: Colors.transparent,
            bottomNavigationBar: const AppBottomNav(current: AppTab.home),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                EventHeroCard(event: event, posterHeight: 250, onTap: () {}),
                const SizedBox(height: 16),
                SizedBox(
                  height: 250 + 140 * scale,
                  child: EventHeroCard(event: event, kicker: 'Featured', onTap: () {}),
                ),
              ],
            ),
          ),
        ),
      );
      await _until(t, () => false);
      expect(t.takeException(), isNull);
      final poster = t.getRect(find.byType(EventPoster).first);
      expect(poster.height, 250);
      for (final s in ['City Cabs launch night', '₹500']) {
        expect(t.getTopLeft(find.textContaining(s).first).dy, greaterThan(poster.bottom));
      }
      if (scale == 1) await _shot(t, 'event_card');
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
