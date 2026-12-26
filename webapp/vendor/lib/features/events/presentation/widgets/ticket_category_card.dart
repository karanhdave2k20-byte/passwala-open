import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../data/models/vendor_event_draft.dart';
import '../../data/vendor_event_store.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// "12 Jan, 06:30 PM" for the date a ticket type belongs to.
String _dateLabel(VendorTicketCategoryDraft c) {
  const m = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  for (final d in VendorEventStore.instance.datesFor(c.eventId)) {
    if (d.id == c.eventDateId) {
      final s = d.startsAt;
      final h = s.hour % 12 == 0 ? 12 : s.hour % 12;
      return '${s.day} ${m[s.month - 1]}, $h:${s.minute.toString().padLeft(2, '0')} ${s.hour < 12 ? 'AM' : 'PM'}';
    }
  }
  return 'one date';
}

class TicketCategoryCard extends StatelessWidget {
  final VendorTicketCategoryDraft category;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const TicketCategoryCard({
    super.key,
    required this.category,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: VendorColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  category.categoryName,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: VendorColors.primaryText,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: VendorColors.lightOrange,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  category.price == 0
                      ? 'Free Entry'
                      : '₹${category.price.toStringAsFixed(2)}',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: VendorColors.primaryOrange,
                  ),
                ),
              ),
            ],
          ),
          if (category.validFor == 'all' || category.eventDateId != null) ...[
            const SizedBox(height: 4),
            Text(
              category.validFor == 'all'
                  ? 'Pass for all dates'
                  : 'For ${_dateLabel(category)}',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: VendorColors.primaryOrange,
              ),
            ),
          ],
          if (category.description != null &&
              category.description!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              category.description!,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: VendorColors.secondaryText,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              if (category.capacity != null) ...[
                const Icon(
                  LucideIcons.users,
                  size: 13,
                  color: VendorColors.secondaryText,
                ),
                const SizedBox(width: 4),
                Text(
                  'Cap: ${category.capacity} passes',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: VendorColors.secondaryText,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              if (category.perCustomerLimit != null) ...[
                const Icon(
                  Icons.pin_outlined,
                  size: 13,
                  color: VendorColors.secondaryText,
                ),
                const SizedBox(width: 4),
                Text(
                  'Max ${category.perCustomerLimit}/person',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: VendorColors.secondaryText,
                  ),
                ),
              ],
              const Spacer(),
              IconButton(
                icon: const Icon(LucideIcons.pencil, size: 16),
                color: VendorColors.secondaryText,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: onEdit,
              ),
              const SizedBox(width: 12),
              IconButton(
                icon: const Icon(LucideIcons.trash2, size: 16),
                color: const PassColor(0xFFC2343C, 0xFFDF868B),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
