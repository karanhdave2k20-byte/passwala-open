import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'motion.dart';
import 'pass_anim.dart';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';

/// Depth and 3D feel for Passwala, made in code (no extra packages):
/// perspective tilt, glossy 3D icons, a mascot, a heart burst, a pin drop,
/// confetti, count-up numbers and a 3D logo reveal.
///
/// It is "pseudo 3D": gradients, light, shadow and perspective transforms,
/// not a real-time 3D engine. Everything finishes by itself, except the soft
/// idle loops (mascot, floating), which stop when the phone asks for reduced
/// motion and never run in tests.
///
/// The same file is used in the customer and the vendor app.

const _orange = PassColor(0xFF17A9B4, 0xFF17A9B4);
const _orangeLight = PassColor(0xFF6FE0E5, 0xFF6FE0E5);
const _orangeDeep = PassColor(0xFF0A7480, 0xFF0A7480);

bool get _inTest {
  try {
    return !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
  } catch (_) {
    return false;
  }
}

/// True only in tests, so screens there settle. On a phone the animations
/// always run: many phones have the Android "animator scale" turned off in
/// developer options or by battery saver, and that must not switch off the
/// whole app's motion.
bool motionOff(BuildContext context) => _inTest;

// ---------------------------------------------------------------------------
//  Tilt3D: a card that leans toward the finger with perspective, then settles.
// ---------------------------------------------------------------------------
class Tilt3D extends StatefulWidget {
  const Tilt3D({
    super.key,
    required this.child,
    this.maxAngle = 0.16,
    this.depth = 0.96,
  });

  final Widget child;

  /// Biggest lean, in radians (0.16 is about 9 degrees).
  final double maxAngle;

  /// Scale while pressed (the card sinks a little).
  final double depth;

  @override
  State<Tilt3D> createState() => _Tilt3DState();
}

class _Tilt3DState extends State<Tilt3D> {
  double _rx = 0;
  double _ry = 0;
  bool _down = false;

