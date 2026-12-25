import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/constants/app_colors.dart';
import '../constants/feature_flags.dart';
import 'dart:async';

import 'package:passwala/constants/app_version.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../services/api_service.dart';
import '../services/google_auth_service.dart';
import 'about_passwala_screen.dart';
import 'get_started_screen.dart';
import 'app_information_screen.dart';
import 'app_preferences_screen.dart';
import 'become_partner_screen.dart';
import 'partner_dashboard_screen.dart';
import 'help_support_screen.dart';
import 'notification_preferences_screen.dart';
import 'personal_information_screen.dart';
import 'privacy_policy_screen.dart';
import 'safety_center_screen.dart';
import 'saved_addresses_screen.dart';
import 'security_account_screen.dart';
import 'wallet_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SettingsScreen extends StatefulWidget {
  final bool isGuest;
  final String? userName;
  final String? userPhone;

  const SettingsScreen({
    super.key,
    this.isGuest = true,
    this.userName,
    this.userPhone,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _loggingOut = false;

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Log Out?',
          style: GoogleFonts.poppins(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        content: Text(
          widget.isGuest
              ? 'You are browsing as a guest. This takes you back to the start screen.'
              : 'Are you sure you want to log out of your account on this device?',
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              if (_loggingOut) return;
              _loggingOut = true;
              await ApiService().logout();
              unawaited(GoogleAuthService().signOut());
              if (!mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const GetStartedScreen()),
                (route) => false,
              );
            },
            style: ElevatedButton.styleFrom(
              shadowColor: const Color(0x14000000),
              backgroundColor: Colors.redAccent,
              foregroundColor: AppColors.textPrimary,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'Log Out',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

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
          'Settings',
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
              // User Status Header Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: AppColors.lightOrange,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.user,
                        color: AppColors.primary,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.userName != null &&
                                    widget.userName!.isNotEmpty
                                ? widget.userName!
                                : 'Guest User',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.userPhone != null &&
                                    widget.userPhone!.isNotEmpty
                                ? widget.userPhone!
                                : 'Preview Mode • Not Authenticated',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.lightOrange,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Preview',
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

              const SizedBox(height: 24),

              // 1. Account Section
              _buildSectionHeader('Account'),
              Container(
                decoration: _cardDecoration(),
                child: Column(
                  children: [
                    _buildSettingsTile(
                      icon: LucideIcons.user,
                      title: 'Personal Information',
                      subtitle: 'Name, email, phone, and profile details',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PersonalInformationScreen(
                              initialName: widget.userName,
                              initialPhone: widget.userPhone,
                            ),
                          ),
                        );
                      },
                    ),
                    const Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border,
                    ),
                    _buildSettingsTile(
                      icon: LucideIcons.mapPin,
                      title: 'Saved Addresses',
                      subtitle: 'Delivery and service appointment locations',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SavedAddressesScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border,
                    ),
                    _buildSettingsTile(
                      icon: LucideIcons.lock,
                      title: 'Security & Account',
                      subtitle:
                          'Password change, sessions, and account options',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SecurityAccountScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border,
                    ),

                    _buildSettingsTile(
                      icon: LucideIcons.wallet,
                      title: 'Passwala Pay',
                      subtitle: 'Wallet balance & saved payment methods',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const WalletScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 2. Preferences Section
              _buildSectionHeader('Preferences'),
              Container(
                decoration: _cardDecoration(),
                child: Column(
                  children: [
                    _buildSettingsTile(
                      icon: LucideIcons.bell,
                      title: 'Notification Preferences',
                      subtitle: 'Channels, categories, and quiet hours',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                const NotificationPreferencesScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border,
                    ),
                    _buildSettingsTile(
                      icon: LucideIcons.languages,
                      title: 'Language Preferences',
                      subtitle: 'English, Hindi and Gujarati',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AppPreferencesScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border,
                    ),
                    _buildSettingsTile(
                      icon: Icons.palette_outlined,
                      title: 'Theme Preferences',
                      subtitle: 'Light, dark, or same as your phone',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AppPreferencesScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 3. Support Section
              _buildSectionHeader('Support & Legal'),
              Container(
                decoration: _cardDecoration(),
                child: Column(
                  children: [
                    _buildSettingsTile(
                      icon: LucideIcons.circleHelp,
                      title: 'Help & Support Center',
                      subtitle: 'Search FAQ and reach our support desk',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const HelpSupportScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border,
                    ),
                    _buildSettingsTile(
                      icon: Icons.health_and_safety_outlined,
                      title: 'Safety Center',
                      subtitle: 'Safety guidance and emergency advice',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SafetyCenterScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border,
                    ),
                    _buildSettingsTile(
                      icon: LucideIcons.shield,
                      title: 'Privacy Policy',
                      subtitle: 'Data handling draft principles',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const PrivacyPolicyScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 4. App Section
              _buildSectionHeader('About'),
              Container(
                decoration: _cardDecoration(),
                child: Column(
                  children: [
                    _buildSettingsTile(
                      icon: LucideIcons.info,
                      title: 'About Passwala',
                      subtitle: 'Platform overview, vision, and mission',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AboutPasswalaScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border,
                    ),
                    _buildSettingsTile(
                      icon: LucideIcons.smartphone,
                      title: 'App Information',
                      subtitle: 'Version $appVersion (Build $appBuild) details',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AppInformationScreen(),
                          ),
                        );
                      },
                    ),
                    // Businesses use the Passwala Business app (FeatureFlags).
                    if (FeatureFlags.showPartner) ...[
                    const Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border,
                    ),
                    _buildSettingsTile(
                      icon: Icons.handshake_outlined,
                      title: 'Become a Partner',
                      subtitle: 'Grow your business with Passwala',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const BecomePartnerScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(
                      height: 1,
                      indent: 56,
                      color: AppColors.border,
                    ),
                    _buildSettingsTile(
                      icon: LucideIcons.store,
                      title: 'Partner Dashboard (Preview)',
                      subtitle: 'Catalog, order & store profile manager',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                const PartnerDashboardScreen(),
                          ),
                        );
                      },
                    ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // 5. Logout Action Button
              Container(
                decoration: _cardDecoration(),
                child: ListTile(
                  onTap: _confirmLogout,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      LucideIcons.logOut,
                      color: Colors.redAccent,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    'Log Out',
                    style: GoogleFonts.poppins(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.redAccent,
                    ),
                  ),
                  subtitle: Text(
                    'Exit preview session',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  trailing: const Icon(
                    LucideIcons.chevronRight,
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                ),
              ),

              const SizedBox(height: 32),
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

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 13.5,
          fontWeight: FontWeight.w800,
          color: AppColors.textSecondary,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.lightOrange,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.primary, size: 20),
      ),
      title: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: GoogleFonts.poppins(
          fontSize: 12,
          color: AppColors.textSecondary,
        ),
      ),
      trailing: const Icon(
        LucideIcons.chevronRight,
        size: 15,
        color: AppColors.textMuted,
      ),
    );
  }
}
