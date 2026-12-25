// Deleting a business account: 24 hours to recover it by logging in again
// (an extra business: from the list on Home), and the support email.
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
import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:passwala_vendor/core/theme/vendor_theme.dart';
import 'package:passwala_vendor/core/widgets/app_text_scale.dart';
import 'package:passwala_vendor/core/widgets/page_canvas.dart';
import 'package:passwala_vendor/features/accounts/presentation/widgets/vendor_accounts_strip.dart';
import 'package:passwala_vendor/features/authentication/presentation/screens/vendor_login_screen.dart';
import 'package:passwala_vendor/features/settings/presentation/screens/vendor_delete_account_screen.dart';
import 'package:passwala_vendor/features/support/presentation/screens/vendor_help_center_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shots = String.fromEnvironment('SHOTS_DIR');
const _dark = bool.fromEnvironment('DARK');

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
    home: PageCanvas(child: home),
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
  final sent = <Map<String, dynamic>>[];
  var recovered = false;

  setUp(() {
    PassTheme.dark = _dark;
    sent.clear();
    recovered = false;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    VendorApi.instance.client = MockClient((req) async {
      http.Response json(Object o, [int status = 200]) => http.Response(
        jsonEncode(o), status, headers: {'content-type': 'application/json'});
      final until = DateTime(2026, 12, 25, 15, 40).toUtc().toIso8601String();
      if (req.url.path.endsWith('/auth/login-email')) {
        final b = jsonDecode(req.body) as Map<String, dynamic>;
        sent.add(b);
        if (b['recover'] == true) return json({'success': false, 'error': 'Recover was sent.'}, 400);
        return json({'success': false, 'code': 'ACCOUNT_DELETED', 'error': 'Deleted.', 'recoverUntil': until}, 409);
      }
      if (req.url.path.endsWith('/accounts/b/recover')) {
        recovered = true;
        return json({'success': true});
      }
      if (req.url.path.endsWith('/accounts')) {
        Map<String, dynamic> a(String id, String name, {bool main = false, String? gone}) => {
          'id': id, 'businessName': name, 'vendorType': 'shop', 'city': 'Surat',
          'isMain': main, 'isCurrent': main, 'approval': 'approved', 'recoverUntil': gone,
        };
        return json({'success': true, 'accounts': [
          a('a', 'Sunrise Store', main: true),
          a('b', 'Second Shop', gone: recovered ? null : until),
        ]});
      }
      return json({'success': true});
    });
  });

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('login on a deleted business asks to recover it', (t) async {
    phone(t);
    await t.pumpWidget(_app(const VendorLoginScreen(email: true)));
    await _settle(t);
    await t.enterText(find.byKey(const Key('login-email')), 'me@example.com');
    await t.enterText(find.byKey(const Key('login-password')), 'Secret123');
    final submit = find.byKey(const Key('login-submit'));
    await t.ensureVisible(submit);
    await _settle(t);

    await t.tap(submit);
    await _settle(t);
    expect(find.text('25 Dec, 3:40 PM'), findsOneWidget);
    await _shot(t, 'v_recover_dialog');
    await t.tap(find.text('Not now'));
    await _settle(t);
    expect(find.text('Your account was not recovered.'), findsOneWidget);
    expect(sent.length, 1);

    await t.tap(submit);
    await _settle(t);
    await t.tap(find.byKey(const Key('recover-account-yes')));
    await _settle(t);
    expect(sent.length, 3);
    expect(sent.last['recover'], true);
    expect(find.text('Recover was sent.'), findsOneWidget);
  });

  testWidgets('a deleted extra business is recovered from the list', (t) async {
    phone(t);
    await t.pumpWidget(_app(const Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(child: Padding(padding: EdgeInsets.all(16), child: VendorAccountsStrip())),
    )));
    await _settle(t);
    await t.drag(find.byType(PageView), const Offset(-300, 0));
    await _settle(t);
    expect(find.text('Deleted · Tap to recover'), findsOneWidget);
    await _shot(t, 'v_strip');
    await t.tap(find.text('Second Shop'));
    await _settle(t);
    await t.tap(find.byKey(const Key('recover-account-yes')));
    await _settle(t);
    expect(recovered, isTrue);
    expect(find.text('Deleted · Tap to recover'), findsNothing);
  });

  testWidgets('delete page tells about the 24 hours', (t) async {
    phone(t);
    await t.pumpWidget(_app(const VendorDeleteAccountScreen()));
    await _settle(t);
    expect(find.text('You have 24 hours to change your mind'), findsOneWidget);
    expect(t.takeException(), isNull);
    await _shot(t, 'v_delete_page');
  });

  testWidgets('help center shows the support email, also with big text', (t) async {
    phone(t);
    await t.pumpWidget(_app(const VendorHelpCenterScreen()));
    await _settle(t);
    expect(find.text('passwalaoffcial@gmail.com'), findsOneWidget);
    await _shot(t, 'v_support');
    await t.pumpWidget(_app(const VendorHelpCenterScreen(), scale: 1.4));
    await _settle(t);
    expect(t.takeException(), isNull);
  });
}