  void _aim(PointerEvent e) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final s = box.size;
    final dx = ((e.localPosition.dx / s.width) - 0.5) * 2; // -1..1
    final dy = ((e.localPosition.dy / s.height) - 0.5) * 2;
    setState(() {
      _down = true;
      _ry = dx.clamp(-1, 1) * widget.maxAngle;
      _rx = -dy.clamp(-1, 1) * widget.maxAngle;
    });
  }

  void _release() {
    if (!mounted) return;
    setState(() {
      _down = false;
      _rx = 0;
      _ry = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _aim,
      onPointerMove: _aim,
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: AnimatedContainer(
        duration: Duration(milliseconds: _down ? 90 : 320),
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        transformAlignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..rotateX(_rx)
          ..rotateY(_ry)
          ..scaleByDouble(_down ? widget.depth : 1, _down ? widget.depth : 1, 1, 1),
        child: widget.child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
//  Glossy3DIcon: an icon on a lit, glossy tile that floats above its shadow.
// ---------------------------------------------------------------------------
class Glossy3DIcon extends StatefulWidget {
  const Glossy3DIcon({
    super.key,
    required this.icon,
    this.size = 64,
    this.colors = const [_orangeLight, _orangeDeep],
    this.iconColor = Colors.white,
    this.float = false,
  });

  final IconData icon;
  final double size;
  final List<Color> colors;
  final Color iconColor;

  /// Bobs gently up and down (off in tests and with reduced motion).
  final bool float;

  @override
  State<Glossy3DIcon> createState() => _Glossy3DIconState();
}

class _Glossy3DIconState extends State<Glossy3DIcon>
    with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = widget.float && !motionOff(context);
    if (on && _c == null) {
      _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))
        ..repeat(reverse: true, count: 4);
    } else if (!on && _c != null) {
      _c!.dispose();
      _c = null;
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  Widget _tile(double lift) {
    final s = widget.size;
    return SizedBox(
      width: s,
      height: s * 1.14,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          // Contact shadow on the "floor": smaller when the tile is higher.
          Positioned(
            bottom: 0,
            child: Container(
              width: s * (0.74 - lift * 0.05),
              height: s * 0.1,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(s),
                color: widget.colors.last.withValues(alpha: 0.28 - lift * 0.05),
                boxShadow: [BoxShadow(color: widget.colors.last.withValues(alpha: 0.22), blurRadius: s * 0.16)],
              ),
            ),
          ),
          Positioned(
            top: -lift * s * 0.05,
            child: Container(
              width: s,
              height: s,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(s * 0.3),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: widget.colors,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.colors.last.withValues(alpha: 0.38),
                    blurRadius: s * 0.28,
                    offset: Offset(0, s * 0.14),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Gloss: a soft light across the top half.
                  Positioned(
                    top: s * 0.04,
                    left: s * 0.08,
                    right: s * 0.08,
                    height: s * 0.42,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(s * 0.26),
                          bottom: Radius.circular(s * 0.5),
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.5),
                            Colors.white.withValues(alpha: 0.02),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Icon(
                    widget.icon,
                    size: s * 0.5,
                    color: widget.iconColor,
                    shadows: [
                      Shadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: s * 0.1, offset: Offset(0, s * 0.04)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return RepaintBoundary(child: _tile(0));
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: c,
        builder: (context, _) => _tile(Curves.easeInOut.transform(c.value)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
//  PassMascot: "Pinny", the Passwala map-pin character.
// ---------------------------------------------------------------------------
enum MascotMood { idle, happy, sad, thinking }

class PassMascot extends StatefulWidget {
  const PassMascot({super.key, this.mood = MascotMood.idle, this.size = 140});

  final MascotMood mood;
  final double size;

  @override
  State<PassMascot> createState() => _PassMascotState();
}

class _PassMascotState extends State<PassMascot>
    with TickerProviderStateMixin {
  AnimationController? _c;

  /// One-shot reaction to a tap: Pinny hops and turns happy.
  late final AnimationController _tap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = !motionOff(context);
    if (on && _c == null) {
      _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))
        ..repeat(count: 3);
    } else if (!on && _c != null) {
      _c!.dispose();
      _c = null;
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    _tap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return PassAnim('mascot', width: widget.size, height: widget.size * 1.12, fallback: Semantics(
      label: 'Passwala mascot',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!motionOff(context)) _tap.forward(from: 0);
        },
        child: RepaintBoundary(
          child: SizedBox(
            width: widget.size,
            height: widget.size * 1.12,
            child: AnimatedBuilder(
              animation: Listenable.merge([?c, _tap]),
              builder: (context, _) {
                final tapping = _tap.isAnimating;
                final t = c?.value ?? 0;
                final mood = tapping ? MascotMood.happy : widget.mood;
                final hop = tapping ? math.sin(_tap.value * math.pi) : 0.0;
                final w = widget.size;
                final bob = math.sin(t * 2 * math.pi) * w * 0.02 - hop * w * 0.14;
                final file = tapping
                    ? 'mascot_cheer'
                    : switch (mood) {
                        MascotMood.idle => 'mascot_idle',
                        MascotMood.happy => 'mascot_happy',
                        MascotMood.sad => 'mascot_sad',
                        MascotMood.thinking => 'mascot_thinking',
                      };
                return Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    // Floor shadow, smaller while Pinny is up in the air.
                    Positioned(
                      bottom: w * 0.02,
                      child: Container(
                        width: w * (0.42 - (bob < 0 ? -bob : 0) / w * 0.5),
                        height: w * 0.05,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(w),
                          color: _orangeDeep.withValues(alpha: 0.16),
                          boxShadow: [BoxShadow(color: _orangeDeep.withValues(alpha: 0.12), blurRadius: w * 0.04)],
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(0, bob),
                      child: Image.asset(
                        'assets/images/3d/$file.webp',
                        width: w,
                        height: w * 1.1,
                        fit: BoxFit.contain,
                        cacheWidth: (w * 3).round(),
                        gaplessPlayback: true,
                        // No picture: the mascot drawn in code.
                        errorBuilder: (_, _, _) => SizedBox(
                          width: w,
                          height: w * 1.12,
                          child: CustomPaint(
                            painter: _MascotPainter(
                              mood,
                              t,
                              hop: hop,
                              cheer: tapping ? _tap.value : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
    );
  }
}

class _MascotPainter extends CustomPainter {
  _MascotPainter(this.mood, this.t, {this.hop = 0, this.cheer});
  final MascotMood mood;
  final double t; // 0..1, one full loop
  final double hop; // 0..1, how high Pinny is jumping after a tap
  final double? cheer; // 0..1 while reacting to a tap (the hand waves faster)

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final bob = math.sin(t * 2 * math.pi) * w * 0.025 - hop * w * 0.14; // floating up and down, hopping on tap
    final lift = (math.sin(t * 2 * math.pi) + 1) / 2;

    // Floor shadow shrinks as the body rises.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w / 2, size.height * 0.95), width: w * (0.52 - lift * 0.08), height: w * 0.075),
      Paint()
        ..color = _orangeDeep.withValues(alpha: 0.24 - lift * 0.06)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.03),
    );

    canvas.save();
    canvas.translate(0, bob);
    final cx = w / 2;
    final top = size.height * 0.04;
    final bodyH = size.height * 0.84;

    // The pin body: round on top, pointed at the bottom.
    final body = Path()
      ..moveTo(cx, top + bodyH)
      ..cubicTo(cx - w * 0.1, top + bodyH * 0.8, cx - w * 0.44, top + bodyH * 0.62, cx - w * 0.44, top + bodyH * 0.38)
      ..cubicTo(cx - w * 0.44, top + bodyH * 0.1, cx - w * 0.24, top, cx, top)
      ..cubicTo(cx + w * 0.24, top, cx + w * 0.44, top + bodyH * 0.1, cx + w * 0.44, top + bodyH * 0.38)
      ..cubicTo(cx + w * 0.44, top + bodyH * 0.62, cx + w * 0.1, top + bodyH * 0.8, cx, top + bodyH)
      ..close();
    final bounds = body.getBounds();
    canvas.drawShadow(body, _orangeDeep, w * 0.05, true);
    canvas.drawPath(
      body,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.55),
          radius: 1.15,
          colors: [PassColor(0xFF35CBD5, 0xFF35CBD5), _orangeLight, _orangeDeep],
          stops: [0, 0.45, 1],
        ).createShader(bounds),
    );
    // Soft rim light on the right edge (studio light from the left).
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.02
        ..color = Colors.white.withValues(alpha: 0.16),
    );
    // Gloss highlight.
    final gloss = Path()
      ..addOval(Rect.fromLTWH(cx - w * 0.3, top + bodyH * 0.06, w * 0.34, bodyH * 0.18));
    canvas.save();
    canvas.translate(cx - w * 0.3, top + bodyH * 0.06);
    canvas.rotate(-0.5);
    canvas.translate(-(cx - w * 0.3), -(top + bodyH * 0.06));
    canvas.drawPath(gloss, Paint()..color = Colors.white.withValues(alpha: 0.38));
    canvas.restore();

    // Face on a white "hole" like a map pin.
    final faceC = Offset(cx, top + bodyH * 0.38);
    final faceR = w * 0.27;
    canvas.drawCircle(faceC, faceR, Paint()..color = Colors.white);
    canvas.drawCircle(
      faceC,
      faceR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.012
        ..color = _orangeDeep.withValues(alpha: 0.18),
    );

    // Eyes: blink near the end of every loop.
    final blink = (t > 0.92 && t < 0.97);
    final eyeY = faceC.dy - faceR * 0.12;
    final eyeDx = faceR * 0.4;
    final ink = const Color(0xFF0E2023);
    for (final s in [-1.0, 1.0]) {
      final e = Offset(faceC.dx + s * eyeDx, eyeY);
      if (blink || mood == MascotMood.happy) {
        // A happy arc (or a closed eye while blinking).
        final p = Path()
          ..moveTo(e.dx - faceR * 0.16, e.dy + faceR * 0.04)
          ..quadraticBezierTo(e.dx, e.dy - faceR * (blink && mood != MascotMood.happy ? -0.02 : 0.22), e.dx + faceR * 0.16, e.dy + faceR * 0.04);
        canvas.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.03
            ..strokeCap = StrokeCap.round
            ..color = ink,
        );
      } else {
        canvas.drawOval(Rect.fromCenter(center: e, width: faceR * 0.3, height: faceR * 0.38), Paint()..color = ink);
        final look = mood == MascotMood.thinking ? Offset(faceR * 0.04, -faceR * 0.05) : Offset.zero;
        canvas.drawCircle(e + Offset(faceR * 0.04, -faceR * 0.07) + look, faceR * 0.06, Paint()..color = Colors.white);
      }
    }
    // Cheeks.
    final cheek = Paint()..color = const Color(0xFFFFB38F).withValues(alpha: 0.5);
    canvas.drawOval(Rect.fromCenter(center: Offset(faceC.dx - faceR * 0.62, faceC.dy + faceR * 0.28), width: faceR * 0.3, height: faceR * 0.18), cheek);
    canvas.drawOval(Rect.fromCenter(center: Offset(faceC.dx + faceR * 0.62, faceC.dy + faceR * 0.28), width: faceR * 0.3, height: faceR * 0.18), cheek);

    // Mouth by mood.
    final mouth = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.028
      ..strokeCap = StrokeCap.round
      ..color = ink;
    final my = faceC.dy + faceR * 0.4;
    switch (mood) {
      case MascotMood.sad:
        canvas.drawPath(Path()..moveTo(faceC.dx - faceR * 0.2, my + faceR * 0.1)..quadraticBezierTo(faceC.dx, my - faceR * 0.12, faceC.dx + faceR * 0.2, my + faceR * 0.1), mouth);
        // A tear.
        canvas.drawOval(Rect.fromCenter(center: Offset(faceC.dx + eyeDx + faceR * 0.1, eyeY + faceR * 0.38), width: faceR * 0.1, height: faceR * 0.16), Paint()..color = const Color(0xFF60A5FA));
      case MascotMood.thinking:
        canvas.drawLine(Offset(faceC.dx - faceR * 0.14, my + faceR * 0.04), Offset(faceC.dx + faceR * 0.16, my - faceR * 0.02), mouth);
      case MascotMood.happy:
        final smile = Path()
          ..moveTo(faceC.dx - faceR * 0.26, my - faceR * 0.04)
          ..quadraticBezierTo(faceC.dx, my + faceR * 0.34, faceC.dx + faceR * 0.26, my - faceR * 0.04)
          ..close();
        canvas.drawPath(smile, Paint()..color = ink);
        canvas.drawOval(Rect.fromCenter(center: Offset(faceC.dx, my + faceR * 0.14), width: faceR * 0.22, height: faceR * 0.12), Paint()..color = const Color(0xFFFF7A7A));
      case MascotMood.idle:
        canvas.drawPath(Path()..moveTo(faceC.dx - faceR * 0.2, my)..quadraticBezierTo(faceC.dx, my + faceR * 0.22, faceC.dx + faceR * 0.2, my), mouth);
    }

    // A little waving hand on the right when happy; a thought bubble when thinking.
    if (mood == MascotMood.happy) {
      final wave = math.sin((cheer ?? t) * 2 * math.pi * (cheer == null ? 3 : 4)) * 0.35;
      canvas.save();
      canvas.translate(cx + w * 0.42, top + bodyH * 0.55);
      canvas.rotate(-0.6 + wave);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(0, -w * 0.05, w * 0.2, w * 0.1), Radius.circular(w * 0.05)),
        Paint()..color = _orangeLight,
      );
      canvas.restore();
    } else if (mood == MascotMood.thinking) {
      final b = Paint()..color = Colors.white;
      final edge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.012
        ..color = _orange.withValues(alpha: 0.4);
      for (final d in [(0.62, 0.05, 0.03), (0.74, -0.02, 0.045), (0.88, -0.1, 0.07)]) {
        final o = Offset(cx + w * d.$1 * 0.5 + w * 0.1, top + bodyH * 0.18 + w * d.$2 * 0.5);
        canvas.drawCircle(o, w * d.$3, b);
        canvas.drawCircle(o, w * d.$3, edge);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MascotPainter old) =>
      old.mood != mood || old.t != t || old.hop != hop || old.cheer != cheer;
}

// ---------------------------------------------------------------------------
//  HeartBurst: a heart that pops and throws small hearts when turned on.
// ---------------------------------------------------------------------------
class HeartBurst extends StatefulWidget {
  const HeartBurst({super.key, required this.active, required this.child});

  /// The burst plays when this turns from false to true.
  final bool active;
  final Widget child;

  @override
  State<HeartBurst> createState() => _HeartBurstState();
}

class _HeartBurstState extends State<HeartBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  @override
  void didUpdateWidget(HeartBurst old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active && !motionOff(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = _c.value;
        final pop = t == 0 || t == 1 ? 1.0 : 1 + 0.35 * math.sin(t * math.pi);
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (t > 0 && t < 1)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _HeartsPainter(t), size: Size.infinite),
                ),
              ),
            Transform.scale(scale: pop, child: child),
          ],
        );
      },
    );
  }
}

class _HeartsPainter extends CustomPainter {
  _HeartsPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const n = 7;
    for (var i = 0; i < n; i++) {
      final a = (i / n) * 2 * math.pi - math.pi / 2;
      final dist = size.shortestSide * (0.35 + 0.75 * Curves.easeOut.transform(t));
      final p = c + Offset(math.cos(a), math.sin(a)) * dist;
      final r = size.shortestSide * 0.12 * (1 - t);
      final paint = Paint()..color = (i.isEven ? const Color(0xFFFF4D6D) : _orangeLight).withValues(alpha: 1 - t);
      final heart = Path()
        ..moveTo(p.dx, p.dy + r * 0.9)
        ..cubicTo(p.dx - r * 1.6, p.dy - r * 0.2, p.dx - r * 0.7, p.dy - r * 1.3, p.dx, p.dy - r * 0.4)
        ..cubicTo(p.dx + r * 0.7, p.dy - r * 1.3, p.dx + r * 1.6, p.dy - r * 0.2, p.dx, p.dy + r * 0.9);
      canvas.drawPath(heart, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeartsPainter old) => old.t != t;
}

// ---------------------------------------------------------------------------
//  PinDrop: a pin that falls, bounces and sends out a ripple, once.
// ---------------------------------------------------------------------------
class PinDrop extends StatefulWidget {
  const PinDrop({super.key, this.size = 44, this.color = _orange, this.icon, this.imageAsset});

  /// A 3D picture to drop instead of the icon.
  final String? imageAsset;

  final double size;
  final Color color;

  /// Shown instead of the plain pin when given.
  final IconData? icon;

  @override
  State<PinDrop> createState() => _PinDropState();
}

class _PinDropState extends State<PinDrop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_c.isAnimating && _c.value == 0) {
      if (motionOff(context)) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s * 2,
      height: s * 2,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          // Fall 0..0.5, bounce 0.5..0.75, settle after.
          double y;
          if (t < 0.5) {
            y = -s * 1.6 * (1 - Curves.easeIn.transform(t / 0.5));
          } else if (t < 0.75) {
            y = -s * 0.35 * math.sin(((t - 0.5) / 0.25) * math.pi);
          } else {
            y = 0;
          }
          final ripple = t < 0.5 ? 0.0 : ((t - 0.5) / 0.5).clamp(0.0, 1.0);
          return Stack(
            alignment: Alignment.center,
            children: [
              if (ripple > 0 && ripple < 1)
                Container(
                  width: s * (0.5 + 1.4 * ripple),
                  height: s * (0.5 + 1.4 * ripple) * 0.45,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: widget.color.withValues(alpha: 0.5 * (1 - ripple)), width: 2),
                  ),
                ),
              Transform.translate(
                offset: Offset(0, y - s * 0.5),
                child: widget.imageAsset != null
                    ? Image.asset(widget.imageAsset!, width: s * 1.3, height: s * 1.3, fit: BoxFit.contain, errorBuilder: (_, _, _) => Icon(Icons.location_on_rounded, size: s, color: widget.color))
                    : Icon(widget.icon ?? Icons.location_on_rounded, size: s, color: widget.color,
                    shadows: [Shadow(color: widget.color.withValues(alpha: 0.4), blurRadius: s * 0.3, offset: Offset(0, s * 0.12))]),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
//  ConfettiBurst: celebration pieces thrown up once (order, booking, payment).
// ---------------------------------------------------------------------------
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, this.height = 160});

  final double height;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_c.isAnimating && _c.value == 0 && !motionOff(context)) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(painter: _ConfettiPainter(_c.value)),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);
  final double t;
  static const _colors = [_orange, _orangeLight, Color(0xFFFFC107), Color(0xFF10B981), Color(0xFF8B5CF6), Color(0xFFEC4899)];

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final rnd = math.Random(7); // the same pieces every time
    for (var i = 0; i < 36; i++) {
      final angle = -math.pi / 2 + (rnd.nextDouble() - 0.5) * math.pi * 0.9;
      final speed = 0.5 + rnd.nextDouble() * 0.7;
      final x0 = size.width / 2;
      final y0 = size.height;
      final x = x0 + math.cos(angle) * speed * size.width * 0.7 * t;
      // Up then down with gravity.
      final y = y0 + math.sin(angle) * speed * size.height * 1.5 * t + size.height * 1.1 * t * t;
      final paint = Paint()..color = _colors[i % _colors.length].withValues(alpha: (1 - t).clamp(0, 1));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * 8 * (i.isEven ? 1 : -1) + i);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 7, height: 11), const Radius.circular(2)),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}

