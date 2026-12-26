import 'package:passwala/theme/pass_theme.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'i18n/app_i18n.dart';
import 'i18n/language_store.dart';
import 'screens/splash_screen.dart';
import 'services/deep_links.dart';
import 'services/phone_alerts.dart';
import 'theme/app_theme.dart';
import 'widgets/web_frame.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([LanguageStore.instance.load(), PassTheme.instance.load()]);
  SystemChrome.setSystemUIOverlayStyle(PassTheme.bars);
  runApp(const PasswalaApp());
  // Shared event links (opened from WhatsApp etc.) go to the event page.
  DeepLinks.init();
  PhoneAlerts.start();
}

class PasswalaApp extends StatelessWidget {
  const PasswalaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([LanguageStore.instance, PassTheme.instance]),
      builder: (context, _) => _buildApp(),
    );
  }

  Widget _buildApp() {
    final language = LanguageStore.instance.language;
    return MaterialApp(
      navigatorKey: DeepLinks.navigatorKey,
      title: 'Passwala',
      locale: Locale(language.code),
      supportedLocales: const [Locale('en'), Locale('hi'), Locale('gu')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      scrollBehavior: const WebScroll(),
      theme: AppTheme.lightTheme,
      themeAnimationDuration: Duration.zero,
      builder: (context, child) {
        // Text never grows past 120%: at "Large" font sizes screens overflow.
        final scaled = MediaQuery.withClampedTextScaling(
          minScaleFactor: 1.0,
          maxScaleFactor: 1.2,
          child: child ?? const SizedBox.shrink(),
        );
        final withLanguage = PassThemeScope(
          child: LanguageScope(language: language, child: WebFrame(child: scaled)),
        );
        if (kIsWeb || !Platform.isIOS) return withLanguage;
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: withLanguage,
        );
      },
      home: const SplashScreen(),
    );
  }
}
