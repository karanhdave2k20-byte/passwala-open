import 'dart:math' as math;
import 'package:flutter/material.dart';

enum ServiceArt { shop, services, events, rider, car }

/// Hand-drawn mini illustrations used for the home service tiles.
class ServiceIllustration extends StatelessWidget {
  final ServiceArt art;
  final double size;

  const ServiceIllustration({super.key, required this.art, this.size = 72});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _ServiceArtPainter(art)),
    );
  }
}

class _ServiceArtPainter extends CustomPainter {
  final ServiceArt art;
  _ServiceArtPainter(this.art);

  static const _orange = Color(0xFF17A9B4);
  static const _deep = Color(0xFF0A7480);
  static const _peach = Color(0xFFF8DCC6);
  static const _cream = Color(0xFFEDFAFA);
  static const _amber = Color(0xFFF59E0B);
  static const _ink = Color(0xFF0E2023);

  Paint _fill(Color c) => Paint()..color = c;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64);

    final bg = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFFCDEBEC), _cream],
      ).createShader(const Rect.fromLTWH(0, 0, 64, 64));
    canvas.drawCircle(const Offset(32, 32), 30, bg);
    canvas.drawCircle(const Offset(50, 46), 2, _fill(_peach));
    canvas.drawCircle(const Offset(10, 18), 1.6, _fill(_amber));
    canvas.drawCircle(const Offset(54, 14), 1.4, _fill(_orange));

    switch (art) {
      case ServiceArt.shop:
        _shop(canvas);
      case ServiceArt.services:
        _toolbox(canvas);
      case ServiceArt.events:
        _ticket(canvas);
      case ServiceArt.rider:
        _scooter(canvas);
      case ServiceArt.car:
        _car(canvas);
    }
    canvas.restore();
  }

  void _shadow(Canvas c, double y, double w) {
    c.drawOval(
      Rect.fromCenter(center: Offset(32, y), width: w, height: 4),
      _fill(_peach),
    );
  }

  void _shop(Canvas c) {
    _shadow(c, 52, 40);
    c.drawRRect(
      RRect.fromLTRBR(15, 26, 49, 51, const Radius.circular(3)),
      _fill(Colors.white),
    );
    c.drawRRect(
      RRect.fromLTRBR(15, 26, 49, 51, const Radius.circular(3)),
      Paint()
        ..color = _deep
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    c.drawRRect(
      RRect.fromLTRBR(19, 34, 29, 51, const Radius.circular(2)),
      _fill(_orange),
    );
    c.drawCircle(const Offset(27, 43), 0.9, _fill(Colors.white));
    c.drawRRect(
      RRect.fromLTRBR(33, 34, 45, 43, const Radius.circular(2)),
      _fill(_peach),
    );
    c.drawRect(const Rect.fromLTRB(38.6, 34, 39.4, 43), _fill(Colors.white));

    // striped awning with scalloped edge
    const top = 17.0, bottom = 25.0, left = 12.0, right = 52.0;
    const stripes = 5;
    const w = (right - left) / stripes;
    for (var i = 0; i < stripes; i++) {
      final x = left + i * w;
      final color = i.isEven ? _orange : Colors.white;
      c.drawRect(Rect.fromLTRB(x, top, x + w, bottom), _fill(color));
      c.drawArc(
        Rect.fromLTWH(x, bottom - w / 2, w, w),
        0,
        math.pi,
        true,
        _fill(color),
      );
    }
    c.drawRRect(
      RRect.fromLTRBR(
        left - 1,
        top - 3,
        right + 1,
        top + 1,
        const Radius.circular(2),
      ),
      _fill(_deep),
    );
  }

  void _toolbox(Canvas c) {
    _shadow(c, 52, 42);
    final handle = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    c.drawPath(
      Path()
        ..moveTo(25, 28)
        ..lineTo(25, 22)
        ..quadraticBezierTo(25, 19, 28, 19)
        ..lineTo(36, 19)
        ..quadraticBezierTo(39, 19, 39, 22)
        ..lineTo(39, 28),
      handle,
    );

    // screwdriver peeking out
    c.save();
    c.translate(44, 24);
    c.rotate(0.5);
    c.drawRRect(
      RRect.fromLTRBR(-2, -12, 2, -2, const Radius.circular(2)),
      _fill(_amber),
    );
    c.drawRect(
      const Rect.fromLTRB(-0.8, -2, 0.8, 4),
      _fill(const Color(0xFF9A9EB0)),
    );
    c.restore();

    final body = RRect.fromLTRBR(12, 27, 52, 51, const Radius.circular(5));
    c.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF6FE0E5), _deep],
        ).createShader(body.outerRect),
    );
    c.drawRect(
      const Rect.fromLTRB(12, 34, 52, 36.5),
      _fill(_ink.withValues(alpha: 0.35)),
    );
    c.drawRRect(
      RRect.fromLTRBR(28, 32, 36, 39, const Radius.circular(1.5)),
      _fill(Colors.white),
    );
    c.drawCircle(const Offset(32, 35.5), 1.2, _fill(_deep));
    c.drawRRect(
      RRect.fromLTRBR(15, 29, 24, 31, const Radius.circular(1)),
      _fill(Colors.white.withValues(alpha: 0.45)),
    );
  }

  void _ticket(Canvas c) {
    _shadow(c, 53, 38);
    c.save();
    c.translate(32, 35);
    c.rotate(-0.2);

    final rect = RRect.fromLTRBR(-20, -12, 20, 12, const Radius.circular(4));
    var ticket = Path()..addRRect(rect);
    final notches = Path()
      ..addOval(Rect.fromCircle(center: const Offset(-20, 0), radius: 4))
      ..addOval(Rect.fromCircle(center: const Offset(20, 0), radius: 4));
    ticket = Path.combine(PathOperation.difference, ticket, notches);
    c.drawPath(
      ticket,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF6FE0E5), _deep],
        ).createShader(rect.outerRect),
    );

    final dash = Paint()
      ..color = Colors.white.withValues(alpha: 0.8)
      ..strokeWidth = 1.2;
    for (var y = -10.0; y < 10; y += 4) {
      c.drawLine(Offset(8, y), Offset(8, y + 2), dash);
    }
    c.drawPath(_star(const Offset(-6, 0), 7, 3), _fill(Colors.white));
    c.drawRRect(
      RRect.fromLTRBR(11.5, -5, 16.5, 5, const Radius.circular(1)),
      _fill(Colors.white.withValues(alpha: 0.5)),
    );
    c.restore();

    // confetti
    c.drawRect(const Rect.fromLTWH(13, 16, 3, 3), _fill(_amber));
    c.save();
    c.translate(48, 18);
    c.rotate(0.6);
    c.drawRect(const Rect.fromLTWH(-1.5, -3, 3, 6), _fill(_orange));
    c.restore();
    c.drawCircle(const Offset(20, 12), 1.5, _fill(_deep));
  }

  void _scooter(Canvas c) {
    _shadow(c, 52, 44);
    final tyre = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2;
    // wheels
    for (final x in [18.0, 46.0]) {
      c.drawCircle(Offset(x, 46), 5.5, _fill(Colors.white));
      c.drawCircle(Offset(x, 46), 5.5, tyre);
      c.drawCircle(Offset(x, 46), 1.6, _fill(_orange));
    }
    // body
    final body = Path()
      ..moveTo(14, 44)
      ..quadraticBezierTo(14, 36, 24, 36)
      ..lineTo(38, 36)
      ..quadraticBezierTo(42, 36, 44, 44)
      ..lineTo(40, 44)
      ..lineTo(40, 41)
      ..lineTo(22, 41)
      ..lineTo(22, 44)
      ..close();
    c.drawPath(body, _fill(_orange));
    // front column and handle
    c.drawLine(const Offset(44, 42), const Offset(42, 26), Paint()
      ..color = _deep
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round);
    c.drawLine(const Offset(38, 25), const Offset(46, 25), Paint()
      ..color = _ink
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round);
    // seat
    c.drawRRect(RRect.fromLTRBR(18, 33, 32, 37, const Radius.circular(2)), _fill(_ink));
    // rider: body, arm, helmet
    c.drawRRect(RRect.fromLTRBR(23, 21, 31, 34, const Radius.circular(3.5)), _fill(_amber));
    c.drawLine(const Offset(30, 25), const Offset(41, 25), Paint()
      ..color = _amber
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round);
    c.drawCircle(const Offset(27, 16), 5.2, _fill(Colors.white));
    c.drawArc(Rect.fromCircle(center: const Offset(27, 16), radius: 5.2), math.pi, math.pi, true, _fill(_deep));
    c.drawRRect(RRect.fromLTRBR(28, 15, 33, 18, const Radius.circular(1.5)), _fill(_ink));
    // speed lines
    final speed = Paint()
      ..color = _peach
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    c.drawLine(const Offset(5, 30), const Offset(12, 30), speed);
    c.drawLine(const Offset(3, 36), const Offset(10, 36), speed);
  }

  void _car(Canvas c) {
    _shadow(c, 52, 46);
    final body = Path()
      ..moveTo(9, 44)
      ..lineTo(9, 37)
      ..quadraticBezierTo(9, 34, 13, 33)
      ..lineTo(19, 24)
      ..quadraticBezierTo(21, 22, 24, 22)
      ..lineTo(40, 22)
      ..quadraticBezierTo(43, 22, 45, 24)
      ..lineTo(51, 33)
      ..quadraticBezierTo(55, 34, 55, 37)
      ..lineTo(55, 44)
      ..close();
    c.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF6FE0E5), _deep],
        ).createShader(const Rect.fromLTWH(9, 22, 46, 22)),
    );
    // windows
    c.drawPath(
      Path()
        ..moveTo(21, 32)
        ..lineTo(25, 25.5)
        ..lineTo(31, 25.5)
        ..lineTo(31, 32)
        ..close(),
      _fill(Colors.white),
    );
    c.drawPath(
      Path()
        ..moveTo(34, 32)
        ..lineTo(34, 25.5)
        ..lineTo(40, 25.5)
        ..lineTo(44, 32)
        ..close(),
      _fill(Colors.white),
    );
    // lights
    c.drawCircle(const Offset(52, 38), 1.8, _fill(const Color(0xFFFFE08A)));
    c.drawCircle(const Offset(12, 38), 1.6, _fill(const Color(0xFFFF4D4D)));
    // wheels
    for (final x in [20.0, 44.0]) {
      c.drawCircle(Offset(x, 44), 5.2, _fill(_ink));
      c.drawCircle(Offset(x, 44), 2.2, _fill(Colors.white));
    }
  }

  Path _star(Offset center, double outer, double inner) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? outer : inner;
      final a = -math.pi / 2 + i * math.pi / 5;
      final p = center + Offset(math.cos(a) * r, math.sin(a) * r);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  bool shouldRepaint(covariant _ServiceArtPainter old) => old.art != art;
}
