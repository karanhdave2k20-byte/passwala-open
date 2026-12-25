// Rider accounts: the sign-up form, and that a rider sees only the rider app.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:passwala_vendor/core/api/vendor_api.dart';
import 'package:passwala_vendor/core/i18n/app_i18n.dart' as i;
import 'package:passwala_vendor/core/state/vendor_account.dart';
import 'package:passwala_vendor/core/state/vendor_sync.dart';
import 'package:passwala_vendor/core/theme/vendor_theme.dart';
import 'package:passwala_vendor/core/utils/id_validators.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:passwala_vendor/features/authentication/presentation/screens/vendor_otp_screen.dart';
import 'package:passwala_vendor/features/dashboard/presentation/screens/vendor_main_dashboard_screen.dart';
import 'package:passwala_vendor/features/rider/presentation/screens/rider_home_screen.dart';
import 'package:passwala_vendor/features/rider/presentation/screens/rider_plans_screen.dart';
import 'package:passwala_vendor/features/rider/presentation/screens/rider_registration_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _aadhaar() {
  for (var d = 0; d <= 9; d++) {
    if (IdValidators.verhoeffValid('23456789012$d')) return '23456789012$d';
  }
  throw StateError('none');
}

Map<String, dynamic> _rider({bool online = false, String state = 'approved'}) =>
    {
      'id': 'r1',
      'phone': '9811100001',
      'name': 'Ravi Rider',
      'businessName': 'Ravi Rider',
      'vendorType': 'rider',
      'licenceNumber': 'GJ0120200012345',
      'address': {'addressLine': '12 Ashram Road', 'city': 'Ahmedabad'},
      'status': 'active',
      'profile': {'percent': 100, 'missing': []},
      'approval': {'state': state, 'autoApproveMinutes': 30},
      'rider': {
        'vehicleType': 'bike',
        'vehicleNumber': 'GJ01AB1234',
        'online': online,
      },
    };

class _OffGps extends GeolocatorPlatform with MockPlatformInterfaceMixin {
  @override
  Future<bool> isLocationServiceEnabled() async => false;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.denied;
}

Map<String, dynamic> _ride(String status) => {
  'id': 'ride-1',
  'reference': 'RD-TEST01',
  'status': status,
  'vehicleType': 'bike',
  'pickup': {'address': 'Law Garden, Ahmedabad', 'lat': 23.0258, 'lng': 72.556},
  'drop': {'address': 'Airport, Ahmedabad', 'lat': 23.0772, 'lng': 72.6347},
  'distanceKm': 10.4,
  'fare': 120,
  'pickupDistanceKm': 1.2,
  'passenger': {'name': 'Meena Shah', 'phone': '9898989898', 'forOther': true},
  'customer': {'name': 'Asha Patel', 'phone': '9876543210'},
};

class _Server {
  final requests = <http.Request>[];
  Map<String, dynamic>? sentRegistration;
  bool online = false;
  bool planRequested = false;
  Map<String, dynamic>? lastPlanBody;

  /// An open request a customer made (shown to the online rider).
  Map<String, dynamic>? open;
  String? activeStatus; // null = no active ride
  String? lastOtp;
  final completed = <Map<String, dynamic>>[];

