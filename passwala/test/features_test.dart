// New customer features: language, Split Bill, Rider maths, Rider screen.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:passwala/i18n/app_i18n.dart' as i;
import 'package:passwala/i18n/language_store.dart';
import 'package:passwala/services/rider_math.dart';
import 'package:passwala/widgets/language_button.dart';
import 'package:passwala/widgets/split_bill_sheet.dart';

class _OffGeolocator extends GeolocatorPlatform
    with MockPlatformInterfaceMixin {
  @override
  Future<bool> isLocationServiceEnabled() async => false;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.denied;
}

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
  builder: (context, c) => ListenableBuilder(
    listenable: LanguageStore.instance,
    builder: (_, _) =>
        i.LanguageScope(language: LanguageStore.instance.language, child: c!),
  ),
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    GeolocatorPlatform.instance = _OffGeolocator();
    await LanguageStore.instance.set(AppLanguage.english);
  });

  test('translations: Hindi and Gujarati exist for the main labels', () {
    for (final label in [
      'Home',
      'Explore',
      'Bookings',
      'Profile',
      'Split Bill',
    ]) {
      expect(i.tr(label, AppLanguage.hindi), isNot(label));
      expect(i.tr(label, AppLanguage.gujarati), isNot(label));
    }
    expect(i.tr('Home', AppLanguage.hindi), 'होम');
    expect(i.tr('Home', AppLanguage.gujarati), 'હોમ');
    expect(i.tr('Something unknown', AppLanguage.hindi), 'Something unknown');
    expect(i.tr('City *', AppLanguage.gujarati), 'શહેર *');
  });

  testWidgets('language sheet switches all text and is remembered', (t) async {
    await t.pumpWidget(
      _app(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: const [LanguageButton(), i.Text('Bookings')],
        ),
      ),
    );
    expect(find.text('Bookings'), findsOneWidget);
    await t.tap(find.byKey(const Key('language-button')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('lang-gu')));
    await t.pumpAndSettle();
    expect(find.text('બુકિંગ'), findsOneWidget);
    expect(LanguageStore.instance.language, AppLanguage.gujarati);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_language'), 'gu');

    await LanguageStore.instance.set(AppLanguage.hindi);
    await t.pumpAndSettle();
    expect(find.text('बुकिंग'), findsOneWidget);
  });

  test('splitEqually always adds up to the total', () {
    expect(splitEqually(100, 3), [33.34, 33.33, 33.33]);
    for (final total in [1.0, 99.99, 250.0, 1234.57]) {
      for (var n = 1; n <= 12; n++) {
        final sum = splitEqually(total, n).fold<double>(0, (a, b) => a + b);
        expect((sum - total).abs() < 0.005, isTrue, reason: '$total / $n');
      }
    }
    expect(splitEqually(10, 0), isEmpty);
  });

  testWidgets('Split Bill sheet: people stepper changes each share', (t) async {
    await t.pumpWidget(_app(const SplitBillButton(amount: 600, title: 'Test')));
    await t.tap(find.byKey(const Key('split-bill-button')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('split-each')), findsOneWidget);
    expect(
      (t.widget(find.byKey(const Key('split-each'))) as i.Text).data,
      '₹300',
    );
    await t.tap(find.byKey(const Key('split-plus')));
    await t.pump();
    expect(
      (t.widget(find.byKey(const Key('split-each'))) as i.Text).data,
      '₹200',
    );
    await t.enterText(find.byKey(const Key('split-amount')), '90');
    await t.pump();
    expect(
      (t.widget(find.byKey(const Key('split-each'))) as i.Text).data,
      '₹30',
    );
    // Cannot go below 2 people.
    await t.tap(find.byKey(const Key('split-minus')));
    await t.tap(find.byKey(const Key('split-minus')));
    await t.pump();
    expect(find.text('2'), findsOneWidget);
  });

  test('rider maths: distance, fare and Google Maps link', () {
    // Ahmedabad to Gandhinagar is about 24 km in a straight line.
    final km = straightKm(23.0225, 72.5714, 23.2156, 72.6369);
    expect(km, inInclusiveRange(21, 25));
    expect(roadKm(10), 13);
    expect(estimateFare(RiderVehicle.bike, 1), 20); // minimum fare
    expect(estimateFare(RiderVehicle.car, 10), 100);
    expect(estimateFare(RiderVehicle.auto, 10), 65);
    final u = googleMapsDirections(
      fromLat: 1,
      fromLng: 2,
      toLat: 3,
      toLng: 4,
      travelMode: RiderVehicle.bike.travelMode,
    );
    expect(u.host, 'www.google.com');
    expect(u.queryParameters['destination'], '3.000000,4.000000');
    expect(u.queryParameters['travelmode'], 'two-wheeler');
  });
}
