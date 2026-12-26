import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../product_catalog/data/models/vendor_product_draft.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Reusable card displaying Before / After inventory quantity comparison for Screen 37.
class StockAdjustmentPreviewCard extends StatelessWidget {
  final int? currentStock;
  final int? targetQuantity;
  final StockAdjustmentType adjustmentType;
  final String unitLabel;

  const StockAdjustmentPreviewCard({
    super.key,
    required this.currentStock,
    required this.targetQuantity,
    required this.adjustmentType,
    required this.unitLabel,
  });

  @override
  Widget build(BuildContext context) {
    final beforeText = currentStock != null
        ? '$currentStock $unitLabel'
        : 'Not Configured';
    final afterText = targetQuantity != null
        ? '$targetQuantity $unitLabel'
        : '--';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VendorColors.lightOrange.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: VendorColors.primaryOrange.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.compare_arrows_rounded,
                size: 18,
                color: VendorColors.primaryOrange,
              ),
              const SizedBox(width: 8),
              Text(
                'Stock After Change',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: VendorColors.primaryText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              // Before
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Before',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      beforeText,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: VendorColors.primaryText,
                      ),
                    ),
                  ],
                ),
              ),

              // Arrow
              Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: VendorColors.cardBg,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.arrowRight,
                  size: 16,
                  color: VendorColors.primaryOrange,
                ),
              ),

              // After
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'After Adjustment',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      afterText,
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: targetQuantity == 0
                            ? const PassColor(0xFFC2343C, 0xFFDF868B)
                            : VendorColors.primaryOrange,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