  late final client = MockClient((req) async {
    requests.add(req);
    final path = req.url.path.replaceFirst(RegExp(r'^/api/vendor'), '');
    final body = req.body.isEmpty ? <String, dynamic>{} : jsonDecode(req.body);
    Map<String, dynamic> out = {};
    var status = 200;
    switch ('${req.method} $path') {
      case 'POST /auth/send-otp':
        sentRegistration = body['registration'] as Map<String, dynamic>?;
        out = {'message': 'OTP sent'};
      case 'POST /auth/verify-otp':
        out = {
          'token': 't',
          'isNewVendor': true,
          'vendor': _rider(online: online),
        };
      case 'POST /rider/online':
        online = body['online'] == true;
        out = {'vendor': _rider(online: online)};
      case 'GET /rider/me':
        out = {
          'stats': {
            'todayTrips': completed.length,
            'todayEarnings': completed.length * 120,
            'totalTrips': completed.length,
            'totalEarnings': completed.length * 120,
          },
        };
      case 'GET /rider/requests':
        out = {'requests': online && open != null && activeStatus == null ? [open] : []};
      case 'GET /rider/active':
        out = {'ride': activeStatus == null ? null : _ride(activeStatus!)};
      case 'POST /rider/rides/ride-1/accept':
        activeStatus = 'accepted';
        open = null;
        out = {'ride': _ride('accepted')};
      case 'POST /rider/rides/ride-1/status':
        final next = body['status'] as String;
        if (next == 'started' && body['otp'] != '4821') {
          status = 400;
          out = {'error': 'The code is wrong. Ask the customer for the 4 digit code.'};
        } else {
          lastOtp = body['otp'] as String?;
          activeStatus = next == 'completed' ? null : next;
          if (next == 'completed') completed.add(_ride('completed'));
          out = {'ride': _ride(next)};
        }
      case 'GET /rider/trips':
        out = {'trips': completed};
      case 'GET /rider/plans':
        out = {
          'plans': [
            {'id': 'p1', 'name': 'Pay per ride', 'description': 'No joining fee.', 'price': 0, 'duration_days': 1, 'commission_percent': 20, 'perks': ['Start any time']},
            {'id': 'p2', 'name': 'Monthly Pass', 'description': 'A month of rides.', 'price': 799, 'duration_days': 30, 'commission_percent': 5, 'perks': ['Valid for 30 days', 'Priority support']},
          ],
          'current': {'active': null, 'waiting': planRequested ? {'plan': {'id': 'p2', 'name': 'Monthly Pass'}} : null},
          'payTo': {'upiId': 'passwala@upi', 'name': 'Passwala'},
        };
      case 'POST /rider/plan':
        planRequested = true;
        lastPlanBody = body as Map<String, dynamic>;
        out = {'id': 's1'};
        status = 201;
    }
    return http.Response(
      jsonEncode(out),
      status,
      headers: {'content-type': 'application/json'},
    );
  });
}

