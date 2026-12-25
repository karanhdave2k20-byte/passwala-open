// The footer stays on every page a vendor opens from Home, the Pay tab shows
// the server's money, and a new business starts with the address already known.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:passwala_vendor/core/api/vendor_api.dart';
import 'package:passwala_vendor/core/state/vendor_account.dart';
import 'package:passwala_vendor/core/state/vendor_sync.dart';
import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:passwala_vendor/core/theme/vendor_theme.dart';
import 'package:passwala_vendor/core/widgets/app_text_scale.dart';
import 'package:passwala_vendor/features/account/data/vendor_account_store.dart';
import 'package:passwala_vendor/features/account/presentation/screens/vendor_account_screen.dart';
import 'package:passwala_vendor/features/account/presentation/screens/vendor_edit_profile_screen.dart';
import 'package:passwala_vendor/features/accounts/presentation/screens/vendor_add_business_screen.dart';
import 'package:passwala_vendor/features/appointments/presentation/screens/vendor_appointments_screen.dart';
import 'package:passwala_vendor/features/attendees/presentation/screens/vendor_attendee_checkin_screen.dart';
import 'package:passwala_vendor/features/attendees/presentation/screens/vendor_attendees_screen.dart';
import 'package:passwala_vendor/features/communications/presentation/screens/vendor_notification_center_screen.dart';
import 'package:passwala_vendor/features/communications/presentation/screens/vendor_notification_preferences_screen.dart';
import 'package:passwala_vendor/features/dashboard/presentation/screens/vendor_activity_screen.dart';
import 'package:passwala_vendor/features/dashboard/presentation/screens/vendor_event_dashboard_screen.dart';
import 'package:passwala_vendor/features/dashboard/presentation/screens/vendor_main_dashboard_screen.dart';
import 'package:passwala_vendor/features/dashboard/presentation/screens/vendor_service_dashboard_screen.dart';
import 'package:passwala_vendor/features/dashboard/presentation/screens/vendor_shop_dashboard_screen.dart';
import 'package:passwala_vendor/features/dashboard/presentation/widgets/vendor_bottom_navigation.dart';
import 'package:passwala_vendor/features/events/presentation/screens/vendor_create_event_screen.dart';
import 'package:passwala_vendor/features/events/presentation/screens/vendor_events_screen.dart';
import 'package:passwala_vendor/features/events/presentation/screens/vendor_ticket_categories_screen.dart';
import 'package:passwala_vendor/features/finance/presentation/screens/vendor_earnings_screen.dart';
import 'package:passwala_vendor/features/finance/presentation/screens/vendor_payout_details_screen.dart';
import 'package:passwala_vendor/features/finance/presentation/screens/vendor_transactions_screen.dart';
import 'package:passwala_vendor/features/inventory/presentation/screens/vendor_inventory_pricing_screen.dart';
import 'package:passwala_vendor/features/inventory/presentation/screens/vendor_inventory_screen.dart';
import 'package:passwala_vendor/features/inventory/presentation/screens/vendor_stock_adjustment_screen.dart';
import 'package:passwala_vendor/features/inventory/presentation/screens/vendor_stock_alerts_screen.dart';
import 'package:passwala_vendor/features/orders/presentation/screens/vendor_orders_screen.dart';
import 'package:passwala_vendor/features/product_catalog/presentation/screens/vendor_add_product_screen.dart';
import 'package:passwala_vendor/features/product_catalog/presentation/screens/vendor_product_catalog_screen.dart';
import 'package:passwala_vendor/features/services/presentation/screens/vendor_add_service_screen.dart';
import 'package:passwala_vendor/features/services/presentation/screens/vendor_service_availability_screen.dart';
import 'package:passwala_vendor/features/services/presentation/screens/vendor_service_catalog_screen.dart';
import 'package:passwala_vendor/features/services/presentation/screens/vendor_service_pricing_screen.dart';
import 'package:passwala_vendor/features/settings/presentation/screens/vendor_app_settings_screen.dart';
import 'package:passwala_vendor/features/settings/presentation/screens/vendor_delete_account_screen.dart';
import 'package:passwala_vendor/features/settings/presentation/screens/vendor_security_privacy_screen.dart';
import 'package:passwala_vendor/features/shop_setup/vendor_shop_setup_screen.dart';
import 'package:passwala_vendor/features/support/presentation/screens/vendor_help_center_screen.dart';
import 'package:passwala_vendor/features/team/presentation/screens/vendor_team_members_screen.dart';
import 'package:passwala_vendor/features/ticket_orders/presentation/screens/vendor_ticket_orders_screen.dart';
import 'package:passwala_vendor/features/ticket_orders/presentation/screens/vendor_ticket_scan_screen.dart';
import 'package:passwala_vendor/features/tours/presentation/screens/vendor_tour_form_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shots = String.fromEnvironment('SHOTS_DIR');
const _dark = bool.fromEnvironment('DARK');

