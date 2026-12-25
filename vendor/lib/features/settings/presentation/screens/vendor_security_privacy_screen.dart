import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/api/vendor_api.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../../core/services/biometric_service.dart';
import '../../data/vendor_settings_store.dart';
import '../widgets/settings_group_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../dashboard/presentation/widgets/vendor_tab_router.dart';

/// SCREEN 99 – SECURITY & PRIVACY SETTINGS
/// Configuration for login security, credentials placeholders, biometric toggles,
/// session overview and merchant data privacy disclosures.
class VendorSecurityPrivacyScreen extends StatefulWidget {
  const VendorSecurityPrivacyScreen({super.key});

  @override
  State<VendorSecurityPrivacyScreen> createState() =>
      _VendorSecurityPrivacyScreenState();
}

class _VendorSecurityPrivacyScreenState
    extends State<VendorSecurityPrivacyScreen> {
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

  Future<void> _setBiometric(bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    if (on) {
      final bio = BiometricService.instance;
      if (!await bio.isAvailable()) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'Set up a fingerprint, face or screen lock in your phone Settings first.',
              ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      // Prove it works before turning it on, so nobody gets locked out.
      final ok = await bio.authenticate(tr('Confirm to turn on app lock'));
      if (!ok) return;
    }
    _settingsStore.toggleBiometrics(on);
    messenger.showSnackBar(
      SnackBar(
        content: Text(tr(on ? 'App lock is on.' : 'App lock is off.')),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showChangePasswordModal() {
    final formKey = GlobalKey<FormState>();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool obscureNew = true;
    bool obscureConfirm = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: VendorColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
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
                        'Change Password',
                        style: GoogleFonts.poppins(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Set a new password for logging in with your email.',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // New Password
                      _buildModalLabel('New Password (min 8 characters) *'),
                      TextFormField(
                        controller: newPasswordController,
                        obscureText: obscureNew,
                        decoration: InputDecoration(
                          hintText: 'Enter new secure password',
                          prefixIcon: const Icon(
                            Icons.lock_reset_rounded,
                            size: 18,
                            color: VendorColors.secondaryText,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureNew ? LucideIcons.eyeOff : LucideIcons.eye,
                              size: 18,
                              color: VendorColors.secondaryText,
                            ),
                            onPressed: () =>
                                setModalState(() => obscureNew = !obscureNew),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: VendorColors.border,
                            ),
                          ),
                        ),
                        validator: trError((v) {
                          if (v == null || v.trim().length < 8) {
                            return 'Password must be at least 8 characters';
                          }
                          return null;
                        }),
                      ),
                      const SizedBox(height: 14),

                      // Confirm New Password
                      _buildModalLabel('Confirm New Password *'),
                      TextFormField(
                        controller: confirmPasswordController,
                        obscureText: obscureConfirm,
                        decoration: InputDecoration(
                          hintText: 'Re-enter new password',
                          prefixIcon: const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 18,
                            color: VendorColors.secondaryText,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureConfirm
                                  ? LucideIcons.eyeOff
                                  : LucideIcons.eye,
                              size: 18,
                              color: VendorColors.secondaryText,
                            ),
                            onPressed: () => setModalState(
                              () => obscureConfirm = !obscureConfirm,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: VendorColors.border,
                            ),
                          ),
                        ),
                        validator: trError((v) {
                          if (v != newPasswordController.text) {
                            return 'Passwords do not match';
                          }
                          return null;
                        }),
                      ),

                      const SizedBox(height: 24),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () async {
                            if (!formKey.currentState!.validate()) return;
                            final messenger = ScaffoldMessenger.of(context);
                            try {
                              await VendorApi.instance.setPassword(
                                newPasswordController.text,
                              );
                            } on VendorApiException catch (e) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    e.message,
                                    style: GoogleFonts.poppins(fontSize: 13),
                                  ),
                                  backgroundColor: VendorColors.action,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                              return;
                            }
                            _settingsStore.recordPasswordChangePreview();
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Password updated.',
                                  style: GoogleFonts.poppins(fontSize: 13),
                                ),
                                backgroundColor: VendorColors.action,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: VendorColors.action,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            'Update Password',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: VendorColors.onAction,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildModalLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 5),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: VendorColors.primaryText,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final security = _settingsStore.security;

    return Scaffold(
      bottomNavigationBar: const VendorNav(4),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          'Security & Privacy',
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
                // Session Banner
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: VendorColors.lightOrange,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const PassColor(0xFFCDEBEC, 0xFF385152),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.shield,
                        size: 18,
                        color: VendorColors.primaryOrange,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'App lock uses your phone fingerprint, face or screen lock. It asks every time the app opens or returns after a while.',
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: VendorColors.primaryOrange,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Section 1: Sign-in & Credentials
                _buildSectionHeader('LOGIN & CREDENTIALS'),
                SettingsGroupCard(
                  children: [
                    ListTile(
                      onTap: _showChangePasswordModal,
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: VendorColors.lightOrange,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.lock_reset_rounded,
                          size: 18,
                          color: VendorColors.primaryOrange,
                        ),
                      ),
                      title: Text(
                        'Change Password',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      subtitle: Text(
                        'Used when you log in with email',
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
                    SwitchListTile.adaptive(
                      value: security.biometricLoginEnabled,
                      activeTrackColor: VendorColors.glow,
                      onChanged: _setBiometric,
                      secondary: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: VendorColors.lightOrange,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.fingerprint_rounded,
                          size: 20,
                          color: VendorColors.primaryOrange,
                        ),
                      ),
                      title: Text(
                        'Biometric Login',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      subtitle: Text(
                        'Ask for fingerprint, face or screen lock when the app opens',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: VendorColors.secondaryText,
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
