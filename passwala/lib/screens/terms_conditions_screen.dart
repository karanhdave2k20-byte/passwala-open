import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/constants/app_colors.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/feature_flags.dart';
import 'contact_support_screen.dart';
import 'privacy_policy_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TermsConditionsScreen extends StatelessWidget {
  const TermsConditionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    var section = 0;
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
          'Terms & Conditions',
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
              // Draft Legal Notice Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.lightOrange,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      LucideIcons.gavel,
                      color: AppColors.primary,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.glow,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Draft – Subject to Legal Review',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.onPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'This document is a preliminary draft provided for platform review and preview purposes only. It has not been approved by legal counsel and does not constitute an active legal contract or warranty.',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              height: 1.45,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Introduction
              Text(
                'Introduction',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                (FeatureFlags.showRides ||
                        FeatureFlags.showCommunity ||
                        FeatureFlags.showMovies)
                    ? 'Welcome to Passwala. These Terms and Conditions outline the draft framework governing user participation across our local discovery, commerce, services, rides, community, and entertainment platform. Formal legal terms will be published prior to full public commercial release.'
                    : 'Welcome to Passwala. These Terms and Conditions outline the draft framework governing user participation across our local discovery, commerce, services, and events platform. Formal legal terms will be published prior to full public commercial release.',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  height: 1.5,
                  color: AppColors.textSecondary,
                ),
              ),

              const SizedBox(height: 20),

              // Expandable Terms Sections
              _buildTermsSection(
                sectionNumber: '${++section}',
                title: 'Acceptance of Terms',
                content:
                    'By accessing or using the Passwala application or preview environment, users acknowledge that these draft terms represent platform principles. Acceptance of finalized terms will be required upon the activation of live user accounts and transactional services.',
              ),
              _buildTermsSection(
                sectionNumber: '${++section}',
                title: 'Account Responsibilities',
                content:
                    'Users are responsible for safeguarding login credentials and OTP codes. Account holders must provide accurate registration information and notify support promptly if unauthorized access is suspected.',
              ),
              _buildTermsSection(
                sectionNumber: '${++section}',
                title: 'User Conduct',
                content:
                    (FeatureFlags.showRides ||
                        FeatureFlags.showCommunity ||
                        FeatureFlags.showMovies)
                    ? 'Users agree to interact respectfully with merchants, service professionals, drivers, and fellow community members. Any unlawful activity, harassment, impersonation, or interference with platform operations is strictly prohibited.'
                    : 'Users agree to interact respectfully with merchants, service professionals, and fellow customers. Any unlawful activity, harassment, impersonation, or interference with platform operations is strictly prohibited.',
              ),
              _buildTermsSection(
                sectionNumber: '${++section}',
                title: 'Shops & Products',
                content:
                    'Passwala acts as a discovery and marketplace facilitator connecting users with independent neighborhood vendors. Product descriptions, availability, warranties, and pricing are subject to direct merchant confirmation upon live integration.',
              ),
              _buildTermsSection(
                sectionNumber: '${++section}',
                title: 'Service Bookings',
                content:
                    'Local home service bookings submitted through Passwala represent appointment requests between users and independent service providers. Final pricing and service scopes are established upon provider inspection and confirmation.',
              ),
              if (FeatureFlags.showRides)
                _buildTermsSection(
                  sectionNumber: '${++section}',
                  title: 'Ride Services',
                  content:
                      'Passwala mobility previews connect riders with independent transport partners. Upfront fare estimates and travel durations are calculated based on standard distance formulas and may vary with traffic, route alterations, or toll conditions.',
                ),
              if (FeatureFlags.showCommunity)
                _buildTermsSection(
                  sectionNumber: '${++section}',
                  title: 'Community Guidelines',
                  content:
                      'Neighborhood posts, discussions, and local recommendations must comply with community standards. Spam, offensive content, unauthorized advertising, and defamatory remarks will result in content removal and account suspension.',
                ),
              _buildTermsSection(
                sectionNumber: '${++section}',
                title: FeatureFlags.showMovies
                    ? 'Events & Movie Services'
                    : 'Event Services',
                content: FeatureFlags.showMovies
                    ? 'Event passes and cinema bookings displayed on Passwala are subject to host venue regulations, seat allocation policies, and organizer admission guidelines. Live ticketing will be coordinated directly with partner organizers.'
                    : 'Event passes displayed on Passwala are subject to host venue regulations, seat allocation policies, and organizer admission guidelines. Live ticketing will be coordinated directly with partner organizers.',
              ),
              _buildTermsSection(
                sectionNumber: '${++section}',
                title: 'Payments & Refunds',
                content:
                    'Payment gateway integrations will process secure transactions once commercial operations commence. Refund procedures will be managed according to individual merchant, provider, or organizer policies as finalized in formal terms.',
              ),
              _buildTermsSection(
                sectionNumber: '${++section}',
                title: 'Cancellations',
                content: FeatureFlags.showRides
                    ? 'Cancellation terms vary by category. Order cancellations, service rescheduling, and ride cancellations will follow defined time windows and fee schedules that will be transparently displayed prior to booking confirmation.'
                    : 'Cancellation terms vary by category. Order cancellations and service rescheduling will follow defined time windows and fee schedules that will be transparently displayed prior to booking confirmation.',
              ),
              _buildTermsSection(
                sectionNumber: '${++section}',
                title: 'Limitation of Liability',
                content:
                    'To the maximum extent permitted by applicable law, Passwala and its team shall not be liable for indirect, incidental, or consequential damages resulting from third-party vendor transactions, service disputes, or platform downtime during this development phase.',
              ),
              _buildTermsSection(
                sectionNumber: '${++section}',
                title: 'Changes to Terms',
                content:
                    'Passwala reserves the right to amend or replace these draft terms at any time. When formal terms are published or updated, users will receive notification through the application interface.',
              ),
              _buildTermsSection(
                sectionNumber: '${++section}',
                title: 'Contact Information',
                content:
                    'For questions or feedback regarding these draft terms, please reach out via our in-app support center or the Contact Support screen.',
              ),

              const SizedBox(height: 24),

              // Date Notice
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.calendar,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Publication Date: Formal date will be assigned upon legal approval.',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Shortcuts
              Row(
                children: [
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
                  const SizedBox(width: 12),
                  Expanded(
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
                        'Support Center',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        shadowColor: const Color(0x14000000),
                        backgroundColor: AppColors.action,
                        foregroundColor: AppColors.onAction,
                        elevation: 4,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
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

  Widget _buildTermsSection({
    required String sectionNumber,
    required String title,
    required String content,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.lightOrange,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              sectionNumber,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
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
