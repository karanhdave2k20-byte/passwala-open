import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/pass_theme.dart';

/// The pictures of Passwala, drawn by the app itself.
///
/// One small world for both apps: day in light mode, and the same street at
/// night with lit windows in dark mode. Being drawn, they are sharp on every
/// phone and need no picture files to load. The same file is in both apps.
enum Scene {
  /// A street of local shops with a map pin over one of them.
  shops,

  /// A home being repaired: ladder, toolbox and paint roller.
  services,

  /// Garba night: stage, lights, dhol and dandiya.
  events,

  /// An auto and a scooter on the road between two pins.
  rides,

  /// A phone with a code and a shield, for the login pages.
  login,

  /// A shop beside sales bars that go up.
  growth,

  /// A calendar and coins, for plans and payments.
  plans,

  /// One vehicle on the road.
  bike,
  auto,
  car,
}

class SceneArt extends StatelessWidget {
  const SceneArt(this.scene, {super.key});

  final Scene scene;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _ScenePainter(scene, PassTheme.dark),
        child: const SizedBox.expand(),
      ),
    ),
  );
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.scene, this.night);

  final Scene scene;
  final bool night;
  late Canvas c;

  Color _of(int day, int dark) => Color(night ? dark : day);
  Color get sky1 => _of(0xFFFFE9D8, 0xFF10262C);
  Color get sky2 => _of(0xFFD9F4F2, 0xFF1D4045);
  Color get far => _of(0xFFBFE7E6, 0xFF1A353B);
  Color get near => _of(0xFFA5DAD9, 0xFF234850);
  Color get ground => _of(0xFFCDEBDD, 0xFF14292B);
  Color get path => _of(0xFFF6E3D3, 0xFF22363B);
  Color get road => _of(0xFF56636B, 0xFF1F2B30);
  Color get white => _of(0xFFFFFFFF, 0xFFDCE8EA);
  Color get cream => _of(0xFFFFF6EC, 0xFF3A4A50);
  Color get peach => _of(0xFFFFD9BE, 0xFF4B4745);
  Color get mint => _of(0xFFCFF1E6, 0xFF2F4F4D);
  Color get aqua => _of(0xFF45C3CB, 0xFF3FB4BC);
  Color get teal => _of(0xFF0F8791, 0xFF1D7C85);
  Color get coral => _of(0xFFF58A6B, 0xFFE07C60);
  Color get amber => _of(0xFFF7BE4D, 0xFFF2B94A);
  Color get leaf => _of(0xFF57B88B, 0xFF2F7F62);
  Color get ink => _of(0xFF2B3A42, 0xFF0C1518);
  Color get wood => _of(0xFFB9805A, 0xFF7C5A45);

  /// Window glass: cool by day, lit at night.
  Color get glass => _of(0xFFBDEBEE, 0xFFFFD98A);

  Paint _p(Color color) => Paint()
    ..color = color
    ..isAntiAlias = true;
  Paint _s(Color color, double w) => _p(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void box(double x, double y, double w, double h, Color color, [double r = 0]) =>
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), _p(color));
  void dot(double x, double y, double r, Color color) => c.drawCircle(Offset(x, y), r, _p(color));
  void line(double x, double y, double x2, double y2, Color color, double w) =>
      c.drawLine(Offset(x, y), Offset(x2, y2), _s(color, w));
  void poly(List<double> v, Color color) {
    final p = Path()..moveTo(v[0], v[1]);
    for (var i = 2; i < v.length; i += 2) {
      p.lineTo(v[i], v[i + 1]);
    }
    c.drawPath(p..close(), _p(color));
  }

  @override
  void paint(Canvas canvas, Size size) {
    c = canvas;
    // Every scene is drawn on 400 x 200 and fills its box; the ground stays.
    const w = 400.0, h = 200.0;
    final single = scene.index >= Scene.bike.index;
    final zoom = max(size.width / w, size.height / h);
    c.save();
    c.clipRect(Offset.zero & size);
    c.translate((size.width - w * zoom) / 2, size.height - h * zoom);
    c.scale(zoom);
    final area = Rect.fromLTWH(-200, -400, 800, 600);
    c.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [sky1, sky2],
        ).createShader(const Rect.fromLTWH(0, 0, 400, 160)),
    );
    if (single) {
      // A tile shows only the middle, so the vehicle is drawn larger.
      box(-200, 158, 800, 60, road);
      box(-200, 154, 800, 5, ground);
      c.translate(200, 160);
      c.scale(2.1);
      switch (scene) {
        case Scene.bike:
          _scooter(0, 0);
        case Scene.auto:
          _rickshaw(0, 0);
        default:
          _car(0, 0);
      }
      c.restore();
      return;
    }
    _backdrop();
    switch (scene) {
      case Scene.shops:
        _shops();
      case Scene.services:
        _services();
      case Scene.events:
        _events();
      case Scene.rides:
        _rides();
      case Scene.login:
        _login();
      case Scene.growth:
        _growth();
      case Scene.plans:
        _plans();
      default:
    }
    c.restore();
  }

  void _backdrop() {
    if (night) {
      final rnd = Random(7);
      for (var i = 0; i < 26; i++) {
        dot(rnd.nextDouble() * 400, rnd.nextDouble() * 84, .5 + rnd.nextDouble() * .8, const Color(0xAAFFFFFF));
      }
      final moon = Path()..addOval(Rect.fromCircle(center: const Offset(338, 36), radius: 15));
      final bite = Path()..addOval(Rect.fromCircle(center: const Offset(331, 31), radius: 13));
      c.drawPath(Path.combine(PathOperation.difference, moon, bite), _p(const Color(0xFFF7E7BF)));
    } else {
      dot(338, 38, 26, const Color(0x55FFC98F));
      dot(338, 38, 17, const Color(0xFFFFC47E));
      _cloud(66, 34, 1);
      _cloud(238, 24, .75);
    }
    // Far skyline: temple tops, a dome and houses.
    const tops = [92, 78, 100, 70, 88, 104, 82, 74, 96, 86, 72, 98, 80, 90];
    for (var i = 0; i < tops.length; i++) {
      box(-14 + i * 31.0, tops[i].toDouble(), 28, 100, far, 3);
    }
    for (final x in const [92.0, 299.0]) {
      c.drawPath(
        Path()
          ..moveTo(x - 13, 90)
          ..quadraticBezierTo(x - 9, 62, x, 48)
          ..quadraticBezierTo(x + 9, 62, x + 13, 90)
          ..close(),
        _p(far),
      );
      line(x, 48, x, 40, far, 1.6);
    }
    for (var i = 0; i < 9; i++) {
      dot(i * 52.0 - 6, 158, 24.0 + (i % 3) * 5, near);
    }
    box(-200, 160, 800, 60, ground);
  }

  void _cloud(double x, double y, double s) {
    const k = Color(0xCCFFFFFF);
    dot(x, y, 9 * s, k);
    dot(x + 11 * s, y - 4 * s, 11 * s, k);
    dot(x + 24 * s, y, 9 * s, k);
    box(x - 6 * s, y, 36 * s, 9 * s, k, 5 * s);
  }

  void _tree(double x, double y, double s) {
    box(x - 2 * s, y - 20 * s, 4 * s, 20 * s, wood, 1);
    dot(x, y - 30 * s, 13 * s, leaf);
    dot(x - 9 * s, y - 23 * s, 9 * s, leaf);
    dot(x + 9 * s, y - 23 * s, 9 * s, leaf);
    dot(x - 3 * s, y - 34 * s, 4 * s, Color.lerp(leaf, white, .25)!);
  }

  void _lamp(double x, double y) {
    line(x, y, x, y - 52, ink, 2.4);
    line(x, y - 52, x + 9, y - 52, ink, 2.4);
    if (night) dot(x + 10, y - 47, 13, const Color(0x44FFD98A));
    dot(x + 10, y - 48, 4, amber);
  }

  void _awning(double x, double y, double w, double h, Color a, Color b) {
    const n = 6;
    final s = w / n;
    for (var i = 0; i < n; i++) {
      final col = i.isEven ? a : b;
      box(x + i * s, y, s + .3, h, col);
      c.drawArc(Rect.fromLTWH(x + i * s, y + h - s / 2, s, s), 0, pi, true, _p(col));
    }
    box(x - 2, y - 3, w + 4, 5, Color.lerp(a, ink, .25)!, 2);
  }

  /// A small shop: [kind] 0 fruit, 1 clothes, 2 cakes.
  void _shop(double x, double y, double w, double h, Color wall, Color tone, int kind) {
    box(x, y - h, w, h, wall, 4);
    box(x + w * .2, y - h - 9, w * .6, 16, Color.lerp(tone, ink, .12)!, 4);
    for (var i = 0; i < 3; i++) {
      dot(x + w * (.35 + i * .15), y - h - 1, 2, white);
    }
    final dx = x + w * .66, ww = w * .5;
    box(dx, y - h * .54, w * .24, h * .54, Color.lerp(tone, ink, .3)!, 2);
    box(dx + 2.5, y - h * .5, w * .24 - 5, h * .28, glass, 1.5);
    dot(dx + 3.4, y - h * .16, 1.2, amber);
    box(x + w * .09, y - h * .54, ww, h * .36, glass, 2);
    final wy = y - h * .18;
    for (var i = 0; i < 3; i++) {
      final ix = x + w * .09 + ww * (.2 + i * .3);
      switch (kind) {
        case 0:
          dot(ix, wy - 4, 4, [coral, amber, leaf][i]);
          dot(ix + 3.4, wy - 9, 3.4, [amber, leaf, coral][i]);
        case 1:
          poly([ix - 6, wy - 16, ix - 2, wy - 18, ix + 2, wy - 18, ix + 6, wy - 16, ix + 4, wy - 11, ix + 3, wy - 12, ix + 3, wy - 3, ix - 3, wy - 3, ix - 3, wy - 12, ix - 4, wy - 11], [coral, teal, amber][i]);
        default:
          box(ix - 5, wy - 7, 10, 7, [peach, coral, wood][i], 1.5);
          box(ix - 5, wy - 10, 10, 4, white, 2);
          dot(ix, wy - 11.5, 1.7, coral);
      }
    }
    box(x + w * .06, wy, ww + w * .06, 4, wood, 1.5);
    _awning(x - 2, y - h * .84, w + 4, h * .17, tone, white);
  }

  void _pin(double x, double y, double s, Color color) {
    c.drawOval(Rect.fromCenter(center: Offset(x, y + 1), width: 14 * s, height: 4 * s), _p(const Color(0x22000000)));
    c.drawPath(
      Path()
        ..moveTo(x, y)
        ..cubicTo(x - 5 * s, y - 9 * s, x - 13 * s, y - 14 * s, x - 13 * s, y - 24 * s)
        ..arcToPoint(Offset(x + 13 * s, y - 24 * s), radius: Radius.circular(13 * s))
        ..cubicTo(x + 13 * s, y - 14 * s, x + 5 * s, y - 9 * s, x, y)
        ..close(),
      _p(color),
    );
    dot(x, y - 24 * s, 6 * s, white);
  }

  void _shops() {
    box(-200, 172, 800, 40, path);
    _tree(22, 174, 1.15);
    _shop(48, 172, 88, 76, peach, coral, 0);
    _shop(152, 172, 100, 90, cream, aqua, 2);
    _shop(268, 172, 88, 74, mint, amber, 1);
    _lamp(142, 176);
    _tree(378, 175, 1.25);
    _pin(202, 66, 1.05, coral);
    // Fruit crates in front.
    box(60, 172, 22, 11, wood, 2);
    dot(66, 171, 4, coral);
    dot(73, 170, 4, amber);
    dot(79, 171, 3.4, leaf);
    box(300, 173, 18, 10, wood, 2);
    dot(305, 171, 4, leaf);
    dot(312, 171, 4, leaf);
  }

  void _house(double x, double y) {
    box(x + 12, y - 70, 116, 70, cream, 3);
    poly([x, y - 66, x + 70, y - 116, x + 140, y - 66, x + 130, y - 62, x + 70, y - 104, x + 10, y - 62], teal);
    poly([x + 14, y - 65, x + 70, y - 105, x + 126, y - 65], cream);
    dot(x + 70, y - 80, 9, glass);
    c.drawCircle(Offset(x + 70, y - 80), 9, _s(teal, 2.4));
    box(x + 40, y - 50, 32, 28, glass, 3);
    line(x + 56, y - 50, x + 56, y - 22, white, 2);
    line(x + 40, y - 36, x + 72, y - 36, white, 2);
    box(x + 88, y - 50, 28, 50, coral, 3);
    dot(x + 110, y - 24, 2, amber);
  }

  void _services() {
    box(-200, 174, 800, 40, path);
    _tree(40, 175, 1.2);
    _house(120, 174);
    // Ladder against the roof.
    line(286, 176, 262, 88, wood, 4);
    line(302, 176, 278, 88, wood, 4);
    for (var i = 0; i < 6; i++) {
      line(266 + i * 3.8, 100 + i * 13.5, 280 + i * 3.8, 100 + i * 13.5, wood, 3);
    }
    // Paint: a stripe half done, and the roller.
    box(137, 136, 11, 38, aqua, 2);
    box(131, 128, 22, 10, coral, 4);
    line(131, 133, 124, 133, ink, 2.4);
    line(124, 133, 124, 145, ink, 2.4);
    box(121, 145, 6, 14, amber, 2);
    // Toolbox with a wrench and a screwdriver.
    line(338, 150, 332, 122, _of(0xFF8FA2AB, 0xFF7E929B), 5);
    c.drawArc(Rect.fromCircle(center: const Offset(330, 116), radius: 7), .1, 4.7, false, _s(_of(0xFF8FA2AB, 0xFF7E929B), 5));
    line(356, 150, 360, 130, ink, 2.6);
    box(356, 112, 8, 20, amber, 3);
    c.drawArc(const Rect.fromLTWH(336, 138, 24, 20), pi, pi, false, _s(ink, 3));
    box(318, 148, 60, 30, coral, 5);
    box(318, 158, 60, 4, Color.lerp(coral, ink, .22)!);
    box(343, 155, 10, 10, amber, 2);
    // Bulb and water drop bubbles.
    dot(84, 92, 17, white);
    dot(84, 89, 7, amber);
    box(80.5, 95, 7, 5, _of(0xFF8FA2AB, 0xFF5E7079), 1.5);
    dot(298, 58, 15, white);
    c.drawPath(
      Path()
        ..moveTo(298, 48)
        ..quadraticBezierTo(306, 58, 304, 62)
        ..arcToPoint(const Offset(292, 62), radius: const Radius.circular(6))
        ..quadraticBezierTo(290, 58, 298, 48),
      _p(aqua),
    );
  }

  void _dancer(double x, double y, Color dress, Color top, bool left) {
    final d = left ? 1.0 : -1.0;
    const skin = Color(0xFFC98B62);
    // Chaniya (wide skirt) with a border, blouse, head and bun.
    c.drawPath(
      Path()
        ..moveTo(x - 5, y - 32)
        ..quadraticBezierTo(x - 22, y - 12, x - 24, y - 4)
        ..quadraticBezierTo(x, y + 4, x + 24, y - 4)
        ..quadraticBezierTo(x + 22, y - 12, x + 5, y - 32)
        ..close(),
      _p(dress),
    );
    c.drawPath(
      Path()
        ..moveTo(x - 22, y - 9)
        ..quadraticBezierTo(x, y - 1, x + 22, y - 9),
      _s(amber, 2.6),
    );
    box(x - 6, y - 46, 12, 16, top, 4);
    line(x + 5 * d, y - 42, x + 17 * d, y - 54, skin, 3.4);
    line(x - 5 * d, y - 42, x - 15 * d, y - 34, skin, 3.4);
    line(x + 12 * d, y - 48, x + 26 * d, y - 64, wood, 2.6);
    line(x - 10 * d, y - 30, x - 24 * d, y - 40, wood, 2.6);
    dot(x, y - 53, 6.4, skin);
    c.drawArc(Rect.fromCircle(center: Offset(x, y - 54), radius: 7), pi, pi, true, _p(ink));
    dot(x - 6 * d, y - 57, 3.4, ink);
  }

  void _events() {
    // It is always evening at the garba.
    c.drawRect(
      const Rect.fromLTWH(-200, -400, 800, 600),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: night
              ? const [Color(0xFF10262C), Color(0xFF274D55)]
              : const [Color(0xFFBCEBEC), Color(0xFFFFE3CB)],
        ).createShader(const Rect.fromLTWH(0, 0, 400, 170)),
    );
    final beam = _of(0x66FFFFFF, 0x22FFE3A0);
    poly([70, 20, 100, 170, 190, 170], beam);
    poly([330, 20, 210, 170, 300, 170], beam);
    // Stage arch with a toran.
    box(92, 46, 12, 126, teal, 4);
    box(296, 46, 12, 126, teal, 4);
    box(84, 36, 232, 18, teal, 8);
    for (var i = 0; i < 11; i++) {
      final x = 108 + i * 18.4;
      poly([x - 7, 54, x + 7, 54, x, 70], [coral, amber, aqua][i % 3]);
    }
    // Strings of lights.
    for (final (a, b) in const [(-20.0, 92.0), (308.0, 420.0)]) {
      c.drawPath(Path()..moveTo(a, 30)..quadraticBezierTo((a + b) / 2, 74, b, 44), _s(ink, 1.4));
      for (var i = 1; i < 6; i++) {
        final t = i / 6, u = 1 - t;
        final x = u * u * a + 2 * u * t * (a + b) / 2 + t * t * b;
        final y = u * u * 30 + 2 * u * t * 74 + t * t * 44;
        dot(x, y + 5, 7, const Color(0x44FFD98A));
        dot(x, y + 4, 3.4, i.isEven ? amber : coral);
      }
    }
    box(-200, 168, 800, 60, _of(0xFFF1C9A8, 0xFF20363B));
    c.drawOval(const Rect.fromLTWH(96, 160, 208, 24), _p(_of(0xFFFFE9D6, 0xFF2C484E)));
    // Garbo (the lit pot) in the middle.
    c.drawOval(const Rect.fromLTWH(180, 134, 40, 34), _p(coral));
    box(190, 128, 20, 9, Color.lerp(coral, ink, .18)!, 3);
    for (var i = 0; i < 5; i++) {
      dot(187 + i * 6.5, 150, 2, i.isEven ? amber : white);
    }
    dot(200, 120, 13, const Color(0x55FFD98A));
    c.drawPath(
      Path()
        ..moveTo(200, 108)
        ..quadraticBezierTo(208, 119, 200, 127)
        ..quadraticBezierTo(192, 119, 200, 108),
      _p(amber),
    );
    _dancer(142, 172, coral, teal, true);
    _dancer(258, 172, aqua, coral, false);
    _dancer(64, 182, amber, coral, true);
    _dancer(336, 182, _of(0xFF9A86E0, 0xFF8674CC), amber, false);
    // Dhol.
    box(362, 160, 34, 22, wood, 9);
    dot(364, 171, 10, cream);
    line(376, 160, 372, 182, white, 1.4);
    line(386, 160, 382, 182, white, 1.4);
  }

  void _wheel(double x, double y, double r) {
    dot(x, y, r, _of(0xFF27333A, 0xFF0A1113));
    dot(x, y, r * .5, _of(0xFFD5DEE2, 0xFF8A9BA3));
  }

  /// Vehicles stand on y with their middle on x, about 90 wide.
  void _rickshaw(double x, double y) {
    c.save();
    c.translate(x, y);
    c.drawOval(const Rect.fromLTWH(-44, -4, 90, 8), _p(const Color(0x33000000)));
    c.drawPath(
      Path()
        ..moveTo(-40, -12)
        ..lineTo(-40, -44)
        ..quadraticBezierTo(-39, -58, -26, -59)
        ..lineTo(14, -59)
        ..quadraticBezierTo(24, -58, 30, -42)
        ..lineTo(40, -26)
        ..quadraticBezierTo(43, -20, 42, -12)
        ..close(),
      _p(_of(0xFF2FA27A, 0xFF2A8C6B)),
    );
    c.drawPath(
      Path()
        ..moveTo(-41, -40)
        ..quadraticBezierTo(-40, -60, -26, -61)
        ..lineTo(14, -61)
        ..quadraticBezierTo(25, -60, 30, -44)
        ..lineTo(24, -44)
        ..lineTo(24, -48)
        ..lineTo(-41, -48)
        ..close(),
      _p(amber),
    );
    box(-30, -46, 28, 22, ink.withValues(alpha: .75), 3);
    box(-28, -32, 24, 8, coral, 3);
    poly([4, -46, 18, -46, 28, -27, 4, -27], glass);
    box(-40, -20, 81, 4, amber);
    dot(39, -22, 3.4, const Color(0xFFFFF0B8));
    _wheel(-24, -8, 9);
    _wheel(30, -8, 9);
    c.restore();
  }

  void _scooter(double x, double y) {
    c.save();
    c.translate(x, y);
    c.drawOval(const Rect.fromLTWH(-36, -4, 74, 8), _p(const Color(0x33000000)));
    _wheel(-24, -9, 9.5);
    _wheel(26, -9, 9.5);
    line(26, -12, 16, -46, _of(0xFF8FA2AB, 0xFF7E929B), 4);
    c.drawPath(
      Path()
        ..moveTo(-34, -20)
        ..quadraticBezierTo(-32, -34, -14, -34)
        ..lineTo(-2, -34)
        ..quadraticBezierTo(0, -17, 8, -17)
        ..lineTo(14, -17)
        ..lineTo(9, -42)
        ..lineTo(19, -44)
        ..quadraticBezierTo(29, -24, 21, -9)
        ..lineTo(-10, -9)
        ..quadraticBezierTo(-14, -22, -34, -20)
        ..close(),
      _p(aqua),
    );
    box(-31, -40, 30, 7, ink, 3.5);
    line(16, -47, 7, -52, ink, 3.4);
    dot(20, -44, 4, const Color(0xFFFFF0B8));
    // Helmet waiting on the seat.
    c.drawArc(const Rect.fromLTWH(-28, -60, 24, 26), pi, pi, true, _p(coral));
    box(-28, -48, 24, 8, coral, 2);
    box(-15, -50, 11, 7, ink, 2);
    c.restore();
  }

  void _car(double x, double y) {
    c.save();
    c.translate(x, y);
    c.drawOval(const Rect.fromLTWH(-46, -4, 94, 8), _p(const Color(0x33000000)));
    c.drawPath(
      Path()
        ..moveTo(-30, -28)
        ..quadraticBezierTo(-24, -48, -12, -49)
        ..lineTo(8, -49)
        ..quadraticBezierTo(16, -48, 27, -28)
        ..close(),
      _p(Color.lerp(coral, ink, .12)!),
    );
    poly([-24, -29, -17, -44, -4, -44, -4, -29], glass);
    poly([0, -29, 0, -44, 8, -44, 19, -29], glass);
    box(-45, -31, 91, 22, coral, 9);
    box(-44, -17, 89, 4, Color.lerp(coral, ink, .22)!);
    dot(42, -23, 3.6, const Color(0xFFFFF0B8));
    box(-45, -26, 5, 6, _of(0xFFC4433F, 0xFFB03A37), 2);
    box(-12, -25, 8, 2.4, white, 1);
    _wheel(-24, -9, 9.5);
    _wheel(25, -9, 9.5);
    c.restore();
  }

  void _rides() {
    box(-200, 150, 800, 80, road);
    box(-200, 146, 800, 6, path);
    for (var i = -2; i < 12; i++) {
      box(i * 44.0, 178, 24, 3.4, _of(0xFFF3F6F7, 0xFF62757D), 2);
    }
    // The way from pin to pin.
    final route = Path()
      ..moveTo(52, 118)
      ..cubicTo(120, 40, 250, 150, 348, 92);
    for (final m in route.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 11) {
        c.drawPath(m.extractPath(d, d + 5), _s(teal, 3.2));
      }
    }
    _pin(52, 120, 1, aqua);
    _pin(348, 94, 1.15, coral);
    _tree(14, 148, 1);
    _tree(388, 148, 1.1);
    c.save();
    c.translate(148, 170);
    c.scale(1.12);
    _rickshaw(0, 0);
    c.restore();
    _scooter(270, 172);
  }

  void _login() {
    box(-200, 174, 800, 40, path);
    c.save();
    c.translate(-56, 0);
    _shop(76, 174, 78, 66, peach, coral, 0);
    c.restore();
    c.save();
    c.translate(230, 0);
    _shop(76, 174, 78, 66, mint, amber, 1);
    c.restore();
    // Phone.
    box(158, 22, 84, 166, ink, 15);
    box(163, 27, 74, 156, cream, 11);
    box(187, 30, 26, 5, ink, 3);
    c.drawPath(
      Path()
        ..moveTo(200, 50)
        ..lineTo(222, 58)
        ..cubicTo(222, 82, 214, 92, 200, 99)
        ..cubicTo(186, 92, 178, 82, 178, 58)
        ..close(),
      _p(aqua),
    );
    c.drawPath(
      Path()
        ..moveTo(190, 74)
        ..lineTo(197, 82)
        ..lineTo(211, 66),
      _s(white, 5),
    );
    for (var i = 0; i < 6; i++) {
      box(170 + i * 10.4, 113, 8, 11, i < 4 ? aqua : _of(0xFFE1EAEC, 0xFF54666D), 2);
    }
    box(172, 138, 56, 15, _of(0xFF17242A, 0xFFE9F3F4), 7);
    box(184, 162, 32, 5, _of(0xFFD9E4E6, 0xFF54666D), 2.5);
    // Message bubble with the code.
    box(250, 44, 60, 28, white, 9);
    poly([254, 66, 246, 80, 268, 70], white);
    for (var i = 0; i < 4; i++) {
      dot(264 + i * 11.0, 58, 3, _of(0xFF0F8791, 0xFF0F6F78));
    }
    _pin(122, 100, .9, coral);
  }

  void _growth() {
    box(-200, 174, 800, 40, path);
    _tree(30, 175, 1.1);
    _shop(54, 174, 112, 96, cream, aqua, 0);
    const hs = [28.0, 48.0, 70.0, 100.0];
    final tones = [amber, coral, aqua, teal];
    for (var i = 0; i < 4; i++) {
      final x = 206 + i * 40.0;
      box(x, 174 - hs[i], 28, hs[i], tones[i], 5);
      box(x + 4, 178 - hs[i], 5, hs[i] - 10, const Color(0x33FFFFFF), 2.5);
    }
    c.drawPath(
      Path()
        ..moveTo(204, 130)
        ..quadraticBezierTo(280, 116, 336, 54),
      _s(_of(0xFF2B3A42, 0xFFDCE8EA), 4.5),
    );
    poly([346, 42, 326, 50, 340, 64], _of(0xFF2B3A42, 0xFFDCE8EA));
    for (final (x, y, r) in const [(190.0, 88.0, 10.0), (246.0, 72.0, 8.0)]) {
      dot(x, y, r, amber);
      c.drawCircle(Offset(x, y), r * .66, _s(Color.lerp(amber, ink, .22)!, 1.5));
    }
  }

  void _plans() {
    box(-200, 174, 800, 40, path);
    _tree(36, 175, 1.2);
    _tree(366, 175, 1.1);
    // Calendar.
    box(136, 56, 112, 118, white, 12);
    box(136, 56, 112, 28, coral, 12);
    box(136, 72, 112, 12, coral);
    for (final x in const [160.0, 224.0]) {
      box(x - 3, 46, 6, 20, ink, 3);
    }
    for (var r = 0; r < 4; r++) {
      for (var k = 0; k < 5; k++) {
        final on = r * 5 + k < 12;
        box(148 + k * 18.6, 94 + r * 18.6, 13, 13, on ? aqua : _of(0xFFE4ECEE, 0xFFAFC0C5), 4);
      }
    }
    // Coins.
    for (var i = 0; i < 5; i++) {
      box(264, 164 - i * 10.0, 48, 11, i.isEven ? amber : Color.lerp(amber, ink, .16)!, 5);
    }
    dot(288, 104, 17, amber);
    c.drawCircle(const Offset(288, 104), 12, _s(Color.lerp(amber, ink, .2)!, 2));
    line(282, 98, 294, 98, ink, 2);
    line(282, 103, 294, 103, ink, 2);
    line(286, 103, 292, 111, ink, 2);
    c.save();
    c.translate(92, 176);
    c.scale(.9);
    _scooter(0, 0);
    c.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.scene != scene || old.night != night;
}
