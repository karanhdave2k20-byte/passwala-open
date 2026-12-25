// The pages that open without data, on a small and a normal phone: nothing may
// overflow. In another language: --dart-define=TEST_LANG=gu (or hi).
// Photos: --dart-define=SHOTS_DIR=<folder>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/screens/about_passwala_screen.dart';
import 'package:passwala/screens/account_deactivation_screen.dart';
import 'package:passwala/screens/bookings_screen.dart';
import 'package:passwala/screens/contact_support_screen.dart';
import 'package:passwala/screens/event_categories_screen.dart';
import 'package:passwala/screens/explore_screen.dart';
import 'package:passwala/screens/forgot_password_screen.dart';
import 'package:passwala/screens/get_started_screen.dart';
import 'package:passwala/screens/help_support_screen.dart';
import 'package:passwala/screens/home_screen.dart';
import 'package:passwala/screens/login_screen.dart';
import 'package:passwala/screens/nearby_shops_screen.dart';
import 'package:passwala/screens/notification_preferences_screen.dart';
import 'package:passwala/screens/notifications_screen.dart';
import 'package:passwala/screens/onboarding_screen.dart';
import 'package:passwala/screens/personal_information_screen.dart';
import 'package:passwala/screens/profile_screen.dart';
import 'package:passwala/screens/saved_addresses_screen.dart';
import 'package:passwala/screens/saved_items_screen.dart';
import 'package:passwala/screens/services_screen.dart';
import 'package:passwala/screens/sign_in_screen.dart';
import 'package:passwala/screens/sign_up_screen.dart';
import 'package:passwala/screens/support_tickets_screen.dart';
import 'package:passwala/screens/transaction_history_screen.dart';
import 'package:passwala/screens/wallet_screen.dart';
import 'package:passwala/theme/app_theme.dart';
import 'package:passwala/theme/pass_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _dir = String.fromEnvironment('SHOTS_DIR');

void main() {
  PassTheme.dark = const bool.fromEnvironment('DARK');
  final pages = <String, Widget Function()>{
    'home': () => const HomeScreen(),
    'explore': () => const ExploreScreen(),
    'bookings': () => const BookingsScreen(),
    'profile': () => const ProfileScreen(),
    'services': () => const ServicesScreen(),
    'near_shops': () => const NearbyShopsScreen(),
    'event_categories': () => const EventCategoriesScreen(location: 'Ahmedabad'),
    'onboarding': () => const OnboardingScreen(),
    'get_started': () => const GetStartedScreen(),
    'login': () => const LoginScreen(),
    'sign_in': () => const SignInScreen(),
    'sign_up': () => const SignUpScreen(),
    'forgot': () => const ForgotPasswordScreen(),
    'help': () => const HelpSupportScreen(),
    'contact': () => const ContactSupportScreen(),
    'tickets': () => const SupportTicketsScreen(),
    'about': () => const AboutPasswalaScreen(),
    'delete_account': () => const AccountDeactivationScreen(),
    'personal': () => const PersonalInformationScreen(),
    'addresses': () => const SavedAddressesScreen(),
    'saved': () => const SavedItemsScreen(),
    'notifications': () => const NotificationsScreen(),
    'alerts': () => const NotificationPreferencesScreen(),
    'pay': () => const WalletScreen(),
    'history': () => const TransactionHistoryScreen(),
  };
  setUp(() {
    SharedPreferences.setMockInitialValues({'hasSeenOnboarding': true});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final e in pages.entries) {
    testWidgets('fits: ${e.key}', (t) async {
      addTearDown(t.view.reset);
      for (final size in const [Size(320, 640), Size(390, 844)]) {
        t.view.physicalSize = size * 2;
        t.view.devicePixelRatio = 2;
        final shot = GlobalKey();
        await t.pumpWidget(
          RepaintBoundary(
            key: shot,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              home: e.value(),
            ),
          ),
        );
        await t.pump(const Duration(milliseconds: 700));
        await t.pump(const Duration(milliseconds: 700));
        expect(t.takeException(), isNull, reason: '${e.key} $size');
        if (_dir.isNotEmpty && size.width == 390) {
          await t.runAsync(() async {
            for (final i in find.byType(Image).evaluate()) {
              await precacheImage((i.widget as Image).image, i);
            }
          });
          await t.pump(const Duration(milliseconds: 100));
          final box =
              shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await t.runAsync(() async {
            final image = await box.toImage();
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$_dir/${e.key}.png')
              ..createSync(recursive: true)
              ..writeAsBytesSync(png!.buffer.asUint8List());
          });
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 80));
      }
    });
  }
}
