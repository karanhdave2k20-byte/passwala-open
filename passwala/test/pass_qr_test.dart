import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/widgets/pass_qr.dart';

void main() {
  testWidgets('a QR is black on white, whatever the theme', (t) async {
    final box = GlobalKey();
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Center(
          child: RepaintBoundary(
            key: box,
            child: const PassQr('upi://pay?pa=test@okaxis&am=2500.97&cu=INR'),
          ),
        ),
      ),
    );
    await t.runAsync(() async {
      final image = await (box.currentContext!.findRenderObject()!
              as RenderRepaintBoundary)
          .toImage(pixelRatio: 2);
      final px = (await image.toByteData())!;
      int at(int x, int y) => px.getUint32((y * image.width + x) * 4);
      // Inside the first corner square, and the white edge around the code.
      expect(at(42, 42), 0x000000FF);
      expect(at(image.width ~/ 2, 20), 0xFFFFFFFF);
      final out = Platform.environment['QR_OUT'];
      if (out != null) {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File(out).writeAsBytesSync(png!.buffer.asUint8List());
      }
    });
  });
}
