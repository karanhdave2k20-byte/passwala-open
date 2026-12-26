import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';
import 'motion.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The Passwala main button: black, a soft shadow, and a round arrow.
/// Pass [backgroundColor] for a flat colour (for example a white button).
class CustomButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool showArrow;
  final IconData? leadingIcon;
  final Color? backgroundColor;
  final Color? textColor;
  final double height;
  final double borderRadius;

  const CustomButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.showArrow = false,
    this.leadingIcon,
    this.backgroundColor,
    this.textColor,
    this.height = 54,
    this.borderRadius = 28,
  });

  @override
  Widget build(BuildContext context) {
    final live = onPressed != null && !isLoading;
    final button = _button(context);
    return Pressable(child: live ? AttentionPulse(scale: 1.018, child: button) : button);
  }

  Widget _button(BuildContext context) {
    final fg = textColor ?? AppColors.onAction;
    final enabled = onPressed != null && !isLoading;
    final flat = backgroundColor != null;
    final radius = BorderRadius.circular(borderRadius);

    return Opacity(
      opacity: onPressed == null && !isLoading ? 0.55 : 1,
      child: Container(
        width: double.infinity,
        height: height,
        decoration: BoxDecoration(
          borderRadius: radius,
          color: flat ? backgroundColor : null,
          gradient: flat
              ? null
              : AppColors.actionGradient,
          boxShadow: [
            BoxShadow(
              color: (flat ? backgroundColor! : Colors.black).withValues(
                alpha: 0.16,
              ),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: enabled ? onPressed : null,
            child: Center(
              child: isLoading
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation<Color>(fg),
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (leadingIcon != null) ...[
                          Icon(leadingIcon, size: 20, color: fg),
                          const SizedBox(width: 10),
                        ],
                        Flexible(
                          child: Text(
                            text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                              color: fg,
                            ),
                          ),
                        ),
                        if (showArrow) ...[
                          const SizedBox(width: 10),
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: fg.withValues(alpha: 0.22),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              LucideIcons.arrowRight,
                              size: 17,
                              color: fg,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
