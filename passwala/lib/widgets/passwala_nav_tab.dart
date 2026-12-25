import 'package:passwala/theme/pass_theme.dart';
import 'pass_anim.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';

/// One tab of the bottom bar: a round white button that glows aqua when open.
class PasswalaNavTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final bool isCenter;

  /// Name of an animated icon in assets/anim (e.g. a Lordicon), if any.
  final String? animName;

  static const _idle = AppColors.textMuted;

  const PasswalaNavTab({
    super.key,
    this.animName,
    required this.icon,
    required this.label,
    required this.isSelected,
    this.isCenter = false,
  });

  @override
  Widget build(BuildContext context) {
    final iconColor = isSelected ? AppColors.onPrimary : AppColors.textPrimary;
    final glyph = animName == null
        ? Icon(icon, size: 20, color: iconColor)
        : PassAnim(
            animName!,
            width: 22,
            height: 22,
            repeat: false,
            animate: isSelected,
            fallback: Icon(icon, size: 20, color: iconColor),
          );
    return SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surface,
              gradient: isSelected ? AppColors.glowGradient : null,
              border: Border.all(
                color: isSelected ? const PassColor(0xFF35CBD5, 0xFF325558) : AppColors.border,
              ),
              boxShadow: isSelected
                  ? const [
                      BoxShadow(
                        color: PassColor(0x4035CBD5, 0x4035CBD5),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            alignment: Alignment.center,
            child: AnimatedScale(
              scale: isSelected ? 1.08 : 1,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutBack,
              child: glyph,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.fade,
            softWrap: false,
            style: GoogleFonts.poppins(
              fontSize: 10.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? AppColors.textPrimary : _idle,
            ),
          ),
        ],
      ),
    );
  }
}
