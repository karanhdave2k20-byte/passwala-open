import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/widgets/empty_illustration.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class EventEmptyState extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback? onAddEvent;

  const EventEmptyState({
    super.key,
    this.title = 'No Events Created',
    this.message =
        'Create your first event. Customers can book it as soon as you publish.',
    this.onAddEvent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: VendorColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EmptyIllustration(
            icon: LucideIcons.partyPopper,
            size: 130,
            accents: const [LucideIcons.music, LucideIcons.ticket],
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: VendorColors.primaryText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w400,
              color: VendorColors.secondaryText,
              height: 1.45,
            ),
          ),
          if (onAddEvent != null) ...[
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: onAddEvent,
              icon: const Icon(LucideIcons.plus, size: 18),
              label: Text(
                'Create event',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: VendorColors.action,
                foregroundColor: VendorColors.onAction,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
