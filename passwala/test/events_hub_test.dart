// The Events hub shows only real server events, splits them by format, and a
// past event never offers a booking button.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:passwala/models/event_model.dart';
import 'package:passwala/screens/event_details_screen.dart';
import 'package:passwala/screens/events_home_screen.dart';
import 'package:passwala/services/api_service.dart';
import 'package:passwala/widgets/event_cards.dart';

Map<String, dynamic> _event(
  String id,
  String title,
  String type,
  Duration fromNow, {
  Duration length = const Duration(hours: 3),
}) {
  final start = DateTime.now().add(fromNow);
  return {
    'id': id,
    'title': title,
    'event_type': type,
    'description': 'About $title',
    'venue': 'Riverfront',
    'city': 'Ahmedabad',
    'starts_at': start.toUtc().toIso8601String(),
    'ends_at': start.add(length).toUtc().toIso8601String(),
    'price': 299,
    'available_seats': 40,
    'created_at': DateTime.now().toUtc().toIso8601String(),
    'category': {'name': 'Music'},
  };
}

void main() {
  late HttpServer server;
  final upcoming = [
    _event('00000000-0000-0000-0000-000000000001', 'Garba Night', 'single', const Duration(days: 2)),
    _event('00000000-0000-0000-0000-000000000002', 'Kite Fest', 'multi_day', const Duration(days: 9), length: const Duration(days: 2)),
    _event('00000000-0000-0000-0000-000000000003', 'Saputara Trip', 'tour', const Duration(days: 12)),
  ];
  final past = [
    _event('00000000-0000-0000-0000-000000000009', 'Old Jazz Evening', 'single', const Duration(days: -5)),
  ];

  setUpAll(() async {
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      req.response.headers.contentType = ContentType.json;
      final path = req.uri.path;
      Object body = {'success': true};
      if (path == '/api/app/events') {
        body = {
          'success': true,
          'events': req.uri.queryParameters['when'] == 'past' ? past : upcoming,
        };
      } else if (path == '/api/app/events/trending') {
        body = {'success': true, 'events': []};
      } else if (path.startsWith('/api/app/events/')) {
        final id = path.split('/').last;
        final e = [...upcoming, ...past].firstWhere((x) => x['id'] == id);
        body = {
          'success': true,
          'event': {...e, 'tickets': [], 'dates': [], 'all_dates': []},
        };
      }
      req.response.write(jsonEncode(body));
      await req.response.close();
    });
    ApiService().setBaseUrl('http://127.0.0.1:${server.port}');
  });
  tearDownAll(() => server.close(force: true));

  setUp(() {
    SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets('hub lists real events and filters by format', (tester) async {
    await phone(tester);
    // A tall screen so every section is built without scrolling.
    tester.view.physicalSize = const Size(1080, 9000);
    await tester.pumpWidget(const MaterialApp(home: EventsHomeScreen()));
    await settle(tester);

    expect(find.text("Don't miss"), findsOneWidget);
    expect(find.text('Garba Night'), findsWidgets);
    // Nothing is trending without bookings, so that section is not shown.
    expect(find.text('Trending now'), findsNothing);
    expect(find.text('Upcoming events'), findsOneWidget);
    expect(find.text('3 events'), findsOneWidget);

    // The format chips scroll sideways; bring "Tours" into view.
    await tester.dragUntilVisible(
      find.byKey(const Key('event-format-tour')),
      find.byKey(const Key('event-format-all')),
      const Offset(-150, 0),
    );
    await tester.tap(find.byKey(const Key('event-format-tour')));
    await settle(tester);
    expect(find.text('1 event'), findsOneWidget);
    expect(find.text('Saputara Trip'), findsWidgets);
    // Only the tour is left in the list (the banner above is not filtered).
    expect(find.byType(EventRowCard), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a past event has no active booking button', (tester) async {
    await phone(tester);
    final e = EventModel.fromServer(past.first);
    expect(e.phase, EventPhase.past);
    await tester.pumpWidget(
      MaterialApp(home: EventDetailsScreen(event: e, location: 'Ahmedabad')),
    );
    await settle(tester);

    final cta = tester.widget<ElevatedButton>(
      find.byKey(const Key('event-book-cta')),
    );
    expect(cta.onPressed, isNull);
    expect(find.text('Event completed'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  test('event type and booking button follow the event data', () {
    final tour = EventModel.fromServer(upcoming[2]);
    expect(tour.eventType, EventType.tour);
    expect(tour.canBook, isTrue);
    expect(tour.bookingCta, 'Book tour');
    final soldOut = EventModel.fromServer({...upcoming[0], 'available_seats': 0});
    expect(soldOut.canBook, isFalse);
    expect(soldOut.bookingCta, 'Sold out');

    final closed = EventModel.fromServer({
      ...upcoming[0],
      'booking_closes_at': DateTime.now().subtract(const Duration(minutes: 5)).toUtc().toIso8601String(),
    });
    expect(closed.canBook, isFalse);
    expect(closed.statusLabel, 'Booking closed');

    final later = EventModel.fromServer({
      ...upcoming[0],
      'booking_opens_at': DateTime.now().add(const Duration(days: 1)).toUtc().toIso8601String(),
    });
    expect(later.canBook, isFalse);
    expect(later.bookingCta, startsWith('Booking opens'));

    final cancelled = EventModel.fromServer({...upcoming[2], 'status': 'cancelled'});
    expect(cancelled.canBook, isFalse);
    expect(cancelled.bookingCta, 'Event cancelled');

    final withDetails = EventModel.fromServer({
      ...upcoming[2],
      'destination': 'Saputara',
      'itinerary': 'Day 1: lake',
      'latitude': 20.57,
      'longitude': 73.75,
    });
    expect(withDetails.destination, 'Saputara');
    expect(withDetails.latitude, 20.57);
  });
}