Future<void> _type(WidgetTester t, String key, String text) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.enterText(f, text);
  await t.pump();
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  late _Server server;

  setUp(() {
    GeolocatorPlatform.instance = _OffGps();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    server = _Server();
    VendorApi.instance.client = server.client;
  });
  tearDown(() => VendorApi.instance.clearSession());

  test('bank checks', () {
    expect(BankValidators.account('123456789012'), isNull);
    expect(BankValidators.account('12345'), isNotNull);
    expect(BankValidators.account('11111111111'), isNotNull);
    expect(BankValidators.account('12AB56789012'), isNotNull);
    expect(BankValidators.ifsc('sbin0001234'), isNull);
    expect(BankValidators.ifsc('SBIN1001234'), isNotNull);
    expect(BankValidators.ifsc('BAD'), isNotNull);
    expect(BankValidators.optionalUpi(''), isNull);
    expect(BankValidators.optionalUpi('ravi@sbi'), isNull);
    expect(BankValidators.optionalUpi('not a upi'), isNotNull);
    expect(BankValidators.holder('R'), isNotNull);
    expect(BankValidators.holder('Ravi Kumar'), isNull);
  });

  test('vehicle number and licence checks', () {
    expect(RiderValidators.vehicleNumber('GJ01AB1234'), isNull);
    expect(RiderValidators.vehicleNumber('gj 01 ab 1234'), isNull);
    expect(RiderValidators.vehicleNumber('MH12DE1433'), isNull);
    expect(RiderValidators.vehicleNumber('1234'), isNotNull);
    expect(RiderValidators.vehicleNumber(''), isNotNull);
    expect(RiderValidators.drivingLicence('GJ0120200012345'), isNull);
    expect(RiderValidators.drivingLicence('ABCDEFGH'), isNotNull); // no digit
    expect(RiderValidators.drivingLicence('GJ01'), isNotNull);
    expect(RiderValidators.drivingLicence(''), isNotNull);
  });

  testWidgets('rider sign-up sends rider details, then opens the rider app', (
    t,
  ) async {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: VendorTheme.lightTheme,
        home: const RiderRegistrationScreen(),
      ),
    );
    await t.pump();

    await _type(t, 'rider-name', 'Ravi Rider');
    await _type(t, 'rider-mobile', '9811100001');
    await _type(t, 'rider-vehicle-number', 'BADPLATE');
    await _type(t, 'rider-licence', 'GJ0120200012345');
    await _type(t, 'bank-holder', 'Ravi Rider');
    await _type(t, 'bank-account', '123456789012');
    await _type(t, 'bank-confirm', '123456789013');
    await _type(t, 'bank-ifsc', 'sbin0001234');
    await _type(t, 'rider-aadhaar', _aadhaar());
    await _type(t, 'rider-address', '12 Ashram Road');
    await _type(t, 'rider-city', 'Ahmedabad');
    await _type(t, 'rider-pincode', '380009');
    await t.ensureVisible(find.byKey(const Key('rider-agree')));
    await t.tap(find.byKey(const Key('rider-agree')));
    await t.pump();
    await t.tap(find.text('Create rider account'));
    await t.pump();
    // A bad plate and two different account numbers stop it before anything is sent.
    expect(find.text('The two account numbers are not the same'), findsOneWidget);
    expect(find.text('Enter a valid number, for example GJ01AB1234'),
        findsOneWidget);
    expect(server.requests, isEmpty);

    await _type(t, 'rider-vehicle-number', 'GJ01AB1234');
    await _type(t, 'bank-confirm', '123456789012');
    await t.ensureVisible(find.byKey(const Key('rider-vehicle-car')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('rider-vehicle-car')));
    await t.pump();
    await t.tap(find.text('Create rider account'));
    await t.pumpAndSettle();
    expect(find.byType(VendorOtpScreen), findsOneWidget);
    final reg = server.sentRegistration!;
    expect(reg['vendorType'], 'rider');
    expect(reg['vehicleType'], 'car');
    expect(reg['vehicleNumber'], 'GJ01AB1234');
    expect(reg['licenceNumber'], 'GJ0120200012345');
    expect(reg['aadhaarNumber'], _aadhaar());
    expect(reg['bank'], {
      'holderName': 'Ravi Rider',
      'accountNumber': '123456789012',
      'ifsc': 'SBIN0001234',
      'bankName': '',
      'upiId': '',
    });
    expect(reg.containsKey('businessName'), isFalse);
    expect(reg.containsKey('gstNumber'), isFalse);

    final boxes = find.byType(TextField);
    for (var i = 0; i < 6; i++) {
      await t.enterText(boxes.at(i), '${i + 1}');
    }
    await t.tap(find.text('Verify'));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(RiderHomeScreen), findsOneWidget);
    expect(find.byType(VendorMainDashboardScreen), findsNothing);
    expect(find.text('You are offline'), findsOneWidget);
    expect(find.textContaining('GJ01AB1234'), findsWidgets);

    // Go online: the server is told, and the screen looks for rides.
    await t.tap(find.byKey(const Key('rider-go-online')));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    expect(server.online, isTrue);
    expect(find.byKey(const Key('rider-looking')), findsOneWidget);

    // A customer books: the request appears on the next check.
    server.open = {..._ride('requested'), 'passenger': null};
    await t.pump(RiderHomeScreen.pollEvery);
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('request-ride-1')), findsOneWidget);
    expect(find.text('₹120'), findsWidgets);
    expect(find.textContaining('Law Garden'), findsOneWidget);
    expect(find.textContaining('1.2 km away'), findsOneWidget);

    // Accept: the ride is now the rider's, with the person who will ride.
    await t.tap(find.byKey(const Key('accept-ride-1')));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Go to the pickup'), findsOneWidget);
    expect(find.textContaining('Meena Shah'), findsWidgets);
    expect(find.textContaining('+91 9898989898'), findsOneWidget);
    await t.tap(find.byKey(const Key('rider-arrived')));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Waiting for the customer'), findsOneWidget);

    // Wrong code: refused, stays on the same step. Right code: trip starts.
    await t.enterText(find.byKey(const Key('rider-otp')), '1111');
    await t.tap(find.byKey(const Key('rider-start')));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('rider-error')), findsOneWidget);
    expect(find.text('Waiting for the customer'), findsOneWidget);
    await t.enterText(find.byKey(const Key('rider-otp')), '4821');
    await t.tap(find.byKey(const Key('rider-start')));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Trip in progress'), findsOneWidget);
    expect(server.lastOtp, '4821');

    // Complete: the earnings show on the top bar.
    await t.tap(find.byKey(const Key('rider-complete')));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('rider-looking')), findsOneWidget);
    expect((t.widget(find.byKey(const Key('rider-today'))) as i.Text).data, '₹120');

    // Trips and Account.
    await t.tap(find.byKey(const Key('rider-tab-trips')));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Law Garden → Airport'), findsOneWidget);
    await t.tap(find.byKey(const Key('rider-tab-account')));
    await t.pumpAndSettle();
    expect(find.text('Ravi Rider'), findsOneWidget);
    expect(find.byKey(const Key('rider-settings')), findsOneWidget);
    // No shop, service, event, order, team or wallet screens.
    for (final w in ['Orders', 'Wallet', 'Team', 'Products', 'Add a shop']) {
      expect(find.text(w), findsNothing);
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
    VendorSync.instance.reset();
  });

  testWidgets('a waiting rider account sees the wait screen, not the app', (
    t,
  ) async {
    final p = VendorProfile.fromJson(_rider(state: 'pending'));
    expect(p.isRider, isTrue);
    expect(p.isWaiting, isTrue);
    final w = vendorHomeFor(p, draftFromProfile(p));
    expect(w.runtimeType.toString(), 'VendorApprovalWaitScreen');
    final a = VendorProfile.fromJson(_rider());
    expect(vendorHomeFor(a, draftFromProfile(a)), isA<RiderHomeScreen>());
  });

  testWidgets('rider plans: choose, pay by UPI, wait for Passwala', (t) async {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(theme: VendorTheme.lightTheme, home: const RiderPlansScreen()),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('plan-Pay per ride')), findsOneWidget);
    expect(find.byKey(const Key('plan-Monthly Pass')), findsOneWidget);
    expect(find.text('₹799'), findsOneWidget);
    expect(find.textContaining('Passwala share 5%'), findsOneWidget);
    await t.tap(find.byKey(const Key('choose-Monthly Pass')));
    await t.pumpAndSettle();
    expect(find.text('passwala@upi'), findsOneWidget);
    await t.enterText(find.byKey(const Key('plan-utr')), '412345678901');
    await t.tap(find.byKey(const Key('plan-send')));
    await t.pumpAndSettle();
    expect(server.lastPlanBody, {'planId': 'p2', 'utr': '412345678901'});
    // Now a request is waiting: the screen says so and no new request can be sent.
    expect(find.byKey(const Key('plan-waiting')), findsOneWidget);
    // Only the plan that was asked for says Waiting; the others do not look approved.
    expect(find.byKey(const Key('plan-badge-Monthly Pass')), findsOneWidget);
    expect(find.byKey(const Key('plan-badge-Weekly Pass')), findsNothing);
    expect(find.text('Waiting for Passwala'), findsOneWidget);
    expect(find.text('Available after your request is answered'), findsWidgets);
  });
}
