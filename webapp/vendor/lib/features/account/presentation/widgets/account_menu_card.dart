import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AccountMenuCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;
  final Color? iconColor;
  final Color? iconBackgroundColor;
  final bool isDestructive;

  const AccountMenuCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.iconColor,
    this.iconBackgroundColor,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDestructive
              ? const PassColor(0xFFF2C4C6, 0xFF573234)
              : VendorColors.border,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color:
                        iconBackgroundColor ??
                        (isDestructive
                            ? const PassColor(0xFFFDEAEA, 0xFF391B1B)
                            : VendorColors.lightOrange),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color:
                        iconColor ??
                        (isDestructive
                            ? const PassColor(0xFFC2343C, 0xFFDF868B)
                            : VendorColors.primaryOrange),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: isDestructive
                              ? const PassColor(0xFFC2343C, 0xFFDF868B)
                              : VendorColors.primaryText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  trailing!,
                ] else ...[
                  const SizedBox(width: 8),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 20,
                    color: VendorColors.secondaryText.withValues(alpha: 0.7),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
