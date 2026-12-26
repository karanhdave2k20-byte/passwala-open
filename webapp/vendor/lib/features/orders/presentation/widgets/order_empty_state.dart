import '../../../../core/widgets/depth3d.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Meaningful empty state explaining that customer orders will populate upon backend integration.
class OrderEmptyState extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;

  const OrderEmptyState({
    super.key,
    this.title = 'No Orders Yet',
    this.message = 'New orders from customers show here.',
    this.icon = LucideIcons.shoppingBag,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Image3D('empty_orders', width: 170, height: 170),
            const SizedBox(height: 14),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: VendorColors.primaryText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: VendorColors.secondaryText,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
