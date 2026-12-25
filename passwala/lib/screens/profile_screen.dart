import 'package:passwala/theme/pass_theme.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:flutter/services.dart';
import '../constants/legal_texts.dart';
import 'account_deactivation_screen.dart';
import 'help_support_screen.dart';
import 'wallet_screen.dart';
import 'saved_addresses_screen.dart';
import 'package:passwala/theme/pass_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_colors.dart';
import '../services/api_service.dart';
import 'email_verify_screen.dart';
import '../services/notification_permission.dart';
import '../services/google_auth_service.dart';
import 'get_started_screen.dart';
import 'saved_items_screen.dart';
import '../widgets/look_settings_card.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 12: Profile Screen
///
/// Features:
/// 1. Profile Header:
///    - Profile avatar placeholder with user icon
///    - Name: "Welcome to Passwala" (Neutral guest state)
///    - Subtitle: "Manage your account and preferences."
///    - "Edit Profile" action
/// 2. Personal Information Section:
///    - Full Name, Email Address, Mobile Number (shows "Not added" until configured)
///    - Interactive local edit sheet ready for backend user profile integration
/// 3. My Addresses:
///    - Saved locations menu card
///    - Opens Saved Addresses (stored on the server)
/// 4. Saved Items:
///    - "No Saved Items Yet" empty state bottom sheet with "Explore Services" action
/// 5. Payment Methods:
///    - Informational placeholder explaining gateway integration in future update
/// 6. Notification Settings:
///    - UI toggles for Booking Updates, Offers & Announcements, Nearby Activity
/// 7. Help & Support:
///    - FAQ accordion & Support channel notice without invented phone/email
/// 8. Legal Information:
///    - Privacy Policy & Terms & Conditions placeholder views
/// 9. Logout:
///    - Separated red button with confirmation dialog and informational notice
/// 10. Bottom Navigation:
///    - 4 tabs: Home, Explore, Bookings, Profile (Active)
/// 11. Responsive Design:
///    - SafeArea, SingleChildScrollView, centered mock frame on > 600px screens
class ProfileScreen extends StatefulWidget {
  final VoidCallback? onHomeTap;
  final VoidCallback? onExploreTap;
  final VoidCallback? onBookingsTap;

  const ProfileScreen({
    super.key,
    this.onHomeTap,
    this.onExploreTap,
    this.onBookingsTap,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Local profile state (neutral guest by default)
  String _fullName = 'Not added';
  String _emailAddress = 'Not added';
  String _mobileNumber = 'Not added';
  bool _hasPassword = false;
  bool _emailVerified = false;
  bool _phoneNotificationsOn = false;

  // Notification toggles (local UI state only)
  bool _notifBookingUpdates = true;
  bool _notifOffersAnnouncements = true;
  bool _notifNearbyActivity = false;

  @override
  void initState() {
    super.initState();
    _loadSignedInUser();
    _loadNotifPrefs();
  }

  Future<void> _loadNotifPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final on = await NotificationPermission.isGranted();
    if (!mounted) return;
    setState(() {
      _phoneNotificationsOn = on;
      _notifBookingUpdates = prefs.getBool('notifBookingUpdates') ?? true;
      _notifOffersAnnouncements = prefs.getBool('notifOffers') ?? true;
      _notifNearbyActivity = prefs.getBool('notifNearby') ?? false;
    });
  }

  Future<void> _saveNotifPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifBookingUpdates', _notifBookingUpdates);
    await prefs.setBool('notifOffers', _notifOffersAnnouncements);
    await prefs.setBool('notifNearby', _notifNearbyActivity);
  }

  Future<void> _loadSignedInUser() async {
    final api = ApiService();
    final saved = await api.getCurrentUser();
    if (saved != null && mounted) _applyUser(saved);
    final fresh = await api.refreshProfile();
    if (fresh != null && mounted) _applyUser(fresh);
  }

  void _applyUser(Map<String, dynamic> user) {
    String pick(List<String> keys) {
      for (final k in keys) {
        final v = user[k]?.toString().trim() ?? '';
        if (v.isNotEmpty && v != 'null') return v;
      }
      return 'Not added';
    }

    setState(() {
      _fullName = pick(['displayName', 'name', 'full_name']);
      _emailAddress = pick(['email']);
      _mobileNumber = pick(['phoneNumber', 'phone']);
      _hasPassword = user['hasPassword'] == true;
      _emailVerified = user['emailVerified'] == true;
    });
  }

