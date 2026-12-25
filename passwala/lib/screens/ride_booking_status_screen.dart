import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../widgets/pass_toon.dart';
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../models/ride_booking_model.dart';
import '../models/ride_trip_summary_model.dart';
import 'home_screen.dart';
import 'ride_home_screen.dart';
import 'ride_safety_toolkit_screen.dart';
import 'ride_trip_summary_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 34: Ride Booking Status Screen
///
/// Features:
/// 1. Default State (When no genuine backend booking reference exists):
///    - "No Active Ride"
///    - "No ride has been booked yet."
///    - Clear explanation that real ride booking, driver assignment, and live tracking
///      will be available after backend integration.
///    - "Book a Ride" CTA and "Back to Home" navigation.
/// 2. Future Genuine Booking State (Activated only when a genuine backend bookingReference exists):
///    - Displays genuine booking reference
///    - Displays route and vehicle specifications
///    - Displays 6-stage ride progress timeline based on backend status
/// 3. Informational Emergency Guidance (Safety Sheet):
///    - Public emergency helpline numbers (National Emergency 112, Women Helpline 1091)
///    - Informational safety tips (Verify vehicle plate, share trip details)
///    - Does NOT imply Passwala has an operational 24/7 proprietary emergency response or integrated SOS.
/// 4. No fake active ride stages, no fake "Pending Driver Assignment" status, and no misleading cancellation flow.
/// 5. Responsive Desktop Wrapper (> 600px).
class RideBookingStatusScreen extends StatelessWidget {
  final RideBookingModel? booking;

  const RideBookingStatusScreen({super.key, this.booking});

  /// Check whether genuine booking data with a backend reference exists
  bool get _hasGenuineBooking =>
      booking != null &&
      booking!.bookingReference != null &&
      booking!.bookingReference!.trim().isNotEmpty;

