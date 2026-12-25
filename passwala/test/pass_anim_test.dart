import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/widgets/pass_anim.dart';

void main() {
  testWidgets('with no file in assets/anim the built-in animation shows', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              PassAnim('splash', fallback: Text('built-in', key: Key('fb'))),
              PassAnim('support', height: 170), // no fallback: takes no room
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('fb')), findsOneWidget);
    expect(await PassAnim.find('splash'), isNull);
  });
}