// ---------------------------------------------------------------------------
//  CountUp: a number that counts up to its value (dashboards, wallet).
// ---------------------------------------------------------------------------
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    required this.builder,
    this.duration = const Duration(milliseconds: 900),
  });

  final double value;

  /// Turns the current number into the widget to show (a Text, usually).
  final Widget Function(BuildContext context, double current) builder;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (motionOff(context)) return builder(context, value);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => builder(context, v),
    );
  }
}

// ---------------------------------------------------------------------------
//  Logo3DReveal: the logo turns in with perspective and springs.
// ---------------------------------------------------------------------------
class Logo3DReveal extends StatefulWidget {
  const Logo3DReveal({super.key, required this.child});

  final Widget child;

  @override
  State<Logo3DReveal> createState() => _Logo3DRevealState();
}

class _Logo3DRevealState extends State<Logo3DReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_c.isAnimating && _c.value == 0) {
      if (motionOff(context)) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final spin = Curves.easeOutBack.transform((_c.value / 0.75).clamp(0.0, 1.0));
        final angle = (1 - spin) * -1.1; // turns from the side to face front
        final scale = 0.6 + 0.4 * spin;
        return Opacity(
          opacity: (_c.value / 0.3).clamp(0.0, 1.0),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0016)
              ..rotateY(angle)
              ..scaleByDouble(scale, scale, 1, 1),
            child: child,
          ),
        );
      },
    );
  }
}


