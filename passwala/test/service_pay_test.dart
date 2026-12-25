// Paying a completed service with UPI from My Bookings, and the QR page:
// "I have paid", waiting for the bank check, and done by itself.
// Photos: --dart-define=SHOTS_DIR=<folder> [--dart-define=DARK=true]
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/screens/bookings_screen.dart';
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
  final calls = <String>[];
  Map<String, dynamic>? payFor;
  var status = 'created', paid = false, balance = 0.0, instant = false;

  setUpAll(() async {
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final path = req.uri.path.replaceFirst('/api/app', '');
      final body = await utf8.decoder.bind(req).join();
      calls.add('${req.method} $path');
      Map<String, dynamic> booking() => {
        'id': 'b1', 'reference': 'PW-CLEAN1', 'kind': 'service', 'status': 'completed',
        'service': {'id': 's', 'name': 'Bathroom deep cleaning'}, 'total': 499,
        'payment_method': paid ? 'wallet' : 'cash', 'payment_status': paid ? 'paid' : 'pending',
        'payment_checking': status == 'processing' && !paid,
        'scheduled_at': '2026-12-20T06:30:00Z', 'created_at': '2026-12-19T06:30:00Z',
        'address': {'full_address': 'A-204, Shanti Residency, Surat'},
      };
      Map<String, dynamic> out = {'success': true};
      if (path == '/bookings') {
        out = {'success': true, 'bookings': [booking()]};
      } else if (path == '/bookings/b1/pay') {
        paid = true;
        out = {'success': true, 'booking': booking()};
      } else if (path == '/wallet') {
        out = {'success': true, 'balance': balance, 'topupAvailable': true, 'transactions': []};
      } else if (path == '/wallet/topup') {
        payFor = (jsonDecode(body) as Map)['payFor'] as Map<String, dynamic>?;
        out = {'success': true, 'payment': {
          'id': 'p1', 'status': 'created', 'connector': 'upi', 'amount': 499.37,
          'instantWithUtr': instant,
          'expires_at': DateTime.now().add(const Duration(minutes: 30)).toUtc().toIso8601String(),
          'redirect_url': 'upi://pay?pa=passwala.shop%40okaxis&pn=Passwala&am=499.37&cu=INR&tn=PAY-7K2Q9X',
        }};
      } else if (path == '/payments/p1/utr') {
        status = 'succeeded'; // auto approve
        paid = true;
        out = {'success': true, 'status': 'succeeded'};
      } else if (path == '/payments/p1/paid') {
        status = 'processing';
      } else if (path == '/payments/p1') {
        out = {'success': true, 'payment': {
          'id': 'p1', 'status': status,
          if (status == 'succeeded') 'payFor': {'status': 'done', 'bookingId': 'b1'},
        }};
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
    calls.clear();
    payFor = null;
    status = 'created';
    paid = false;
    balance = 0;
    instant = false;
    SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true, 'currentUser': jsonEncode({'id': 'u1', 'displayName': 'Asha'})});
    FlutterSecureStorage.setMockInitialValues({'authToken': 't'});
  });

  Future<void> open(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(const BookingsScreen()));
    await _until(t, () => find.byKey(const Key('pay-service')).evaluate().isNotEmpty);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 80));
  }

  testWidgets('completed service: QR, I have paid, then paid by itself', (t) async {
    await open(t);
    expect(find.text('Pay ₹499 with Paytm / UPI'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('pay-service')));
    await t.pump(const Duration(milliseconds: 300));
    await _shot(t, 'service_pay_card');
    await t.tap(find.byKey(const Key('pay-service')));
    await _until(t, () => find.byKey(const Key('pay-qr')).evaluate().isNotEmpty);
    expect(payFor, {'type': 'service', 'bookingId': 'b1'});
    await _shot(t, 'pay_qr');

    final btn = find.text('I have paid');
    await t.ensureVisible(btn);
    await t.pump(const Duration(milliseconds: 300));
    await _shot(t, 'pay_qr_bottom');
    await t.tap(btn);
    await _until(t, () => find.text('Verifying payment').evaluate().isNotEmpty);
    expect(calls, contains('POST /payments/p1/paid'));
    await _shot(t, 'pay_checking');

    status = 'succeeded'; // the admin saw it in the bank
    paid = true;
    await t.pump(const Duration(seconds: 3));
    await _until(t, () => find.text('Payment done. Thank you!').evaluate().isNotEmpty);
    expect(find.text('Payment done. Thank you!'), findsOneWidget);
    await _until(t, () => find.byKey(const Key('pay-service')).evaluate().isEmpty);
    expect(find.byKey(const Key('pay-service')), findsNothing);
    await close(t);
  });

  testWidgets('auto approve: the UTR finishes the payment at once', (t) async {
    instant = true;
    await open(t);
    await t.ensureVisible(find.byKey(const Key('pay-service')));
    await t.tap(find.byKey(const Key('pay-service')));
    await _until(t, () => find.byKey(const Key('pay-qr')).evaluate().isNotEmpty);
    Future<void> paidTap() async {
      await t.ensureVisible(find.text('I have paid'));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text('I have paid'));
    }

    // Without the number it asks for it first.
    await paidTap();
    await t.pump();
    expect(find.textContaining('Enter the 12 digit number'), findsOneWidget);
    // It says what a UTR is, and takes it out of a copied text.
    await t.ensureVisible(find.byKey(const Key('utr-help')));
    await t.tap(find.byKey(const Key('utr-help')));
    await t.pump();
    expect(find.textContaining('UPI transaction ID.'), findsOneWidget);
    await t.tap(find.byKey(const Key('utr-help')));
    await t.pump();
    var copied = 'no number';
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (c) async => c.method == 'Clipboard.getData' ? {'text': copied} : null,
    );
    await t.tap(find.byKey(const Key('utr-paste')));
    await t.pump();
    expect(find.text('No 12 digit number was copied.'), findsOneWidget);
    copied = 'UPI transaction ID: 612345678901';
    await t.tap(find.byKey(const Key('utr-paste')));
    await t.pump();
    expect(find.text('612345678901'), findsOneWidget);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    await t.enterText(find.byKey(const Key('pay-utr')), '');
    expect(calls, isNot(contains('POST /payments/p1/paid')));
    await _shot(t, 'pay_utr');

    // Then it goes to a check by hand, and the number still helps there.
    await paidTap();
    await _until(t, () => find.text('Verifying payment').evaluate().isNotEmpty);
    await t.enterText(find.byKey(const Key('pay-utr')), '123456789012');
    await t.ensureVisible(find.text('Confirm now'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Confirm now'));
    await _until(t, () => find.text('Payment done. Thank you!').evaluate().isNotEmpty);
    expect(calls, contains('POST /payments/p1/utr'));
    expect(find.text('Payment done. Thank you!'), findsOneWidget);
    await close(t);
  });

  testWidgets('closing while it is checked: no second Pay button', (t) async {
    await open(t);
    await t.ensureVisible(find.byKey(const Key('pay-service')));
    await t.tap(find.byKey(const Key('pay-service')));
    await _until(t, () => find.byKey(const Key('pay-qr')).evaluate().isNotEmpty);
    await t.ensureVisible(find.text('I have paid'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('I have paid'));
    await _until(t, () => find.text('Verifying payment').evaluate().isNotEmpty);
    await t.tap(find.text('Close'));
    await _until(t, () => find.byKey(const Key('payment-checking')).evaluate().isNotEmpty);
    expect(find.byKey(const Key('payment-checking')), findsOneWidget);
    expect(find.byKey(const Key('pay-service')), findsNothing);
    await close(t);
  });

  testWidgets('enough balance: paid from the wallet, no QR', (t) async {
    balance = 600;
    await open(t);
    await t.ensureVisible(find.byKey(const Key('pay-service')));
    await t.tap(find.byKey(const Key('pay-service')));
    await _until(t, () => find.byKey(const Key('pay-from-wallet')).evaluate().isNotEmpty);
    await t.tap(find.byKey(const Key('pay-from-wallet')));
    await _until(t, () => paid);
    await _until(t, () => find.text('Payment done. Thank you!').evaluate().isNotEmpty);
    expect(calls, isNot(contains('POST /wallet/topup')));
    await close(t);
  });
}
