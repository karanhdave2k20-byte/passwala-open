import '../widgets/depth3d.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import 'service_booking_screen.dart';
import 'service_categories_screen.dart';
import 'service_review_screen.dart';
import '../widgets/app_bottom_nav.dart';

/// Passwala – Screen 29: Service Booking Status Screen
///
/// Features:
/// 1. Header: "Service Booking" with back navigation
/// 2. Booking Reference Section (when genuine booking reference exists)
/// 3. Provider Information Summary
/// 4. Requested Service & Schedule Details
/// 5. Service Address Section
/// 6. Booking Progress Timeline (5 Stages):
///    - Request Submitted, Provider Review, Accepted, Service in Progress, Completed
///    - Labeled with transparent pending indicators without fabricated completed timestamps
/// 7. Contact Provider Section (Call Pro & Chat)
/// 8. Help and Support Section
/// 9. Polished Empty State:
///    - "No Confirmed Service Bookings Yet."
///    - Explains that real booking confirmation requires backend booking services
/// 10. Responsive Desktop Wrapper (> 600px)
class ServiceBookingStatusScreen extends StatelessWidget {
  final ServiceBookingFormData? bookingData;
  final String? bookingReference;
  final VoidCallback? onHomeTap;
  final VoidCallback? onExploreTap;
  final VoidCallback? onBookingsTap;
  final VoidCallback? onProfileTap;

  const ServiceBookingStatusScreen({
    super.key,
    this.bookingData,
    this.bookingReference,
    this.onHomeTap,
    this.onExploreTap,
    this.onBookingsTap,
    this.onProfileTap,
  });

  void _exploreServices(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => ServiceCategoriesScreen(
          onHomeTap: onHomeTap,
          onExploreTap: onExploreTap,
          onBookingsTap: onBookingsTap,
          onProfileTap: onProfileTap,
        ),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasGenuineBooking =
        bookingReference != null &&
        bookingReference!.isNotEmpty &&
        bookingData != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth > 600;

        Widget content = Scaffold(
          bottomNavigationBar: const AppBottomNav(current: AppTab.bookings),
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Column(
              children: [
                // 1. Header Section
                _buildHeader(context),

                // Content
                Expanded(
                  child: hasGenuineBooking
                      ? _buildBookingDetailsContent(context)
                      : _buildEmptyState(context),
                ),
              ],
            ),
          ),
        );

        if (isDesktop) {
          return Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 480),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: content,
            ),
          );
        }

        return content;
      },
    );
  }

  // ==========================================
  // 1. HEADER SECTION
  // ==========================================

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.transparent,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Service Booking',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                bookingReference != null
                    ? 'Reference #$bookingReference'
                    : 'Service request tracking',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 9. POLISHED EMPTY STATE
  // ==========================================

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const PassMascot(mood: MascotMood.sad, size: 96),
            const SizedBox(height: 20),
            Text(
              'No Confirmed Service Bookings Yet.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Book a service and its status will appear here.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => _exploreServices(context),
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                elevation: 4,
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                'Explore Services',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // GENUINE BOOKING DETAILS CONTENT
  // ==========================================

  Widget _buildBookingDetailsContent(BuildContext context) {
    final data = bookingData!;
    final dateFormatted =
        '${data.preferredDate.day}/${data.preferredDate.month}/${data.preferredDate.year}';

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 2. Booking Reference Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Booking Reference',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      '#$bookingReference',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lightOrange,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Awaiting provider',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 6. Booking Progress Timeline (5 Stages)
          _buildProgressTimeline(),

          const SizedBox(height: 16),

          // 3. Provider Information
          _buildProviderInfo(data),

          const SizedBox(height: 16),

          // 4, 5 & 6. Requested Service & Schedule
          _buildScheduleAndAddressInfo(data, dateFormatted),

          const SizedBox(height: 16),

          // 7. Contact Provider Section
          const SizedBox(height: 16),

          // 8. Help and Support Section
          _buildHelpSection(context),
        ],
      ),
    );
  }

  // ==========================================
  // 6. BOOKING PROGRESS TIMELINE
  // ==========================================

  Widget _buildProgressTimeline() {
    final stages = [
      {'title': 'Request Submitted', 'subtitle': 'Sent to service provider'},
      {'title': 'Provider Review', 'subtitle': 'Checking slot availability'},
      {'title': 'Accepted', 'subtitle': 'Technician assigned to visit'},
      {'title': 'Service in Progress', 'subtitle': 'Work underway on-site'},
      {'title': 'Completed', 'subtitle': 'Service verified and finished'},
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Booking Progress',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'The provider will accept or decline your request. You will get a notification, and My Bookings shows the latest status.',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          ...List.generate(stages.length, (index) {
            final stage = stages[index];
            final isLast = index == stages.length - 1;

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: AppColors.lightBg,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.border,
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          '${index + 1}',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    if (!isLast)
                      Container(
                        width: 2,
                        height: 32,
                        color: AppColors.lightBg,
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stage['title']!,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          stage['subtitle']!,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lightBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Pending',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  // ==========================================
  // 3. PROVIDER INFO
  // ==========================================

  Widget _buildProviderInfo(ServiceBookingFormData data) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Assigned Provider',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            data.provider.name,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          Text(
            data.provider.serviceCategory,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 4 & 5. SCHEDULE & ADDRESS INFO
  // ==========================================

  Widget _buildScheduleAndAddressInfo(
    ServiceBookingFormData data,
    String dateFormatted,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Requested Service Details',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Services: ${data.selectedServices.join(", ")}',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Preferred Slot: $dateFormatted (${data.preferredTimeSlot})',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Address: ${data.fullAddress}',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 7. CONTACT PROVIDER SECTION
  // ==========================================

  // ==========================================
  // 8. HELP & SUPPORT SECTION
  // ==========================================

  Widget _buildHelpSection(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Need Assistance?',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Your booking is saved in My Bookings, where you can see its status or cancel it.',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                onBookingsTap?.call();
              },
              icon: const Icon(Icons.event_note_outlined, size: 16),
              label: const Text('Open My Bookings'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          if (bookingData != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ServiceReviewScreen(
                        serviceName: bookingData!.selectedServices.isNotEmpty
                            ? bookingData!.selectedServices.join(', ')
                            : bookingData!.provider.serviceCategory,
                        providerName: bookingData!.provider.name,
                        providerCategory: bookingData!.provider.serviceCategory,
                        bookingReference: bookingReference,
                        serviceId: bookingData!.provider.id,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.star_outline_rounded, size: 16),
                label: const Text('Rate Service Provider'),
                style: ElevatedButton.styleFrom(
                  shadowColor: const Color(0x14000000),
                  backgroundColor: AppColors.action,
                  foregroundColor: AppColors.onAction,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 4,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