// ---------------------------------------------------------------------------
//  FeedbackBadge: a glossy success or error badge that pops in (and shakes on error).
// ---------------------------------------------------------------------------
class FeedbackBadge extends StatefulWidget {
  const FeedbackBadge({super.key, this.success = true, this.size = 72});

  final bool success;
  final double size;

  @override
  State<FeedbackBadge> createState() => _FeedbackBadgeState();
}

class _FeedbackBadgeState extends State<FeedbackBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_c.isAnimating && _c.value == 0) {
      if (motionOff(context)) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final good = widget.success;
    final colors = good
        ? const [Color(0xFF34D399), Color(0xFF059669)]
        : const [Color(0xFFF87171), Color(0xFFDC2626)];
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final pop = Curves.elasticOut.transform(_c.value.clamp(0.0, 1.0));
        // Errors shake sideways once while they settle.
        final shake = good ? 0.0 : math.sin(_c.value * math.pi * 6) * (1 - _c.value) * 8;
        return Transform.translate(
          offset: Offset(shake, 0),
          child: Transform.scale(
            scale: 0.4 + 0.6 * pop,
            child: Glossy3DIcon(
              icon: good ? Icons.check_rounded : Icons.close_rounded,
              size: widget.size,
              colors: colors,
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
//  PackageOpen: a parcel whose lid lifts and a star rises out (order placed).
// ---------------------------------------------------------------------------
class PackageOpen extends StatefulWidget {
  const PackageOpen({super.key, this.size = 110});

  final double size;

  @override
  State<PackageOpen> createState() => _PackageOpenState();
}

class _PackageOpenState extends State<PackageOpen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_c.isAnimating && _c.value == 0) {
      if (motionOff(context)) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(painter: _PackagePainter(_c.value)),
        ),
      ),
    );
  }
}