  /// Mail a code to the profile email and verify it.
  Future<void> _verifyEmail() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EmailVerifyScreen(email: _emailAddress),
      ),
    );
    if (ok == true && mounted) setState(() => _emailVerified = true);
    final fresh = await ApiService().refreshProfile();
    if (fresh != null && mounted) _applyUser(fresh);
  }

  /// Set or change the password used for email login.
  Future<void> _openPasswordSheet() async {
    if (_emailAddress == 'Not added') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add your email in Edit Profile first, then set a password.',
          ),
        ),
      );
      _openEditProfileSheet();
      return;
    }
    final pass = TextEditingController();
    final confirm = TextEditingController();
    String? error;
    bool saving = false;
    bool hide = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> save() async {
            final p = pass.text;
            if (p.length < 8 ||
                !RegExp(r'[A-Za-z]').hasMatch(p) ||
                !RegExp(r'\d').hasMatch(p)) {
              setSheet(
                () => error =
                    'Use at least 8 characters with a letter and a number.',
              );
              return;
            }
            if (p != confirm.text) {
              setSheet(() => error = 'Passwords do not match.');
              return;
            }
            setSheet(() {
              saving = true;
              error = null;
            });
            final r = await ApiService().setPassword(p);
            if (!ctx.mounted) return;
            if (!r.ok) {
              setSheet(() {
                saving = false;
                error = r.error ?? 'Could not save the password.';
              });
              return;
            }
            Navigator.of(ctx).pop();
            if (!mounted) return;
            setState(() => _hasPassword = true);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: const Color(0xFF2A855D),
                behavior: SnackBarBehavior.floating,
                content: Text(
                  _emailVerified
                      ? 'Password saved. You can now log in with $_emailAddress.'
                      : 'Password saved. Verify your email to log in with it.',
                ),
                action: _emailVerified
                    ? null
                    : SnackBarAction(
                        label: 'VERIFY',
                        textColor: AppColors.onAction,
                        onPressed: _verifyEmail,
                      ),
              ),
            );
          }

          InputDecoration deco(String label) => InputDecoration(
            labelText: label,
            prefixIcon: const Icon(LucideIcons.lock, size: 20),
            suffixIcon: IconButton(
              icon: Icon(
                hide
                    ? LucideIcons.eyeOff
                    : LucideIcons.eye,
                size: 20,
              ),
              onPressed: () => setSheet(() => hide = !hide),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.5,
              ),
            ),
          );

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _hasPassword ? 'Change Password' : 'Set Password',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _emailVerified
                      ? 'Log in with $_emailAddress and this password.'
                      : 'For $_emailAddress. Verify this email to log in with it.',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('new_password'),
                  controller: pass,
                  obscureText: hide,
                  decoration: deco('New password'),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('confirm_password'),
                  controller: confirm,
                  obscureText: hide,
                  decoration: deco('Confirm password'),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.red.shade700,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: saving ? null : save,
                    style: ElevatedButton.styleFrom(
                      shadowColor: const Color(0x14000000),
                      elevation: 4,
                      backgroundColor: AppColors.action,
                      foregroundColor: AppColors.onAction,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      saving ? 'Saving...' : 'Save Password',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  bool _loggingOut = false;

  Future<void> _logOut() async {
    if (_loggingOut) return;
    _loggingOut = true;
    await ApiService().logout();
    // Google sign-out can be slow; it does not need to block the screen.
    unawaited(GoogleAuthService().signOut());
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const GetStartedScreen()),
      (route) => false,
    );
  }

  /// Sends an OTP to [phone]; the number is saved only once the OTP is right.
  Future<void> _verifyMobile(String phone) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EmailVerifyScreen(email: phone, isPhone: true),
      ),
    );
    if (ok == true && mounted) setState(() => _mobileNumber = '+91$phone');
  }

  /// The first number of an account made with Google or email.
  Future<void> _openAddMobileSheet() async {
    final phone = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _AddMobileSheet(),
    );
    if (phone != null && mounted) await _verifyMobile(phone);
  }

  void _openEditProfileSheet() {
    final nameController = TextEditingController(
      text: _fullName == 'Not added' ? '' : _fullName,
    );
    final emailController = TextEditingController(
      text: _emailAddress == 'Not added' ? '' : _emailAddress,
    );
    // Only the 10 digits are editable; "+91" is a fixed label beside them,
    // so clearing the number never deletes the country code.
    final savedDigits = _mobileNumber.replaceAll(RegExp(r'\D'), '');
    final phoneController = TextEditingController(
      text: savedDigits.length > 10
          ? savedDigits.substring(savedDigits.length - 10)
          : savedDigits,
    );

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final content = Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.lightBg,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Edit Personal Information',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'A new email or mobile number is saved only after you verify it with a code.',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),

              // Full Name Field
              _buildModalTextField(
                label: 'Full Name',
                controller: nameController,
                hintText: 'Enter your full name',
                icon: LucideIcons.user,
              ),
              const SizedBox(height: 14),

              // Email Address Field
              _buildModalTextField(
                label: 'Email Address',
                controller: emailController,
                hintText: 'Enter your email address',
                icon: LucideIcons.mail,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 14),

              // Mobile Number Field
              _buildModalTextField(
                label: 'Mobile Number',
                controller: phoneController,
                hintText: '10-digit mobile number',
                icon: LucideIcons.phone,
                keyboardType: TextInputType.phone,
                countryCode: '+91',
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
              ),
              const SizedBox(height: 22),

              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () async {
                    final n = nameController.text.trim();
                    final e = emailController.text.trim().toLowerCase();
                    final p = phoneController.text.replaceAll(
                      RegExp(r'\D'),
                      '',
                    );
                    final newPhone = p.length > 10
                        ? p.substring(p.length - 10)
                        : p;
                    final oldEmail = _emailAddress == 'Not added'
                        ? ''
                        : _emailAddress.toLowerCase();
                    final oldDigits = _mobileNumber.replaceAll(
                      RegExp(r'\D'),
                      '',
                    );
                    final oldPhone = oldDigits.length > 10
                        ? oldDigits.substring(oldDigits.length - 10)
                        : oldDigits;
                    final emailChanged = e.isNotEmpty && e != oldEmail;
                    final phoneChanged =
                        newPhone.isNotEmpty && newPhone != oldPhone;
                    final messenger = ScaffoldMessenger.of(context);
                    void say(String text) => messenger.showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.error,
                        behavior: SnackBarBehavior.floating,
                        content: Text(
                          text,
                          style: GoogleFonts.poppins(color: AppColors.onAction),
                        ),
                      ),
                    );

                    if (emailChanged &&
                        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(e)) {
                      say('Enter a valid email address.');
                      return;
                    }
                    if (phoneChanged &&
                        !RegExp(r'^[6-9]\d{9}$').hasMatch(newPhone)) {
                      say('Enter a valid 10-digit mobile number.');
                      return;
                    }

                    final api = ApiService();
                    if (!await api.hasServerSession()) {
                      say('Please log in again to change your details.');
                      return;
                    }
                    if (n.isNotEmpty && n != _fullName) {
                      final r = await api.updateProfile(fullName: n);
                      if (!r.ok) {
                        say(r.error ?? 'Could not save your name.');
                        return;
                      }
                      if (mounted) setState(() => _fullName = n);
                    }
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (!mounted) return;

                    // Email and mobile change only after the code is right.
                    if (emailChanged) {
                      final ok = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => EmailVerifyScreen(email: e),
                        ),
                      );
                      if (ok == true && mounted) {
                        setState(() {
                          _emailAddress = e;
                          _emailVerified = true;
                        });
                      }
                    }
                    if (phoneChanged && mounted) await _verifyMobile(newPhone);
                  },
                  style: ElevatedButton.styleFrom(
                    shadowColor: const Color(0x14000000),
                    elevation: 4,
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.onAction,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Save Details',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
        if (!kIsWeb && Platform.isIOS) {
          return SafeArea(
            top: false,
            child: SingleChildScrollView(child: content),
          );
        }
        return content;
      },
    );
  }

  Widget _buildModalTextField({
    required String label,
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? countryCode,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          style: GoogleFonts.poppins(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: GoogleFonts.poppins(
              fontSize: 12.5,
              color: AppColors.textMuted,
            ),
            prefixIcon: countryCode == null
                ? Icon(icon, color: AppColors.textSecondary, size: 18)
                : Padding(
                    padding: const EdgeInsets.only(left: 12, right: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, color: AppColors.textSecondary, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          countryCode,
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 1,
                          height: 20,
                          color: AppColors.raised,
                        ),
                      ],
                    ),
                  ),
            filled: true,
            fillColor: AppColors.lightBg,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _openAddressesSheet() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SavedAddressesScreen()));
  }

  void _openSavedItemsSheet() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SavedItemsScreen()),
    );
  }

  Future<void> _openNotificationSettingsSheet() async {
    final on = await NotificationPermission.isGranted();
    if (!mounted) return;
    setState(() => _phoneNotificationsOn = on);
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.lightBg,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Notification Settings',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Choose what Passwala tells you about.',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  SwitchListTile(
                    key: const Key('phone_notifications_switch'),
                    secondary: _notifIcon(
                      LucideIcons.bellRing,
                      AppColors.primary,
                    ),
                    value: _phoneNotificationsOn,
                    activeThumbColor: AppColors.onAction,
                    activeTrackColor: AppColors.glow,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Allow Notifications',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      _phoneNotificationsOn
                          ? 'Passwala can send notifications to this phone'
                          : 'Off on this phone. Tap to turn on.',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    onChanged: (val) async {
                      // Show the new position at once; correct it if the
                      // phone says otherwise.
                      setState(() => _phoneNotificationsOn = val);
                      setSheetState(() {});
                      final bool on;
                      if (val) {
                        on = await NotificationPermission.turnOn(context);
                      } else {
                        on = await NotificationPermission.turnOff(context);
                      }
                      if (!mounted) return;
                      setState(() => _phoneNotificationsOn = on);
                      if (context.mounted) setSheetState(() {});
                    },
                  ),
                  const Divider(height: 18, color: AppColors.border),

                  SwitchListTile(
                    value: _notifBookingUpdates,
                    secondary: _notifIcon(
                      LucideIcons.calendarCheck,
                      const PassColor(0xFF2A66B8, 0xFF82ABE3),
                    ),
                    activeThumbColor: AppColors.onAction,
                    activeTrackColor: AppColors.glow,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Booking Updates',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Status changes on your bookings and orders',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    onChanged: (val) {
                      setState(() => _notifBookingUpdates = val);
                      _saveNotifPrefs();
                      setSheetState(() {});
                    },
                  ),
                  SwitchListTile(
                    value: _notifOffersAnnouncements,
                    secondary: _notifIcon(
                      LucideIcons.tag,
                      const PassColor(0xFFB92E63, 0xFFE184A8),
                    ),
                    activeThumbColor: AppColors.onAction,
                    activeTrackColor: AppColors.glow,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Offers & Announcements',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Curated highlights and community updates',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    onChanged: (val) {
                      setState(() => _notifOffersAnnouncements = val);
                      _saveNotifPrefs();
                      setSheetState(() {});
                    },
                  ),
                  SwitchListTile(
                    value: _notifNearbyActivity,
                    secondary: _notifIcon(
                      LucideIcons.navigation,
                      const PassColor(0xFF0B7F56, 0xFF79ECC3),
                    ),
                    activeThumbColor: AppColors.onAction,
                    activeTrackColor: AppColors.glow,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Nearby Activity',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Alerts when new events or services launch near you',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    onChanged: (val) {
                      setState(() => _notifNearbyActivity = val);
                      _saveNotifPrefs();
                      setSheetState(() {});
                    },
                  ),

                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.lightOrange,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'Your choices are saved on this phone.',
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
          },
        );
      },
    );
  }

  Widget _notifIcon(IconData icon, Color color) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 20, color: color),
    );
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  void _openLegalSheet(String title, String subtitle) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.lightBg,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                width: 58,
                height: 58,
                decoration: const BoxDecoration(
                  color: AppColors.lightOrange,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.fileText,
                  color: AppColors.primary,
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                LegalTexts.updated,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: AppColors.textPrimary,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    shadowColor: const Color(0x14000000),
                    elevation: 4,
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.onAction,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Close',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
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

  void _handleLogoutTap() {
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Log Out?',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        content: Text(
          'Are you sure you want to log out of your Passwala account?',
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dCtx).pop();
              _logOut();
            },
            style: ElevatedButton.styleFrom(
              shadowColor: const Color(0x14000000),
              elevation: 4,
              backgroundColor: const Color(0xFFC94F55),
              foregroundColor: AppColors.onAction,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Log Out',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isDesktop = mediaQuery.size.width > 600;

    Widget body = Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),

              // STEP 3: Profile Header
              _buildProfileHeader(),

              const SizedBox(height: 20),

              // STEP 4: Personal Information Section
              _buildPersonalInformation(),

              const SizedBox(height: 20),

              _buildSectionTitle('App settings'),
              const SizedBox(height: 10),
              const LookSettingsCard(),

              const SizedBox(height: 20),

              // STEP 5–9: Profile Menu Options
              _buildSectionTitle('Account & Activity'),
              const SizedBox(height: 10),

              _buildMenuCard(
                icon: LucideIcons.mapPinned,
                iconColor: AppColors.primary,
                bgColor: AppColors.lightOrange,
                title: 'My Addresses',
                subtitle: 'Manage your saved locations.',
                onTap: _openAddressesSheet,
              ),
              const SizedBox(height: 8),

              _buildMenuCard(
                icon: LucideIcons.bookmarkCheck,
                iconColor: const PassColor(0xFFB92E63, 0xFFE184A8),
                bgColor: const PassColor(0xFFFCE8F0, 0xFF381C27),
                title: 'Saved Items',
                subtitle: 'Your favourite places and services.',
                onTap: _openSavedItemsSheet,
              ),
              const SizedBox(height: 8),

              _buildMenuCard(
                icon: LucideIcons.wallet,
                iconColor: const PassColor(0xFF0B7F56, 0xFF79ECC3),
                bgColor: const PassColor(0xFFE2F5EC, 0xFF21332B),
                title: 'Passwala Pay',
                subtitle: 'Balance, refunds and payments.',
                onTap: () => _push(const WalletScreen()),
              ),
              const SizedBox(height: 8),

              _buildMenuCard(
                icon: LucideIcons.bellRing,
                iconColor: const PassColor(0xFF2A66B8, 0xFF82ABE3),
                bgColor: const PassColor(0xFFE6F0FC, 0xFF1C2938),
                title: 'Notifications',
                subtitle: 'Manage your notification preferences.',
                onTap: _openNotificationSettingsSheet,
              ),
              const SizedBox(height: 8),

              _buildMenuCard(
                icon: LucideIcons.keyRound,
                iconColor: AppColors.primary,
                bgColor: AppColors.lightOrange,
                title: _hasPassword ? 'Change Password' : 'Set Password',
                subtitle: 'For logging in with your email.',
                onTap: _openPasswordSheet,
              ),

              const SizedBox(height: 22),

              // STEP 9 & 10: Help, Support & Legal
              _buildSectionTitle('Support & Legal'),
              const SizedBox(height: 10),

              _buildMenuCard(
                icon: LucideIcons.lifeBuoy,
                iconColor: const PassColor(0xFF0A7480, 0xFF79E0EC),
                bgColor: AppColors.raised,
                title: 'Help',
                subtitle: "We're here to help you.",
                onTap: () => _push(const HelpSupportScreen()),
              ),
              const SizedBox(height: 8),

              _buildMenuCard(
                icon: LucideIcons.shieldCheck,
                iconColor: AppColors.primary,
                bgColor: AppColors.lightOrange,
                title: 'Privacy Policy',
                subtitle: 'Learn how your data is handled.',
                onTap: () =>
                    _openLegalSheet('Privacy Policy', LegalTexts.privacy),
              ),
              const SizedBox(height: 8),

              _buildMenuCard(
                icon: LucideIcons.scrollText,
                iconColor: const PassColor(0xFF9A5E00, 0xFFECBF79),
                bgColor: AppColors.lightOrange,
                title: 'Terms & Conditions',
                subtitle: 'Terms governing Passwala services.',
                onTap: () =>
                    _openLegalSheet('Terms & Conditions', LegalTexts.terms),
              ),

              const SizedBox(height: 24),

              // STEP 11: Logout Option
              _buildLogoutButton(),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: () => _push(const AccountDeactivationScreen()),
                  child: Text(
                    'Delete Account',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const PassColor(0xFFC2343C, 0xFFDF868B),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
    );

    if (!isDesktop) {
      return body;
    }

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

  /// STEP 3: Profile Header
  Widget _buildProfileHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Avatar Placeholder
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.violetSoft, AppColors.violetSoft],
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.surface, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(
                    LucideIcons.user,
                    color: AppColors.textPrimary,
                    size: 32,
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // User Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _fullName != 'Not added'
                          ? _fullName
                          : 'Welcome to Passwala',
                      style: GoogleFonts.poppins(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Manage your account and preferences.',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Edit Profile Action Pill
          SizedBox(
            width: double.infinity,
            height: 38,
            child: OutlinedButton.icon(
              onPressed: _openEditProfileSheet,
              icon: const Icon(LucideIcons.pencil, size: 15),
              label: Text(
                'Edit Profile',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.primary, width: 1.1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// STEP 4: Personal Information Section
  Widget _buildPersonalInformation() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Personal Information',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),

          _buildInfoRow(
            icon: LucideIcons.user,
            label: 'Full Name',
            value: _fullName,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(color: AppColors.border, height: 1),
          ),
          _buildInfoRow(
            icon: LucideIcons.mail,
            label: 'Email Address',
            value: _emailAddress,
          ),
          if (_emailAddress != 'Not added') ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: _emailVerified
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          LucideIcons.badgeCheck,
                          size: 15,
                          color: PassColor(0xFF0B7F56, 0xFF79ECC3),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Verified',
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: const PassColor(0xFF0B7F56, 0xFF79ECC3),
                          ),
                        ),
                      ],
                    )
                  : InkWell(
                      key: const Key('verify_email_link'),
                      onTap: _verifyEmail,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        child: Text(
                          'Not verified · Verify now',
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(color: AppColors.border, height: 1),
          ),
          _buildInfoRow(
            icon: LucideIcons.phone,
            label: 'Mobile Number',
            value: _mobileNumber,
          ),
          // The number is checked with an OTP at sign up, login
          // and every number change, so a saved number is always verified.
          if (RegExp(r'\d{10}').hasMatch(_mobileNumber)) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Row(
                key: const Key('phone_verified'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    LucideIcons.badgeCheck,
                    size: 15,
                    color: PassColor(0xFF0B7F56, 0xFF79ECC3),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Verified',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: const PassColor(0xFF0B7F56, 0xFF79ECC3),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_mobileNumber == 'Not added') ...[
            // An account made with Google has no number yet.
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                key: const Key('add_mobile'),
                onPressed: _openAddMobileSheet,
                icon: const Icon(LucideIcons.smartphone, size: 18),
                label: const Text('Add mobile number'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.action,
                  foregroundColor: AppColors.onAction,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(23),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    final bool isNotAdded = value == 'Not added';

    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: 10),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: isNotAdded ? FontWeight.w500 : FontWeight.w700,
              color: isNotAdded ? AppColors.textMuted : AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: 14.5,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget _buildMenuCard({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border, width: 1.1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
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
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              LucideIcons.chevronRight,
              size: 13,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  /// STEP 11: Logout Button
  Widget _buildLogoutButton() {
    return GestureDetector(
      onTap: _handleLogoutTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const PassColor(0xFFF2C4C6, 0xFF573234), width: 1.0),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              LucideIcons.logOut,
              color: PassColor(0xFFC2343C, 0xFFDF868B),
              size: 19,
            ),
            const SizedBox(width: 8),
            Text(
              'Log Out',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: const PassColor(0xFFC2343C, 0xFFDF868B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for a 10 digit number and returns it.
class _AddMobileSheet extends StatefulWidget {
  const _AddMobileSheet();

  @override
  State<_AddMobileSheet> createState() => _AddMobileSheetState();
}

class _AddMobileSheetState extends State<_AddMobileSheet> {
  final _phone = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _next() {
    final phone = _phone.text.trim();
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
      setState(() => _error = 'Enter a valid 10-digit mobile number.');
      return;
    }
    Navigator.of(context).pop(phone);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        24,
        20,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Add your mobile number',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'We send an OTP to check it is yours. Shops and drivers use it to reach you.',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            key: const Key('add_mobile_field'),
            controller: _phone,
            autofocus: true,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            onSubmitted: (_) => _next(),
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
            decoration: InputDecoration(
              prefixText: '+91  ',
              hintText: tr('10-digit mobile number'),
              errorText: _error == null ? null : tr(_error!),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              key: const Key('add_mobile_send'),
              onPressed: _next,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
              ),
              child: const Text('Send OTP'),
            ),
          ),
        ],
      ),
    );
  }
}
