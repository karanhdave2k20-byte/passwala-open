// Festival colours, the shared ticket and the split bill QR.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/models/event_ticket_model.dart';
import 'package:passwala/screens/event_eticket_screen.dart';
import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/utils/share_poster.dart';
import 'package:passwala/widgets/split_bill_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _aqua = PassColor(0xFF08727B, 0xFF6FE0E5);
const _green = PassColor(0xFF0B7F56, 0xFF79ECC3);
const _id = '11111111-1111-1111-1111-111111111111';

EventTicketModel _ticket(int quantity) => ticketFromBooking({
  'reference': 'PW-GOOD01',
  'status': 'confirmed',
  'quantity': quantity,
  'total': 250.0 * quantity,
  'ticket_name': 'VIP',
  'notes': 'Attendee: Asha Patel, a@b.in, 9876543210',
  'scheduled_at': DateTime(2099, 1, 5, 0, 30).toIso8601String(),
  'event': {
    'id': _id,
    'title': 'Garba Night',
    'venue': 'Law Garden',
    'city': 'Ahmedabad',
    'price': 300,
    'starts_at': DateTime(2099, 1, 1, 19).toIso8601String(),
  },
});

bool _red(Color c) {
  final h = HSLColor.fromColor(Color(c.toARGB32())).hue;
  return h > 345 || h < 10;
}

void _save(String name, List<int> png) {
  const dir = String.fromEnvironment('SHOTS');
  if (dir.isNotEmpty) File('$dir/$name.png').writeAsBytesSync(png);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() async {
    PassTheme.dark = false;
    await PassTheme.instance.setFestivalOn(true);
    await PassTheme.instance.setFestival(null);
  });

  test('Christmas turns aqua into red, and only aqua', () async {
    final theme = PassTheme.instance;
    expect(_red(_aqua), isFalse);
    await theme.setFestival({'art': 'christmas', 'theme': 'leaf', 'ends_on': '2099-12-25'});
    expect(_red(_aqua), isTrue);
    expect(_green.toARGB32(), 0xFF0B7F56);
    PassTheme.dark = true;
    expect(_red(_aqua), isTrue);
    PassTheme.dark = false;

    // Remembered for the next start, and it can be switched off.
    await theme.setFestivalOn(false);
    expect(_aqua.toARGB32(), 0xFF08727B);
    await theme.setFestivalOn(true);
    expect(_red(_aqua), isTrue);

    await theme.setFestival(null);
    expect(_aqua.toARGB32(), 0xFF08727B);
  });

  test('a festival that is over is not used at the next start', () async {
    SharedPreferences.setMockInitialValues({'festival_look': 'christmas|2020-12-25'});
    await PassTheme.instance.load();
    expect(_aqua.toARGB32(), 0xFF08727B);
    SharedPreferences.setMockInitialValues({'festival_look': 'christmas|2099-12-25'});
    await PassTheme.instance.load();
    expect(_red(_aqua), isTrue);
  });

  testWidgets('a shared ticket has the date, place, booking ID, QR and link', (t) async {
    final share = TicketShare(_ticket(2));
    expect(share.text, contains('Garba Night'));
    expect(share.text, contains('5 Jan 2099, 12:30 AM'));
    expect(share.text, contains('Law Garden, Ahmedabad'));
    expect(share.text, contains('2 × VIP'));
    expect(share.text, contains('PW-GOOD01'));
    expect(share.text, contains('/e/$_id'));
    await t.runAsync(() async {
      final png = await share.image();
      expect(png.sublist(1, 4), 'PNG'.codeUnits);
      expect(png.length, greaterThan(10000));
      _save('ticket', png);
      _save(
        'split',
        await drawSharePoster(
          heading: 'PASSWALA SPLIT BILL',
          title: 'Garba Night',
          rows: const [('Total', '₹500'), ('People', '2'), ('Pay to', 'Asha Patel')],
          bigLabel: 'Each person pays',
          big: '₹250',
          qr: upiPayLink(upiId: 'asha@okaxis', name: 'Asha Patel', amount: 250, note: 'Garba Night'),
          code: 'asha@okaxis',
          note: 'Scan with Paytm, GPay, PhonePe or any UPI app. The amount is filled in.',
        ),
      );
    });
  });

  testWidgets('split bill: not for 1 ticket, for 2 with the paid total', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: EventETicketScreen(ticket: _ticket(1))));
    expect(find.byKey(const Key('ticket-share')), findsOneWidget);
    expect(find.byKey(const Key('split-bill-button')), findsNothing);

    await t.pumpWidget(MaterialApp(home: EventETicketScreen(key: UniqueKey(), ticket: _ticket(3))));
    final b = t.widget<SplitBillButton>(find.byType(SplitBillButton));
    expect(b.amount, 750);
    expect(b.people, 3);
    expect(t.takeException(), isNull);
  });

  testWidgets('split bill asks for the UPI ID and refuses a wrong one', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final sent = <String>[];
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: SplitBillButton(amount: 500, onShare: sent.add))),
    );
    await t.tap(find.byKey(const Key('split-bill-button')));
    await t.pumpAndSettle();
    Future<void> share() async {
      await t.ensureVisible(find.byKey(const Key('split-share')));
      await t.tap(find.byKey(const Key('split-share')));
      await t.pumpAndSettle();
    }

    await share();
    expect(sent, isEmpty);
    expect(find.textContaining('Add your UPI ID'), findsOneWidget);
    await t.enterText(find.byKey(const Key('split-upi')), 'asha');
    await share();
    expect(sent, isEmpty);
    await t.enterText(find.byKey(const Key('split-upi')), 'asha@okaxis');
    await share();
    expect(sent.single, contains('asha@okaxis'));
    expect(sent.single, contains('₹250'));
  });

  test('UPI link: the name and note are escaped, the amount has 2 decimals', () {
    expect(isUpiId('9876543210@paytm'), isTrue);
    expect(isUpiId('a@b&am=1'), isFalse);
    expect(
      upiPayLink(upiId: 'a.b@okaxis', name: 'Asha & Co', amount: 33.3, note: 'Garba & food'),
      'upi://pay?pa=a.b@okaxis&pn=Asha%20%26%20Co&am=33.30&cu=INR&tn=Garba%20%20%20food',
    );
  });
}
