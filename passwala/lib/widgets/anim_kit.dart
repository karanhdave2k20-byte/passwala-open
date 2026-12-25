import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/constants/app_colors.dart';
import 'pass_anim.dart';
import 'pass_toon.dart';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Animations drawn in Flutter itself (no files, no licences, small and fast).
/// Loops do not run in tests so screens there still settle.

bool get _inTest {
  try {
    return !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
  } catch (_) {
    return false;
  }
}

const _orange = AppColors.primary;
const _orangeSoft = AppColors.lightOrange;

/// A circle that draws itself, then a check mark that draws itself, then a
/// small pop. For "order placed", "booking confirmed", "payment recorded".
class SuccessCheck extends StatefulWidget {
  const SuccessCheck({super.key, this.size = 96, this.color = const PassColor(0xFF0B7F56, 0xFF79ECC3)});
  final double size;
  final Color color;

  @override
  State<SuccessCheck> createState() => _SuccessCheckState();
}

class _SuccessCheckState extends State<SuccessCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final pop = Curves.elasticOut.transform(
            ((_c.value - 0.7) / 0.3).clamp(0.0, 1.0),
          );
          return Transform.scale(
            scale: 0.92 + 0.08 * pop,
            child: SizedBox(
              width: widget.size,
              height: widget.size,
              child: CustomPaint(painter: _CheckPainter(_c.value, widget.color)),
            ),
          );
        },
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 4;
    final fill = Paint()..color = color.withValues(alpha: 0.12 * Curves.easeOut.transform((t * 2).clamp(0.0, 1.0)));
    canvas.drawCircle(c, r, fill);
    final ring = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.06
      ..strokeCap = StrokeCap.round;
    final sweep = Curves.easeInOut.transform((t / 0.6).clamp(0.0, 1.0)) * math.pi * 2;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, sweep, false, ring);
    final p = Path()
      ..moveTo(size.width * 0.28, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.67)
      ..lineTo(size.width * 0.72, size.height * 0.36);
    final k = Curves.easeOut.transform(((t - 0.5) / 0.35).clamp(0.0, 1.0));
    for (final m in p.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * k), ring..strokeWidth = size.width * 0.075);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t;
}

/// Rings that spread out from an icon, like a radar. For "finding a rider".
class RadarPulse extends StatefulWidget {
  const RadarPulse({super.key, this.icon = LucideIcons.bike, this.size = 140});
  final IconData icon;
  final double size;

  @override
  State<RadarPulse> createState() => _RadarPulseState();
}

class _RadarPulseState extends State<RadarPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void initState() {
    super.initState();
    if (!_inTest) _c.repeat();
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
          builder: (context, _) => CustomPaint(
            painter: _RadarPainter(_c.value),
            child: Center(
              child: Container(
                width: widget.size * 0.36,
                height: widget.size * 0.36,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [AppColors.violetSoft, AppColors.violetDeep],
                  ),
                  boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 14)],
                ),
                child: Icon(widget.icon, color: AppColors.textPrimary, size: widget.size * 0.18),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    for (var i = 0; i < 3; i++) {
      final v = (t + i / 3) % 1.0;
      final r = size.width * (0.18 + 0.32 * v);
      final paint = Paint()
        ..color = _orange.withValues(alpha: 0.28 * (1 - v))
        ..style = PaintingStyle.fill;
      canvas.drawCircle(c, r, paint);
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) => old.t != t;
}

/// A friendly empty screen: a floating icon on soft rings, a title and a line.
class EmptyStateView extends StatefulWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  State<EmptyStateView> createState() => _EmptyStateViewState();
}

class _EmptyStateViewState extends State<EmptyStateView> {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PassAnim('empty_state', width: 150, height: 150, fallback: PassToon(toonForWord(widget.title), size: 140)),
            const SizedBox(height: 10),
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
            ),
            if (widget.message != null) ...[
              const SizedBox(height: 4),
              Text(
                widget.message!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
              ),
            ],
            if (widget.action != null) ...[const SizedBox(height: 16), widget.action!],
          ],
        ),
      ),
    );
  }
}


