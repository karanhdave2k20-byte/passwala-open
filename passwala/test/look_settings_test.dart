import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/i18n/language_store.dart';
import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/widgets/look_settings_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('dark mode and language are switched right on Profile', (t) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(() {
      LanguageStore.instance.set(AppLanguage.english);
      PassTheme.instance.set(PassThemeMode.light);
    });
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: LookSettingsCard())),
      ),
    );
    await t.tap(find.byKey(const Key('theme-dark')));
    await t.pump();
    expect(PassTheme.dark, isTrue);
    await t.tap(find.byKey(const Key('theme-light')));
    await t.pump();
    expect(PassTheme.dark, isFalse);

    await t.tap(find.byKey(const Key('profile-language')));
    await t.pumpAndSettle();
    await t.tap(find.text('ગુજરાતી').last);
    await t.pumpAndSettle();
    expect(LanguageStore.instance.language, AppLanguage.gujarati);
  });
}
