import '../../../../core/widgets/depth3d.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../data/models/vendor_ticket_order.dart';
import 'ticket_order_status_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TicketOrderCard extends StatelessWidget {
  final VendorTicketOrder order;
  final VoidCallback onTap;

  const TicketOrderCard({super.key, required this.order, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final d = order.createdAt;
    final dateStr =
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

    return Tilt3D(
      maxAngle: 0.05,
      depth: 0.985,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: VendorColors.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: VendorColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.tag,
                        size: 16,
                        color: VendorColors.primaryOrange,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        order.orderReference,
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryText,
                        ),
                      ),
                    ],
                  ),
                  TicketOrderStatusBadge(status: order.status),
                ],
              ),
              const Divider(height: 20, color: VendorColors.borderSubtle),
              Text(
                order.eventTitle,
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: VendorColors.primaryText,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${order.ticketCategoryName} • ${order.quantity} ${order.quantity == 1 ? "pass" : "passes"}',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: VendorColors.primaryOrange,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    LucideIcons.user,
                    size: 14,
                    color: VendorColors.secondaryText,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      order.customerName,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: VendorColors.primaryText,
                      ),
                    ),
                  ),
                  Text(
                    '₹${order.totalAmount.toStringAsFixed(2)}',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: VendorColors.primaryText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: VendorColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: VendorColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.calendar,
                      size: 13,
                      color: VendorColors.secondaryText,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Booked on $dateStr • ${order.paymentStatus}',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                    const Spacer(),
                    const Icon(
                      LucideIcons.chevronRight,
                      size: 16,
                      color: VendorColors.secondaryText,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