/// The floating-icon picture used by [EmptyStateView]; use it alone inside a
/// card that has its own title and text.
class EmptyIllustration extends StatefulWidget {
  const EmptyIllustration({super.key, required this.icon, this.size = 150});
  final IconData icon;
  final double size;

  @override
  State<EmptyIllustration> createState() => _EmptyIllustrationState();
}

class _EmptyIllustrationState extends State<EmptyIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();
    if (!_inTest) _c.repeat(reverse: true, count: 4);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.size / 150;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final e = Curves.easeInOut.transform(_c.value);
          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: (150 - 10 * e) * k,
                  height: (150 - 10 * e) * k,
                  decoration: const BoxDecoration(color: AppColors.lightOrange, shape: BoxShape.circle),
                ),
                Container(
                  width: (112 + 6 * e) * k,
                  height: (112 + 6 * e) * k,
                  decoration: const BoxDecoration(color: _orangeSoft, shape: BoxShape.circle),
                ),
                Transform.translate(
                  offset: Offset(0, (-6 * e + 3) * k),
                  child: Container(
                    width: 70 * k,
                    height: 70 * k,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22 * k),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.violetSoft, AppColors.violetDeep],
                      ),
                      boxShadow: [BoxShadow(color: _orange.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 8))],
                    ),
                    child: Icon(widget.icon, color: AppColors.textPrimary, size: 34 * k),
                  ),
                ),
                Positioned(top: (18 + 4 * e) * k, right: 22 * k, child: _Dot(10 * k)),
                Positioned(bottom: (26 - 4 * e) * k, left: 18 * k, child: _Dot(7 * k)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.size);
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: _orange.withValues(alpha: 0.5), shape: BoxShape.circle),
  );
}

/// A bike riding along a dotted road, for order and delivery tracking.
class DeliveryTrack extends StatefulWidget {
  const DeliveryTrack({super.key, this.height = 70, this.icon = LucideIcons.bike});
  final double height;
  final IconData icon;

  @override
  State<DeliveryTrack> createState() => _DeliveryTrackState();
}

class _DeliveryTrackState extends State<DeliveryTrack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void initState() {
    super.initState();
    if (!_inTest) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PassAnim('delivery', height: widget.height, fallback: RepaintBoundary(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            painter: _TrackPainter(_c.value),
            child: LayoutBuilder(
              builder: (context, box) {
                final x = (box.maxWidth - 36) * _c.value;
                final y = widget.height * 0.5 - 22 - math.sin(_c.value * math.pi * 6) * 2;
                return Stack(
                  children: [
                    Positioned(
                      left: x,
                      top: y,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: _orange,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [BoxShadow(color: _orange.withValues(alpha: 0.35), blurRadius: 10)],
                        ),
                        child: Icon(widget.icon, color: AppColors.textPrimary, size: 20),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ));
  }
}

class _TrackPainter extends CustomPainter {
  _TrackPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * 0.5 + 8;
    final paint = Paint()
      ..color = _orange.withValues(alpha: 0.35)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const dash = 10.0;
    const gap = 8.0;
    var x = -(t * (dash + gap));
    while (x < size.width) {
      canvas.drawLine(Offset(math.max(0, x), y), Offset(math.min(size.width, x + dash), y), paint);
      x += dash + gap;
    }
    final home = Paint()..color = _orange;
    canvas.drawCircle(Offset(size.width - 6, y), 5, home);
    canvas.drawCircle(Offset(6, y), 5, Paint()..color = const Color(0xFF16A34A));
  }

  @override
  bool shouldRepaint(_TrackPainter old) => old.t != t;
}

/// A grey bar with a light sweep, shown while a list loads.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, this.height = 16, this.width, this.radius = 10});
  final double height;
  final double? width;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void initState() {
    super.initState();
    if (!_inTest) _c.repeat();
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
      builder: (context, _) => Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          gradient: LinearGradient(
            begin: Alignment(-1.5 + _c.value * 3, 0),
            end: Alignment(-0.5 + _c.value * 3, 0),
            colors: const [AppColors.lightBg, AppColors.surface, AppColors.lightBg],
          ),
        ),
      ),
    );
  }
}
