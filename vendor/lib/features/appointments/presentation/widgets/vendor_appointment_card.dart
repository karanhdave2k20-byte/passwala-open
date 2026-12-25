import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../data/models/vendor_appointment_draft.dart';
import 'appointment_decision.dart';
import 'appointment_status_badge.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "Today", "Tomorrow" or "Fri, 25 Dec" (with the year when it is another one).
String appointmentDay(DateTime d) {
  final now = DateTime.now();
  final gap = DateTime.utc(d.year, d.month, d.day)
      .difference(DateTime.utc(now.year, now.month, now.day))
      .inDays;
  if (gap == 0) return tr('Today');
  if (gap == 1) return tr('Tomorrow');
  final year = d.year == now.year ? '' : ' ${d.year}';
  return '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}$year';
}

/// One booking: who, what, when and where. A new request is answered here,
/// without opening another page.
class VendorAppointmentCard extends StatelessWidget {
  final VendorAppointmentDraft appointment;
  final VoidCallback onTap;

  const VendorAppointmentCard({
    super.key,
    required this.appointment,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final a = appointment;
    final customer = a.customerDetails;
    final hasPhone = RegExp(r'\d{10}').hasMatch(customer.customerPhone);
    final note = customer.specialInstructions?.trim() ?? '';
    final total = a.totalPrice ?? 0;
    return Material(
      color: VendorColors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: VendorColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.serviceDetails.serviceTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 17,
                            height: 1.25,
                            fontWeight: FontWeight.w800,
                            color: VendorColors.primaryText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          a.appointmentReference,
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            color: VendorColors.tertiaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  AppointmentStatusBadge(status: a.status),
                ],
              ),
              const SizedBox(height: 14),
              // When: what the vendor decides on.
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: VendorColors.lightOrange,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.calendarClock,
                      size: 20,
                      color: VendorColors.primaryOrange,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${appointmentDay(a.appointmentDate)}, ${a.timeSlot}',
                        style: GoogleFonts.poppins(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryText,
                        ),
                      ),
                    ),
                    if (total > 0) ...[
                      const SizedBox(width: 8),
                      Text(
                        '₹${total.toStringAsFixed(total == total.roundToDouble() ? 0 : 2)}',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: VendorColors.primaryText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        _line(LucideIcons.user, customer.customerName, bold: true),
                        const SizedBox(height: 6),
                        _line(LucideIcons.mapPin, customer.serviceAddress),
                        if (note.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          _line(LucideIcons.messageSquareText, note),
                        ],
                      ],
                    ),
                  ),
                  if (hasPhone) ...[
                    const SizedBox(width: 10),
                    IconButton.outlined(
                      key: Key('call-${a.id}'),
                      tooltip: tr('Call'),
                      onPressed: () =>
                          callCustomer(context, customer.customerPhone),
                      icon: const Icon(LucideIcons.phone, size: 19),
                      style: IconButton.styleFrom(
                        foregroundColor: VendorColors.primaryOrange,
                        side: const BorderSide(color: VendorColors.border),
                        minimumSize: const Size(48, 48),
                      ),
                    ),
                  ],
                ],
              ),
              if (a.status == AppointmentStatus.pending) ...[
                const SizedBox(height: 16),
                AppointmentDecisionButtons(appointment: a),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(IconData icon, String text, {bool bold = false}) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Icon(icon, size: 16, color: VendorColors.tertiaryText),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
            fontSize: bold ? 14 : 13,
            fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
            color: bold ? VendorColors.primaryText : VendorColors.secondaryText,
          ),
        ),
      ),
    ],
  );
}