Map<String, dynamic> _vendor(String type) => {
  'id': 'a',
  'phone': '9000000001',
  'name': 'Test Owner',
  'businessName': 'Sunrise Events',
  'vendorType': type,
  'status': 'active',
  'address': {
    'addressLine': '12, Test Road',
    'city': 'Surat',
    'state': 'Gujarat',
    'pincode': '395007',
  },
  'profile': {'percent': 100, 'missing': []},
  'approval': {'state': 'approved'},
};

Map<String, dynamic>? _added;

Future<void> _login(WidgetTester t, [String type = 'event']) async {
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({});
  VendorApi.instance.client = MockClient((req) async {
    final path = req.url.path;
    http.Response json(Object o) => http.Response(
      jsonEncode(o),
      200,
      headers: {'content-type': 'application/json'},
    );
    if (path.endsWith('/auth/verify-otp')) {
      return json({'success': true, 'token': 't', 'vendor': _vendor(type)});
    }
    if (path.endsWith('/wallet')) {
      return json({
        'success': true,
        'balance': 1240.5,
        'minPayout': 100,
        'transactions': [
          {
            'id': 's1', 'type': 'sale', 'amount': 1540.5,
            'created_at': '2026-12-20T10:00:00Z',
            'booking': {'reference': 'TK-1001', 'kind': 'event'},
          },
        ],
        'payouts': [
          {
            'id': 'p1', 'reference': 'PO-1', 'amount': 300, 'upi_id': 'test@bank',
            'status': 'requested', 'created_at': '2026-12-21T10:00:00Z',
          },
        ],
      });
    }
    if (path.endsWith('/accounts') && req.method == 'POST') {
      _added = jsonDecode(req.body) as Map<String, dynamic>;
    }
    return http.Response('{"success":false,"message":"no"}', 404);
  });
  await t.runAsync(() => VendorApi.instance.verifyOtp('9000000001', '424242'));
  VendorAccountStore.instance.updateDraft(
    draftFromProfile(VendorApi.instance.profile!),
  );
  await t.runAsync(VendorSync.instance.reloadWallet);
}

final _key = GlobalKey();

