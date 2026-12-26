import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../widgets/pass_toon.dart';
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../widgets/pass_qr.dart';
import '../constants/app_colors.dart';
import '../models/event_ticket_model.dart';
import 'event_organizer_profile_screen.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/split_bill_sheet.dart';
import '../utils/quick_actions.dart';
import '../utils/share_poster.dart';
import '../utils/format.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Screen 90 – Event E-Ticket Preview
///
/// Features:
/// 1. Premium digital event ticket card with perforated divider.
/// 2. Event title, category, date, venue, organizer.
/// 3. Ticket tier, quantity, and attendee details when supplied.
/// 4. Prominent label: "TICKET PREVIEW – NOT VALID FOR ENTRY".
/// 5. Non-scannable QR/barcode placeholder explaining real pass is issued post-launch.
/// 6. Navigation to Screen 92 (Organizer Profile).
/// 7. Honest empty state if event details are completely missing.
/// 8. Responsive desktop container wrapper (> 600px).
class EventETicketScreen extends StatelessWidget {
  final EventTicketModel? ticket;

  const EventETicketScreen({super.key, this.ticket});

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    final event = ticket?.event;
    if (ticket == null || event == null) {
      return Scaffold(
        bottomNavigationBar: const AppBottomNav(current: AppTab.bookings),
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: Colors.transparent,
          elevation: 0,

          title: Text(
            'Event Ticket',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const PassToon(Toon.tiko, size: 124),
                const SizedBox(height: 18),
                Text(
                  'No Event Ticket Selected',
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Book an event, or open one of your passes, to see its ticket here.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    shadowColor: const Color(0x14000000),
                    elevation: 4,
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.onAction,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                  child: Text(
                    'Go Back',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final eventTitle = event.title;
    final category = event.category;
    final organizer =
        ticket?.organizerName ?? event.organizerName ?? 'Verified Event Host';
    final venue = event.venue ?? 'Venue announced soon';
    final city = event.city ?? 'Local City';

    String dateTimeStr = 'Date to be confirmed';
    final when = ticket?.sessionAt ?? event.startDateTime;
    if (when != null) dateTimeStr = '${Fmt.date(when)} • ${Fmt.time(when)}';
    final splitTotal =
        ticket?.total ??
        (event.price ?? 0) * (ticket?.ticketQuantity ?? 1);

    final ticketType = ticket?.ticketType ?? 'General Admission';
    final quantity = ticket?.ticketQuantity ?? 1;
    final attendee = ticket?.attendeeName ?? 'Attendee';
    final attendeeEmail = ticket?.attendeeEmail ?? 'Registered User';

    final Widget content = Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,

        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Event E-Ticket',
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              'Booking confirmed',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: const PassColor(0xFF0B7F56, 0xFF79ECC3),
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.raised, height: 1),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          children: [
            // Prominent Non-Entry Banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const PassColor(0xFFE2F5EC, 0xFF21332B),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const PassColor(0xFFB9E4D2, 0xFF385247)),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.badgeCheck,
                    color: PassColor(0xFF0B7F56, 0xFF79ECC3),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Show this QR code at the entry. The organiser scans it to let you in. It works once, from 1 hour before the event.',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: const PassColor(0xFF0B7F56, 0xFF79ECC3),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Premium Digital Ticket Card
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.violetSoft, AppColors.violetDeep],
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.ticket,
                          color: AppColors.textPrimary,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'PASSWALA EVENT PASS',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'CONFIRMED',
                            style: GoogleFonts.poppins(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: const PassColor(0xFF0B7F56, 0xFF79ECC3),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Top Ticket Section
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Event Badge / Placeholder
                            Container(
                              width: 64,
                              height: 74,
                              decoration: BoxDecoration(
                                color: AppColors.lightOrange,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const PassColor(0xFFCDEBEC, 0xFF385152),
                                ),
                              ),
                              child: const Icon(
                                LucideIcons.tent,
                                color: AppColors.primary,
                                size: 32,
                              ),
                            ),
                            const SizedBox(width: 14),

                            // Event Header
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    eventTitle,
                                    style: GoogleFonts.poppins(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.lightOrange,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      category,
                                      style: GoogleFonts.poppins(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 18),
                        const Divider(height: 1, color: AppColors.border),
                        const SizedBox(height: 16),

                        // Date & Time
                        _buildInfoRow(
                          LucideIcons.calendar,
                          'DATE & TIME',
                          dateTimeStr,
                        ),

                        const SizedBox(height: 14),

                        // Venue
                        _buildInfoRow(
                          LucideIcons.mapPin,
                          'VENUE',
                          '$venue, $city',
                        ),

                        const SizedBox(height: 14),

                        // Organizer with interactive tap to Screen 92
                        InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => EventOrganizerProfileScreen(
                                  organizerName: organizer,
                                  organizerContact:
                                      ticket?.organizerContact ??
                                      event.organizerContact,
                                  initialEvent: event,
                                ),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: AppColors.lightOrange,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.corporate_fare_rounded,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'ORGANIZER',
                                      style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textMuted,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    Text(
                                      organizer,
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                LucideIcons.chevronRight,
                                size: 12,
                                color: AppColors.textMuted,
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Ticket Tier & Quantity
                        Row(
                          children: [
                            Expanded(
                              child: _buildDetailCol('TICKET TIER', ticketType),
                            ),
                            Expanded(
                              child: _buildDetailCol(
                                'PASSES',
                                '$quantity ${quantity == 1 ? "Pass" : "Passes"}',
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 14),

                        // Attendee Info
                        _buildDetailCol(
                          'ATTENDEE',
                          '$attendee ($attendeeEmail)',
                        ),
                      ],
                    ),
                  ),

                  // Perforated Divider
                  _buildPerforatedDivider(),

                  // Bottom Stub / Non-Scannable QR Placeholder
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 16,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.lightOrange,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
                          ),
                          child: Column(
                            children: [
                              if (ticket?.id != null &&
                                  ticket?.status != 'Cancelled') ...[
                                PassQr(
                                  key: const Key('ticket-qr'),
                                  ticketQrData(ticket!.id!),
                                ),
                                const SizedBox(height: 12),
                              ] else if (ticket?.status == 'Cancelled') ...[
                                Text(
                                  'CANCELLED – NOT VALID FOR ENTRY',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: const PassColor(0xFFC2343C, 0xFFDF868B),
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                              Text(
                                ticket?.id ?? '-',
                                style: GoogleFonts.poppins(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.5,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'BOOKING ID',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'You can also find this booking in My Bookings.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('ticket-share'),
                    onPressed: () {
                      final share = TicketShare(ticket!);
                      QuickActions.shareWithImage(
                        share.text,
                        share.image,
                        'passwala-ticket.png',
                      );
                    },
                    icon: const Icon(LucideIcons.share2, size: 18),
                    label: Text(
                      'Share Ticket',
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, 46),
                    ),
                  ),
                ),
                // One ticket is one person: nothing to split.
                if (splitTotal > 0 &&
                    quantity >= 2 &&
                    ticket?.status != 'Cancelled') ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: SplitBillButton(
                      amount: splitTotal,
                      people: quantity,
                      title: event.title,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),

            // Organizer Profile Action Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.person_pin_outlined, size: 18),
                label: Text(
                  'View Organizer Profile',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EventOrganizerProfileScreen(
                        organizerName: organizer,
                        organizerContact:
                            ticket?.organizerContact ?? event.organizerContact,
                        initialEvent: event,
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  shadowColor: const Color(0x14000000),
                  backgroundColor: AppColors.action,
                  foregroundColor: AppColors.onAction,
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  backgroundColor: AppColors.surface,
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  'Back to Event',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );

    if (isDesktop) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Container(
            width: 410,
            height: 870,
            margin: const EdgeInsets.symmetric(vertical: 24),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(38),
              border: Border.all(color: AppColors.border, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: content,
          ),
        ),
      );
    }

    return content;
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppColors.lightOrange,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: AppColors.primary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted,
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailCol(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: AppColors.textMuted,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildPerforatedDivider() {
    return Row(
      children: [
        Container(
          width: 14,
          height: 28,
          decoration: const BoxDecoration(
            color: AppColors.lightOrange,
            borderRadius: BorderRadius.horizontal(right: Radius.circular(14)),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              const dashWidth = 5.0;
              const dashSpace = 4.0;
              final dashCount =
                  (constraints.constrainWidth() / (dashWidth + dashSpace))
                      .floor();
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(dashCount, (_) {
                  return Container(
                    width: dashWidth,
                    height: 1.5,
                    color: AppColors.raised,
                  );
                }),
              );
            },
          ),
        ),
        Container(
          width: 14,
          height: 28,
          decoration: const BoxDecoration(
            color: AppColors.lightOrange,
            borderRadius: BorderRadius.horizontal(left: Radius.circular(14)),
          ),
        ),
      ],
    );
  }
}
