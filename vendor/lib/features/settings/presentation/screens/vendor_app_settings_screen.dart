import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:passwala_vendor/core/constants/app_version.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/api/vendor_api.dart';
import '../../../../core/state/vendor_sync.dart';
import '../../../onboarding/presentation/screens/vendor_welcome_screen.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../communications/presentation/screens/vendor_notification_preferences_screen.dart';
import '../../data/models/vendor_security_settings.dart';
import '../../data/vendor_settings_store.dart';
import '../widgets/settings_group_card.dart';
import 'vendor_delete_account_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../dashboard/presentation/widgets/vendor_tab_router.dart';

/// SCREEN 100 – VENDOR APP SETTINGS & ABOUT
/// Application preferences, locale configuration, legal notices, platform about section,
/// and local session logout action.
class VendorAppSettingsScreen extends StatefulWidget {
  const VendorAppSettingsScreen({super.key});

  @override
  State<VendorAppSettingsScreen> createState() =>
      _VendorAppSettingsScreenState();
}

class _VendorAppSettingsScreenState extends State<VendorAppSettingsScreen> {
  final VendorSettingsStore _settingsStore = VendorSettingsStore.instance;

  @override
  void initState() {
    super.initState();
    _settingsStore.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    _settingsStore.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  void _showLanguageSelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: VendorColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: VendorColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Select Display Language',
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: VendorColors.primaryText,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Interface language preference for Passwala Vendor portal.',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: VendorColors.secondaryText,
                ),
              ),
              const SizedBox(height: 16),
              ...AppLanguage.values.map((lang) {
                final isSelected = _settingsStore.language == lang;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? VendorColors.lightOrange
                        : VendorColors.cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? VendorColors.primaryOrange
                          : VendorColors.border,
                    ),
                  ),
                  child: ListTile(
                    onTap: () {
                      _settingsStore.setLanguage(lang);
                      Navigator.of(ctx).pop();
                    },
                    title: Text(
                      lang.displayName,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? VendorColors.primaryOrange
                            : VendorColors.primaryText,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: VendorColors.primaryOrange,
                            size: 20,
                          )
                        : null,
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  void _showLegalModal({required String title, required String content}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: VendorColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.75,
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: VendorColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: VendorColors.primaryText,
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: VendorColors.border),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: Text(
                    content,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: VendorColors.primaryText,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VendorColors.action,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'Close',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      color: VendorColors.onAction,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _confirmLogoutPreview() {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Log out?',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: VendorColors.primaryText,
            ),
          ),
          content: Text(
            'You will be logged out of Passwala Business on this phone.',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: VendorColors.secondaryText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: VendorColors.secondaryText,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await VendorApi.instance.logout();
                VendorSync.instance.reset();
                if (!mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(
                    builder: (_) => const VendorWelcomeScreen(),
                  ),
                  (_) => false,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFC94F55),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Log Out',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  color: VendorColors.onAction,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const VendorNav(4),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          'App Settings',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: VendorColors.primaryText,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: VendorColors.primaryText),
      ),
      body: AppBackground(
        showAmbientGlow: false,
        child: ResponsiveLayout(
          padding: EdgeInsets.zero,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Section 1: App Preferences
                _buildSectionHeader('APPLICATION PREFERENCES'),
                SettingsGroupCard(
                  children: [
                    const _ThemeChooser(),
                    ListTile(
                      onTap: _showLanguageSelector,
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: VendorColors.lightOrange,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          LucideIcons.languages,
                          size: 18,
                          color: VendorColors.primaryOrange,
                        ),
                      ),
                      title: Text(
                        'Language',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      subtitle: Text(
                        _settingsStore.language.displayName,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                      trailing: const Icon(
                        LucideIcons.chevronRight,
                        size: 20,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                    ListTile(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) =>
                                const VendorNotificationPreferencesScreen(),
                          ),
                        );
                      },
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: VendorColors.lightOrange,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          LucideIcons.bellRing,
                          size: 18,
                          color: VendorColors.primaryOrange,
                        ),
                      ),
                      title: Text(
                        'Notification Preferences',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      subtitle: Text(
                        'Choose which alerts you get',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                      trailing: const Icon(
                        LucideIcons.chevronRight,
                        size: 20,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Section 3: Legal & About
                _buildSectionHeader('ABOUT & LEGAL'),
                SettingsGroupCard(
                  children: [
                    ListTile(
                      onTap: () {
                        _showLegalModal(
                          title: 'Passwala Merchant Agreement',
                          content:
                              '1. Acceptance of Terms: By registering as a merchant on Passwala, you agree to comply with merchant quality standards and fulfill customer orders in good faith.\n\n'
                              '2. Settlement Cycles: Customer payments collected via Passwala platform are disbursed to your verified bank account following successful order completion.\n\n'
                              '3. Prohibited Products: Vendors may not list counterfeit items, unverified pharmaceuticals, or goods prohibited by Indian law.\n\n'
                              '4. Customer Privacy: Customer details received for delivery purposes must be protected and never reused for unsolicited marketing.',
                        );
                      },
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: VendorColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          LucideIcons.fileText,
                          size: 18,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                      title: Text(
                        'Terms of Service',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      trailing: const Icon(
                        LucideIcons.chevronRight,
                        size: 20,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                    ListTile(
                      onTap: () {
                        _showLegalModal(
                          title: 'Merchant Privacy Policy',
                          content:
                              'Passwala respects your business privacy. We store registration certificates, tax identifiers, and banking details using encrypted vaults compliant with applicable IT rules.\n\n'
                              'Information collected is strictly utilized to authenticate business legitimacy and enable payment settlements.',
                        );
                      },
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: VendorColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.policy_outlined,
                          size: 18,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                      title: Text(
                        'Privacy Policy',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      trailing: const Icon(
                        LucideIcons.chevronRight,
                        size: 20,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                    ListTile(
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: VendorColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          LucideIcons.info,
                          size: 18,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                      title: Text(
                        'App Version',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      trailing: Text(
                        '$appVersion ($appBuild)',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Section 4: Log Out
                _buildSectionHeader('SESSION'),
                SettingsGroupCard(
                  children: [
                    ListTile(
                      onTap: _confirmLogoutPreview,
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          LucideIcons.logOut,
                          size: 18,
                          color: PassColor(0xFFC2343C, 0xFFDF868B),
                        ),
                      ),
                      title: Text(
                        'Log Out',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const PassColor(0xFFC2343C, 0xFFDF868B),
                        ),
                      ),
                      subtitle: Text(
                        'Log out of this phone',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                    ),
                    ListTile(
                      key: const Key('settings-delete-account'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const VendorDeleteAccountScreen(),
                        ),
                      ),
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.delete_forever_outlined,
                          size: 18,
                          color: PassColor(0xFFC2343C, 0xFFDF868B),
                        ),
                      ),
                      title: Text(
                        'Delete account',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const PassColor(0xFFC2343C, 0xFFDF868B),
                        ),
                      ),
                      subtitle: Text(
                        'Remove your business and its data',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 28),

                Center(
                  child: Text(
                    'Passwala Business • Built for Indian Merchants',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: VendorColors.secondaryText.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: VendorColors.secondaryText,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

/// Light, dark, or the same as the phone. Applies at once and is saved.
class _ThemeChooser extends StatelessWidget {
  const _ThemeChooser();

  static const _options = [
    (PassThemeMode.light, 'Light', Icons.light_mode_outlined),
    (PassThemeMode.dark, 'Dark', Icons.dark_mode_outlined),
    (PassThemeMode.system, 'Phone', Icons.brightness_auto_rounded),
  ];

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Theme',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: VendorColors.primaryText,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final (mode, label, icon) in _options) ...[
              if (mode != PassThemeMode.light) const SizedBox(width: 8),
              Expanded(child: _option(mode, label, icon)),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                'Festival colours',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: VendorColors.primaryText,
                ),
              ),
            ),
            Switch(
              key: const Key('festival-colours'),
              value: PassTheme.instance.festivalOn,
              activeTrackColor: VendorColors.primaryOrange,
              onChanged: PassTheme.instance.setFestivalOn,
            ),
          ],
        ),
      ],
    ),
  );

  Widget _option(PassThemeMode mode, String label, IconData icon) {
    final on = PassTheme.instance.mode == mode;
    final color = on ? VendorColors.primaryOrange : VendorColors.secondaryText;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        key: ValueKey('theme-${mode.name}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => PassTheme.instance.set(mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: on ? VendorColors.lightOrange : VendorColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: on
                  ? VendorColors.primaryOrange
                  : VendorColors.borderSubtle,
              width: on ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: 4),
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