class _PackagePainter extends CustomPainter {
  _PackagePainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final open = Curves.easeOutBack.transform(((t - 0.15) / 0.5).clamp(0.0, 1.0));
    final rise = Curves.easeOut.transform(((t - 0.45) / 0.55).clamp(0.0, 1.0));
    final boxTop = w * 0.42;
    final boxRect = Rect.fromLTWH(w * 0.14, boxTop, w * 0.72, w * 0.48);

    canvas.drawOval(
      Rect.fromCenter(center: Offset(w / 2, w * 0.93), width: w * 0.7, height: w * 0.07),
      Paint()
        ..color = _orangeDeep.withValues(alpha: 0.25)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.03),
    );

    // The star that rises out of the box.
    if (rise > 0) {
      final c = Offset(w / 2, boxTop - rise * w * 0.28);
      final star = Path();
      for (var i = 0; i < 10; i++) {
        final r = i.isEven ? w * 0.13 : w * 0.055;
        final a = -math.pi / 2 + i * math.pi / 5;
        final p = c + Offset(math.cos(a) * r, math.sin(a) * r);
        i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
      }
      star.close();
      canvas.drawPath(star, Paint()..color = const Color(0xFFFFC107).withValues(alpha: rise));
    }

    // Box body with a front face and a lit side.
    canvas.drawRRect(
      RRect.fromRectAndRadius(boxRect, Radius.circular(w * 0.05)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_orangeLight, _orangeDeep],
        ).createShader(boxRect),
    );
    canvas.drawRect(
      Rect.fromLTWH(w / 2 - w * 0.05, boxTop, w * 0.1, w * 0.48),
      Paint()..color = Colors.white.withValues(alpha: 0.55),
    );

    // The lid: hinged at the back, lifts and tilts open.
    canvas.save();
    canvas.translate(w / 2, boxTop);
    canvas.rotate(-open * 0.9);
    final lid = Rect.fromLTWH(-w * 0.4, -w * 0.12, w * 0.8, w * 0.12);
    canvas.drawRRect(
      RRect.fromRectAndRadius(lid, Radius.circular(w * 0.03)),
      Paint()
        ..shader = const LinearGradient(colors: [PassColor(0xFF35CBD5, 0xFF35CBD5), _orange]).createShader(lid),
    );
    canvas.drawRect(Rect.fromLTWH(-w * 0.05, -w * 0.12, w * 0.1, w * 0.12), Paint()..color = Colors.white.withValues(alpha: 0.55));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PackagePainter old) => old.t != t;
}

