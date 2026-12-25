import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala_vendor/features/settings/data/models/vendor_security_settings.dart';
import 'package:passwala_vendor/features/settings/data/vendor_settings_store.dart';

/// `--dart-define=TEST_LANG=gu` (or hi) opens every page in that language, drawn
/// with a Windows font that has its letters: finds texts that do not fit.
const _lang = String.fromEnvironment('TEST_LANG');
const testLangFont = 'C:/Windows/Fonts/Nirmala.ttc';

Future<void> _useLanguage() async {
  final loader = FontLoader('Poppins');
  loader.addFont(
    Future.value(ByteData.sublistView(File(testLangFont).readAsBytesSync())),
  );
  await loader.load();
  VendorSettingsStore.instance.setLanguage(
    AppLanguage.values.firstWhere((l) => l.code == _lang),
  );
}

/// Every test draws with the app's real font. The wide test font would report
/// overflows that no phone shows.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  if (const bool.fromEnvironment('TEST_IOS')) _IPhoneBinding();
  if (_lang.isNotEmpty) {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _useLanguage();
    return testMain();
  }
  final loader = FontLoader('Poppins');
  for (final w in const ['Light', 'Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
    final bytes = File('assets/fonts/Poppins-$w.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
  await testMain();
}

/// Runs the whole test as an iPhone (scrolling, back swipe, dialogs, fonts):
/// flutter test --dart-define=TEST_IOS=true
class _IPhoneBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  Future<void> runTest(
    Future<void> Function() testBody,
    VoidCallback invariantTester, {
    String description = '',
  }) => super.runTest(
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await testBody();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
    invariantTester,
    description: description,
  );
}
