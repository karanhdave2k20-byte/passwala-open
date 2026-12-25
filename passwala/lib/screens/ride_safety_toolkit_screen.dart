import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 107: Ride Safety & Emergency Toolkit
///
/// Comprehensive passenger safety guidelines, verification checklist,
/// and direct access to public emergency helpline numbers.
///
/// STRICT SAFETY RESTRICTIONS:
/// - SOS and trip sharing are frontend previews only.
/// - Does NOT place real emergency phone calls or send automated SMS/WhatsApp alerts.
/// - Does NOT track live GPS coordinates or claim 24/7 internal surveillance.
/// - Prominently informs users to dial 112 directly on their telephone for real emergencies.
class RideSafetyToolkitScreen extends StatelessWidget {
  final String? vehicleInfo;
  final String? driverInfo;
  final String? rideReference;

  const RideSafetyToolkitScreen({
    super.key,
    this.vehicleInfo,
    this.driverInfo,
    this.rideReference,
  });

  void _showSosPreviewDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(
              LucideIcons.triangleAlert,
              color: PassColor(0xFFC2343C, 0xFFDF868B),
              size: 28,
            ),
            const SizedBox(width: 10),
            Text(
              'Emergency Notice',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const PassColor(0xFFF2C4C6, 0xFF573234)),
              ),
              child: Text(
                'Passwala emergency and live trip-sharing features are not connected yet. For an actual emergency in India, call 112 directly.',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: const PassColor(0xFFC2343C, 0xFFDF868B),
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'In a life-threatening situation or road distress, exit the vehicle safely and dial 112 (National Emergency Helpline) or 181 (Abhayam Women Helpline - Gujarat) directly from your mobile phone dialer.',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              shadowColor: const Color(0x14000000),
              elevation: 4,
              backgroundColor: const Color(0xFFC94F55),
              foregroundColor: AppColors.onAction,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'Understood',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  void _showShareTripPreview(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Passwala emergency and live trip-sharing features are not connected yet. For an actual emergency in India, call 112 directly.',
          style: GoogleFonts.poppins(fontSize: 12),
        ),
        backgroundColor: AppColors.action,
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    final content = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,

        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ride Safety',
              style: GoogleFonts.poppins(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              'Safety & Emergency Guidance',
              style: GoogleFonts.poppins(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Mandatory Disclaimer Banner
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const PassColor(0xFFF2C4C6, 0xFF573234)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    LucideIcons.shield,
                    color: PassColor(0xFFC2343C, 0xFFDF868B),
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Public Emergency Information',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: const PassColor(0xFFC2343C, 0xFFDF868B),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Passwala emergency and live trip-sharing features are not connected yet. For an actual emergency in India, call 112 directly.',
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            color: const PassColor(0xFFC2343C, 0xFFDF868B),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Emergency Contacts Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.local_phone_rounded,
                        color: PassColor(0xFFC2343C, 0xFFDF868B),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Public Emergency Contact Numbers',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildEmergencyContactRow(
                    'National Emergency Helpline',
                    '112',
                    'Primary Emergency • Police, Fire, Medical',
                  ),
                  const Divider(height: 16, color: AppColors.border),
                  _buildEmergencyContactRow(
                    'Abhayam Women Helpline (Gujarat)',
                    '181',
                    '24/7 Women Rescue & Support',
                  ),
                  const Divider(height: 16, color: AppColors.border),
                  _buildEmergencyContactRow(
                    'Ambulance / Medical Emergency',
                    '108',
                    'Emergency Medical Service',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // SOS & Trip Sharing Preview Controls
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _showSosPreviewDialog(context),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const PassColor(0xFFF2C4C6, 0xFF573234)),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.sos_rounded,
                            color: PassColor(0xFFC2343C, 0xFFDF868B),
                            size: 30,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'SOS Emergency',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: const PassColor(0xFFC2343C, 0xFFDF868B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Preview Only',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: const PassColor(0xFFC2343C, 0xFFDF868B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: () => _showShareTripPreview(context),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.lightOrange,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.share_location_rounded,
                            color: AppColors.primary,
                            size: 30,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Share Trip Details',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Preview Only',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Safety Verification Checklist
            Text(
              'Before You Board – Safety Checklist',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _buildChecklistItem(
                    icon: LucideIcons.mapPinned,
                    title: 'Confirm Your Destination',
                    description:
                        'Verify with the driver that they are heading to your designated drop location before commencing the ride.',
                  ),
                  const Divider(height: 20, color: AppColors.border),
                  _buildChecklistItem(
                    icon: LucideIcons.car,
                    title: 'Match Vehicle Plate & Color',
                    description:
                        'Always cross-check the physical vehicle license number with your booking details prior to boarding.',
                  ),
                  const Divider(height: 20, color: AppColors.border),
                  _buildChecklistItem(
                    icon: Icons.person_pin_circle_outlined,
                    title: 'Verify Driver Details',
                    description:
                        'Ask the driver to state your passenger name instead of asking who they are picking up.',
                  ),
                  const Divider(height: 20, color: AppColors.border),
                  _buildChecklistItem(
                    icon: Icons.connect_without_contact_outlined,
                    title: 'Share Trip with Family/Friends',
                    description:
                        'Keep a family member or trusted friend informed about your estimated arrival time.',
                  ),
                  const Divider(height: 20, color: AppColors.border),
                  _buildChecklistItem(
                    icon: LucideIcons.eye,
                    title: 'Stay Aware During the Journey',
                    description:
                        'Keep track of route turns. If you feel uncomfortable, ask the driver to stop at a well-lit public place.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Safety FAQ Accordion
            Text(
              'Safety FAQs',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            _buildFaqItem(
              'What should I do in an emergency?',
              'If you feel unsafe or in distress, immediately ask the driver to stop in a safe, crowded public location and dial 112 on your phone dialer. Public emergency responders will be dispatched directly to your location.',
            ),
            _buildFaqItem(
              'Does Passwala track rides in real time?',
              'Live ride GPS telemetry is planned for future server integrations. Currently, active GPS tracking is not operational in this frontend preview.',
            ),
            _buildFaqItem(
              'How are drivers verified?',
              'Driver verification protocols (including driving license authentication and vehicle document audits) will be conducted by authorized transport partners prior to live commercial operations.',
            ),
            const SizedBox(height: 20),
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
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(38),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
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

  Widget _buildEmergencyContactRow(String label, String number, String role) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                role,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const PassColor(0xFFF2C4C6, 0xFF573234)),
          ),
          child: Text(
            number,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: const PassColor(0xFFC2343C, 0xFFDF868B),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChecklistItem({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.lightOrange,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: AppColors.primary, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFaqItem(String question, String answer) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        title: Text(
          question,
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Text(
              answer,
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
