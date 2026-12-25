// The location picker shows suggestions while typing and saves the chosen one.
//   SERVE=1 POSTGREST_BIN=... node backend/test/e2e.mjs
//   flutter test test/location_suggest_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:54332
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:passwala/services/api_service.dart';
import 'package:passwala/services/location_service.dart';
import 'package:passwala/widgets/location_picker_sheet.dart';

const _api = String.fromEnvironment('API_BASE_URL');

Future<void> _login() async {
  final stamp = DateTime.now().millisecondsSinceEpoch % 100000000;
  final phone = '7${stamp.toString().padLeft(9, '0')}';
  final r = await http.post(
    Uri.parse('$_api/api/app/auth/send-otp'),
    headers: {
      'content-type': 'application/json',
      'x-forwarded-for': '10.9.${stamp % 200}.${stamp % 97}',
    },
    body: jsonEncode({'phone': phone, 'purpose': 'signup'}),
  );
  final otp = (jsonDecode(r.body) as Map)['otp'] as String;
  final ok = await ApiService().verifyOtp(phone, otp, fullName: 'Place Tester', purpose: 'signup');
  expect(ok['success'], isTrue, reason: '$ok');
}

Future<void> _settle(WidgetTester t, bool Function() done) async {
  await t.runAsync(() async {
    for (var i = 0; i < 80 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await t.pump();
    }
  });
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() => HttpOverrides.global = null);
  setUp(() {
    SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true});
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('typing shows real suggestions; picking one saves its coordinates', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.runAsync(_login);
    AppLocation? picked;
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: TextButton(
            onPressed: () async => picked = await showLocationPicker(ctx),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    // No Enter key and no button: the suggestions come by themselves.
    await t.enterText(find.byKey(const Key('location_search')), 'law garden');
    await t.pump(const Duration(milliseconds: 400));
    await _settle(t, () => find.text('Law Garden').evaluate().isNotEmpty);
    expect(find.text('Law Garden'), findsOneWidget);

    await t.tap(find.text('Law Garden'));
    await t.pumpAndSettle();
    expect(find.text('Select Your Location'), findsNothing); // closed
    expect(picked?.latitude, 23.0258);
    expect(picked?.longitude, 72.556);
    expect(picked?.city, 'Ahmedabad');
    expect(picked?.state, 'Gujarat');
    // Saved: the rest of the app sees it.
    expect(LocationService.instance.current?.latitude, 23.0258);
    expect(LocationService.instance.label, contains('Law Garden'));
  });

  testWidgets('a place that does not exist says so', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.runAsync(_login);
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: TextButton(onPressed: () => showLocationPicker(ctx), child: const Text('open')),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('location_search')), 'nowhere land');
    await t.pump(const Duration(milliseconds: 400));
    await _settle(t, () => find.textContaining('No place found').evaluate().isNotEmpty);
    expect(find.textContaining('No place found'), findsOneWidget);
  });
}
