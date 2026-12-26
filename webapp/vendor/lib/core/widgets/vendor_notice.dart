import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';

import '../theme/vendor_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Small, calm note strip (soft orange on white) used for "not live yet"
/// and other short info messages.
class VendorNotice extends StatelessWidget {
  final String message;
  final IconData icon;
  final Widget? trailing;
  final EdgeInsetsGeometry margin;

  const VendorNotice({
    super.key,
    required this.message,
    this.icon = LucideIcons.clock,
    this.trailing,
    this.margin = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: margin,
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
      decoration: BoxDecoration(
        color: VendorColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: VendorColors.lightOrange),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: VendorColors.lightOrange,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 15, color: VendorColors.primaryOrange),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                height: 1.35,
                color: VendorColors.primaryText,
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}
