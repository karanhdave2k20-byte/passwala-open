import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/widgets/depth3d.dart';

void main() {
  testWidgets('tapping the mascot does not break it', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: PassMascot(size: 100)))));
    await t.tap(find.byType(PassMascot));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('3D kit builds, settles and does not overflow', (t) async {
    var saved = false;
    late StateSetter set;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (c, s) {
              set = s;
              return SingleChildScrollView(
                child: Column(
                  children: [
                    for (final m in MascotMood.values) PassMascot(mood: m, size: 90),
                    const Glossy3DIcon(icon: Icons.store, float: true),
                    Tilt3D(child: Container(key: const Key('card'), width: 100, height: 60, color: Colors.orange)),
                    HeartBurst(active: saved, child: const Icon(Icons.favorite)),
                    const PinDrop(),
                    const ConfettiBurst(),
                    CountUp(value: 1250, builder: (c, v) => Text('₹${v.round()}', key: const Key('count'))),
                    const Logo3DReveal(child: FlutterLogo()),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('₹1250'), findsOneWidget); // in tests there is no counting
    // Pressing the card leans it and it settles back.
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('card'))) + const Offset(20, 10));
    await t.pump(const Duration(milliseconds: 100));
    await g.up();
    set(() => saved = true);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
