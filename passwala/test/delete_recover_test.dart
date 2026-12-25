// Deleting an account: 24 hours to recover it by logging in again, and the
// support email. Photos: --dart-define=SHOTS_DIR=<folder> [--dart-define=DARK=true]
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/screens/account_deactivation_screen.dart';
import 'package:passwala/screens/contact_support_screen.dart';
import 'package:passwala/screens/login_screen.dart';
import 'package:passwala/services/api_service.dart';
import 'package:passwala/theme/app_theme.dart';
import 'package:passwala/theme/pass_theme.dart';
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
  final sent = <Map<String, dynamic>>[];

  setUpAll(() async {
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final body = await utf8.decoder.bind(req).join();
      Map<String, dynamic> out = {'success': true};
      if (req.uri.path.endsWith('/auth/login-email')) {
        final b = jsonDecode(body) as Map<String, dynamic>;
        sent.add(b);
        // Never says yes, so the test stays on the login page.
        req.response.statusCode = b['recover'] == true ? 400 : 409;
        out = b['recover'] == true
            ? {'success': false, 'error': 'Recover was sent.'}
            : {
                'success': false,
                'code': 'ACCOUNT_DELETED',
                'error': 'This account was deleted.',
                'recoverUntil': DateTime(2026, 12, 25, 15, 40).toUtc().toIso8601String(),
              };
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
    sent.clear();
    SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true});
    FlutterSecureStorage.setMockInitialValues({});
  });

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('login on a deleted account asks to recover it', (t) async {
    phone(t);
    await t.pumpWidget(_app(const LoginScreen()));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Email Login'));
    await t.pump(const Duration(milliseconds: 500));
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(0), 'me@example.com');
    await t.enterText(fields.at(1), 'Secret123');

    Future<void> logIn() async {
      final b = find.text('Login').last;
      await t.ensureVisible(b);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(b);
      await _until(t, () => find.byKey(const Key('recover-account-dialog')).evaluate().isNotEmpty);
    }

    // "Not now" changes nothing.
    await logIn();
    expect(find.text('25 Dec, 3:40 PM'), findsOneWidget);
    await _shot(t, 'recover_dialog');
    await t.tap(find.text('Not now'));
    await _until(t, () => find.text('Your account was not recovered.').evaluate().isNotEmpty);
    expect(sent.length, 1);

    // "Recover account" sends the same login again with recover.
    await logIn();
    await t.tap(find.byKey(const Key('recover-account-yes')));
    await _until(t, () => sent.length == 3);
    expect(sent.last['recover'], true);
    expect(sent.last['password'], 'Secret123');
    await t.pump(const Duration(seconds: 30)); // messages and idle connections end
  });

  testWidgets('delete page tells about the 24 hours', (t) async {
    phone(t);
    await t.pumpWidget(_app(const AccountDeactivationScreen()));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('For 24 hours you can log in again'), findsOneWidget);
    expect(find.textContaining('permanent'), findsNothing);
    expect(t.takeException(), isNull);
    await _shot(t, 'delete_page');
  });

  testWidgets('contact support shows the email, also with big text', (t) async {
    phone(t);
    await t.pumpWidget(_app(const ContactSupportScreen()));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('passwalaoffcial@gmail.com'), findsOneWidget);
    await _shot(t, 'support');
    await t.pumpWidget(_app(const ContactSupportScreen(), scale: 1.4));
    await t.pump(const Duration(milliseconds: 500));
    expect(t.takeException(), isNull);
  });
}