Widget _app(Widget home, {double scale = 1}) => RepaintBoundary(
  key: _key,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: VendorTheme.lightTheme,
    builder: (c, child) => clampTextScale(
      c,
      MediaQuery(
        data: MediaQuery.of(c).copyWith(
          textScaler: TextScaler.linear(scale),
          padding: const EdgeInsets.only(top: 28, bottom: 16),
        ),
        child: child!,
      ),
    ),
    home: home,
  ),
);

Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
  await t.runAsync(VendorApi.instance.clearSession);
  await t.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() => PassTheme.dark = _dark);

  final d = VendorAccountStore.instance;
  final pages = <String, Widget Function()>{
    'home': () => VendorMainDashboardScreen(draft: d.activeDraft),
    'event_hub': () => VendorEventDashboardScreen(draft: d.activeDraft),
    'shop_hub': () => VendorShopDashboardScreen(draft: d.activeDraft),
    'service_hub': () => VendorServiceDashboardScreen(draft: d.activeDraft),
    'pay': () => const VendorEarningsScreen(),
    'payment': () => const VendorPayoutDetailsScreen(transactionId: 's1'),
    'payments': () => const VendorTransactionsScreen(),
    'activity': () => VendorActivityScreen(draft: d.activeDraft),
    'account': () => VendorAccountScreen(draft: d.activeDraft),
    'edit_profile': () => VendorEditProfileScreen(draft: d.activeDraft),
    'add_business': () => const VendorAddBusinessScreen(),
    'appointments': () => const VendorAppointmentsScreen(),
    'attendees': () => const VendorAttendeesScreen(),
    'checkin': () => const VendorAttendeeCheckinScreen(),
    'notifications': () => const VendorNotificationCenterScreen(),
    'notification_settings': () => const VendorNotificationPreferencesScreen(),
    'create_event': () => VendorCreateEventScreen(draft: d.activeDraft),
    'events': () => const VendorEventsScreen(),
    'ticket_types': () => const VendorTicketCategoriesScreen(),
    'stock': () => const VendorInventoryScreen(),
    'stock_change': () => const VendorStockAdjustmentScreen(),
    'stock_alerts': () => const VendorStockAlertsScreen(),
    'prices': () => const VendorInventoryPricingScreen(),
    'orders': () => VendorOrdersScreen(draft: d.activeDraft),
    'products': () => VendorProductCatalogScreen(draft: d.activeDraft),
    'add_product': () => VendorAddProductScreen(draft: d.activeDraft),
    'services': () => const VendorServiceCatalogScreen(),
    'add_service': () => VendorAddServiceScreen(draft: d.activeDraft),
    'service_prices': () => const VendorServicePricingScreen(),
    'service_times': () => const VendorServiceAvailabilityScreen(),
    'settings': () => const VendorAppSettingsScreen(),
    'security': () => const VendorSecurityPrivacyScreen(),
    'delete_account': () => const VendorDeleteAccountScreen(),
    'shop_setup': () => const VendorShopSetupScreen(),
    'help': () => const VendorHelpCenterScreen(),
    'team': () => const VendorTeamMembersScreen(),
    'ticket_orders': () => const VendorTicketOrdersScreen(),
    'scan': () => const VendorTicketScanScreen(),
    'tour_form': () => const VendorTourFormScreen(),
  };

  for (final e in pages.entries) {
    testWidgets('footer stays and fits: ${e.key}', (t) async {
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await _login(t);
      for (final (size, scale) in const [
        (Size(320, 640), 1.6),
        (Size(360, 800), 1.0),
      ]) {
        t.view.physicalSize = size * 2;
        final cut = <String>[];
        final old = FlutterError.onError;
        FlutterError.onError = (x) {
          if (x.exception is MissingPluginException) return; // camera
          final at = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch('$x');
          cut.add('${x.exceptionAsString().split('\n').first} ${at?[0]}');
        };
        await t.pumpWidget(_app(e.value(), scale: scale));
        await t.pump(const Duration(milliseconds: 700));
        await t.pump(const Duration(milliseconds: 700));
        FlutterError.onError = old;
        expect(cut, isEmpty, reason: '$size, text x$scale');
        final nav = find.byType(VendorBottomNavigation);
        expect(nav, findsOneWidget);
        expect(t.getBottomLeft(nav).dy, size.height, reason: 'at the bottom');
        expect(t.takeException(), anyOf(isNull, isA<MissingPluginException>()));
        if (_shots.isNotEmpty && scale == 1.0) {
          await t.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 150));
          });
          await t.pump(const Duration(milliseconds: 100));
          await t.runAsync(() async {
            final b = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final img = await b.toImage(pixelRatio: 1.5);
            final png = await img.toByteData(format: ui.ImageByteFormat.png);
            File('$_shots/${e.key}.png').writeAsBytesSync(png!.buffer.asUint8List());
          });
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 10));
      }
      await _end(t);
    });
  }

  for (final e in pages.entries) {
    testWidgets('footer never moves when opening and closing: ${e.key}', (t) async {
      // A real phone: status bar and the three system buttons.
      t.view.physicalSize = const Size(360, 800);
      t.view.devicePixelRatio = 1;
      t.view.viewPadding = const FakeViewPadding(top: 30, bottom: 48);
      t.view.padding = const FakeViewPadding(top: 30, bottom: 48);
      addTearDown(t.view.reset);
      await _login(t);
      final old = FlutterError.onError;
      FlutterError.onError = (x) {
        if (x.exception is! MissingPluginException) old?.call(x); // camera
      };
      await t.pumpWidget(_app(VendorMainDashboardScreen(draft: d.activeDraft)));
      await t.pump(const Duration(seconds: 1));
      final bar = find.byType(PassPillNav);
      final home = t.getRect(bar);
      expect(home.bottom, 800);
      final moved = <String>{};
      Future<void> watch(String when) async {
        for (var f = 0; f < 40; f++) {
          await t.pump(const Duration(milliseconds: 16));
          final n = bar.evaluate().length;
          if (n == 0) moved.add('$when: gone');
          for (var i = 0; i < n; i++) {
            final r = t.getRect(bar.at(i));
            if ((r.top - home.top).abs() > 0.5 || (r.left - home.left).abs() > 0.5) {
              moved.add('$when: $r');
            }
          }
        }
      }

      final nav = Navigator.of(t.element(bar.first));
      nav.push(MaterialPageRoute<void>(builder: (_) => e.value()));
      await watch('open');
      nav.pop();
      await watch('close');
      FlutterError.onError = old;
      expect(moved.take(3), isEmpty, reason: 'home $home');
      t.takeException();
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
      await _end(t);
    });
  }

  testWidgets('Pay tab shows the balance and what is on the way', (t) async {
    await _login(t);
    await t.pumpWidget(
      _app(VendorMainDashboardScreen(draft: d.activeDraft)),
    );
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.byKey(const Key('nav-pay')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(VendorEarningsScreen), findsOneWidget);
    expect(find.byKey(const Key('pay-balance')), findsOneWidget);
    expect(find.text('₹1240.50'), findsOneWidget);
    expect(find.text('₹300.00'), findsWidgets);
    expect(find.text('₹1540.50'), findsOneWidget);
    await _end(t);
  });

  testWidgets('a form asks before the footer leaves it', (t) async {
    await _login(t);
    await t.pumpWidget(_app(const VendorAddBusinessScreen()));
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.byKey(const Key('nav-pay')));
    await t.pumpAndSettle();
    expect(find.text('Leave this page?'), findsOneWidget);
    await t.tap(find.text('Stay'));
    await t.pumpAndSettle();
    expect(find.byType(VendorAddBusinessScreen), findsOneWidget);
    await _end(t);
  });

  testWidgets('another business starts with the known address', (t) async {
    t.view.physicalSize = const Size(360, 1100);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await _login(t); // an event account
    await t.pumpWidget(_app(const VendorAddBusinessScreen()));
    await t.pump(const Duration(milliseconds: 700));
    for (final s in ['12, Test Road', 'Surat', 'Gujarat', '395007']) {
      expect(find.text(s), findsOneWidget);
    }
    // Another address: the fields empty, and come back.
    final toggle = find.byKey(const Key('add-business-address-toggle'));
    await t.tap(toggle);
    await t.pump();
    expect(find.text('Surat'), findsNothing);
    await t.tap(toggle);
    await t.pump();
    // Service, name, add: the address goes with it.
    await t.tap(find.text('Service'));
    await t.enterText(find.byType(TextField).first, 'Sunrise Repairs');
    await t.tap(find.text('Add business'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pump(const Duration(milliseconds: 300));
    expect(_added?['vendorType'], 'service');
    expect(_added?['address'], {
      'addressLine': '12, Test Road',
      'city': 'Surat',
      'state': 'Gujarat',
      'pincode': '395007',
    });
    await _end(t);
  });

  testWidgets('no vendor footer before approval', (t) async {
    await t.pumpWidget(_app(const VendorHelpCenterScreen()));
    await t.pump(const Duration(milliseconds: 700));
    expect(find.byType(VendorBottomNavigation), findsNothing);
    await _end(t);
  });
}
