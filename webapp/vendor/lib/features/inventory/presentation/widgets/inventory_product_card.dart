import '../../../../core/widgets/depth3d.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/widgets/photo_picker.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../product_catalog/data/models/vendor_product_draft.dart';
import 'stock_status_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Reusable inventory card showing stock status, quantity (if configured), and threshold.
class InventoryProductCard extends StatelessWidget {
  final VendorProductDraft product;
  final VoidCallback onManageStock;
  final VoidCallback? onPricingTap;

  const InventoryProductCard({
    super.key,
    required this.product,
    required this.onManageStock,
    this.onPricingTap,
  });

  @override
  Widget build(BuildContext context) {
    final isConfigured = product.isStockConfigured;

    return Tilt3D(
      maxAngle: 0.05,
      depth: 0.985,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: VendorColors.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: VendorColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Image Thumbnail
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: VendorColors.lightOrange,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: VendorColors.borderSubtle),
                  ),
                  child: product.imagePath != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(10 - 1),
                          child: LocalPhoto(
                            path: product.imagePath!,
                            iconSize: 24,
                          ),
                        )
                      : const Center(
                          child: Icon(
                            LucideIcons.package,
                            size: 24,
                            color: VendorColors.primaryOrange,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.productName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        product.categoryName,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                StockStatusBadge(status: product.stockStatus),
              ],
            ),

            const SizedBox(height: 12),
            const Divider(height: 1, color: VendorColors.borderSubtle),
            const SizedBox(height: 10),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Current Stock',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isConfigured
                          ? '${product.stockQuantity} ${product.unit.label}'
                          : 'Not Configured',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: isConfigured
                            ? VendorColors.primaryText
                            : VendorColors.secondaryText,
                      ),
                    ),
                  ],
                ),
                if (product.reorderThreshold != null) ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Reorder Level',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${product.reorderThreshold} ${product.unit.label}',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryOrange,
                        ),
                      ),
                    ],
                  ),
                ],
                OutlinedButton.icon(
                  onPressed: onManageStock,
                  icon: const Icon(LucideIcons.slidersHorizontal, size: 14),
                  label: const Text('Manage Stock'),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: VendorColors.primaryOrange,
                    side: const BorderSide(color: VendorColors.primaryOrange),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    textStyle: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
