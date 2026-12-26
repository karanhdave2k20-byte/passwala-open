import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'depth3d.dart' show motionOff;

/// The Passwala crew: small cartoon friends drawn in code, so they are ours,
/// stay sharp at every size and add nothing to the app size. Each one is an
/// everyday thing from the neighbourhood with the same face: big eyes, pink
/// cheeks and a smile. They bob, blink and wave, and hop when tapped.
///
/// The same file is used in the customer and the vendor app.
enum Toon {
  /// Rupi, the rupee coin: wallet, payments, transactions.
  rupi,

  /// Tiko, the ticket: events and shows.
  tiko,

  /// Thelo, the shopping bag: cart, shops, saved products.
  thelo,

  /// Dabbo, the parcel: products and orders.
  dabbo,

  /// Chai, the clay tea cup: "nothing here yet, sit for a while".
  chai,

  /// Riku, the auto rickshaw: rides.
  riku,

  /// Pano, the tool box: home services.
  pano,

  /// Shodhu, the magnifier: search found nothing.
  shodhu,

  /// Pinu, the map pin: addresses and location.
  pinu,

  /// Taru, the calendar: bookings and appointments.
  taru,

  /// Vaatu, the speech bubble: chat, support, community.
  vaatu,

  /// Filmi, the clapper board: movies.
  filmi,

  /// Dil, the heart: saved things and reviews.
  dil,

  /// Taalo, the lock: password and security.
  taalo,

  /// Davai, the capsule: pharmacy and clinics.
  davai,

  /// Dumbo, the dumbbell: gym and sports.
  dumbo,
}

enum ToonMood { happy, sad, thinking }

/// Picks the friend that fits an icon (for screens that only know an icon).
Toon toonForWord(String word) {
  final w = word.toLowerCase();
  bool has(List<String> l) => l.any(w.contains);
  if (has(['wallet', 'pay', 'money', 'earning', 'payout', 'transaction', 'offer', 'coupon'])) return Toon.rupi;
  if (has(['ticket', 'event', 'pass', 'attendee', 'tour'])) return Toon.tiko;
  if (has(['appointment', 'booking', 'schedule'])) return Toon.taru;
  if (has(['service'])) return Toon.pano;
  if (has(['order', 'product', 'stock', 'catalog', 'inventory'])) return Toon.dabbo;
  if (has(['chat', 'message', 'inquir', 'conversation', 'support', 'review'])) return Toon.vaatu;
  if (has(['ride', 'trip'])) return Toon.riku;
  if (has(['search', 'found', 'match'])) return Toon.shodhu;
  return Toon.chai;
}

class PassToon extends StatefulWidget {
  const PassToon(this.toon, {super.key, this.size = 120, this.mood = ToonMood.happy});

  final Toon toon;
  final double size;
  final ToonMood mood;

  @override
  State<PassToon> createState() => _PassToonState();
}

