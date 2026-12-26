import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../data/models/vendor_attendee.dart';
import 'attendee_status_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AttendeeCard extends StatelessWidget {
  final VendorAttendee attendee;
  final VoidCallback onTap;

  const AttendeeCard({super.key, required this.attendee, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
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
                      LucideIcons.idCard,
                      size: 16,
                      color: VendorColors.primaryOrange,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      attendee.passNumber,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: VendorColors.primaryText,
                      ),
                    ),
                  ],
                ),
                AttendeeStatusBadge(status: attendee.checkInStatus),
              ],
            ),
            const Divider(height: 18, color: VendorColors.borderSubtle),
            Text(
              attendee.attendeeName,
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: VendorColors.primaryText,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${attendee.ticketCategoryName} • ${attendee.eventTitle}',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: VendorColors.secondaryText,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  LucideIcons.receipt,
                  size: 13,
                  color: VendorColors.secondaryText,
                ),
                const SizedBox(width: 4),
                Text(
                  'Order: ${attendee.orderReference}',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: VendorColors.secondaryText,
                  ),
                ),
                const Spacer(),
                if (attendee.checkInTimestamp != null) ...[
                  const Icon(
                    LucideIcons.clock,
                    size: 13,
                    color: VendorColors.success,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Checked in at ${attendee.checkInTimestamp!.hour.toString().padLeft(2, '0')}:${attendee.checkInTimestamp!.minute.toString().padLeft(2, '0')}',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: VendorColors.success,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