// ---------------------------------------------------------------------------
//  flyToCart: a small ball flies from where the person tapped to the cart.
// ---------------------------------------------------------------------------
void flyToCart(BuildContext context, {required Offset from, required Offset to}) {
  if (motionOff(context)) return;
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _FlyingBall(from: from, to: to, onDone: () => entry.remove()),
  );
  overlay.insert(entry);
}

class _FlyingBall extends StatefulWidget {
  const _FlyingBall({required this.from, required this.to, required this.onDone});

  final Offset from;
  final Offset to;
  final VoidCallback onDone;

  @override
  State<_FlyingBall> createState() => _FlyingBallState();
}

class _FlyingBallState extends State<_FlyingBall>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_c.value);
          final x = widget.from.dx + (widget.to.dx - widget.from.dx) * t;
          // An arc: rises above the straight line, then drops into the cart.
          final y = widget.from.dy + (widget.to.dy - widget.from.dy) * t - math.sin(t * math.pi) * 90;
          final s = 18 * (1 - 0.5 * t);
          return Stack(
            children: [
              Positioned(
                left: x - s / 2,
                top: y - s / 2,
                child: Container(
                  width: s,
                  height: s,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      center: Alignment(-0.4, -0.4),
                      colors: [PassColor(0xFF35CBD5, 0xFF35CBD5), _orangeDeep],
                    ),
                    boxShadow: [BoxShadow(color: _orange.withValues(alpha: 0.5), blurRadius: 8)],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}


/// Shows [value] as text. A whole number (maybe with a sign or unit around it,
/// like "₹1,250") counts up to itself; any other text shows as it is.
class CountUpText extends StatelessWidget {
  const CountUpText(this.value, {super.key, this.style});

  final String value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final m = RegExp(r'^(\D*)([\d,]+)(\D*)$').firstMatch(value);
    final target = m == null ? null : double.tryParse(m.group(2)!.replaceAll(',', ''));
    if (m == null || target == null) return Text(value, style: style);
    final grouped = m.group(2)!.contains(',');
    return CountUp(
      value: target,
      builder: (context, v) {
        var digits = v.round().toString();
        if (grouped) {
          digits = digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
        }
        return Text('${m.group(1)}$digits${m.group(3)}', style: style);
      },
    );
  }
}


/// A 3D picture from assets/images/3d (a transparent WebP), floating softly.
class Image3D extends StatelessWidget {
  const Image3D(
    this.name, {
    super.key,
    this.width,
    this.height,
    this.float = true,
    this.distance = 5,
  });

  /// File name without the extension, e.g. `icon_wallet`.
  final String name;
  final double? width;
  final double? height;
  final bool float;
  final double distance;

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(
      'assets/images/3d/$name.webp',
      width: width,
      height: height,
      fit: BoxFit.contain,
      cacheWidth: width == null ? 600 : (width! * 3).round(),
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    return float ? Floating(distance: distance, child: img) : img;
  }
}
