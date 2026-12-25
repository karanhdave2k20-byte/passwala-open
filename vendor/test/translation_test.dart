import 'dart:io';

import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala_vendor/core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/i18n/translations.dart';
import 'package:passwala_vendor/features/settings/data/models/vendor_security_settings.dart';
import 'package:passwala_vendor/features/settings/data/vendor_settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Words that are the same in every language.
final _same = RegExp(
  r'^(Passwala( Pay| Business)?|UPI|Paytm( / UPI)?|GPay|PhonePe|AM|PM|IST.*|'
  r'UTR.*|MRP.*|GST.*|© OpenStreetMap|[a-z]+@[a-z.]+|OTP|QR|[A-Z0-9 :/.-]+)$',
);

/// The files the app really uses: main.dart and everything it imports.
Set<File> _shownFiles() {
  final seen = <String, File>{};
  final import = RegExp(r"^(?:import|export|part) '([^']+)'", multiLine: true);
  void visit(Uri uri) {
    final f = File.fromUri(uri);
    if (seen.containsKey(uri.path) || !f.existsSync()) return;
    seen[uri.path] = f;
    for (final m in import.allMatches(f.readAsStringSync())) {
      final to = m.group(1)!;
      if (to.startsWith('package:passwala_vendor/')) {
        visit(Directory('lib').absolute.uri.resolve(to.split('/').skip(1).join('/')));
      } else if (!to.contains(':')) {
        visit(uri.resolve(to));
      }
    }
  }

  visit(File('lib/main.dart').absolute.uri);
  return seen.values.toSet();
}

void main() {
  const gu = AppLanguage.gujarati;
  const hi = AppLanguage.hindi;

  test('sentences with a value inside are translated', () {
    expect(tr('5 days', gu), isNot(contains('days')));
    expect(tr('Get ₹200 more', gu), 'Get ₹200 more'); // unknown stays
    expect(
      tr('Sharma Store received ₹500 in cash for PW-1.', gu),
      'Sharma Store ને PW-1 માટે ₹500 રોકડ મળ્યા.',
    );
    expect(tr('Thu, 24 Dec, 5:30 PM', hi), 'गुरु, 24 दिस, 5:30 PM');
    // A name is never taken for a sentence.
    expect(tr('Made in India', gu), 'Made in India');
    expect(tr('Sharma Store', gu), 'Sharma Store');
  });

  test('every translation has the same values as the English', () {
    final hole = RegExp(r'\{(\d?)\}');
    kTranslations.forEach((en, to) {
      expect(to, hasLength(2), reason: en);
      final n = hole.allMatches(en).length;
      for (final t in to) {
        expect(t.trim(), isNotEmpty, reason: en);
        final found = hole.allMatches(t).toList();
        final plain = found.where((m) => m.group(1)!.isEmpty).length;
        expect(plain <= n, isTrue, reason: '$en | $t');
        for (final m in found) {
          if (m.group(1)!.isEmpty) continue;
          expect(int.parse(m.group(1)!), inInclusiveRange(1, n), reason: t);
        }
      }
    });
  });

  test('every plain text on a screen has a translation', () {
    final text = RegExp(
      r"(?:\bText\(|hintText:|labelText:|\btooltip: tr\()\s*'((?:[^'\\$]|\\.)+)'(?=\s*[,)])",
    );
    final missing = <String>{};
    for (final f in _shownFiles()) {
      if (f.path.contains('i18n')) continue;
      if (RegExp('legal_texts').hasMatch(f.path)) continue;
      for (final m in text.allMatches(f.readAsStringSync())) {
        final s = m.group(1)!.replaceAll(r"\'", "'").replaceAll(r'\n', '\n');
        if (!RegExp('[A-Za-z]{2}').hasMatch(s) || _same.hasMatch(s)) continue;
        if (tr(s, gu) == s) missing.add('${f.uri.pathSegments.last}: $s');
      }
    }
    expect(missing, isEmpty);
  });

  testWidgets('hints, errors, tooltips and rich text follow the language', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    VendorSettingsStore.instance.setLanguage(gu);
    addTearDown(() => VendorSettingsStore.instance.setLanguage(AppLanguage.english));
    final form = GlobalKey<FormState>();
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: form,
            child: Column(
              children: [
                TextFormField(
                  decoration: const InputDecoration(labelText: 'Home'),
                  validator: trError((_) => 'Cancel'),
                ),
                RichText(text: const TextSpan(text: 'Home')),
                const Tooltip(message: 'Home', child: SizedBox(width: 9)),
              ],
            ),
          ),
        ),
      ),
    );
    form.currentState!.validate();
    await t.pumpAndSettle();
    expect(find.text('હોમ', findRichText: true), findsNWidgets(2));
    expect(find.byTooltip('હોમ'), findsOneWidget);
    expect(find.text('રદ કરો'), findsOneWidget);
  });
}
