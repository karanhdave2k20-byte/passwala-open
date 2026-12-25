// Home, Explore, Rider and Profile in each language on small and large phones,
// at large font sizes: nothing may overflow.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:passwala/i18n/app_i18n.dart' as i;
import 'package:passwala/i18n/language_store.dart';
import 'package:passwala/screens/explore_screen.dart';
import 'package:passwala/screens/home_screen.dart';
import 'package:passwala/screens/rider_screen.dart';
import 'package:passwala/widgets/split_bill_sheet.dart';

class _Off extends GeolocatorPlatform with MockPlatformInterfaceMixin {
  @override
  Future<bool> isLocationServiceEnabled() async => false;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.denied;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true});
    FlutterSecureStorage.setMockInitialValues({});
    GeolocatorPlatform.instance = _Off();
  });

  final screens = <String, Widget Function()>{
    'home': () => const HomeScreen(),
    'explore': () => const ExploreScreen(),
    'rider': () => const RiderScreen(),
    'split': () => const SplitBillButton(amount: 1250),
  };

  for (final lang in AppLanguage.values) {
    for (final size in const [Size(320, 568), Size(360, 640), Size(412, 915)]) {
      for (final scale in const [1.0, 1.3]) {
        for (final e in screens.entries) {
          testWidgets('${e.key} ${lang.code} ${size.width.toInt()} x$scale', (
            t,
          ) async {
            await LanguageStore.instance.set(lang);
            t.view.physicalSize = size * 2;
            t.view.devicePixelRatio = 2;
            addTearDown(t.view.reset);
            await t.pumpWidget(
              MaterialApp(
                builder: (context, c) => i.LanguageScope(
                  language: lang,
                  child: MediaQuery.withClampedTextScaling(
                    minScaleFactor: scale,
                    maxScaleFactor: scale,
                    child: c!,
                  ),
                ),
                home: e.key == 'split'
                    ? Scaffold(body: Center(child: e.value()))
                    : e.value(),
              ),
            );
            await t.pump(const Duration(milliseconds: 600));
            expect(t.takeException(), isNull);
            await t.pumpWidget(const SizedBox());
            await t.pump(const Duration(seconds: 75));
          });
        }
      }
    }
  }
}
