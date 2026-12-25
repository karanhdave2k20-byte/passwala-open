import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/constants/app_colors.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/feature_flags.dart';
import 'contact_support_screen.dart';
import 'help_support_screen.dart';
import 'privacy_policy_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SafetyCenterScreen extends StatelessWidget {
  const SafetyCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    Widget body = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 20,

        title: Text(
          'Safety Center',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.lightBg, height: 1),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Welcome Hero
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.lightOrange, AppColors.lightOrange],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.glow,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.health_and_safety_rounded,
                            color: AppColors.onPrimary,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your Safety Matters',
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Essential safety guidance across the platform',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      (FeatureFlags.showRides ||
                              FeatureFlags.showCommunity ||
                              FeatureFlags.showMovies)
                          ? 'Passwala is committed to transparent, responsible community interaction. Review our guidelines below to maintain safety while booking local services, taking rides, or chatting with neighbours.'
                          : 'Passwala is committed to transparent, responsible interaction. Review our guidelines below to maintain safety while shopping nearby or booking local services.',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        height: 1.45,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Emergency Information Section
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const PassColor(0xFFF2C4C6, 0xFF573234)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.emergency_rounded,
                          color: PassColor(0xFFC2343C, 0xFFDF868B),
                          size: 24,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Emergency Assistance Information',
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: const PassColor(0xFFC2343C, 0xFFDF868B),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Please note that Passwala does not currently provide an integrated emergency dispatch, live SOS responder, or 24/7 security monitoring service. Passwala will not contact emergency authorities on your behalf.',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        height: 1.45,
                        color: const PassColor(0xFFC2343C, 0xFFDF868B),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const PassColor(0xFFF2C4C6, 0xFF573234)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.phone_in_talk_rounded,
                            size: 20,
                            color: PassColor(0xFFC2343C, 0xFFDF868B),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'In India, for immediate police, fire, or medical emergencies, dial 112 directly from your phone.',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Practical Safety Tips
              Text(
                'Everyday Safety Practices',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _buildTipItem(
                icon: LucideIcons.lock,
                title: 'Never Share Confidential Credentials',
                subtitle:
                    'Passwala staff will never request your OTP, account password, or UPI PIN via call or chat.',
              ),
              _buildTipItem(
                icon: LucideIcons.shieldCheck,
                title: 'Verify Details Before Taking Decisions',
                subtitle: FeatureFlags.showRides
                    ? 'Match vehicle numbers before boarding rides, and confirm technician identity at your doorstep.'
                    : 'Confirm technician identity at your doorstep before any work begins.',
              ),
              _buildTipItem(
                icon: LucideIcons.receipt,
                title: 'Keep Transactions Documented',
                subtitle:
                    'Always review quotes and itemized estimates within the application before releasing payments.',
              ),
              _buildTipItem(
                icon: Icons.report_problem_outlined,
                title: 'Report Inappropriate Behaviour',
                subtitle:
                    'Once community reporting is live, flag offensive posts, scams, or misconduct immediately.',
              ),

              const SizedBox(height: 24),

              // Safety Guidance Categories
              Text(
                'Safety Guidance by Service',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              _buildCategoryAccordion(
                icon: LucideIcons.user,
                title: 'Account Safety',
                content:
                    'Use a secure phone number and safeguard your OTP verification messages. Never forward verification SMS to third parties. If you suspect your mobile number is compromised, submit a support notice immediately.',
              ),
              _buildCategoryAccordion(
                icon: LucideIcons.shoppingBag,
                title: 'Shopping Safety',
                content:
                    'Verify merchant address details, inspect perishable items upon delivery, and ensure packaging seals are intact before accepting store parcels. In-store returns will follow merchant-specific policies.',
              ),
              _buildCategoryAccordion(
                icon: LucideIcons.hammer,
                title: 'Service Provider Safety',
                content:
                    'For home visits, ensure an adult is present. Confirm provider identity cards and agree on service scopes and replacement parts before commencement of repairs.',
              ),
              if (FeatureFlags.showRides)
                _buildCategoryAccordion(
                  icon: LucideIcons.car,
                  title: 'Ride Safety',
                  content:
                      'Always cross-check license plate numbers, vehicle models, and driver details before starting a trip. During commutes, keep your mobile device accessible and follow public roadway regulations.',
                ),
              if (FeatureFlags.showCommunity)
                _buildCategoryAccordion(
                  icon: LucideIcons.users,
                  title: 'Community Safety',
                  content:
                      'Do not share personal residential addresses or sensitive financial details in public forums. When meeting neighbors for buy-and-sell items, arrange meetings in well-lit public areas during daytime.',
                ),
              _buildCategoryAccordion(
                icon: LucideIcons.ticket,
                title: FeatureFlags.showMovies
                    ? 'Event & Movie Safety'
                    : 'Event Safety',
                content: FeatureFlags.showMovies
                    ? 'Follow venue capacity guidelines and cinema fire exit instructions. Purchase event passes only through authorized Passwala partner screens to avoid counterfeit tickets.'
                    : 'Follow venue capacity guidelines and fire exit instructions. Purchase event passes only through authorized Passwala partner screens to avoid counterfeit tickets.',
              ),

              const SizedBox(height: 24),

              // Useful Shortcuts
              Text(
                'Related Resources',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const HelpSupportScreen(),
                          ),
                        );
                      },
                      icon: const Icon(
                        LucideIcons.circleHelp,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      label: Text(
                        'Help Center',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const PrivacyPolicyScreen(),
                          ),
                        );
                      },
                      icon: const Icon(
                        LucideIcons.shield,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      label: Text(
                        'Privacy Policy',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ContactSupportScreen(),
                      ),
                    );
                  },
                  icon: const Icon(LucideIcons.headset, size: 18),
                  label: Text(
                    'Contact Support Team',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    shadowColor: const Color(0x14000000),
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.onAction,
                    elevation: 4,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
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
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: body,
          ),
        ),
      );
    }

    return body;
  }

  Widget _buildTipItem({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.lightOrange,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryAccordion({
    required IconData icon,
    required String title,
    required String content,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Theme(
        data: ThemeData(
          dividerColor: Colors.transparent,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
        ),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          iconColor: AppColors.primary,
          collapsedIconColor: AppColors.textSecondary,
          leading: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.lightOrange,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 18, color: AppColors.primary),
          ),
          title: Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.lightBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                content,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  height: 1.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