class _PassToonState extends State<PassToon> with TickerProviderStateMixin {
  AnimationController? _loop;
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Still for people who asked their phone for less motion, and in tests.
    final off = motionOff(context) || MediaQuery.disableAnimationsOf(context);
    if (!off && _loop == null) {
      _loop = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 4000),
      )..repeat(count: 3);
    } else if (off && _loop != null) {
      _loop!.dispose();
      _loop = null;
    }
  }

  @override
  void dispose() {
    _loop?.dispose();
    _hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: GestureDetector(
        onTap: () {
          if (!motionOff(context)) _hop.forward(from: 0);
        },
        child: RepaintBoundary(
          child: SizedBox.square(
            dimension: widget.size,
            child: AnimatedBuilder(
              animation: Listenable.merge([?_loop, _hop]),
              builder: (_, _) => CustomPaint(
                painter: _ToonPainter(
                  widget.toon,
                  _hop.isAnimating ? ToonMood.happy : widget.mood,
                  _loop?.value ?? 0.25,
                  math.sin(_hop.value * math.pi),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _ink = Color(0xFF2A2118);
const _gold = Color(0xFFF0BE4B);
const _goldLight = Color(0xFFFBDD8E);
const _goldDeep = Color(0xFFC98F22);
const _violet = Color(0xFF63D5DC);
const _violetDeep = Color(0xFF1C8E99);
const _green = Color(0xFF6FD3A5);
const _greenDeep = Color(0xFF2F8F68);
const _blue = Color(0xFF8FBEF9);
const _blueDeep = Color(0xFF3F74B8);
const _rose = Color(0xFFF58CA0);
const _roseDeep = Color(0xFFBF4F68);
const _clay = Color(0xFFD98A5B);
const _clayDeep = Color(0xFF9C5530);
const _cream = Color(0xFFFFF4DC);

/// Everything is drawn on a 100 x 100 board and scaled to the widget.
class _ToonPainter extends CustomPainter {
  _ToonPainter(this.toon, this.mood, this.t, this.hop);

  final Toon toon;
  final ToonMood mood;
  final double t; // 0..1, one idle loop
  final double hop; // 0..1..0 after a tap

  late Canvas _c;

  double get _sway => math.sin(t * 2 * math.pi);

  Paint _fill(Color c) => Paint()
    ..color = c
    ..isAntiAlias = true;
  Paint _line(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;
  RRect _box(double x, double y, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

  /// A body: soft light from the top left and a darker rim.
  void _body(Path p, Color light, Color deep) {
    final r = p.getBounds();
    _c.drawPath(
      p,
      Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(light, Colors.white, 0.28)!, light, Color.lerp(light, deep, 0.45)!],
          stops: const [0, 0.45, 1],
        ).createShader(r),
    );
    _c.drawPath(p, _line(deep, 2.2));
  }

  void _shine(double x, double y, double w, double h, [double a = 0.45]) {
    _c.save();
    _c.translate(x, y);
    _c.rotate(-0.5);
    _c.drawOval(Rect.fromCenter(center: Offset.zero, width: w, height: h), _fill(Colors.white.withValues(alpha: a)));
    _c.restore();
  }

  void _legs(double left, double right, double y, Color c) {
    // Both feet leave the floor in a hop, so the legs only stretch a little.
    for (final x in [left, right]) {
      _c.drawLine(Offset(x, y - 3), Offset(x, y + 7), _line(c, 3.4));
      _c.drawOval(Rect.fromCenter(center: Offset(x + (x < 50 ? -1.4 : 1.4), y + 8), width: 9, height: 5), _fill(c));
    }
  }

  /// Left arm hangs, right arm waves (both up when happy after a tap).
  void _arms(double left, double right, double y, Color c) {
    final p = _line(c, 3.4);
    final up = hop > 0.05;
    final l = Path()..moveTo(left, y);
    if (up) {
      l.quadraticBezierTo(left - 8, y - 2, left - 9, y - 11);
    } else {
      l.quadraticBezierTo(left - 7, y + 2, left - 6, y + 9 + _sway * 0.8);
    }
    _c.drawPath(l, p);
    final r = Path()..moveTo(right, y);
    if (mood == ToonMood.sad && !up) {
      r.quadraticBezierTo(right + 7, y + 2, right + 6, y + 9);
    } else if (mood == ToonMood.thinking && !up) {
      r.quadraticBezierTo(right + 9, y + 6, right + 1, y - 1);
    } else {
      final wave = math.sin(t * 8 * math.pi) * 2.4;
      r.quadraticBezierTo(right + 8, y - 1, right + 9 + wave, y - 11);
    }
    _c.drawPath(r, p);
  }

  /// The family face. [s] = 1 is a face about 34 wide.
  void _face(double x, double y, [double s = 1]) {
    final blink = hop == 0 && t > 0.94 && t < 0.98;
    final look = mood == ToonMood.thinking ? const Offset(1.2, -1.4) : Offset(_sway * 0.5, 0);
    for (final d in const [-1, 1]) {
      final e = Offset(x + d * 9 * s, y);
      if (blink) {
        _c.drawLine(e.translate(-3 * s, 0), e.translate(3 * s, 0), _line(_ink, 1.9 * s));
      } else if (hop > 0.05) {
        // Happy closed eyes: ^ ^
        _c.drawPath(
          Path()
            ..moveTo(e.dx - 3.6 * s, e.dy + 1.6 * s)
            ..quadraticBezierTo(e.dx, e.dy - 4.6 * s, e.dx + 3.6 * s, e.dy + 1.6 * s),
          _line(_ink, 2.1 * s),
        );
      } else {
        _c.drawOval(Rect.fromCenter(center: e, width: 8.2 * s, height: 9.8 * s), _fill(_ink));
        final g = e + look * s;
        _c.drawCircle(g.translate(1.3 * s, -2 * s), 1.75 * s, _fill(Colors.white));
        _c.drawCircle(g.translate(-1.3 * s, 1.9 * s), 0.9 * s, _fill(Colors.white.withValues(alpha: 0.85)));
      }
      if (mood == ToonMood.sad) {
        _c.drawLine(e.translate(d * 4.2 * s, -6.6 * s), e.translate(d * -1.6 * s, -8.6 * s), _line(_ink, 1.5 * s));
      }
      _c.drawOval(
        Rect.fromCenter(center: Offset(x + d * 15 * s, y + 6 * s), width: 6.4 * s, height: 3.8 * s),
        _fill(const Color(0xFFFF7D8C).withValues(alpha: 0.6)),
      );
    }
    final m = Offset(x, y + 6.6 * s);
    switch (mood) {
      case ToonMood.happy:
        final open = Path()
          ..moveTo(m.dx - 4.4 * s, m.dy - 0.6 * s)
          ..quadraticBezierTo(m.dx, m.dy + 0.6 * s, m.dx + 4.4 * s, m.dy - 0.6 * s)
          ..quadraticBezierTo(m.dx + 3.6 * s, m.dy + 6 * s, m.dx, m.dy + 6 * s)
          ..quadraticBezierTo(m.dx - 3.6 * s, m.dy + 6 * s, m.dx - 4.4 * s, m.dy - 0.6 * s)
          ..close();
        _c.drawPath(open, _fill(_ink));
        _c.save();
        _c.clipPath(open);
        _c.drawOval(Rect.fromCenter(center: m.translate(0, 6 * s), width: 6 * s, height: 5 * s), _fill(const Color(0xFFFF7D8C)));
        _c.restore();
      case ToonMood.sad:
        _c.drawPath(
          Path()
            ..moveTo(m.dx - 3.4 * s, m.dy + 3.4 * s)
            ..quadraticBezierTo(m.dx, m.dy - 1 * s, m.dx + 3.4 * s, m.dy + 3.4 * s),
          _line(_ink, 1.9 * s),
        );
      case ToonMood.thinking:
        _c.drawOval(Rect.fromCenter(center: m.translate(1.6 * s, 2 * s), width: 3.6 * s, height: 4.2 * s), _fill(_ink));
    }
  }

  void _sparkle(double x, double y, double r, Color c) {
    final k = r * (0.75 + 0.25 * math.sin((t + x / 100) * 4 * math.pi));
    final p = Path()
      ..moveTo(x, y - k)
      ..quadraticBezierTo(x, y, x + k, y)
      ..quadraticBezierTo(x, y, x, y + k)
      ..quadraticBezierTo(x, y, x - k, y)
      ..quadraticBezierTo(x, y, x, y - k);
    _c.drawPath(p, _fill(c));
  }

  @override
  void paint(Canvas canvas, Size size) {
    _c = canvas;
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final lift = _sway * 1.4 - hop * 11 - (hop > 0 ? 0 : 1);
    // Floor shadow.
    final sh = 1 - (hop * 0.35) + _sway * 0.03;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(50, 95), width: 44 * sh, height: 5 * sh),
      _fill(const Color(0xFF000000).withValues(alpha: 0.34)),
    );
    if (mood != ToonMood.sad) {
      _sparkle(12, 24, 4.4, _goldLight);
      _sparkle(90, 58, 3.2, _violet);
      _sparkle(84, 14, 2.8, _cream);
    }
    canvas.translate(0, lift);
    // A tiny lean, around the feet.
    canvas.translate(50, 92);
    canvas.rotate(_sway * 0.022);
    canvas.translate(-50, -92);
    switch (toon) {
      case Toon.rupi:
        _rupi();
      case Toon.tiko:
        _tiko();
      case Toon.thelo:
        _thelo();
      case Toon.dabbo:
        _dabbo();
      case Toon.chai:
        _chai();
      case Toon.riku:
        _riku();
      case Toon.pano:
        _pano();
      case Toon.shodhu:
        _shodhu();
      case Toon.pinu:
        _pinu();
      case Toon.taru:
        _taru();
      case Toon.vaatu:
        _vaatu();
      case Toon.filmi:
        _filmi();
      case Toon.dil:
        _dil();
      case Toon.taalo:
        _taalo();
      case Toon.davai:
        _davai();
      case Toon.dumbo:
        _dumbo();
    }
    canvas.restore();
  }

  void _rupi() {
    _legs(40, 60, 84, _goldDeep);
    _arms(21, 79, 56, _goldDeep);
    _body(Path()..addOval(Rect.fromCircle(center: const Offset(50, 52), radius: 31)), _gold, _goldDeep);
    _c.drawCircle(const Offset(50, 52), 25.5, _line(_goldDeep.withValues(alpha: 0.5), 1.4));
    // A small rupee sign on the forehead.
    final p = _line(const Color(0xFF7A5310), 2.2);
    _c.drawLine(const Offset(44, 31), const Offset(56, 31), p);
    _c.drawLine(const Offset(44, 35.4), const Offset(56, 35.4), p);
    _c.drawPath(
      Path()
        ..moveTo(44, 31)
        ..lineTo(47.5, 31)
        ..cubicTo(55, 31, 55, 39.6, 47.5, 39.6)
        ..lineTo(45, 39.6)
        ..lineTo(53, 45),
      p,
    );
    _shine(31, 35, 5, 12);
    _face(50, 55);
  }

  void _tiko() {
    _legs(40, 60, 80, _violetDeep);
    _arms(16, 84, 54, _violetDeep);
    final ticket = Path()
      ..addRRect(_box(15, 30, 70, 48, 8));
    final cut = Path()
      ..addOval(Rect.fromCircle(center: const Offset(31, 30), radius: 5))
      ..addOval(Rect.fromCircle(center: const Offset(31, 78), radius: 5));
    _body(Path.combine(PathOperation.difference, ticket, cut), _violet, _violetDeep);
    for (var y = 39.0; y < 72; y += 6) {
      _c.drawLine(Offset(31, y), Offset(31, y + 2.4), _line(_violetDeep, 1.8));
    }
    _sparkle(22.6, 54, 5, _goldLight);
    // Party hat.
    final hat = Path()
      ..moveTo(47, 31)
      ..lineTo(60, 8)
      ..lineTo(70, 31)
      ..close();
    _body(hat, _gold, _goldDeep);
    _c.drawCircle(const Offset(60, 8), 3.6, _fill(_rose));
    _shine(76, 38, 4, 7, 0.35);
    _face(58, 53, 0.95);
  }

  void _thelo() {
    _c.drawArc(const Rect.fromLTWH(35, 12, 30, 34), math.pi, math.pi, false, _line(_goldDeep, 3.8));
    _legs(40, 60, 84, _goldDeep);
    _arms(21, 79, 56, _goldDeep);
    final bag = Path()
      ..moveTo(26, 30)
      ..lineTo(74, 30)
      ..quadraticBezierTo(77, 30, 77.6, 33)
      ..lineTo(82, 77)
      ..quadraticBezierTo(82, 84, 75, 84)
      ..lineTo(25, 84)
      ..quadraticBezierTo(18, 84, 18, 77)
      ..lineTo(22.4, 33)
      ..quadraticBezierTo(23, 30, 26, 30)
      ..close();
    _body(bag, _gold, _goldDeep);
    // Bandhani dots along the hem.
    for (var i = 0; i < 8; i++) {
      _c.drawCircle(Offset(25.5 + i * 7, 78), 1.5, _fill(i.isEven ? _cream : _roseDeep));
    }
    // A leaf of coriander peeking out.
    _c.drawPath(
      Path()
        ..moveTo(66, 30)
        ..quadraticBezierTo(62, 20, 70, 16)
        ..quadraticBezierTo(76, 23, 70, 30)
        ..close(),
      _fill(_green),
    );
    _shine(28, 41, 4, 10);
    _face(50, 53);
  }

  void _dabbo() {
    _legs(40, 60, 84, _clayDeep);
    _arms(19, 81, 60, _clayDeep);
    _body(Path()..addRRect(_box(20, 36, 60, 48, 6)), const Color(0xFFE0A878), _clayDeep);
    // Open flaps.
    _body(
      Path()
        ..moveTo(21, 38)
        ..lineTo(47, 38)
        ..lineTo(38, 25)
        ..lineTo(11, 28)
        ..close(),
      const Color(0xFFEBBE93),
      _clayDeep,
    );
    _body(
      Path()
        ..moveTo(79, 38)
        ..lineTo(53, 38)
        ..lineTo(62, 25)
        ..lineTo(89, 28)
        ..close(),
      const Color(0xFFEBBE93),
      _clayDeep,
    );
    _c.drawRect(const Rect.fromLTWH(46, 73, 8, 10), _fill(_goldLight.withValues(alpha: 0.9)));
    _shine(27, 48, 3.6, 8, 0.35);
    _face(50, 55);
  }

  void _chai() {
    // Steam.
    for (final x in const [40.0, 51.0, 62.0]) {
      final s = math.sin((t * 2 + x / 40) * math.pi) * 2;
      _c.drawPath(
        Path()
          ..moveTo(x, 27)
          ..quadraticBezierTo(x + 4 + s, 21, x, 16)
          ..quadraticBezierTo(x - 4 + s, 11, x + 1, 6),
        _line(Colors.white.withValues(alpha: 0.42), 2.6),
      );
    }
    _legs(42, 58, 84, _clayDeep);
    _arms(22, 78, 54, _clayDeep);
    final cup = Path()
      ..moveTo(20, 35)
      ..lineTo(80, 35)
      ..quadraticBezierTo(77, 58, 70, 78)
      ..quadraticBezierTo(68, 84, 62, 84)
      ..lineTo(38, 84)
      ..quadraticBezierTo(32, 84, 30, 78)
      ..quadraticBezierTo(23, 58, 20, 35)
      ..close();
    _body(cup, _clay, _clayDeep);
    // The tea.
    _c.drawOval(const Rect.fromLTWH(20, 28, 60, 14), _fill(_clayDeep));
    _c.drawOval(const Rect.fromLTWH(23.5, 30, 53, 10), _fill(const Color(0xFFE9B67C)));
    // Painted ring on the clay.
    _c.drawPath(
      Path()
        ..moveTo(29, 74)
        ..quadraticBezierTo(50, 80, 71, 74),
      _line(_cream.withValues(alpha: 0.75), 1.8),
    );
    _shine(29, 50, 3.8, 9, 0.35);
    _face(50, 55);
  }

  void _riku() {
    // Wheels first, the body sits on them.
    for (final x in const [27.0, 73.0]) {
      _c.drawCircle(Offset(x, 83), 8.4, _fill(const Color(0xFF3A3F4C)));
      _c.drawCircle(Offset(x, 83), 3.8, _fill(_cream));
      _c.save();
      _c.translate(x, 83);
      _c.rotate(t * 4 * math.pi);
      _c.drawLine(const Offset(-3, 0), const Offset(3, 0), _line(const Color(0xFF3A3F4C), 1.2));
      _c.restore();
    }
    _arms(12, 88, 60, _greenDeep);
    // Yellow hood.
    final hood = Path()
      ..moveTo(19, 50)
      ..quadraticBezierTo(19, 17, 50, 17)
      ..quadraticBezierTo(81, 17, 81, 50)
      ..close();
    _body(hood, _gold, _goldDeep);
    // Windscreen, where the face looks out.
    _c.drawRRect(_box(25, 28, 50, 30, 11), _fill(_cream));
    _c.drawRRect(_box(25, 28, 50, 30, 11), _line(_goldDeep, 1.8));
    // Green front.
    final front = Path()
      ..moveTo(13, 56)
      ..lineTo(87, 56)
      ..quadraticBezierTo(90, 80, 80, 80)
      ..lineTo(20, 80)
      ..quadraticBezierTo(10, 80, 13, 56)
      ..close();
    _body(front, _green, _greenDeep);
    _c.drawCircle(const Offset(50, 67), 5.8, _fill(_goldLight));
    _c.drawCircle(const Offset(50, 67), 5.8, _line(_greenDeep, 1.8));
    _c.drawCircle(const Offset(24, 66), 2.8, _fill(const Color(0xFFFFB26B)));
    _c.drawCircle(const Offset(76, 66), 2.8, _fill(const Color(0xFFFFB26B)));
    _face(50, 40, 0.9);
  }

  void _pano() {
    _legs(38, 62, 84, _greenDeep);
    _arms(17, 83, 60, _greenDeep);
    // Tools sticking out.
    _c.save();
    _c.translate(33, 34);
    _c.rotate(-0.25);
    _c.drawRRect(_box(-2.6, -16, 5.2, 24, 2), _fill(const Color(0xFFC6CBD6)));
    _c.drawPath(
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(0, -18), radius: 6.6))
        ..addRect(const Rect.fromLTWH(-2, -26, 4, 8))
        ..fillType = PathFillType.evenOdd,
      _fill(const Color(0xFFC6CBD6)),
    );
    _c.restore();
    _c.save();
    _c.translate(68, 34);
    _c.rotate(0.2);
    _c.drawRRect(_box(-2, -16, 4, 14, 1.4), _fill(const Color(0xFFC6CBD6)));
    _c.drawRRect(_box(-4, -4, 8, 14, 3), _fill(_rose));
    _c.restore();
    _c.drawArc(const Rect.fromLTWH(38, 24, 24, 26), math.pi, math.pi, false, _line(_greenDeep, 4));
    _body(Path()..addRRect(_box(17, 38, 66, 46, 9)), _green, _greenDeep);
    _c.drawLine(const Offset(19, 47), const Offset(81, 47), _line(_greenDeep.withValues(alpha: 0.7), 1.8));
    _c.drawRRect(_box(45.5, 43, 9, 8, 2.4), _fill(_goldLight));
    _c.drawRRect(_box(45.5, 43, 9, 8, 2.4), _line(_goldDeep, 1.4));
    _shine(25, 56, 3.6, 8, 0.4);
    _face(50, 62, 0.95);
  }

  void _shodhu() {
    // The handle is the body's tail.
    _c.drawLine(const Offset(67, 68), const Offset(83, 84), _line(_blueDeep, 9));
    _c.drawLine(const Offset(70, 71), const Offset(82, 83), _line(_blue, 4.6));
    _legs(38, 54, 84, _blueDeep);
    _arms(16, 76, 50, _blueDeep);
    _body(Path()..addOval(Rect.fromCircle(center: const Offset(46, 48), radius: 32)), _blue, _blueDeep);
    _c.drawCircle(const Offset(46, 48), 24.5, _fill(const Color(0xFFEAF3FF)));
    _c.drawCircle(const Offset(46, 48), 24.5, _line(_blueDeep, 1.8));
    _c.drawArc(Rect.fromCircle(center: const Offset(46, 48), radius: 19.5), math.pi * 1.05, 0.8, false, _line(Colors.white, 3));
    _face(46, 47, 0.98);
  }

  void _pinu() {
    _arms(22, 78, 46, _roseDeep);
    final pin = Path()
      ..moveTo(50, 92)
      ..cubicTo(40, 74, 19, 62, 19, 41)
      ..cubicTo(19, 22, 33, 10, 50, 10)
      ..cubicTo(67, 10, 81, 22, 81, 41)
      ..cubicTo(81, 62, 60, 74, 50, 92)
      ..close();
    _body(pin, _rose, _roseDeep);
    _c.drawCircle(const Offset(50, 41), 22, _fill(_cream));
    _c.drawCircle(const Offset(50, 41), 22, _line(_roseDeep, 1.6));
    _shine(29, 26, 4.4, 9);
    _face(50, 40, 0.95);
  }

  void _taru() {
    _legs(40, 60, 84, _blueDeep);
    _arms(19, 81, 60, _blueDeep);
    _body(Path()..addRRect(_box(20, 22, 60, 62, 10)), _cream, _blueDeep);
    // Blue head strip, only the top corners are round.
    final strip = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          const Rect.fromLTWH(20, 22, 60, 16),
          topLeft: const Radius.circular(10),
          topRight: const Radius.circular(10),
        ),
      );
    _body(strip, _blue, _blueDeep);
    for (final x in const [35.0, 65.0]) {
      _c.drawLine(Offset(x, 16), Offset(x, 28), _line(_goldLight, 4.4));
    }
    _c.drawCircle(const Offset(72, 77), 2, _fill(_rose));
    for (final x in const [28.0, 39.0, 50.0, 61.0]) {
      _c.drawCircle(Offset(x, 77), 2, _fill(_blue.withValues(alpha: 0.7)));
    }
    _face(50, 53);
  }

  void _vaatu() {
    _legs(42, 60, 80, _violetDeep);
    _arms(17, 83, 50, _violetDeep);
    final b = Path.combine(
      PathOperation.union,
      Path()..addRRect(_box(16, 22, 68, 55, 25)),
      Path()
        ..moveTo(24, 62)
        ..quadraticBezierTo(24, 80, 14, 86)
        ..quadraticBezierTo(32, 86, 42, 74)
        ..close(),
    );
    _body(b, _violet, _violetDeep);
    // A second, tiny bubble with dots.
    _body(Path()..addRRect(_box(68, 8, 26, 17, 8.5)), _goldLight, _goldDeep);
    for (var i = 0; i < 3; i++) {
      final up = math.max(0, math.sin((t * 4 - i * 0.25) * 2 * math.pi)) * 1.6;
      _c.drawCircle(Offset(75.0 + i * 6, 16.5 - up), 1.6, _fill(const Color(0xFF7A5310)));
    }
    _shine(29, 33, 4.4, 9);
    _face(50, 47);
  }

  void _filmi() {
    _legs(40, 60, 84, const Color(0xFF515A70));
    _arms(18, 82, 62, const Color(0xFF515A70));
    _body(Path()..addRRect(_box(19, 41, 62, 43, 6)), const Color(0xFF9AA6C2), const Color(0xFF515A70));
    // The clapper snaps a little.
    _c.save();
    _c.translate(20, 40);
    _c.rotate(-0.24 - math.max(0, _sway) * 0.1);
    _c.drawRRect(_box(0, -12, 62, 12, 3), _fill(_cream));
    _c.clipRRect(_box(0, -12, 62, 12, 3));
    for (var x = 2.0; x < 66; x += 15) {
      _c.drawPath(
        Path()
          ..moveTo(x, -12)
          ..lineTo(x + 7, -12)
          ..lineTo(x + 1, 0)
          ..lineTo(x - 6, 0)
          ..close(),
        _fill(const Color(0xFF3A3F4C)),
      );
    }
    _c.restore();
    _shine(26, 52, 3.4, 7, 0.35);
    _face(50, 58);
  }

  void _dil() {
    _legs(43, 57, 83, _roseDeep);
    _arms(18, 82, 50, _roseDeep);
    final h = Path()
      ..moveTo(50, 85)
      ..cubicTo(26, 70, 14, 56, 14, 40)
      ..cubicTo(14, 17, 42, 14, 50, 32)
      ..cubicTo(58, 14, 86, 17, 86, 40)
      ..cubicTo(86, 56, 74, 70, 50, 85)
      ..close();
    _body(h, _rose, _roseDeep);
    _shine(27, 33, 6, 11);
    _face(50, 48);
  }

  void _taalo() {
    _c.drawArc(const Rect.fromLTWH(32, 10, 36, 48), math.pi, math.pi, false, _line(const Color(0xFF8D94A5), 7.4));
    _c.drawArc(const Rect.fromLTWH(32, 10, 36, 48), math.pi, math.pi, false, _line(const Color(0xFFD5D9E2), 3.4));
    _legs(40, 60, 84, _goldDeep);
    _arms(20, 80, 60, _goldDeep);
    _body(Path()..addRRect(_box(21, 35, 58, 49, 13)), _gold, _goldDeep);
    _shine(29, 45, 4, 9);
    _face(50, 53);
    _c.drawCircle(const Offset(50, 73.4), 2.8, _fill(_ink));
    _c.drawRRect(_box(48.9, 73.6, 2.2, 6.4, 1), _fill(_ink));
  }

  void _davai() {
    _legs(41, 59, 85, _roseDeep);
    _arms(25, 75, 56, _roseDeep);
    final all = Path()..addRRect(_box(26, 12, 48, 74, 24));
    _body(all, _cream, _roseDeep);
    // Rose top half.
    _body(
      Path.combine(PathOperation.intersect, all, Path()..addRect(const Rect.fromLTWH(20, 8, 60, 31))),
      _rose,
      _roseDeep,
    );
    final p = _line(Colors.white, 3.6);
    _c.drawLine(const Offset(50, 20), const Offset(50, 32), p);
    _c.drawLine(const Offset(44, 26), const Offset(56, 26), p);
    _face(50, 55, 0.92);
  }

  void _dumbo() {
    _legs(41, 59, 80, _blueDeep);
    _arms(20, 80, 40, _blueDeep);
    for (final x in const [6.0, 82.0]) {
      _body(Path()..addRRect(_box(x, 38, 12, 34, 5)), const Color(0xFF9AA6C2), const Color(0xFF515A70));
    }
    for (final x in const [14.0, 72.0]) {
      _body(Path()..addRRect(_box(x, 31, 14, 48, 6)), const Color(0xFF9AA6C2), const Color(0xFF515A70));
    }
    _body(Path()..addRRect(_box(24, 34, 52, 42, 16)), _blue, _blueDeep);
    // Sweat band.
    _c.drawPath(
      Path()
        ..moveTo(28, 41)
        ..quadraticBezierTo(50, 34, 72, 41),
      _line(_rose, 4.6),
    );
    _face(50, 54, 0.95);
  }

  @override
  bool shouldRepaint(_ToonPainter o) => o.t != t || o.hop != hop || o.mood != mood || o.toon != toon;
}
