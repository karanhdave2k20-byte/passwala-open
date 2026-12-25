// Vendor login has no rider option; choosing Rider offers Create account and Login.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala_vendor/core/state/vendor_session.dart';
import 'package:passwala_vendor/core/theme/vendor_theme.dart';
import 'package:passwala_vendor/features/authentication/presentation/screens/vendor_login_screen.dart';
import 'package:passwala_vendor/features/onboarding/presentation/screens/vendor_get_started_screen.dart';
import 'package:passwala_vendor/features/onboarding/presentation/screens/vendor_welcome_screen.dart';
import 'package:passwala_vendor/features/rider/presentation/screens/rider_registration_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _app(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: VendorTheme.lightTheme, home: home));
  await t.pumpAndSettle();
}

void main() {
  setUp(() {
    VendorFlags.showRider = true; // rider code is hidden in the app, still tested
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('vendor login screen has no Join as a Rider', (t) async {
    await _app(t, const VendorGetStartedScreen());
    expect(find.text('I have an account'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Join as a Rider'), findsNothing);
    expect(find.byKey(const Key('join-as-rider')), findsNothing);
  });

  testWidgets('Rider on the welcome screen opens Create account and Login', (t) async {
    await _app(t, const VendorWelcomeScreen());
    await t.tap(find.byKey(const Key('welcome-rider')));
    await t.pumpAndSettle();
    await t.tap(find.text('Continue as Rider'));
    await t.pumpAndSettle();
    expect(find.byType(VendorGetStartedScreen), findsOneWidget);
    expect(find.text('Riding with Passwala'), findsOneWidget);
    expect(find.text('Create rider account'), findsOneWidget);
    // A new rider is not sent to a login page.
    expect(find.byType(VendorLoginScreen), findsNothing);
    expect(find.byKey(const Key('get-started-create')), findsOneWidget);
    expect(find.byKey(const Key('get-started-login')), findsOneWidget);
  });

  testWidgets('Create account opens the rider registration form', (t) async {
    await _app(t, const VendorGetStartedScreen(rider: true));
    await t.tap(find.byKey(const Key('get-started-create')));
    await t.pumpAndSettle();
    expect(find.byType(RiderRegistrationScreen), findsOneWidget);
  });

  testWidgets('one login page: phone first, email behind the switch', (t) async {
    await _app(t, const VendorGetStartedScreen(rider: true));
    await t.tap(find.byKey(const Key('get-started-login')));
    await t.pumpAndSettle();
    expect(find.byType(VendorLoginScreen), findsOneWidget);
    expect(find.byKey(const Key('login-phone')), findsOneWidget);
    expect(find.byKey(const Key('login-password')), findsNothing);

    // A wrong number is refused on the phone.
    await t.enterText(find.byType(TextFormField), '12345');
    await t.ensureVisible(find.byKey(const Key('login-submit')));
    await t.tap(find.byKey(const Key('login-submit')));
    await t.pump();
    expect(find.byKey(const Key('login-error')), findsOneWidget);

    await t.ensureVisible(find.byKey(const Key('login-way-email')));
    await t.tap(find.byKey(const Key('login-way-email')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('login-email')), findsOneWidget);
    expect(find.byKey(const Key('login-password')), findsOneWidget);
    expect(find.byKey(const Key('login-error')), findsNothing);

    // The number is still there after going back.
    await t.tap(find.byKey(const Key('login-way-phone')));
    await t.pumpAndSettle();
    expect(find.text('12345'), findsOneWidget);
  });
}
