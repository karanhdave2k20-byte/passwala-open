import 'dart:math' as math;

import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:passwala/theme/pass_fonts.dart';

import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';

/// Booking success: an orange circle pops in, a check mark draws itself and
/// small dots burst out (one short animation, ~1.1 s, then it stays still).
/// Shown only after the server has confirmed the booking.
Future<void> showBookingSuccess(
  BuildContext context, {
  required String title,
  required String message,
  String? reference,
  String primaryLabel = 'View ticket',
  VoidCallback? onPrimary,
}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, _) => _SuccessCard(
      title: title,
      message: message,
      reference: reference,
      primaryLabel: primaryLabel,
      onPrimary: onPrimary,
    ),
    transitionBuilder: (_, anim, _, child) => FadeTransition(
      opacity: anim,
      child: ScaleTransition(
        scale: Tween(begin: 0.92, end: 1.0).animate(
          CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
        ),
        child: child,
      ),
    ),
  );
}

class _SuccessCard extends StatefulWidget {
  const _SuccessCard({
    required this.title,
    required this.message,
    required this.primaryLabel,
    this.reference,
    this.onPrimary,
  });

  final String title;
  final String message;
  final String? reference;
  final String primaryLabel;
  final VoidCallback? onPrimary;

  @override
  State<_SuccessCard> createState() => _SuccessCardState();
}

class _SuccessCardState extends State<_SuccessCard>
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
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: 310,
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 130,
                height: 130,
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, _) =>
                      CustomPaint(painter: _CheckBurstPainter(_c.value)),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.message,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
              if (widget.reference != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.lightOrange,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Booking ID  ${widget.reference}',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDark,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              if (widget.onPrimary != null)
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    key: const Key('success-primary'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onPrimary!();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.action,
                      foregroundColor: AppColors.onAction,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      widget.primaryLabel,
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              TextButton(
                key: const Key('success-done'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Done',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 0.0–0.35 circle pops in, 0.3–0.75 check draws, 0.45–1.0 dots burst out.
class _CheckBurstPainter extends CustomPainter {
  _CheckBurstPainter(this.t);
  final double t;

  double _seg(double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width * 0.32;

    // Burst dots
    final burst = Curves.easeOut.transform(_seg(0.45, 1.0));
    if (burst > 0) {
      final dot = Paint()
        ..color = AppColors.primary.withValues(alpha: (1 - burst) * 0.9);
      for (var i = 0; i < 10; i++) {
        final a = i * math.pi * 2 / 10;
        final d = r + 6 + burst * r * 0.55;
        canvas.drawCircle(
          c + Offset(math.cos(a) * d, math.sin(a) * d),
          (i.isEven ? 4.5 : 3) * (1 - burst * 0.5),
          dot,
        );
      }
    }

    // Circle
    final pop = Curves.elasticOut.transform(_seg(0.0, 0.35));
    canvas.drawCircle(
      c,
      r * pop,
      Paint()
        ..shader = const LinearGradient(
          colors: [AppColors.primaryLight, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );

    // Check mark
    final draw = Curves.easeInOut.transform(_seg(0.3, 0.75));
    if (draw > 0) {
      final p1 = c + Offset(-r * 0.42, r * 0.02);
      final p2 = c + Offset(-r * 0.1, r * 0.34);
      final p3 = c + Offset(r * 0.46, -r * 0.3);
      final l1 = (p2 - p1).distance, l2 = (p3 - p2).distance;
      final len = (l1 + l2) * draw;
      final path = Path()..moveTo(p1.dx, p1.dy);
      if (len <= l1) {
        final q = Offset.lerp(p1, p2, len / l1)!;
        path.lineTo(q.dx, q.dy);
      } else {
        path.lineTo(p2.dx, p2.dy);
        final q = Offset.lerp(p2, p3, (len - l1) / l2)!;
        path.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.16
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_CheckBurstPainter old) => old.t != t;
}
