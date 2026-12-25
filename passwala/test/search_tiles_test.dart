import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/screens/place_search_screen.dart';

void main() {
  testWidgets('search opens with the grouped suggestion tiles, typing hides them', (t) async {
    await t.pumpWidget(const MaterialApp(home: PlaceSearchScreen(title: 'Where to?')));
    await t.pumpAndSettle();
    for (final title in ['Education', 'Worship', 'Health and fitness']) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.byKey(const Key('cat-School')), findsOneWidget);
    await t.dragUntilVisible(find.byKey(const Key('cat-Pol')), find.byType(ListView).first, const Offset(0, -300));
    expect(find.byKey(const Key('cat-Pol')), findsOneWidget);
    expect(find.text('Living and roads'), findsOneWidget);

    await t.enterText(find.byKey(const Key('place-search-field')), 'sch');
    await t.pump();
    expect(find.byKey(const Key('cat-School')), findsNothing);
  });
}
