// The rider app on small and large phones at big font sizes: nothing may overflow.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:passwala_vendor/core/api/vendor_api.dart';
import 'package:passwala_vendor/core/theme/vendor_theme.dart';
import 'package:passwala_vendor/features/rider/presentation/screens/rider_home_screen.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OffGps extends GeolocatorPlatform with MockPlatformInterfaceMixin {
  @override
  Future<bool> isLocationServiceEnabled() async => false;
}

Map<String, dynamic> _ride(String status) => {
  'id': 'ride-1',
  'reference': 'RD-TEST01',
  'status': status,
  'vehicleType': 'bike',
  'pickup': {
    'address': 'A very long pickup address near Law Garden, Ellisbridge, Ahmedabad, Gujarat 380006',
    'lat': 23.0258,
    'lng': 72.556,
  },
  'drop': {
    'address': 'Sardar Vallabhbhai Patel International Airport, Hansol, Ahmedabad, Gujarat',
    'lat': 23.0772,
    'lng': 72.6347,
  },
  'distanceKm': 10.4,
  'fare': 12480,
  'fareNote': 'Evening rush x1.25',
  'pickupDistanceKm': 1.2,
  'passenger': {'name': 'Meena Shah', 'phone': '9898989898', 'forOther': true},
  'customer': {'name': 'Asha Patel', 'phone': '9876543210'},
};

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  for (final state in ['offline', 'looking', 'accepted', 'arrived', 'started']) {
    for (final size in const [Size(320, 568), Size(360, 640), Size(412, 915)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('rider $state ${size.width.toInt()} x$scale', (t) async {
          SharedPreferences.setMockInitialValues({});
          FlutterSecureStorage.setMockInitialValues({});
          GeolocatorPlatform.instance = _OffGps();
          final online = state != 'offline';
          VendorApi.instance.client = MockClient((req) async {
            final path = req.url.path.replaceFirst(RegExp(r'^/api/vendor'), '');
            Map<String, dynamic> out = {};
            switch ('${req.method} $path') {
              case 'POST /auth/verify-otp':
                out = {
                  'token': 't',
                  'vendor': {
                    'id': 'r1', 'phone': '9811100001', 'name': 'Ravi Kumar Rider',
                    'businessName': 'Ravi', 'vendorType': 'rider', 'status': 'active',
                    'profile': {'percent': 100, 'missing': []},
                    'approval': {'state': 'approved'},
                    'rider': {'vehicleType': 'bike', 'vehicleNumber': 'GJ01AB1234', 'online': online},
                  },
                };
              case 'GET /rider/me':
                out = {'stats': {'todayTrips': 3, 'todayEarnings': 12480, 'totalTrips': 30, 'totalEarnings': 123456}};
              case 'GET /rider/requests':
                out = {'requests': state == 'looking' ? [_ride('requested'), _ride('requested')..['id'] = 'ride-2'] : []};
              case 'GET /rider/active':
                out = {'ride': ['accepted', 'arrived', 'started'].contains(state) ? _ride(state) : null};
              case 'GET /rider/trips':
                out = {'trips': []};
            }
            return http.Response(jsonEncode(out), 200, headers: {'content-type': 'application/json'});
          });
          await VendorApi.instance.verifyOtp('9811100001', '123456');
          t.view.physicalSize = size * 2;
          t.view.devicePixelRatio = 2;
          addTearDown(t.view.reset);
          await t.pumpWidget(
            MaterialApp(
              theme: VendorTheme.lightTheme,
              builder: (c, child) => MediaQuery.withClampedTextScaling(
                minScaleFactor: scale,
                maxScaleFactor: scale,
                child: child!,
              ),
              home: const RiderHomeScreen(),
            ),
          );
          await t.pump(const Duration(milliseconds: 100));
          await t.pump(RiderHomeScreen.pollEvery);
          await t.pump(const Duration(milliseconds: 100));
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 10));
          await VendorApi.instance.clearSession();
        });
      }
    }
  }
}
