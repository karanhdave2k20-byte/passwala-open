// The Passwala Pay page and the cartoon crew: right UPI data, no overflow on
// small phones with big text, and an expired QR is never shown.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:passwala/theme/app_theme.dart';
import 'package:passwala/widgets/pass_toon.dart';
import 'package:passwala/widgets/passwala_pay_view.dart';

const _link =
    'upi://pay?pa=passwala.shop%40okaxis&pn=Passwala%20Shop&am=200.37&cu=INR&tn=PAY-7K2Q9X';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  test('reads the UPI link and keeps the same payment for every app', () {
    final r = UpiRequest.parse(_link)!;
    expect(r.upiId, 'passwala.shop@okaxis');
    expect(r.name, 'Passwala Shop');
    expect(r.amount, '200.37');
    expect(r.reference, 'PAY-7K2Q9X');
    final g = r.forApp('tez://upi/pay');
    expect(g.scheme, 'tez');
    expect(g.queryParameters, Uri.parse(_link).queryParameters);
    expect(g.toString(), isNot(contains('+')));
    expect(UpiRequest.parse('https://example.com/pay?pa=a@b&am=1'), isNull);
    expect(UpiRequest.parse('upi://pay?pa=nobody&am=1'), isNull);
    expect(UpiRequest.parse('upi://pay?pa=a@b'), isNull);
    expect(UpiRequest.parse(null), isNull);
  });

  Future<void> show(WidgetTester t, Size size, double scale, DateTime expires) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: PasswalaPayView(request: UpiRequest.parse(_link)!, expiresAt: expires),
            ),
          ),
        ),
      ),
    );
    await t.pump();
  }

  for (final size in const [Size(320, 640), Size(360, 780), Size(412, 915)]) {
    for (final scale in const [1.0, 1.3, 1.6]) {
      testWidgets('pay page fits ${size.width.toInt()} x$scale', (t) async {
        await show(t, size, scale, DateTime.now().add(const Duration(minutes: 30)));
        expect(t.takeException(), isNull);
        expect(find.byKey(const Key('pay-qr')), findsOneWidget);
        expect(find.text('₹200.37'), findsWidgets);
        await t.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('copies the UPI ID and the exact amount', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copied = (c.arguments as Map)['text'] as String;
      return null;
    });
    await show(t, const Size(412, 1200), 1, DateTime.now().add(const Duration(minutes: 30)));
    await t.tap(find.byKey(const Key('pay-upi-id')));
    await t.pump();
    expect(copied, 'passwala.shop@okaxis');
    await t.tap(find.byKey(const Key('pay-copy-amount')));
    await t.pump();
    expect(copied, '200.37');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('an expired payment shows no QR', (t) async {
    await show(t, const Size(360, 780), 1, DateTime.now().subtract(const Duration(seconds: 1)));
    expect(find.byKey(const Key('pay-qr')), findsNothing);
    expect(find.text('This QR has expired'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('every cartoon draws in every mood', (t) async {
    for (final toon in Toon.values) {
      for (final mood in ToonMood.values) {
        await t.pumpWidget(Center(child: PassToon(toon, size: 60, mood: mood)));
        expect(t.takeException(), isNull, reason: '$toon $mood');
      }
    }
  });
}
