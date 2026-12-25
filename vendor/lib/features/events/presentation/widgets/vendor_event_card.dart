import '../../../../core/widgets/depth3d.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../data/models/vendor_event_draft.dart';
import 'event_status_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class VendorEventCard extends StatelessWidget {
  final VendorEventDraft event;
  final VoidCallback onEdit;
  final VoidCallback onView;
  final VoidCallback onTickets;

  const VendorEventCard({
    super.key,
    required this.event,
    required this.onEdit,
    required this.onView,
    required this.onTickets,
  });

  @override
  Widget build(BuildContext context) {
    final start = event.startDate;
    final end = event.endDate;
    final dateStr = start.isAtSameMomentAs(end)
        ? '${start.day}/${start.month}/${start.year}'
        : '${start.day}/${start.month}/${start.year} - ${end.day}/${end.month}/${end.year}';

    final venueDisplay = event.venueType == EventVenueType.online
        ? 'Online Virtual Stream'
        : (event.venueName != null && event.venueName!.isNotEmpty
              ? '${event.venueName}${event.city != null ? ", ${event.city}" : ""}'
              : (event.city ?? 'Venue to be confirmed'));

    return Tilt3D(
      maxAngle: 0.05,
      depth: 0.985,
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
            // Title & Status
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        event.category,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: VendorColors.primaryOrange,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                EventStatusBadge(status: event.status),
              ],
            ),

            const SizedBox(height: 12),

            // Date & Time
            Row(
              children: [
                const Icon(
                  LucideIcons.calendarDays,
                  size: 15,
                  color: VendorColors.secondaryText,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '$dateStr • ${event.startTime} - ${event.endTime}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: VendorColors.primaryText,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 6),

            // Venue & Type
            Row(
              children: [
                Icon(
                  event.venueType.icon,
                  size: 15,
                  color: VendorColors.secondaryText,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '$venueDisplay (${event.venueType.label})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: VendorColors.secondaryText,
                    ),
                  ),
                ),
              ],
            ),

            const Divider(height: 20, color: VendorColors.borderSubtle),

            // Action Shortcuts
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(LucideIcons.pencil, size: 13),
                    label: Text(
                      'Edit',
                      style: GoogleFonts.poppins(fontSize: 11.5),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: VendorColors.primaryText,
                      side: const BorderSide(color: VendorColors.border),
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onTickets,
                    icon: const Icon(LucideIcons.layers, size: 13),
                    label: Text(
                      'Tickets',
                      style: GoogleFonts.poppins(fontSize: 11.5),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: VendorColors.primaryOrange,
                      side: const BorderSide(color: VendorColors.primaryOrange),
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: onView,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: VendorColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: VendorColors.border),
                    ),
                    child: const Icon(
                      LucideIcons.eye,
                      size: 16,
                      color: VendorColors.primaryText,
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
