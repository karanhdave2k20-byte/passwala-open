// The footer must not move, fade or cut the page while the vendor changes tabs.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:passwala_vendor/core/api/vendor_api.dart';
import 'package:passwala_vendor/core/state/vendor_account.dart';
import 'package:passwala_vendor/core/theme/vendor_theme.dart';
import 'package:passwala_vendor/features/account/data/vendor_account_store.dart';
import 'package:passwala_vendor/features/dashboard/presentation/screens/vendor_main_dashboard_screen.dart';
import 'package:passwala_vendor/features/dashboard/presentation/widgets/vendor_bottom_navigation.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the footer stays still on every frame of a tab change', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    VendorApi.instance.client = MockClient((req) async {
      if (!req.url.path.endsWith('/auth/verify-otp')) {
        return http.Response('{"success":false,"message":"no"}', 404);
      }
      return http.Response(
        jsonEncode({
          'success': true,
          'token': 't',
          'vendor': {
            'id': 'a', 'phone': '9000000001', 'name': 'Test Owner',
            'businessName': 'Sunrise', 'vendorType': 'service', 'status': 'active',
            'profile': {'percent': 100, 'missing': []},
            'approval': {'state': 'approved'},
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    await t.runAsync(() => VendorApi.instance.verifyOtp('9000000001', '424242'));
    VendorAccountStore.instance.updateDraft(
      draftFromProfile(VendorApi.instance.profile!),
    );
    await t.pumpWidget(
      MaterialApp(
        theme: VendorTheme.lightTheme,
        home: VendorMainDashboardScreen(
          draft: VendorAccountStore.instance.activeDraft,
        ),
      ),
    );
    await t.pump(const Duration(seconds: 1));

    // Every bar on screen, with how solid it is after all fades above it.
    List<(Rect, double)> bars() => [
      for (final e in find.byType(PassPillNav).evaluate())
        (
          t.getRect(find.byElementPredicate((x) => x == e)),
          () {
            var o = 1.0;
            e.visitAncestorElements((a) {
              final w = a.widget;
              if (w is FadeTransition) o *= w.opacity.value;
              if (w is Opacity) o *= w.opacity;
              return true;
            });
            return o;
          }(),
        ),
    ];

    final still = bars().single.$1;
    for (final tab in ['Business', 'Pay', 'Activity', 'Profile', 'Pay', 'Home']) {
      await t.tap(
        find.descendant(of: find.byType(PassPillNav), matching: find.text(tab)).last,
      );
      for (var f = 0; f < 40; f++) {
        await t.pump(const Duration(milliseconds: 16));
        final now = bars();
        expect(now.map((b) => b.$1).toSet(), {still}, reason: '$tab, frame $f: moved');
        expect(
          now.any((b) => b.$2 > 0.99),
          isTrue,
          reason: '$tab, frame $f: faded ${now.map((b) => b.$2)}',
        );
      }
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
    await t.runAsync(VendorApi.instance.clearSession);
    await t.pump(const Duration(seconds: 1));
  });
}