  void _showSafetyGuidanceSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: AppColors.lightOrange,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.shield,
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ride Safety & Emergency Information',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Public emergency contacts & safety guidelines',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.emergency_rounded,
                  color: AppColors.error,
                  size: 20,
                ),
              ),
              title: Text(
                'National Emergency Helpline: 112',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: AppColors.textPrimary,
                ),
              ),
              subtitle: Text(
                'Government toll-free helpline across India for police, ambulance, or fire services.',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.borderLight),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.phone_in_talk_rounded,
                  color: AppColors.error,
                  size: 20,
                ),
              ),
              title: Text(
                'Women Helpline: 1091',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: AppColors.textPrimary,
                ),
              ),
              subtitle: Text(
                '24-hour national helpline dedicated to women safety and assistance.',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.borderLight),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.lightBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  LucideIcons.badgeCheck,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              title: Text(
                'Passenger Safety Checklist',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: AppColors.textPrimary,
                ),
              ),
              subtitle: Text(
                'Always verify the vehicle license plate, vehicle model, and driver identity before starting your journey.',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RideSafetyToolkitScreen(
                        vehicleInfo: booking?.selectedVehicle.name,
                        rideReference: booking?.bookingReference,
                      ),
                    ),
                  );
                },
                icon: const Icon(LucideIcons.shield, size: 18),
                label: Text(
                  'Open Safety & Emergency Toolkit',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  shadowColor: const Color(0x14000000),
                  elevation: 4,
                  backgroundColor: AppColors.action,
                  foregroundColor: AppColors.onAction,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isDesktop = mediaQuery.size.width > 600;

    Widget body;

    if (_hasGenuineBooking) {
      body = _buildGenuineBookingView(context, booking!);
    } else {
      body = _buildNoActiveRideView(context);
    }

    if (!isDesktop) return body;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Container(
          width: 410,
          height: 870,
          margin: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(38),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 36,
                offset: const Offset(0, 16),
              ),
            ],
            border: Border.all(color: AppColors.border, width: 8),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: body,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // 1. DEFAULT VIEW: NO ACTIVE RIDE
  // ==========================================
  Widget _buildNoActiveRideView(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.bookings),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,

        title: Text(
          'Ride Status',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.shield, color: AppColors.primary),
            tooltip: tr('Safety Guidelines'),
            onPressed: () => _showSafetyGuidanceSheet(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const PassToon(Toon.riku, size: 124),
              const SizedBox(height: 24),
              Text(
                'No Active Ride',
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'No ride has been booked yet.',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Real ride booking, driver assignment, fare calculation, and live ride tracking will be available after backend integration.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 36),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const RideHomeScreen()),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    shadowColor: const Color(0x14000000),
                    backgroundColor: AppColors.action,
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    'Book a Ride',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onAction,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const HomeScreen()),
                    (route) => false,
                  );
                },
                child: Text(
                  'Back to Passwala Home',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // 2. FUTURE VIEW: GENUINE BOOKING SUPPLIED
  // ==========================================
  Widget _buildGenuineBookingView(
    BuildContext context,
    RideBookingModel genuineBooking,
  ) {
    final vehicle = genuineBooking.vehicleOption;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,

        title: Text(
          'Ride Status',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.shield, color: AppColors.primary),
            tooltip: tr('Safety Guidelines'),
            onPressed: () => _showSafetyGuidanceSheet(context),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Genuine Booking Reference
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColors.lightOrange,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: AppColors.glow,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.tag,
                        color: AppColors.onPrimary,
                        size: 14,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Booking Reference',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            genuineBooking.bookingReference!,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Six-stage ride timeline
              _buildTimelineSection(genuineBooking),
              const SizedBox(height: 16),
              // Trip summary card
              _buildTripSummaryCard(genuineBooking, vehicle),
              if (genuineBooking.bookingStatus == 'Completed') ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RideTripSummaryScreen(
                            tripSummary: RideTripSummaryModel(
                              rideReference: genuineBooking.bookingReference,
                              pickupLocation: genuineBooking.pickupLocation,
                              destinationLocation:
                                  genuineBooking.destinationLocation,
                              distanceKm: genuineBooking.estimatedDistance,
                              totalFare: genuineBooking.estimatedFare,
                              paymentMethod: genuineBooking.paymentPreference,
                              rideStatus: 'Completed',
                              completedAt: DateTime.now(),
                            ),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.star_outline_rounded, size: 18),
                    label: Text(
                      'View Trip Summary & Rate',
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      shadowColor: const Color(0x14000000),
                      elevation: 4,
                      backgroundColor: AppColors.action,
                      foregroundColor: AppColors.onAction,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimelineSection(RideBookingModel booking) {
    final stages = [
      {'title': 'Ride Requested', 'desc': 'Booking received by system'},
      {'title': 'Finding Driver', 'desc': 'Matching with nearest partner'},
      {'title': 'Driver Assigned', 'desc': 'Driver details confirmed'},
      {'title': 'Driver Arriving', 'desc': 'Approaching pickup point'},
      {'title': 'Ride Started', 'desc': 'Trip in progress'},
      {'title': 'Ride Completed', 'desc': 'Dropped at destination'},
    ];

    final currentStatus = booking.bookingStatus ?? 'Ride Requested';
    int currentStageIndex = stages.indexWhere(
      (s) => s['title']!.toLowerCase() == currentStatus.toLowerCase(),
    );
    if (currentStageIndex < 0) currentStageIndex = 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ride Progress Timeline',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          Column(
            children: List.generate(stages.length, (index) {
              final stage = stages[index];
              final isCompleted = index < currentStageIndex;
              final isCurrent = index == currentStageIndex;
              final isLast = index == stages.length - 1;

              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: isCompleted || isCurrent
                                ? AppColors.glow
                                : AppColors.surface,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isCompleted || isCurrent
                                  ? AppColors.primary
                                  : AppColors.border,
                              width: 2,
                            ),
                          ),
                          child: Center(
                            child: isCompleted
                                ? const Icon(
                                    Icons.check,
                                    size: 12,
                                    color: AppColors.onPrimary,
                                  )
                                : isCurrent
                                ? const Icon(
                                    Icons.circle,
                                    size: 8,
                                    color: AppColors.onPrimary,
                                  )
                                : Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: AppColors.indicatorInactive,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                          ),
                        ),
                        if (!isLast)
                          Expanded(
                            child: Container(
                              width: 2,
                              color: isCompleted
                                  ? AppColors.glow
                                  : AppColors.border,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              stage['title']!,
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: isCurrent
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: isCurrent
                                    ? AppColors.primary
                                    : (isCompleted
                                          ? AppColors.textPrimary
                                          : AppColors.textSecondary),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              stage['desc']!,
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildTripSummaryCard(
    RideBookingModel booking,
    RideVehicleOption vehicle,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Trip Details',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              Row(
                children: [
                  Icon(vehicle.icon, size: 16, color: AppColors.primary),
                  const SizedBox(width: 6),
                  Text(
                    '${vehicle.title} (${vehicle.rateDisplay})',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.success,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  booking.pickupLocation,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          for (final s in booking.stops) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: AppColors.secondary,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Via: $s',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.glow,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  booking.destinationLocation,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20, color: AppColors.borderLight),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Payment Mode: ${booking.paymentPreference}',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                'Passengers: ${booking.passengerCount}',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
