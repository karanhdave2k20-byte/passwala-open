// Customer ride booking: place search, prices from the server, booking for
// someone else, and the trip screen. A small fake server stands in for the
// Passwala server.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:passwala/i18n/app_i18n.dart' as i;
import 'package:passwala/models/ride_models.dart';
import 'package:passwala/screens/place_search_screen.dart';
import 'package:passwala/screens/rider_screen.dart';
import 'package:passwala/screens/rider_trip_screen.dart';
import 'package:passwala/services/api_service.dart';
import 'package:passwala/services/route_service.dart';
import 'package:passwala/widgets/split_bill_sheet.dart';
import 'package:passwala/services/photon_client.dart';

class _Off extends GeolocatorPlatform with MockPlatformInterfaceMixin {
  @override
  Future<bool> isLocationServiceEnabled() async => false;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.denied;
}

Map<String, dynamic> _ride(String status, {bool forOther = false}) => {
  'id': 'ride-1',
  'reference': 'RD-TEST01',
  'status': status,
  'vehicleType': 'bike',
  'pickup': {'address': 'Law Garden, Ahmedabad', 'lat': 23.0258, 'lng': 72.556},
  'drop': {'address': 'Airport, Ahmedabad', 'lat': 23.0772, 'lng': 72.6347},
  'distanceKm': 10.4,
  'fare': 120,
  'forOther': forOther,
  'passenger': forOther ? {'name': 'Meena Shah', 'phone': '9898989898'} : null,
  'otp': status == 'accepted' ? '4821' : null,
  'rider': status == 'requested'
      ? null
      : {
          'name': 'Ravi Rider',
          'phone': '9811100001',
          'vehicleType': 'bike',
          'vehicleNumber': 'GJ01AB1234',
        },
};

class _Server {
  late HttpServer http;
  final seen = <String>[];
  Map<String, dynamic>? booked;
  String rideStatus = 'requested';

  Future<void> start() async {
    http = await HttpServer.bind('127.0.0.1', 0);
    http.listen((req) async {
      final body = await utf8.decodeStream(req);
      final path = req.uri.path.replaceFirst('/api/app', '');
      seen.add('${req.method} $path');
      Map<String, dynamic> out = {};
      var status = 200;
      switch ('${req.method} $path') {
        case 'GET /rides/active':
          out = {'ride': null};
        case 'GET /rides/quote':
          out = {
            'distanceKm': 10.4,
            'surge': {'label': 'Evening rush', 'multiplier': 1.25},
            'quotes': [
              {'vehicleType': 'bike', 'fare': 120, 'multiplier': 1.25},
              {'vehicleType': 'auto', 'fare': 160, 'multiplier': 1.25},
              {'vehicleType': 'car', 'fare': 260, 'multiplier': 1.25},
            ],
          };
        case 'GET /places/search':
          out = {
            'places': [
              {'name': 'Law Garden', 'address': 'Law Garden, Ahmedabad', 'lat': 23.0258, 'lng': 72.556},
              {'name': 'Law College', 'address': 'Law College Road, Ahmedabad', 'lat': 23.03, 'lng': 72.54},
            ],
          };
        case 'GET /places/reverse':
          out = {
            'place': {'name': 'Airport', 'address': 'Airport, Ahmedabad', 'lat': 23.0772, 'lng': 72.6347},
          };
        case 'POST /rides':
          booked = jsonDecode(body) as Map<String, dynamic>;
          out = {'ride': _ride('requested', forOther: booked!['forOther'] == true)};
          status = 201;
        case 'GET /rides/ride-1':
          out = {'ride': _ride(rideStatus)};
        case 'POST /rides/ride-1/cancel':
          out = {'ride': {..._ride('cancelled'), 'cancelReason': 'Cancelled by customer'}};
        case 'GET /me':
          out = {};
        default:
          status = 404;
          out = {'error': 'Not found'};
      }
      req.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(out));
      await req.response.close();
    });
    ApiService().setBaseUrl('http://127.0.0.1:${http.port}');
  }

  Future<void> stop() => http.close(force: true);
}

