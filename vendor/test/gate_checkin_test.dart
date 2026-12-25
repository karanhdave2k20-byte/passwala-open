// The gate page: scan button, guest search, event date, and entry on the server.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:passwala_vendor/core/api/vendor_api.dart';
import 'package:passwala_vendor/features/attendees/data/models/vendor_attendee.dart';
import 'package:passwala_vendor/features/attendees/data/vendor_attendee_store.dart';
import 'package:passwala_vendor/features/attendees/presentation/screens/vendor_attendee_checkin_screen.dart';
import 'package:passwala_vendor/features/ticket_orders/presentation/screens/vendor_ticket_scan_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    VendorTicketScanScreen.useCamera = false;
    VendorAttendeeStore.instance.upsert(
      VendorAttendee(
        id: 'a1',
        attendeeName: 'Ashaben Rameshbhai Patel with a very long name for one line',
        orderId: 'o1',
        orderReference: 'PW-GOOD01',
        eventId: 'e1',
        eventTitle: 'Navratri Garba Mahotsav at the GMDC Ground, Ahmedabad',
        ticketCategoryId: 't',
        ticketCategoryName: 'General Admission',
        passNumber: 'PW-GOOD01',
        eventStartsAt: DateTime(2026, 12, 25, 19),
        createdAt: DateTime(2026),
      ),
    );
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('gate page works at $width', (t) async {
      t.view.physicalSize = Size(width, 1100);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      var early = true;
      VendorApi.instance.client = MockClient(
        (_) async => early
            ? http.Response(
                jsonEncode({'success': false, 'error': 'Entry opens later.', 'code': 'TOO_EARLY'}),
                409,
              )
            : http.Response(jsonEncode({'success': true, 'ticket': {}}), 200),
      );
      // An event that is not in the list must not break the dropdown.
      await t.pumpWidget(
        const MaterialApp(
          home: VendorAttendeeCheckinScreen(preselectedAttendeeId: 'a1'),
        ),
      );
      await t.pump();
      expect(t.takeException(), isNull);
      expect(find.text('25/12/2026, 7:00 PM'), findsOneWidget);

      Future<void> admit() async {
        final button = find.textContaining('Confirm Gate Admission');
        await t.ensureVisible(button);
        await t.tap(button);
        await t.pumpAndSettle();
        await t.tap(find.text('Admit Attendee'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
      }

      await admit();
      expect(find.text('Entry opens later.'), findsOneWidget);
      expect(find.textContaining('Checked in:'), findsNothing);
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      early = false;
      await admit();
      expect(find.textContaining('Checked in:'), findsOneWidget);

      await t.enterText(find.byType(TextField).first, 'nobody');
      await t.pump();
      expect(find.byKey(const Key('checkin-none')), findsOneWidget);
      expect(t.takeException(), isNull);

      await t.ensureVisible(find.byKey(const Key('checkin-scan')));
      await t.tap(find.byKey(const Key('checkin-scan')));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(VendorTicketScanScreen), findsOneWidget);
    });
  }
}
