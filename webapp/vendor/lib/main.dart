import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:flutter/services.dart';
import 'core/widgets/app_text_scale.dart';
import 'core/theme/pass_theme.dart';
import 'core/theme/vendor_theme.dart';
import 'features/onboarding/presentation/screens/vendor_splash_screen.dart';
import 'features/tours/data/vendor_tour_store.dart';
import 'core/api/vendor_api.dart';
import 'core/i18n/app_i18n.dart';
import 'core/services/notifier.dart';
import 'core/services/order_alerts.dart';
import 'features/communications/data/vendor_communication_store.dart';
import 'core/widgets/app_lock.dart';
import 'core/widgets/web_frame.dart';
import 'features/settings/data/models/vendor_security_settings.dart';
import 'features/settings/data/vendor_settings_store.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([
    VendorTourStore.instance.load(),
    VendorSettingsStore.instance.load(),
    PassTheme.instance.load(),
    VendorCommunicationStore.instance.loadSettings(),
  ]);
  SystemChrome.setSystemUIOverlayStyle(PassTheme.bars);
  Notifier.instance.init();
  runApp(const PasswalaVendorApp());
  // On a festival the app wears its colours.
  VendorApi.instance.todayFestival().then(
    PassTheme.instance.setFestival,
    onError: (_) {},
  );
  OrderAlerts.startBackground();
  // Asked at the very start, so orders and the approval can ring.
  // A browser may only be asked after a tap, so it is asked after the login.
  if (!kIsWeb) Notifier.instance.requestPermission();
}

class PasswalaVendorApp extends StatelessWidget {
  const PasswalaVendorApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Redraws every Text when the language changes in App Settings.
    return ListenableBuilder(
      listenable: Listenable.merge([
        VendorSettingsStore.instance,
        PassTheme.instance,
      ]),
      builder: (context, _) => LanguageScope(
        language: VendorSettingsStore.instance.language,
        child: MaterialApp(
          title: 'Passwala Vendor',
          debugShowCheckedModeBanner: false,
          scrollBehavior: const WebScroll(),
          theme: VendorTheme.lightTheme,
          themeAnimationDuration: Duration.zero,
          locale: Locale(VendorSettingsStore.instance.language.code),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('en'), Locale('hi'), Locale('gu')],
          builder: (context, child) {
            final scaled = PassThemeScope(
              child: WebFrame(child: AppLock(child: clampTextScale(context, child))),
            );
            if (kIsWeb || !Platform.isIOS) return scaled;
            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: scaled,
            );
          },
          home: const VendorSplashScreen(),
        ),
      ),
    );
  }
}
