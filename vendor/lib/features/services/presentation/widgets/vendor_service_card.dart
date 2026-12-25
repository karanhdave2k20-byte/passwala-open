import '../../../../core/widgets/depth3d.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../data/models/vendor_service_draft.dart';
import 'service_draft_status_badge.dart';
import 'service_pricing_type_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Service item card displaying name, category, pricing, and actions.
class VendorServiceCard extends StatelessWidget {
  final VendorServiceDraft service;
  final VoidCallback onEdit;
  final VoidCallback onView;

  const VendorServiceCard({
    super.key,
    required this.service,
    required this.onEdit,
    required this.onView,
  });

  @override
  Widget build(BuildContext context) {
    return Tilt3D(
      maxAngle: 0.05,
      depth: 0.985,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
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
        child: InkWell(
          onTap: onView,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Service Icon / Placeholder
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: VendorColors.lightOrange,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: VendorColors.borderSubtle),
                      ),
                      child: const Icon(
                        LucideIcons.wrench,
                        size: 24,
                        color: VendorColors.primaryOrange,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            service.serviceName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: VendorColors.primaryText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            service.categoryName,
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: VendorColors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ServiceDraftStatusBadge(status: service.draftStatus),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  service.shortDescription,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: VendorColors.secondaryText,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: VendorColors.borderSubtle),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Text(
                          service.formattedPrice,
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: VendorColors.primaryOrange,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ServicePricingTypeBadge(
                          pricingType: service.pricingType,
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            LucideIcons.pencil,
                            size: 20,
                            color: VendorColors.secondaryText,
                          ),
                          tooltip: tr('Edit Service'),
                          onPressed: onEdit,
                          visualDensity: VisualDensity.compact,
                        ),
                        IconButton(
                          icon: const Icon(
                            LucideIcons.chevronRight,
                            size: 14,
                            color: VendorColors.primaryOrange,
                          ),
                          tooltip: tr('View Details'),
                          onPressed: onView,
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
