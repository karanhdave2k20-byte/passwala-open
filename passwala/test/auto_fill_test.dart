// The user's own details fill the service booking form by themselves.
//   SERVE=1 node backend/test/e2e.mjs
//   flutter test test/auto_fill_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:54332
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:passwala/models/saved_address_model.dart';
import 'package:passwala/screens/add_edit_address_screen.dart';
import 'package:passwala/screens/service_booking_screen.dart';
import 'package:passwala/screens/service_listing_screen.dart';
import 'package:passwala/screens/sign_up_screen.dart';
import 'package:passwala/services/api_service.dart';

const _api = String.fromEnvironment('API_BASE_URL');

Future<String> _login() async {
  final stamp = DateTime.now().microsecondsSinceEpoch % 1000000000;
  final phone = '7${stamp.toString().padLeft(9, '0')}';
  final r = await http.post(
    Uri.parse('$_api/api/app/auth/send-otp'),
    headers: {
      'content-type': 'application/json',
      'x-forwarded-for': '10.8.${stamp % 200}.${stamp % 97}',
    },
    body: jsonEncode({'phone': phone, 'purpose': 'signup'}),
  );
  final otp = (jsonDecode(r.body) as Map)['otp'] as String;
  final ok = await ApiService().verifyOtp(
    phone,
    otp,
    fullName: 'Auto Fill',
    purpose: 'signup',
  );
  expect(ok['success'], isTrue, reason: '$ok');
  return phone;
}

Future<void> _settle(WidgetTester t, bool Function() done) async {
  await t.runAsync(() async {
    for (var i = 0; i < 60 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await t.pump();
    }
  });
  await t.pump(const Duration(milliseconds: 300));
}

Finder _field(String text) => find.widgetWithText(TextFormField, text);

const _provider = ServiceProvider(
  id: 'p1',
  name: 'Test Plumber',
  serviceCategory: 'Plumber',
  servicesOffered: ['Tap repair'],
);

void main() {
  setUpAll(() async {
    HttpOverrides.global = null;
    // The app's real font: the wide test font would report false overflows.
    const weights = {
      'Regular': 400, 'Medium': 500, 'SemiBold': 600, 'Bold': 700, 'ExtraBold': 800,
    };
    for (final w in weights.entries) {
      final bytes = File('assets/fonts/Poppins-${w.key}.ttf').readAsBytesSync();
      for (final family in ['Poppins', 'Poppins_${w.value}', 'Poppins_regular']) {
        await (FontLoader(family)
              ..addFont(Future.value(ByteData.sublistView(bytes))))
            .load();
      }
    }
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> show(WidgetTester t, Widget page) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: page));
    await t.pump();
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 75));
  }

  testWidgets('booking: name, mobile and the default address come by themselves', (t) async {
    late String phone;
    await t.runAsync(() async {
      phone = await _login();
      final api = ApiService();
      final a = await api.addAddress({
        'label': 'Home',
        'fullAddress': '302, Sunrise Heights, University Road',
        'houseFlat': '302, Sunrise Heights',
        'streetArea': 'University Road',
        'city': 'Surat',
        'state': 'Gujarat',
        'postalCode': '395007',
      });
      expect(a.ok, isTrue, reason: '${a.error}');
      final b = await api.addAddress({
        'label': 'Work',
        'fullAddress': '12, City Mall, Ring Road',
        'city': 'Rajkot',
        'state': 'Gujarat',
        'postalCode': '360001',
      });
      expect(b.ok, isTrue, reason: '${b.error}');
    });
    await show(t, const ServiceBookingScreen(provider: _provider));
    await _settle(t, () => _field('395007').evaluate().isNotEmpty);
    expect(_field('Auto Fill'), findsOneWidget);
    expect(_field(phone), findsOneWidget);
    expect(_field('302, Sunrise Heights'), findsOneWidget);
    expect(_field('University Road'), findsOneWidget);
    expect(_field('Surat'), findsOneWidget);
    expect(_field('395007'), findsOneWidget);

    // Another saved address: one tap fills it.
    await t.tap(find.textContaining('Work • '));
    await t.pump();
    expect(_field('12'), findsOneWidget);
    expect(_field('City Mall, Ring Road'), findsOneWidget);
    expect(_field('Rajkot'), findsOneWidget);
    expect(_field('360001'), findsOneWidget);
    expect(t.takeException(), isNull);
    await close(t);
  }, skip: _api.isEmpty);

  testWidgets('booking: a typed address is not replaced', (t) async {
    await t.runAsync(() async {
      await _login();
      await ApiService().addAddress({
        'label': 'Home',
        'fullAddress': '1, Old Street',
        'postalCode': '395007',
      });
    });
    await show(t, const ServiceBookingScreen(provider: _provider));
    await t.enterText(find.byType(TextFormField).first, 'My typed house');
    await _settle(t, () => find.textContaining('Home • ').evaluate().isNotEmpty);
    expect(find.textContaining('Home • '), findsOneWidget);
    expect(_field('My typed house'), findsOneWidget);
    expect(_field('395007'), findsNothing);
    await close(t);
  }, skip: _api.isEmpty);

  testWidgets('new address starts with own name and mobile', (t) async {
    SharedPreferences.setMockInitialValues({
      'currentUser': jsonEncode({
        'displayName': 'Asha Test',
        'phoneNumber': '+919876500000',
      }),
    });
    await show(t, const AddEditAddressScreen());
    await t.pump(const Duration(milliseconds: 100));
    expect(_field('Asha Test'), findsOneWidget);
    expect(_field('9876500000'), findsOneWidget);
    await close(t);
  });

  testWidgets('Google email with no account: Create Account opens filled', (t) async {
    await show(
      t,
      const SignUpScreen(
        initialName: 'Asha Test',
        initialEmail: 'asha@example.com',
      ),
    );
    expect(find.byKey(const Key('no-account-note')), findsOneWidget);
    expect(_field('Asha Test'), findsOneWidget);
    expect(_field('asha@example.com'), findsOneWidget);
    await close(t);
  });

  test('an address saved as one line is split into house and area', () {
    AddressItem a(String full, {String? house, String? area}) => AddressItem(
      id: '1',
      label: 'Home',
      category: 'Home',
      fullAddress: full,
      landmark: '',
      city: '',
      state: '',
      postalCode: '',
      houseFlat: house,
      streetArea: area,
    );
    expect(a('7, Ring Road, Adajan').housePart, '7');
    expect(a('7, Ring Road, Adajan').areaPart, 'Ring Road, Adajan');
    expect(a('x, y', house: 'x', area: 'y').housePart, 'x');
    expect(a('x, y', house: 'x', area: 'y').areaPart, 'y');
    expect(a('Only one').areaPart, '');
  });
}