void main() {
  late _Server server;

  setUp(() async {
    PhotonClient.enabled = false;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    GeolocatorPlatform.instance = _Off();
    HttpOverrides.global = null;
    RouteService.enabled = false; // never the internet in tests
    // flutter_map keeps a tile cache in the app cache folder.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => Directory.systemTemp.path,
        );
    server = _Server();
  });

  /// Lets the app's calls to the fake server finish: the app's own waits
  /// need pumps, the network needs real time.
  Future<void> pumpFor(WidgetTester t, [int ms = 600]) async {
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 50));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    }
    await t.pump(Duration(milliseconds: ms));
  }

  testWidgets('place search: type, search, pick a place', (t) async {
    await t.runAsync(server.start);
    addTearDown(() => t.runAsync(server.stop));
    Place? picked;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              key: const Key('open'),
              onPressed: () async => picked = await Navigator.of(c).push<Place>(
                MaterialPageRoute(
                  builder: (_) => const PlaceSearchScreen(title: 'Where to?'),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const Key('open')));
    await t.pumpAndSettle();
    // Too short: nothing is asked.
    await t.enterText(find.byKey(const Key('place-search-field')), 'l');
    await t.tap(find.byKey(const Key('place-search-go')));
    await t.pump();
    expect(find.text('Type at least 2 letters.'), findsOneWidget);
    expect(server.seen.where((s) => s.contains('places/search')), isEmpty);

    await t.enterText(find.byKey(const Key('place-search-field')), 'law garden');
    await t.tap(find.byKey(const Key('place-search-go')));
    await pumpFor(t);
    expect(find.text('Law Garden'), findsOneWidget);
    expect(find.text('Law College'), findsOneWidget);
    await t.tap(find.text('Law Garden'));
    await t.pumpAndSettle();
    expect(picked?.lat, 23.0258);
    // It is remembered for next time.
    expect((await RecentPlaces.load()).first.name, 'Law Garden');
  });

  testWidgets('book a ride: server prices, someone else, trip screen', (t) async {
    await t.runAsync(server.start);
    addTearDown(() => t.runAsync(server.stop));
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: RiderScreen()));
    await pumpFor(t);
    expect(find.text('Where to?'), findsWidgets);

    // Pickup is chosen on the map (no GPS in tests), then the drop.
    final map = t.getRect(find.byKey(const Key('rider-map')));
    await t.longPressAt(map.center - const Offset(60, 0));
    await pumpFor(t);
    await t.tapAt(map.center + const Offset(60, 0));
    await pumpFor(t, 900);
    await pumpFor(t, 300);
    expect(server.seen, contains('GET /rides/quote'));
    // Fares are the server's, and the busy-time note shows.
    expect(find.byKey(const Key('rider-surge')), findsOneWidget);
    expect(
      (t.widget(find.byKey(const Key('rider-fare-bike'))) as i.Text).data,
      '₹120',
    );
    expect(
      (t.widget(find.byKey(const Key('rider-fare-car'))) as i.Text).data,
      '₹260',
    );
    // No Split Bill on the ride screen.
    expect(find.byKey(const Key('split-bill-button')), findsNothing);

    await t.tap(find.byKey(const Key('rider-vehicle-auto')));
    await t.pump();
    expect(find.text('Book Auto · ₹160'), findsOneWidget);

    // Booking for someone else needs their name and a real number.
    await t.ensureVisible(find.byKey(const Key('rider-for-other')));
    await t.tap(find.byKey(const Key('rider-for-other')));
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('rider-book')));
    await t.tap(find.byKey(const Key('rider-book')));
    await pumpFor(t, 200);
    expect(find.byKey(const Key('rider-message')), findsOneWidget);
    expect(server.booked, isNull);
    await t.enterText(find.byKey(const Key('rider-passenger-name')), 'Meena Shah');
    await t.enterText(find.byKey(const Key('rider-passenger-phone')), '9898989898');
    await t.ensureVisible(find.byKey(const Key('rider-book')));
    await t.tap(find.byKey(const Key('rider-book')));
    await pumpFor(t, 900);
    await pumpFor(t, 600);

    final b = server.booked!;
    expect(b['vehicleType'], 'auto');
    expect(b['forOther'], true);
    expect(b['passenger'], {'name': 'Meena Shah', 'phone': '9898989898'});
    expect((b['pickup'] as Map)['lat'], isA<double>());
    expect(b.containsKey('fare'), isFalse); // the app never sends a price
    expect(find.byType(RiderTripScreen), findsOneWidget);
    expect(find.text('Finding a rider...'), findsOneWidget);
    expect(find.byKey(const Key('trip-passenger')), findsOneWidget);

    // The rider takes it: the trip screen shows the rider and the code.
    server.rideStatus = 'accepted';
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pump(RiderTripScreen.pollEvery);
    await pumpFor(t, 300);
    expect(find.text('Your rider is on the way'), findsOneWidget);
    expect(find.text('Ravi Rider'), findsOneWidget);
    expect(find.byKey(const Key('trip-otp')), findsOneWidget);
    expect((t.widget(find.byKey(const Key('trip-otp'))) as i.Text).data, '4821');

    // Cancel it.
    await t.ensureVisible(find.byKey(const Key('trip-cancel')));
    await t.tap(find.byKey(const Key('trip-cancel')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('trip-cancel-yes')));
    await pumpFor(t, 400);
    expect(find.text('Ride cancelled'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('split bill message carries the payer and Passwala Pay', (t) async {
    await t.runAsync(server.start);
    addTearDown(() => t.runAsync(server.stop));
    SharedPreferences.setMockInitialValues({
      'currentUser': jsonEncode({'name': 'Asha Patel', 'phone': '9876543210'}),
    });
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    String? shared;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SplitBillButton(
            amount: 900,
            title: 'Garba night',
            onShare: (m) => shared = m,
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const Key('split-bill-button')));
    await pumpFor(t);
    await t.tap(find.byKey(const Key('split-plus')));
    await t.pump();
    await t.enterText(find.byKey(const Key('split-upi')), 'asha@okaxis');
    await t.ensureVisible(find.byKey(const Key('split-share')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('split-share')));
    await t.pump();
    expect(shared, contains('Split Bill · Garba night'));
    expect(shared, contains('Each person pays: ₹300'));
    expect(shared, contains('Asha Patel'));
    expect(shared, contains('+91 9876543210'));
    expect(shared, contains('Passwala Pay'));
    expect(shared, contains('Send money'));
  });

  for (final status in ['requested', 'accepted', 'arrived', 'started', 'completed', 'cancelled']) {
    for (final size in const [Size(320, 568), Size(360, 640)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('trip screen fits: $status ${size.width.toInt()} x$scale', (t) async {
          t.view.physicalSize = size * 2;
          t.view.devicePixelRatio = 2;
          addTearDown(t.view.reset);
          final json = _ride(status, forOther: true);
          json['pickup'] = {
            'address': 'A very long pickup address near Law Garden, Ellisbridge, Ahmedabad, Gujarat 380006',
            'lat': 23.0258,
            'lng': 72.556,
          };
          await t.pumpWidget(
            MaterialApp(
              builder: (c, child) => MediaQuery.withClampedTextScaling(
                minScaleFactor: scale,
                maxScaleFactor: scale,
                child: child!,
              ),
              home: RiderTripScreen(ride: Ride.fromJson(json)),
            ),
          );
          await t.pump(const Duration(milliseconds: 300));
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 10));
        });
      }
    }
  }
}
