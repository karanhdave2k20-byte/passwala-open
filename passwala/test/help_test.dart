// The Help page: last orders, topics with answers, and writing to us.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/screens/contact_support_screen.dart';
import 'package:passwala/screens/help_support_screen.dart';
import 'package:passwala/services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late HttpServer server;
  setUpAll(() async {
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      req.response.headers.contentType = ContentType.json;
      req.response.write(
        jsonEncode({
          'success': true,
          'bookings': [
            {
              'id': 'b1', 'reference': 'PW-GARBA1', 'kind': 'event',
              'event': {'title': 'Garba Night'}, 'total': 250,
              'created_at': '2026-12-20T06:30:00Z',
            },
          ],
        }),
      );
      await req.response.close();
    });
    ApiService().setBaseUrl('http://127.0.0.1:${server.port}');
  });
  tearDownAll(() => server.close(force: true));

  for (final (width, scale) in [(320.0, 1.4), (390.0, 1.0)]) {
    testWidgets('help works at $width x$scale', (t) async {
      t.view.physicalSize = Size(width, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true});
      FlutterSecureStorage.setMockInitialValues({'authToken': 't'});
      await t.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const HelpSupportScreen(),
        ),
      );
      final order = find.byKey(const Key('help-order-PW-GARBA1'));
      for (var i = 0; i < 40 && order.evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(order, findsOneWidget);

      // An order: the contact page already knows which one.
      await t.tap(order);
      await t.pumpAndSettle();
      expect(find.byType(ContactSupportScreen), findsOneWidget);
      expect(find.text('PW-GARBA1: Garba Night'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();

      final topic = find.byKey(const Key('help-Payments'));
      await t.ensureVisible(topic);
      await t.tap(topic);
      await t.pumpAndSettle();
      await t.tap(find.text('What is a UTR and where do I find it?'));
      await t.pumpAndSettle();
      expect(find.textContaining('12 digit number every UPI payment gets'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }

  test('every topic opens a category the contact page has', () {
    const known = ['Account', 'Orders', 'Services', 'Events', 'Payments', 'Other'];
    for (final topic in helpTopics) {
      expect(known, contains(topic.contact));
      expect(topic.faqs, isNotEmpty);
    }
  });
}
