import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:passwala_vendor/core/theme/vendor_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _ink = PassColor(0xFF111111, 0xFFEEEEEE);
const _card = PassColor(0xFFFFFFFF, 0xFF18242A);

void main() {
  tearDown(() => PassTheme.dark = false);

  testWidgets('dark mode recolours open pages and keeps what was typed', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await PassTheme.instance.load();
    expect(PassTheme.instance.mode, PassThemeMode.light);

    await tester.pumpWidget(
      ListenableBuilder(
        listenable: PassTheme.instance,
        builder: (_, _) => MaterialApp(
          theme: VendorTheme.lightTheme,
          themeAnimationDuration: Duration.zero,
          builder: (_, child) => PassThemeScope(child: child!),
          home: const Scaffold(
            body: Column(
              children: [
                TextField(),
                DecoratedBox(
                  key: Key('card'),
                  decoration: BoxDecoration(color: _card),
                  child: Text('Hello', style: TextStyle(color: _ink)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Rina');
    final card = find.byKey(const Key('card'));
    expect(card, paints..rect(color: const Color(0xFFFFFFFF)));

    await PassTheme.instance.set(PassThemeMode.dark);
    await tester.pump();
    await tester.pump();

    expect(card, paints..rect(color: const Color(0xFF18242A)));
    expect(find.text('Rina'), findsOneWidget);
    expect(
      Theme.of(tester.element(card)).brightness,
      Brightness.dark,
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');

    await PassTheme.instance.set(PassThemeMode.light);
    await tester.pump();
    expect(card, paints..rect(color: const Color(0xFFFFFFFF)));
    expect(tester.takeException(), isNull);
  });

  test('phone mode follows the phone', () async {
    final view = TestWidgetsFlutterBinding.ensureInitialized();
    view.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(view.platformDispatcher.clearPlatformBrightnessTestValue);
    await PassTheme.instance.set(PassThemeMode.system);
    expect(PassTheme.dark, isTrue);
    await PassTheme.instance.set(PassThemeMode.light);
    expect(PassTheme.dark, isFalse);
  });
}
